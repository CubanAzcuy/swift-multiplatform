#if canImport(Combine)
import Combine
#endif
import Observation
import Foundation
import XCTest
@testable import SwiftMultiplatformRuntime

@Observable
final class CounterModel {
    var count = 0
    var other = 0
}

#if canImport(ObjectiveC)
final class KVOModel: NSObject {
    @objc dynamic var title = "a"
}
#endif

final class Probe: RememberObserver {
    var events: [String] = []
    func onRemembered() { events.append("remembered") }
    func onForgotten() { events.append("forgotten") }
    func onAbandoned() { events.append("abandoned") }
}

final class BridgeTests: XCTestCase {
    var root: TNode!
    var recomposer: Recomposer!
    var composition: Composition!

    override func setUp() {
        root = TNode("root")
        recomposer = Recomposer()
        composition = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
    }

    override func tearDown() { composition.dispose(); recomposer.cancel() }

    private func frame() {
        recomposer.performRecompose()
        composition.slotTable.validate()
    }

    /// Runs the main queue briefly so DispatchQueue.main.async hops and Tasks complete.
    private func drain(_ seconds: TimeInterval = 0.05) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    // MARK: Deferred edits

    func testPrecomposeHasNoSideEffectsUntilApplied() {
        let probe = Probe()
        let pending = composition.precompose({
            _ = remember { probe }
            Leaf("x")
        }, reuse: false)
        XCTAssertTrue(root.children.isEmpty, "nodes are inserted only on apply")
        XCTAssertTrue(probe.events.isEmpty)
        pending.apply()
        XCTAssertEqual(root.texts, ["x"])
        XCTAssertEqual(probe.events, ["remembered"])
    }

    func testAbandonRestoresPreviousComposition() {
        composition.setContent { Leaf("a"); Leaf("b") }
        let probe = Probe()
        let pending = composition.precompose({
            _ = remember { probe }
            Leaf("c")
        }, reuse: false)
        pending.abandon()
        XCTAssertEqual(root.texts, ["a", "b"])
        XCTAssertEqual(probe.events, ["abandoned"])
        composition.slotTable.validate()
        composition.setContent { Leaf("b") }
        XCTAssertEqual(root.texts, ["b"])
    }

    // MARK: Lifecycle

    func testLifecycleEffectsFollowHostState() {
        let lifecycle = Lifecycle()
        var log: [String] = []
        composition.setContent {
            CompositionLocalProvider(LocalLifecycle.provides(lifecycle)) {
                LifecycleStartEffect("k") {
                    log.append("start")
                    return { log.append("stop") }
                }
                LifecycleEventEffect(.onResume) { log.append("resume") }
            }
        }
        lifecycle.moveTo(.resumed)
        lifecycle.moveTo(.created)
        lifecycle.moveTo(.started)
        composition.dispose()
        XCTAssertEqual(log, ["start", "resume", "stop", "start", "stop"])
    }

    // MARK: Swift Observation

    func testAutomaticObservationTrackingWithoutWrapper() {
        let model = CounterModel()
        var inner = 0
        composition.setContent {
            Restartable { inner += 1; Leaf("count \(model.count)") }      // plain read, no observed { }
        }
        XCTAssertEqual(root.texts, ["count 0"])
        model.count = 5
        drain()
        frame()
        XCTAssertEqual(root.texts, ["count 5"])
        XCTAssertEqual(inner, 2)
        model.other = 1                                                    // not read
        drain()
        XCTAssertFalse(composition.hasInvalidations)
    }

    func testObservedRecomposesOnlyTheReadingScope() {
        // Exact scoping needs automatic tracking off (Observation merges nested trackers).
        ComposeObservation.isAutomaticTrackingEnabled = false
        defer { ComposeObservation.isAutomaticTrackingEnabled = true }
        let model = CounterModel()
        var outer = 0
        composition.setContent {
            outer += 1
            Restartable { Leaf("count \(observed { model.count })") }
        }
        model.count = 3
        drain()
        frame()
        XCTAssertEqual(root.texts, ["count 3"])
        XCTAssertEqual(outer, 1, "only the scope that read the property recomposed")
        model.other = 1           // not read: no invalidation
        drain()
        XCTAssertFalse(composition.hasInvalidations)
    }

    // MARK: KVO

