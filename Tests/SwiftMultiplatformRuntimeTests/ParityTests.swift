import XCTest
#if canImport(Combine)
import Combine
#endif
@testable import SwiftMultiplatformRuntime
#if canImport(Observation)
import Observation
#endif

// Tests for the items that took compose/compiler, compose/runtime and runtime-retain/tracing/interop
// to full parity: pausable composition, error recovery, ReusableContentHost, bottom-up appliers,
// concurrent recomposition, hot reload and live literals, state delegates, SnapshotStateObserver,
// retain, @Published per property, and the macro's statement salting.

// MARK: - Helpers

final class Tracked: RememberObserver {
    static var remembered = 0, forgotten = 0, abandoned = 0
    static func reset() { remembered = 0; forgotten = 0; abandoned = 0 }
    let id: Int
    init(_ id: Int) { self.id = id }
    func onRemembered() { Tracked.remembered += 1 }
    func onForgotten() { Tracked.forgotten += 1 }
    func onAbandoned() { Tracked.abandoned += 1 }
}

/// A node with children, for applier tests.
func Box(_ name: String, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
         content: () -> Void) {
    ComposeNode(factory: { TNode(name) }, update: { u in u.set(name) { n, v in n.text = v } },
                file: file, line: line, column: column, content: content)
}

/// Builds the tree bottom-up only: children are attached before their parent.
final class BottomUpApplier: AbstractApplier<TNode> {
    var log: [String] = []
    override func insertBottomUp(index: Int, instance: TNode) {
        current.children.insert(instance, at: index)
        log.append(instance.name)
    }
    override func remove(index: Int, count: Int) { current.children.removeSubrange(index..<(index + count)) }
    override func move(from: Int, to: Int, count: Int) {
        let chunk = Array(current.children[from..<(from + count)])
        current.children.removeSubrange(from..<(from + count))
        current.children.insert(contentsOf: chunk, at: to)
    }
    override func onClear() { root.children.removeAll() }
}

struct TestError: Error, Equatable { let message: String }

class ParityTestCase: XCTestCase {
    var root: TNode!
    var recomposer: Recomposer!
    var composition: Composition!

    override func setUp() {
        root = TNode("root")
        recomposer = Recomposer()
        composition = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
        Tracked.reset()
    }

    override func tearDown() {
        composition.dispose()
        composition = nil
        recomposer = nil
    }

    func frame() {
        Snapshot.sendApplyNotifications()
        recomposer.performRecompose()
    }

    func drain(_ seconds: TimeInterval = 0.05) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }
}

// MARK: - 2.1.8 PausableComposition

/// Ours; Google's PausableCompositionTests are in their own file.
final class PausableSliceTests: ParityTestCase {
    private func content() {
        Restartable("root") {
            for i in 0..<5 {
                key(i) {
                    Restartable(i) {
                        _ = remember { Tracked(i) }
                        Leaf("item \(i)")
                    }
                }
            }
        }
    }

    func testComposesInSlicesAndAppliesAtOnce() {
        let paused = composition.setPausableContent { self.content() }
        var resumes = 0
        while !paused.resume(shouldPause: { true }) {
            resumes += 1
            XCTAssertTrue(root.children.isEmpty, "no node may be inserted before apply()")
            XCTAssertEqual(Tracked.remembered, 0, "no onRemembered before apply()")
            XCTAssertLessThan(resumes, 50)
        }
        #if os(Android) || os(Linux) || os(WASI)
        // As Compose: a slice runs every body that was put off before, so the items are one slice.
        XCTAssertEqual(resumes, 2)
        #else
        XCTAssertEqual(resumes, 6, "a slice for the content root, then one per item, the last one completes")
        #endif
        paused.apply()
        XCTAssertEqual(root.texts, (0..<5).map { "item \($0)" })
        XCTAssertEqual(Tracked.remembered, 5)
        composition.slotTable.validate()

        // The composition works normally afterwards.
        let label = mutableStateOf("x")
        composition.setContent { Restartable("l") { Leaf(label.value) } }
        label.value = "y"
        frame()
        XCTAssertEqual(root.texts, ["y"])
    }

