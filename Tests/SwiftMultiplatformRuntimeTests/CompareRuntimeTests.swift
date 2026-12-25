import XCTest
@testable import SwiftMultiplatformRuntime

private final class LifeNode: ComposeNodeLifecycleCallback {
    let log: (String) -> Void
    init(_ log: @escaping (String) -> Void) { self.log = log }
    func onReuse() { log("reuse") }
    func onDeactivate() { log("deactivate") }
    func onRelease() { log("release") }
}

private final class LifeApplier: Applier {
    var updates = 0
    func insert(parent: AnyObject, index: Int, node: AnyObject) {}
    func remove(parent: AnyObject, index: Int, count: Int) {}
    func move(parent: AnyObject, from: Int, to: Int, count: Int) {}
    func clear() {}
    func apply(_ node: AnyObject, _ update: () -> Void) { updates += 1; update() }
}

private final class Watcher: RememberObserver {
    let log: (String) -> Void
    init(_ log: @escaping (String) -> Void) { self.log = log }
    func onRemembered() { log("remembered") }
    func onForgotten() { log("forgotten") }
}

/// What the comparison of the runtime with Compose 1.13.1 ported.
final class CompareRuntimeTests: XCTestCase {
    private var recomposer: Recomposer!, comp: Composition!, root: TNode!
    override func setUp() {
        root = TNode("root")
        recomposer = Recomposer()
        comp = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
    }
    override func tearDown() { comp.dispose(); recomposer.cancel() }
    private func settle() { Snapshot.sendApplyNotifications(); recomposer.performRecompose() }

    // MARK: Saver.kt, SaveableStateRegistry.kt

    func testASaverAsksTheRegistryWhatItCanSave() {
        let saver = Saver<Int, Int>(save: { (scope: SaverScope, v: Int) -> Int? in scope.canBeSaved(v) ? v : nil }, restore: { $0 })
        XCTAssertEqual(saver.save(3, in: SaveableStateRegistry()), 3)
        XCTAssertNil(saver.save(3, in: SaveableStateRegistry(canBeSaved: { _ in false })))
    }

    func testASaveableStateListIsRestored() {
        let registry = SaveableStateRegistry()
        var list: SnapshotStateList<String>?
        let content = { (r: SaveableStateRegistry) in
            CompositionLocalProvider(LocalSaveableStateRegistry.provides(r)) { list = rememberSaveable { mutableStateListOf("a") } }
        }
        comp.setContent {
            content(registry)
        }
        list!.add("b")
        let saved = registry.performSavePropertyList()
        comp.dispose()
        let again = SaveableStateRegistry(propertyList: saved)
        let other = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
        other.setContent {
            content(again)
        }
        XCTAssertEqual(list!.toList(), ["a", "b"])
        other.dispose()
    }

    // MARK: Frame clocks

    @MainActor
    func testAwaitFrameRunsInTheFrameAndACancelledClockEndsIt() async throws {
        let clock = BroadcastFrameClock()
        var inFrame = false
        let task = Task { @MainActor in try await clock.awaitFrame { t -> Int64 in inFrame = true; return t } }
        while !clock.hasAwaiters { await Task.yield() }
        clock.sendFrame(5)
        XCTAssertTrue(inFrame, "during sendFrame")
        let time = try await task.value
        XCTAssertEqual(time, 5)
        let waiting = Task { @MainActor in try await clock.awaitFrame { $0 } }
        while !clock.hasAwaiters { await Task.yield() }
        clock.cancel()
        do { _ = try await waiting.value; XCTFail("cancelled") } catch {}
        do { _ = try await clock.awaitFrame { $0 }; XCTFail("cancelled") } catch {}
    }