    #if canImport(ObjectiveC)
    func testKVOStateUpdatesAndStopsWhenRemoved() {
        let model = KVOModel()
        let show = mutableStateOf(true)
        composition.setContent {
            if show.value { Leaf(observeAsState(model, \.title)) }
        }
        model.title = "b"
        frame()
        XCTAssertEqual(root.texts, ["b"])
        show.value = false
        frame()
        model.title = "c"
        XCTAssertFalse(composition.hasInvalidations)
    }

    /// Nothing reads the state once it left, so the observer itself is asked.
    func testKVOStateStopsObservingWhenForgotten() {
        let model = KVOModel()
        let kvo = KVOState(model, \.title)
        kvo.onRemembered()
        model.title = "b"
        XCTAssertEqual(kvo.state.value, "b")
        kvo.onForgotten()
        model.title = "z"
        XCTAssertEqual(kvo.state.value, "b")
    }
    #endif

    // MARK: Combine / AsyncSequence

    #if canImport(Combine)
    func testCollectAsStateFromCurrentValueSubject() {
        let subject = CurrentValueSubject<Int, Never>(1)
        composition.setContent { Leaf("v\(collectAsState(subject))") }
        XCTAssertEqual(root.texts, ["v1"])
        subject.send(2)
        frame()
        XCTAssertEqual(root.texts, ["v2"])
    }
    #endif

    func testCollectAsStateFromAsyncStreamIsCancelledWithComposition() {
        let (stream, continuation) = AsyncStream<Int>.makeStream()
        composition.setContent { Leaf("v\(collectAsState(stream, initial: 0))") }
        continuation.yield(5)
        drain()
        frame()
        XCTAssertEqual(root.texts, ["v5"])
        let ended = expectation(description: "collector cancelled")
        continuation.onTermination = { if case .cancelled = $0 { ended.fulfill() } }
        composition.dispose()
        wait(for: [ended], timeout: 1)
    }

    #if canImport(Combine)
    func testObservedObjectRecomposesItsScope() {
        final class Model: ObservableObject { @Published var n = 0 }
        let model = Model()
        composition.setContent { Leaf("v\(observedObject(model).n)") }
        XCTAssertEqual(root.texts, ["v0"])
        model.n = 1
        drain()
        frame()
        XCTAssertEqual(root.texts, ["v1"])
    }
    #endif
}

/// Same call site in both compositions, as an item's content is when it comes back.
func SavedToggle(_ registry: SaveableStateRegistry, _ out: (MutableState<Bool>) -> Void) {
    CompositionLocalProvider(LocalSaveableStateRegistry.provides(registry)) {
        let s = rememberSaveable { mutableStateOf(false) }
        out(s)
        Leaf(s.value ? "on" : "off")
    }
}

final class SaveableTests: XCTestCase {
    func testRememberSaveableRestoresAcrossCompositions() {
        let registry = SaveableStateRegistry()
        var selected: MutableState<Bool>!
        let root1 = TNode("r1")
        let first = Composition(rootNode: root1, applier: TApplier(root1), recomposer: nil)
        first.setContent { SavedToggle(registry) { selected = $0 } }
        selected.value = true
        let saved = registry.performSave()     // what a lazy list does before recycling the item
        first.dispose()

        let restoredRegistry = SaveableStateRegistry(restored: saved)
        let root2 = TNode("r2")
        let second = Composition(rootNode: root2, applier: TApplier(root2), recomposer: nil)
        second.setContent { SavedToggle(restoredRegistry) { _ in } }
        XCTAssertEqual(root2.texts, ["on"])
        second.dispose()
    }

    func testRecomposingUnchangedKeyedContentMovesNoNodes() {
        let items = mutableStateOf(Array(0..<200))
        let root = TNode("r")
        let applier = TApplier(root)
        let recomposer = Recomposer()
        let comp = Composition(rootNode: root, applier: applier, recomposer: recomposer)
        let bump = mutableStateOf(0)
        comp.setContent {
            _ = bump.value                       // root scope re-runs on bump
            for i in items.value { key(i) { Leaf("\(i)") } }
        }
        applier.ops.removeAll()
        bump.value = 1
        recomposer.performRecompose()
        XCTAssertTrue(applier.ops.isEmpty, "unchanged keyed groups are entered, not rebuilt or moved")
        items.value = Array((0..<200).reversed())
        recomposer.performRecompose()
        XCTAssertFalse(applier.ops.contains("insert"))
        XCTAssertEqual(root.texts, (0..<200).reversed().map { "\($0)" })
        comp.slotTable.validate()
        comp.dispose()
    }
}