    func testNeverPausingCompletesInOneResume() {
        let paused = composition.setPausableContent { self.content() }
        XCTAssertTrue(paused.resume(shouldPause: { false }))
        paused.apply()
        XCTAssertEqual(root.children.count, 5)
    }

    func testCancelAbandonsWhatWasComposed() {
        let paused = composition.setPausableContent { self.content() }
        for _ in 0..<3 { paused.resume(shouldPause: { true }) }   // composition root, content root, item 0
        paused.cancel()
        XCTAssertEqual(Tracked.remembered, 0)
        #if os(Android) || os(Linux) || os(WASI)
        XCTAssertEqual(Tracked.abandoned, 5, "the third slice composed every item")
        #else
        XCTAssertEqual(Tracked.abandoned, 1, "the one item composed so far is abandoned")
        #endif
        XCTAssertTrue(composition.isDisposed)
        XCTAssertTrue(root.children.isEmpty)
    }
}

// MARK: - 2.1.24 Error recovery

final class CompositionErrorTests: ParityTestCase {
    func testFailedPassIsAbandonedAndCompositionStaysUsable() {
        let value = mutableStateOf(1)
        var errors: [String] = []
        composition.onError = { errors.append(($0 as! TestError).message) }
        composition.setContent {
            Restartable("v") {
                let v = value.value
                if v < 0 { reportCompositionError(TestError(message: "negative \(v)")) }
                Leaf("value \(v)")
            }
        }
        XCTAssertEqual(root.texts, ["value 1"])

        value.value = -5
        frame()
        XCTAssertEqual(root.texts, ["value 1"], "the failed pass changed nothing")
        XCTAssertEqual(errors, ["negative -5"])
        XCTAssertEqual((composition.lastError as? TestError)?.message, "negative -5")
        XCTAssertEqual(recomposer.currentErrors.count, 1)
        XCTAssertTrue(recomposer.currentErrors[0].isRecoverable)
        XCTAssertFalse(composition.hasInvalidations, "no busy retry until new input")
        composition.slotTable.validate()

        value.value = 7
        frame()
        XCTAssertEqual(root.texts, ["value 7"], "recovers on the next change")
        recomposer.clearErrors()
        XCTAssertTrue(recomposer.currentErrors.isEmpty)
    }

    func testCatchingCompositionErrors() {
        var got: Int? = 5
        composition.setContent {
            let r: Int? = catchingCompositionErrors { () throws -> Int in throw TestError(message: "boom") }
            got = r
        }
        XCTAssertNil(got)
        XCTAssertEqual(composition.lastError as? TestError, TestError(message: "boom"))
        XCTAssertTrue(root.children.isEmpty)
    }

    func testInitialSetContentErrorLeavesNothingBehind() {
        composition.setContent {
            _ = remember { Tracked(1) }
            Leaf("a")
            reportCompositionError(TestError(message: "init"))
        }
        XCTAssertTrue(root.children.isEmpty)
        XCTAssertEqual(Tracked.remembered, 0)
        XCTAssertEqual(Tracked.abandoned, 1)
    }
}

// MARK: - 2.1.15 ReusableContentHost

final class ReusableContentHostTests: ParityTestCase {
    func testInactiveForgetsStateButKeepsNodes() {
        let active = mutableStateOf(true)
        var instances: [Int] = []
        var counter = 0
        composition.setContent {
            Restartable("host") {
                ReusableContentHost(active.value) {
                    let t = remember { counter += 1; return Tracked(counter) }
                    instances.append(t.id)
                    Leaf("content")
                }
            }
        }
        let node = root.children.first
        XCTAssertEqual(Tracked.remembered, 1)

        active.value = false
        frame()
        XCTAssertEqual(Tracked.forgotten, 1, "deactivation forgets remembered values")
        XCTAssertTrue(root.children.first === node, "nodes stay")
        composition.slotTable.validate()

        active.value = true
        frame()
        XCTAssertEqual(Tracked.remembered, 2, "state is recreated")
        XCTAssertEqual(instances.last, 2)
        XCTAssertTrue(root.children.first === node, "the node is reused, not recreated")
        XCTAssertEqual(root.children.count, 1)
        composition.slotTable.validate()
    }
}