    @MainActor
    func testAPausedClockHoldsFramesBack() async throws {
        let clock = FrameClock(), pausable = PausableMonotonicFrameClock(clock)
        pausable.pause()
        let task = Task { @MainActor in try await pausable.awaitFrame { $0 } }
        for _ in 0..<20 { await Task.yield() }
        XCTAssertFalse(clock.hasAwaiters)
        pausable.resume()
        while !clock.hasAwaiters { await Task.yield() }
        clock.sendFrame(7)
        let time = try await task.value
        XCTAssertEqual(time, 7)
    }

    func testAFrameEndCallbackRunsOnceWhenTheFrameIsOver() {
        var runs = 0, asked = 0
        recomposer.onFrameRequested = { asked += 1 }
        recomposer.scheduleFrameEndCallback { runs += 1 }
        recomposer.scheduleFrameEndCallback { runs += 100 }.cancel()
        XCTAssertEqual(asked, 1)
        XCTAssertEqual(runs, 0)
        recomposer.performRecompose()
        recomposer.performRecompose()
        XCTAssertEqual(runs, 1)
    }

    // MARK: Composables.kt, ComposeNodeLifecycleCallback.kt

    func testAReusableNodeIsKeptOnReuseAndHearsOfIt() {
        var log: [String] = [], made = 0, plain = 0
        let applier = LifeApplier()
        let c = Composition(rootNode: root, applier: applier, recomposer: recomposer)
        let key = mutableStateOf(1), active = mutableStateOf(true)
        c.setContent {
            let k = key.value
            ReusableContentHost(active.value) {
                ReusableContent(k) {
                    ReusableComposeNode(factory: { made += 1; return LifeNode { log.append($0) } }, update: { u in u.set(k) { _, _ in } })
                    ComposeNode(factory: { plain += 1; return TNode("plain") }, update: { _ in })
                }
            }
        }
        XCTAssertEqual([made, plain], [1, 1])
        XCTAssertEqual(applier.updates, 1)
        key.value = 2; settle()
        XCTAssertEqual([made, plain], [1, 2], "a plain node is made anew")
        XCTAssertEqual(log, ["reuse"])
        log = []
        active.value = false; settle()
        XCTAssertEqual(log, ["deactivate"])
        active.value = true; settle()
        XCTAssertEqual(log, ["deactivate", "reuse"])
        log = []
        c.dispose()
        XCTAssertEqual(log, ["release"])
    }

    func testAnObjectThatMovesToAnotherSlotIsForgottenAndRemembered() {
        var log: [String] = []
        let watcher = Watcher { log.append($0) }, key = mutableStateOf(1)
        comp.setContent { let k = key.value; _ = remember(k) { watcher } }
        key.value = 2; settle()
        XCTAssertEqual(log, ["remembered", "forgotten", "remembered"])
    }

    // MARK: PausableComposition.kt

    func testAChangeAfterAPausedCompositionWasCompleteIsComposedBeforeApply() {
        let s = mutableStateOf(0)
        var seen: [Int] = []
        let p = comp.setPausableContent { restartable(1, []) { seen.append(s.value) } }
        p.resume { false }
        XCTAssertTrue(p.isComplete)
        s.value = 1
        Snapshot.sendApplyNotifications()
        XCTAssertFalse(p.isComplete)
        p.resume { false }
        XCTAssertEqual(seen, [0, 1])
        p.apply()
        XCTAssertTrue(p.isApplied)
        XCTAssertFalse(p.isCancelled)
        settle()
        XCTAssertEqual(seen, [0, 1])
    }

    // MARK: DerivedState.kt, CompositionLocal.kt

    func testADerivedStateWithAPolicyKeepsAnEquivalentResult() {
        final class Box { let n: Int; init(_ n: Int) { self.n = n } }
        let s = mutableStateOf(0)
        let d = derivedStateOf(policy: SnapshotMutationPolicy<Box> { $0.n == $1.n }) { Box(s.value / 10) }
        let first = d.value
        s.value = 1
        XCTAssertTrue(d.value === first)
        s.value = 10
        XCTAssertEqual(d.value.n, 1)
    }