// MARK: - 2.1.4 Applier top-down / bottom-up, AbstractApplier

final class ApplierTests: XCTestCase {
    func testBottomUpApplierAttachesChildrenFirst() {
        let root = TNode("root")
        let applier = BottomUpApplier(root: root)
        let show = mutableStateOf(true)
        let recomposer = Recomposer()
        let c = Composition(rootNode: root, applier: applier, recomposer: recomposer)
        defer { c.dispose() }
        c.setContent {
            Restartable("tree") {
                Box("outer") {
                    Box("inner") { if show.value { Leaf("a") } }
                    Leaf("b")
                }
            }
        }
        XCTAssertEqual(applier.log, ["leaf", "inner", "leaf", "outer"])
        XCTAssertEqual(root.children.map(\.name), ["outer"])
        XCTAssertEqual(root.children[0].children.map(\.name), ["inner", "leaf"])
        XCTAssertEqual(root.children[0].children[0].children.map(\.text), ["a"])

        show.value = false
        Snapshot.sendApplyNotifications()
        recomposer.performRecompose()
        XCTAssertTrue(root.children[0].children[0].children.isEmpty)
        show.value = true
        Snapshot.sendApplyNotifications()
        recomposer.performRecompose()
        XCTAssertEqual(root.children[0].children[0].children.map(\.text), ["a"])
    }

    func testDownUpTracksCurrent() {
        let a = TNode("a"), b = TNode("b")
        let applier = BottomUpApplier(root: a)
        applier.down(b)
        XCTAssertTrue(applier.current === b)
        applier.up()
        XCTAssertTrue(applier.current === a)
    }
}

// MARK: - 2.1.11 Concurrent recomposition

@MainActor
final class ConcurrentRecompositionTests: XCTestCase {
    func testRecomposesOffMainAndAppliesOnMain() async {
        let root = TNode("root")
        let recomposer = Recomposer()
        let c = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
        let text = mutableStateOf("a")
        var bodyThreads: [Bool] = []
        await c.setContentConcurrently {
            Restartable("t") {
                bodyThreads.append(Thread.isMainThread)
                Leaf(text.value)
            }
        }
        XCTAssertEqual(root.texts, ["a"])
        XCTAssertEqual(bodyThreads, [false], "composed off the main thread")

        text.value = "b"
        Snapshot.sendApplyNotifications()
        let applied = await c.recomposeConcurrently()
        XCTAssertTrue(applied)
        XCTAssertEqual(root.texts, ["b"])
        XCTAssertEqual(bodyThreads, [false, false])
        c.slotTable.validate()
        c.dispose()
    }

    #if !os(WASI)   // wasm: waits on a DispatchSemaphore for another thread
    func testInvalidationsDuringAConcurrentPassAreQueued() async {
        let root = TNode("root")
        let recomposer = Recomposer()
        let c = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
        let text = mutableStateOf("a")
        let gate = DispatchSemaphore(value: 0), parked = DispatchSemaphore(value: 0)
        var blockOnce = false
        c.setContent {
            Restartable("t") {
                if blockOnce { blockOnce = false; parked.signal(); gate.wait() }
                Leaf(text.value)
            }
        }
        text.value = "b"
        Snapshot.sendApplyNotifications()
        blockOnce = true
        async let pass: Bool = c.recomposeConcurrently()
        // While the background pass is parked, a new write invalidates the scope again.
        while parked.wait(timeout: .now()) == .timedOut { await Task.yield() }
        XCTAssertTrue(c.isComposingConcurrently)
        text.value = "c"
        Snapshot.sendApplyNotifications()
        gate.signal()
        _ = await pass
        XCTAssertEqual(root.texts, ["b"], "the pass composed what it saw")
        XCTAssertTrue(c.hasInvalidations, "the queued invalidation was replayed")
        recomposer.performRecompose()
        XCTAssertEqual(root.texts, ["c"])
        c.dispose()
    }