    func testAStaticLocalWithAComputedDefaultAndTheLocalMap() {
        let base = staticCompositionLocalOf { 2 }
        let twice = staticCompositionLocalWithComputedDefaultOf { $0.currentValue(base) * 2 }
        var seen: [Int] = []
        comp.setContent {
            CompositionLocalProvider(base.provides(5)) {
                seen.append(twice.current)
                seen.append(Composer.current!.currentCompositionLocalMap[base])
            }
            seen.append(CompositionLocalMap.Empty.get(twice))
        }
        XCTAssertEqual(seen, [10, 5, 4])
    }

    // MARK: SnapshotStateList.kt

    func testSubListAndListIteratorChangeTheList() {
        let list = mutableStateListOf(1, 2, 3, 4)
        let sub = list.subList(1, 3)
        sub.add(9)
        XCTAssertEqual(list.toList(), [1, 2, 3, 9, 4])
        XCTAssertEqual(Array(sub), [2, 3, 9])
        sub.clear()
        XCTAssertEqual(list.toList(), [1, 4])
        let i = list.listIterator()
        XCTAssertEqual(i.next(), 1)
        i.add(2)
        XCTAssertEqual(i.next(), 4)
        i.set(5)
        XCTAssertEqual(i.previous(), 5)
        i.remove()
        XCTAssertEqual(list.toList(), [1, 2])
        XCTAssertEqual(list.set(0, 7), 1)
        list.sort()
        XCTAssertEqual(list.toList(), [2, 7])
    }

    func testAStateMapAndSetAreSequences() {
        let map = [("a", 1), ("a", 2), ("b", 3)].toMutableStateMap()
        XCTAssertEqual(map.map(\.value).sorted(), [2, 3])
        XCTAssertEqual(map.getOrPut("c") { 4 }, 4)
        XCTAssertEqual(map.count, 3)
        XCTAssertEqual(mutableStateSetOf(2, 1).sorted(), [1, 2])
    }

    // MARK: tooling

    func testASnapshotObserverHearsOfSnapshots() {
        final class Seen: SnapshotObserver {
            var created = 0, disposed = 0, changed = 0, reads = 0
            func onPreCreate(_ parent: Snapshot?, readonly: Bool) -> SnapshotInstanceObservers? {
                SnapshotInstanceObservers(readObserver: { _ in self.reads += 1 })
            }
            func onCreated(_ snapshot: Snapshot, _ parent: Snapshot?, _ observers: SnapshotInstanceObservers?) { created += 1 }
            func onPreDispose(_ snapshot: Snapshot) { disposed += 1 }
            func onApplied(_ snapshot: Snapshot, _ changed: [StateObject]) { self.changed += changed.count }
        }
        let seen = Seen(), state = mutableStateOf(0)
        let handle = Snapshot.observeSnapshots(seen)
        let s = Snapshot.takeMutableSnapshot()
        s.enter { state.value += 1 }
        _ = s.apply()
        s.dispose()
        handle.dispose()
        Snapshot.takeMutableSnapshot().dispose()
        XCTAssertEqual([seen.created, seen.disposed, seen.changed], [1, 1, 1])
        XCTAssertEqual(seen.reads, 1)
    }