    func testDisposeDuringAConcurrentPass() async {
        let root = TNode("root")
        let recomposer = Recomposer()
        let c = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
        let text = mutableStateOf("a")
        let gate = DispatchSemaphore(value: 0), parked = DispatchSemaphore(value: 0)
        var blockOnce = false
        var forgotten = 0
        c.setContent {
            Restartable("t") {
                DisposableEffect(0) { { forgotten += 1 } }
                if blockOnce { blockOnce = false; parked.signal(); gate.wait() }
                Leaf(text.value)
            }
        }
        text.value = "b"
        Snapshot.sendApplyNotifications()
        blockOnce = true
        async let pass: Bool = c.recomposeConcurrently()
        while parked.wait(timeout: .now()) == .timedOut { await Task.yield() }
        c.dispose()
        gate.signal()
        _ = await pass
        XCTAssertTrue(c.isDisposed)
        XCTAssertEqual(forgotten, 1, "the effect ended once")
        XCTAssertTrue(root.children.isEmpty)
    }
    #endif

    func testRecomposerRecomposesAllDirtyCompositionsConcurrently() async {
        let recomposer = Recomposer()
        let roots = [TNode("r1"), TNode("r2")]
        let state = mutableStateOf(0)
        let comps = roots.map { r in Composition(rootNode: r, applier: TApplier(r), recomposer: recomposer) }
        for c in comps { c.setContent { Restartable("x") { Leaf("v\(state.value)") } } }
        state.value = 1
        let did = await recomposer.performRecomposeConcurrently()
        XCTAssertTrue(did)
        XCTAssertEqual(roots.map { $0.texts }, [["v1"], ["v1"]])
        for c in comps { c.dispose() }
    }
}

// MARK: - 1.14 Hot reload and live literals

final class HotReloadTests: ParityTestCase {
    func testHotReloadRerunsEveryBodyAndKeepsState() {
        var runs = 0
        var ids: [ObjectIdentifier] = []
        composition.setContent {
            Restartable("outer") {
                Restartable("inner") {
                    runs += 1
                    ids.append(ObjectIdentifier(remember { Tracked(0) }))
                    Leaf("x")
                }
            }
        }
        XCTAssertEqual(runs, 1)
        HotReloader.hotReload()
        XCTAssertEqual(runs, 2, "skipping is disabled for a hot reload")
        XCTAssertEqual(Set(ids).count, 1, "remembered state survives")
        XCTAssertEqual(Tracked.forgotten, 0)
        frame()
        XCTAssertEqual(runs, 2, "normal skipping afterwards")
    }

    func testInvalidateGroupsWithKey() {
        var a = 0, b = 0
        composition.setContent {
            restartable(4242, []) { a += 1; Leaf("a") }
            restartable(4343, []) { b += 1; Leaf("b") }
        }
        HotReloader.invalidateGroups(withKey: 4242)
        frame()
        XCTAssertEqual(a, 2)
        XCTAssertEqual(b, 1)
    }

    func testResetDropsState() {
        composition.setContent { _ = remember { Tracked(1) }; Leaf("x") }
        HotReloader.reset()
        XCTAssertEqual(Tracked.forgotten, 1)
        XCTAssertEqual(Tracked.remembered, 2)
        XCTAssertEqual(root.texts, ["x"])
    }

    func testLiveLiteralUpdateRecomposesReaders() {
        composition.setContent {
            Restartable("lit") { Leaf(liveLiteral("ParityTests.title", "hello")) }
        }
        XCTAssertEqual(root.texts, ["hello"])
        LiveLiterals.update("ParityTests.title", "edited")
        frame()
        XCTAssertEqual(root.texts, ["edited"])
        LiveLiterals.resetAll()
        frame()
        XCTAssertEqual(root.texts, ["hello"])
        XCTAssertTrue(LiveLiterals.keys.contains("ParityTests.title"))
    }