    func testACompositionObserverHearsOfScopesAndReads() {
        final class Seen: CompositionObserver {
            var log: [String] = []
            func onBeginComposition(_ composition: any ObservableComposition) { log.append("begin") }
            func onScopeEnter(_ scope: RecomposeScope) { log.append("enter") }
            func onReadInScope(_ scope: RecomposeScope, _ value: AnyObject) { log.append("read") }
            func onScopeExit(_ scope: RecomposeScope) { log.append("exit") }
            func onEndComposition(_ composition: any ObservableComposition) { log.append("end") }
            func onScopeInvalidated(_ scope: RecomposeScope, _ value: Any?) { log.append(value == nil ? "invalid" : "changed") }
            func onScopeDisposed(_ scope: RecomposeScope) { log.append("disposed") }
        }
        let seen = Seen(), state = mutableStateOf(0)
        let handle = comp.setObserver(seen)
        comp.setContent { _ = state.value }
        XCTAssertEqual(seen.log, ["begin", "enter", "read", "exit", "end"])
        seen.log = []
        state.value = 1; settle()
        XCTAssertEqual(seen.log, ["changed", "begin", "enter", "read", "exit", "end"])
        XCTAssertFalse(comp.compositionGroups.isEmpty)
        handle.dispose()
        seen.log = []
        state.value = 2; settle()
        XCTAssertEqual(seen.log, [])
    }

    func testAnErrorComesWithTheComposablesAroundIt() {
        struct Broken: Error {}
        registerSourceInformation(771, "Outer (A.swift:1)")
        comp.setContent { restartable(771, []) { Composer.current!.reportError(Broken()) } }
        let trace = recomposer.currentErrors.first?.composeStackTrace
        XCTAssertEqual(trace?.frames.first?.sourceInfo, "Outer (A.swift:1)")
    }

    // MARK: ComputedState.kt: a scope's own value; SnapshotFlow.kt: cold

    func testAScopeThatStillHasItsValueDoesNotRunAgain() {
        let n = mutableStateOf(0), positive = computedStateOf { n.value > 0 }, tick = mutableStateOf(0)
        var first = 0, second: [Bool] = []
        comp.setContent {
            restartable(901, []) { first += 1; _ = positive.value }
            restartable(902, []) { _ = tick.value; second.append(positive.value) }
        }
        n.value = 1
        tick.value = 1              // the second scope reads true before the change is told
        Snapshot.sendApplyNotifications()
        n.value = 0
        settle()
        XCTAssertEqual(second.last, false)
        XCTAssertEqual(first, 1, "false, then false again: nothing changed for the first scope")
        n.value = 2; settle()
        XCTAssertEqual(first, 2, "and it is still followed")
    }

    func testNoCalculationOnceNobodyReads() {
        var runs = 0
        let n = mutableStateOf(0), c = computedStateOf { runs += 1; return n.value }, show = mutableStateOf(true)
        comp.setContent { restartable(903, []) { if show.value { _ = c.value } } }
        show.value = false; settle()
        n.value = 1; settle()
        runs = 0
        n.value = 2; settle()
        n.value = 3; settle()
        XCTAssertEqual(runs, 0)
    }

    @MainActor
    func testSnapshotFlowIsColdAndForEveryCollector() async {
        var runs = 0
        let n = mutableStateOf(1), flow = snapshotFlow { runs += 1; return n.value }
        XCTAssertEqual(runs, 0, "not before it is collected")
        var a = flow.makeAsyncIterator(), b = flow.makeAsyncIterator()
        let first = await a.next(), second = await b.next()
        XCTAssertEqual([first, second], [1, 1])
        n.value = 2
        Snapshot.sendApplyNotifications()
        let third = await a.next(), fourth = await b.next()
        XCTAssertEqual([third, fourth], [2, 2])
    }

    @MainActor
    func testSnapshotFlowAsAnAsyncStreamRunsWhenAsked() async {
        var runs = 0
        let n = mutableStateOf(1)
        let stream: AsyncStream<Int> = snapshotFlow { runs += 1; return n.value }
        XCTAssertEqual(runs, 0, "not before it is collected")
        var values = stream.makeAsyncIterator()
        let first = await values.next()
        XCTAssertEqual(first, 1)
        n.value = 2
        Snapshot.sendApplyNotifications()
        n.value = 3
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(runs, 1, "not while the collector is busy")
        let second = await values.next()
        XCTAssertEqual(second, 3)
        XCTAssertEqual(runs, 2)
    }

    // MARK: CompositionContext.kt, CompositionErrorContext.kt, ProduceState.kt