    func testLiveLiteralsMacroRewritesArguments() {
        composition.setContent { LiteralScreen() }
        XCTAssertEqual(root.texts, ["greeting", "3"])
        let keys = LiveLiterals.keys.filter { $0.hasPrefix("ParityTests.swift:") }
        XCTAssertEqual(keys.count, 2, "\(LiveLiterals.keys)")
        // A String override only fits the String literal; the Int literal keeps its source value.
        for k in keys { LiveLiterals.update(k, "changed") }
        frame()
        XCTAssertEqual(root.texts, ["changed", "3"])
        LiveLiterals.resetAll()
        frame()
        XCTAssertEqual(root.texts, ["greeting", "3"])
    }
}

@LiveLiterals @Composable
private func LiteralScreen() {
    Leaf("greeting")
    Leaf(String(3))
}

// MARK: - 2.2.4 State delegates

final class StateDelegateTests: ParityTestCase {
    func testByReadsAndWritesState() {
        let state = mutableStateOf(1)
        @By(state) var value
        value += 1
        XCTAssertEqual(state.value, 2)
        let derived = derivedStateOf { state.value * 10 }
        @By(derived) var tens
        XCTAssertEqual(tens, 20)
    }

    func testRememberedKeepsStateAcrossRecompositions() {
        var states: [ObjectIdentifier] = []
        let tick = mutableStateOf(0)
        composition.setContent {
            Restartable("r") {
                _ = tick.value
                @Remembered var count = 10
                @Remembered var other = "x"
                states.append(ObjectIdentifier($count))
                if count == 10 { count = 11 }
                Leaf("\(count) \(other)")
            }
        }
        tick.value = 1
        frame()
        XCTAssertEqual(Set(states).count, 1, "same MutableState on every run")
        XCTAssertEqual(root.texts, ["11 x"])
    }
}

// MARK: - 2.2.16 SnapshotStateObserver

final class SnapshotStateObserverTests: XCTestCase {
    final class Scope {}

    func testCallsBackForTheScopeThatReadTheState() {
        let a = mutableStateOf(0), b = mutableStateOf(0)
        var fired: [String] = []
        let observer = SnapshotStateObserver { $0() }
        observer.start()
        defer { observer.stop() }
        let s1 = Scope(), s2 = Scope()
        let first: (Scope) -> Void = { _ in fired.append("s1") }
        observer.observeReads(s1, onValueChangedForScope: first) { _ = a.value }
        observer.observeReads(s2, onValueChangedForScope: { _ in fired.append("s2") }) {
            _ = b.value
            observer.withNoObservations { _ = a.value }
        }
        a.value = 1
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(fired, ["s1"])

        // Observing again with the same callback replaces the reads.
        observer.observeReads(s1, onValueChangedForScope: first) { _ = b.value }
        a.value = 2
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(fired, ["s1"])
        b.value = 1
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(fired.sorted(), ["s1", "s1", "s2"])

        observer.clear(s1)
        b.value = 2
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(fired.filter { $0 == "s1" }.count, 2)
        observer.clearIf { _ in true }
        b.value = 3
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(fired.count, 4)
    }
}

// MARK: - 4.1 retain

final class RetainProbe: RetainObserver {
    var log: [String] = []
    func onRetained() { log.append("retained") }
    func onEnteredComposition() { log.append("entered") }
    func onExitedComposition() { log.append("exited") }
    func onRetired() { log.append("retired") }
    func onUnused() { log.append("unused") }
}

/// Ours; Google's RetainTests are in their own file.
final class RetainParityTests: ParityTestCase {
    override func frame() { recomposer.frameClock.sendFrame(recomposer.frameClock.lastFrameNanos + 16_000_000); super.frame() }

    /// Content under a store, shown or not.
    private func page(_ show: MutableState<Bool>, _ store: RetainedValuesStore, _ seen: @escaping (RetainProbe) -> Void) {
        Restartable("page") {
            if show.value { LocalRetainedValuesStoreProvider(store) { seen(SwiftMultiplatformRuntime.retain { RetainProbe() }) } }
        }
    }

    func testValuesOfContentThatLeavesAreKept() {
        let store = ManagedRetainedValuesStore(), show = mutableStateOf(true)
        var seen: [RetainProbe] = []
        composition.setContent { self.page(show, store) { seen.append($0) } }
        let first = seen[0]
        XCTAssertEqual(first.log, ["retained", "entered"])
        frame()
        XCTAssertFalse(store.isRetainingExitedValues, "not while its content is composed")

        show.value = false; frame()
        XCTAssertEqual(first.log, ["retained", "entered", "exited"])
        XCTAssertEqual(store.keptCount, 1)

        show.value = true; frame(); frame()
        XCTAssertTrue(seen.last === first, "the same instance comes back")
        XCTAssertEqual(first.log, ["retained", "entered", "exited", "entered"])
        XCTAssertEqual(store.keptCount, 0)

        store.disableRetainingExitedValues()
        show.value = false; frame()
        XCTAssertEqual(first.log.last, "retired")
    }

    func testAValueThatLeavesAloneIsRetired() {
        let store = ManagedRetainedValuesStore(), show = mutableStateOf(true)
        var probe: RetainProbe?
        composition.setContent {
            LocalRetainedValuesStoreProvider(store) { Restartable("r") { if show.value { probe = SwiftMultiplatformRuntime.retain { RetainProbe() } } } }
        }
        frame()
        show.value = false; frame()
        XCTAssertEqual(probe?.log, ["retained", "entered", "exited", "retired"], "its content is still there")
    }

    func testWhatNobodyTookBackIsRetired() {
        let store = ManagedRetainedValuesStore(), show = mutableStateOf(true), both = mutableStateOf(true)
        var second: RetainProbe?
        composition.setContent {
            Restartable("page") {
                if show.value {
                    LocalRetainedValuesStoreProvider(store) {
                        _ = SwiftMultiplatformRuntime.retain { RetainProbe() }
                        if both.value { second = SwiftMultiplatformRuntime.retain { RetainProbe() } }
                    }
                }
            }
        }
        frame()
        show.value = false; frame()
        both.value = false; show.value = true; frame(); frame()
        XCTAssertEqual(second?.log.last, "retired")
        XCTAssertEqual(store.keptCount, 0)
    }

    func testARegistryKeepsEachChild() {
        let registry = RetainedValuesStoreRegistry(), tab = mutableStateOf(0)
        var seen: [Int: [RetainProbe]] = [:]
        composition.setContent {
            Restartable("tabs") { let t = tab.value; key(t) { registry.LocalRetainedValuesStoreProvider(t) { seen[t, default: []].append(SwiftMultiplatformRuntime.retain { RetainProbe() }) } } }
        }
        frame(); tab.value = 1; frame(); frame(); tab.value = 0; frame(); frame()
        XCTAssertTrue(seen[0]!.first === seen[0]!.last)
        registry.clearChild(1)
        XCTAssertEqual(seen[1]!.last!.log.last, "retired")
    }

    func testRetainedContentHostKeepsValuesWhileInactive() {
        let active = mutableStateOf(true)
        var seen: [RetainProbe] = []
        composition.setContent {
            Restartable("r") {
                RetainedContentHost(active.value) {
                    seen.append(SwiftMultiplatformRuntime.retain { RetainProbe() })
                    Leaf("content")
                }
            }
        }
        active.value = false
        frame()
        XCTAssertTrue(root.children.isEmpty, "inactive content leaves the composition")
        active.value = true
        frame()
        XCTAssertEqual(root.texts, ["content"])
        XCTAssertTrue(seen.first === seen.last, "the retained value came back")
        XCTAssertFalse(seen[0].log.contains("retired"))
    }

    func testAnAbandonedPassUsesTheValueUp() {
        let store = ManagedRetainedValuesStore(), show = mutableStateOf(true)
        var seen: [RetainProbe] = []
        let content: () -> Void = { self.page(show, store) { seen.append($0) } }
        composition.setContent(content)
        frame()
        show.value = false; frame()
        show.value = true
        composition.precompose(content, reuse: false).abandon()
        XCTAssertEqual(store.keptCount, 0)
        XCTAssertEqual(seen[0].log.last, "unused")
    }
}