    func testASubcompositionGoesOnFromTheKeyHashAndProvidesAnErrorContext() {
        var here: CompositionContext?, there: CompositionContext?, outer = 0, error: CompositionErrorContext?
        comp.setContent {
            restartable(904, []) {
                here = rememberCompositionContext()
                outer = Composer.current!.currentCompositeKeyHash
                error = LocalCompositionErrorContext.current
            }
            restartable(906, []) { there = rememberCompositionContext() }
        }
        XCTAssertNotNil(error)
        XCTAssertNil(LocalCompositionErrorContext.value(in: [:]), "none outside a composition")
        XCTAssertEqual(here?.compositeKeyHash, outer)
        // As in Compose, the root's own group is mixed in at the top of the content: compared between subcompositions.
        func top(_ context: CompositionContext) -> Int {
            var hash = 0
            let subRoot = TNode("sub"), sub = Composition(rootNode: subRoot, applier: TApplier(subRoot), parent: context)
            sub.setContent { hash = Composer.current!.currentCompositeKeyHash }
            sub.dispose()
            return hash
        }
        XCTAssertEqual(top(here!), top(here!))
        XCTAssertNotEqual(top(here!), top(there!))
    }

    @MainActor
    func testProduceStateWithAPolicy() async {
        var shown: [Int] = [], scope: ProduceStateScope<Int>?
        comp.setContent {
            restartable(905, []) {
                shown.append(produceState(initial: 1, policy: SnapshotMutationPolicy(equivalent: { $0 % 10 == $1 % 10 })) { scope = $0 })
            }
        }
        while scope == nil { await Task.yield() }
        scope!.value = 11; settle()
        XCTAssertEqual(shown, [1], "equivalent to what is there")
        scope!.value = 2; settle()
        XCTAssertEqual(shown, [1, 2])
    }

    // MARK: DerivedState.kt and RecomposeScopeImpl.kt's isInvalidFor

    func testADerivedStateThatIsBackBeforeRecompositionRunsNothing() {
        let n = mutableStateOf(1), even = derivedStateOf { n.value % 2 == 0 }
        var runs = 0
        comp.setContent { restartable(920, []) { runs += 1; _ = even.value } }
        n.value = 2; Snapshot.sendApplyNotifications()
        n.value = 3; Snapshot.sendApplyNotifications()
        recomposer.performRecompose()
        XCTAssertEqual(runs, 1, "false again: the scope has the value")
        n.value = 4; settle()
        XCTAssertEqual(runs, 2)
        n.value = 6; settle()
        XCTAssertEqual(runs, 2, "still true")
    }

    // MARK: Composer.kt's imminent invalidation

    func testAWriteWhileComposingReachesAScopeFurtherOnInTheSamePass() {
        let trigger = mutableStateOf(0), shared = mutableStateOf(0)
        var seen: [Int] = []
        comp.setContent {
            restartable(921, []) { if trigger.value > 0 { shared.value = trigger.value } }
            restartable(922, []) { seen.append(shared.value) }
        }
        trigger.value = 5
        Snapshot.sendApplyNotifications()
        recomposer.performRecompose(maxPasses: 1)
        XCTAssertEqual(seen, [0, 5])
        XCTAssertFalse(comp.hasInvalidations, "and it does not run a second time")
    }

    // MARK: SnapshotStateSet.kt, SnapshotIdSet.kt

    func testTwoSnapshotsThatChangeASetConflictAsInCompose() {
        let set = mutableStateSetOf(1)
        let a = Snapshot.takeMutableSnapshot(), b = Snapshot.takeMutableSnapshot()
        a.enter { _ = set.insert(2) }
        b.enter { _ = set.insert(2) }
        XCTAssertTrue(a.apply().succeeded)
        XCTAssertFalse(b.apply().succeeded)
        a.dispose(); b.dispose()
    }

    func testTheSnapshotIdSetAgreesWithASet() {
        var bits = SnapshotIdSet(), model = Set<Int>()
        var seed: UInt64 = 7
        func random(_ n: Int) -> Int { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Int(seed >> 33) % n }
        var top = 0
        for _ in 0..<20_000 {
            top += random(3)
            let id = max(0, top - (random(10) == 0 ? random(700) : random(60)))
            if random(3) == 0 { bits.remove(id); model.remove(id) } else { bits.insert(id); model.insert(id) }
            let probe = max(0, top - random(400))
            XCTAssertEqual(bits.contains(probe), model.contains(probe))
        }
        var all: [Int] = []
        bits.forEach { all.append($0) }
        XCTAssertEqual(all, model.sorted())
        XCTAssertEqual(bits.lowest(-1), model.min())
        var other = SnapshotIdSet()
        other.formUnion((top - 10)..<(top + 200))
        XCTAssertTrue(bits.union(other).contains(top + 199))
        other.subtract(bits)
        XCTAssertFalse(model.contains { other.contains($0) })
    }

    // MARK: ProduceState.kt as a State

    @MainActor
    func testAProducedStateIsReadWhereTheCallerLikes() async {
        var scope: ProduceStateScope<Int>?, state: (any ComposeState<Int>)?, runs = 0
        comp.setContent {
            restartable(923, []) { runs += 1; state = producedStateOf(initial: 1) { scope = $0 } }
        }
        while scope == nil { await Task.yield() }
        scope!.value = 2; settle()
        XCTAssertEqual(state?.value, 2)
        XCTAssertEqual(runs, 1, "nothing read it while composing")
    }

    // MARK: RecompositionTracer.jvmAndAndroid.kt, SnapshotFlow.kt, HotReloader.kt

    func testTheRecompositionTracerJoinsAReadToTheWriteThatRunsTheScopeAgain() {
        final class Collector: RecompositionTracer.TraceCollector {
            var events: [(name: String, ids: [Int64])] = [], sections: [[Int64]] = [], ended = 0
            func beginSection(_ sectionName: String, flowIds: [Int64]) { sections.append(flowIds) }
            func endSection() { ended += 1 }
            func instantEvent(_ sectionName: String, stackTrace: [String], id: Int, flowIds: [Int64]) { events.append((sectionName, flowIds)) }
            func isEnabled() -> Bool { true }
        }
        let collector = Collector(), n = mutableStateOf(1)
        let handle = RecompositionTracer(collector).installTracing(recomposer)
        comp.setContent { restartable(924, []) { _ = n.value } }
        n.value = 2; settle()
        let read = collector.events.first { $0.name.hasPrefix("State read") }, write = collector.events.first { $0.name.hasPrefix("State write") }
        XCTAssertNotNil(read)
        XCTAssertNotNil(write)
        XCTAssertEqual(collector.sections.first.map { Set($0) }, Set((read?.ids ?? []) + (write?.ids ?? [])))
        XCTAssertEqual(collector.ended, collector.sections.count)
        handle.cancel()
        let count = collector.events.count
        n.value = 3; settle()
        XCTAssertEqual(collector.events.count, count)
    }

    @MainActor
    func testFlowsOfOneManagerEachHearOfTheirOwnStates() async {
        let manager = SnapshotFlowManager(), a = mutableStateOf(1), b = mutableStateOf(10)
        var runs = 0
        var first = snapshotFlow(manager) { a.value }.makeAsyncIterator()
        var second = snapshotFlow(manager) { runs += 1; return b.value }.makeAsyncIterator()
        let x = await first.next(), y = await second.next()
        XCTAssertEqual([x, y], [1, 10])
        a.value = 2
        Snapshot.sendApplyNotifications()
        let z = await first.next()
        XCTAssertEqual(z, 2)
        XCTAssertEqual(runs, 1, "what the second flow read did not change")
        manager.dispose()
    }
}