// MARK: - 4.5 @Published per property, 2.4.7 locals outside composition

#if canImport(Combine)
final class PublishedModel: ObservableObject {
    @Published var name = "a"
    @Published var other = 0
}

final class PublishedTests: ParityTestCase {
    func testOnlyThePropertyReadRecomposes() {
        let model = PublishedModel()
        var runs = 0
        composition.setContent {
            Restartable("p") {
                runs += 1
                Leaf(collectAsState(model, \.$name))
            }
        }
        XCTAssertEqual(root.texts, ["a"])
        model.other = 5
        drain()
        frame()
        XCTAssertEqual(runs, 1, "another property's change doesn't recompose")
        model.name = "b"
        drain()
        frame()
        XCTAssertEqual(root.texts, ["b"])
        XCTAssertEqual(runs, 2)
    }
}
#endif

final class LocalDefaultTests: XCTestCase {
    func testDefaultValueIsReadableOutsideComposition() {
        let local = compositionLocalOf { 42 }
        XCTAssertEqual(local.defaultValue, 42)
    }

    func testDisallowComposableCallsPassesValuesThrough() {
        XCTAssertEqual(disallowComposableCalls { 7 }, 7)
    }
}

// MARK: - 1.19 Statement salting in @Composable bodies

private var siteRecords: [Int] = []
private func site(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    siteRecords.append(siteKey(file, line, column))
}

@Composable
private func SaltedStatements(items: [Int]) {
    site()
    guard !items.isEmpty else { return }
    site()
    items.prefix(1).forEach {
        site()
        _ = $0
        site()
    }
    for i in items {
        if i > 100 { break }
        site()
    }
    site()
}

@Composable
private func WrappedLocals(show: Bool, out: @escaping (MutableState<Int>, MutableState<String>) -> Void) {
    if show { Leaf("first") }
    @Remembered var a = 1
    @Remembered var b = "b"
    out($a, $b)
}

final class StatementSaltingTests: XCTestCase {
    func testStatementsWithDollarZeroAndGuardGetTheirOwnSites() {
        siteRecords = []
        let root = TNode("root")
        let c = Composition(rootNode: root, applier: TApplier(root), recomposer: nil)
        c.setContent { SaltedStatements(items: [1, 2]) }
        c.dispose()
        // site() x7: before guard, after guard, two inside forEach, loop (2 iterations, each its own), last.
        XCTAssertEqual(siteRecords.count, 7)
        XCTAssertEqual(Set(siteRecords).count, 7, "\(siteRecords)")
        XCTAssertNotEqual(siteRecords[2], siteRecords[3], "two statements in a $0 closure differ")
        XCTAssertNotEqual(siteRecords[4], siteRecords[5], "each turn of a loop has its own (as the groups of Kotlin's compiler)")

        let first = siteRecords
        siteRecords = []
        let c2 = Composition(rootNode: root, applier: TApplier(root), recomposer: nil)
        c2.setContent { SaltedStatements(items: [1, 2]) }
        c2.dispose()
        XCTAssertEqual(siteRecords, first, "deterministic")
    }

    func testPropertyWrapperLocalsKeepTheirStateWhenSiblingsChange() {
        let root = TNode("root")
        let recomposer = Recomposer()
        let c = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
        let show = mutableStateOf(true)
        var seen: [(ObjectIdentifier, ObjectIdentifier)] = []
        c.setContent {
            WrappedLocals(show: show.value) { a, b in seen.append((ObjectIdentifier(a), ObjectIdentifier(b))) }
        }
        show.value = false
        Snapshot.sendApplyNotifications()
        recomposer.performRecompose()
        show.value = true
        Snapshot.sendApplyNotifications()
        recomposer.performRecompose()
        XCTAssertEqual(seen.count, 3)
        XCTAssertNotEqual(seen[0].0, seen[0].1)
        XCTAssertTrue(seen.allSatisfy { $0 == seen[0] }, "each wrapper keeps its own state")
        c.dispose()
    }
}

// MARK: - Compose's `used` flag

#if canImport(Observation)
@Observable private final class Observed { var count = 0 }
#endif

final class UsedScopeTests: ParityTestCase {
    /// A derived state's own states are reported to the app's read observers, not to the composition: a body that reads only the derived
    /// state runs again when its value changes, and only then.
    func testAReaderOfADerivedStateRunsOnlyWhenItsValueChanges() {
        let count = mutableStateOf(0)
        let positive = derivedStateOf { count.value > 0 }
        var seen: [Bool] = []
        composition.setContent { restartable(1, []) { seen.append(positive.value) } }
        count.value = -1
        frame()
        XCTAssertEqual(seen, [false])
        count.value = 1
        frame()
        XCTAssertEqual(seen, [false, true])
        count.value = 2
        frame()
        XCTAssertEqual(seen, [false, true])
        // Also when the pass that read it took it from the cache, inside a snapshot the app observes.
        var states: [StateObject] = []
        Snapshot.observe(readObserver: { states.append($0) }) { _ = positive.value }
        XCTAssertEqual(states.map(ObjectIdentifier.init), [ObjectIdentifier(positive), ObjectIdentifier(count)])
    }

    /// Only a scope that read something is kept: `invalidateAll` runs those again, as Compose's does.
    func testOnlyAScopeThatReadRunsAgain() {
        let state = mutableStateOf(0)
        var plain = 0, reads = 0
        composition.setContent {
            restartable(1, []) { plain += 1 }
            restartable(2, []) { reads += 1; _ = state.value }
        }
        composition.invalidateAll()
        frame()
        XCTAssertEqual(plain, 1)
        XCTAssertEqual(reads, 2)
    }

    func testAScopeAskedForIsKept() {
        var runs = 0
        var scope: RecomposeScope?
        composition.setContent { restartable(1, []) { runs += 1; scope = currentRecomposeScope } }
        scope?.invalidate()
        frame()
        XCTAssertEqual(runs, 2)
    }

    #if canImport(Observation)
    func testAnObservableReadKeepsTheScope() {
        let model = Observed()
        var seen: [Int] = [], plain = 0
        composition.setContent {
            restartable(1, []) { plain += 1 }
            restartable(2, []) { seen.append(model.count) }
        }
        for i in 1...2 {
            model.count = i
            drain()
            frame()
        }
        XCTAssertEqual(seen, [0, 1, 2])
        XCTAssertEqual(plain, 1)
    }
    #endif

    /// A group with the key that was not kept runs again through what is around it, and nothing else does.
    func testInvalidatingAnUnusedGroupGoesThroughTheScopeAroundIt() {
        let state = mutableStateOf(0)
        var outer = 0, inner = 0, other = 0
        composition.setContent {
            restartable(1, []) {
                outer += 1; _ = state.value
                restartable(2, []) { restartable(3, []) { inner += 1 } }
                restartable(4, []) { other += 1 }
            }
        }
        HotReloader.invalidateGroups(withKey: 3)
        frame()
        XCTAssertEqual([outer, inner, other], [2, 2, 1])
    }
}

// MARK: - Compose's cancel and join

final class RecomposerCancelTests: ParityTestCase {
    #if !os(WASI)   // wasm: under WasmKit the executor sits out a long sleep before it runs what would cancel it
    @MainActor
    func testCancelEndsTheEffectsAndJoinWaitsForThem() async {
        var ended = false
        composition.setContent {
            LaunchedEffect(0) { _ in
                try? await Task.sleep(nanoseconds: 3_600_000_000_000)
                ended = true
            }
        }
        await Task.yield()
        XCTAssertFalse(ended)
        recomposer.cancel()
        await recomposer.join()
        XCTAssertTrue(ended)
        XCTAssertEqual(recomposer.currentState, .shutDown)
    }
    #endif
}
