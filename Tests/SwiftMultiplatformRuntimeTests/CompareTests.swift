import XCTest
@testable import SwiftMultiplatformRuntime

private let LocalBase = compositionLocalOf { 1 }
private let LocalMade = compositionLocalOf { 0 }

/// What the file by file comparison with Compose 1.13.1 found.
final class CompareTests: XCTestCase {
    private var recomposer: Recomposer!, comp: Composition!
    override func setUp() {
        let root = TNode("root")
        recomposer = Recomposer()
        comp = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
    }
    override func tearDown() { comp.dispose(); recomposer.cancel() }
    private func settle() { Snapshot.sendApplyNotifications(); recomposer.performRecompose() }

    // MARK: DerivedState.kt

    func testADerivedStateReadBetweenTwoWritesIsNotStale() {
        let n = mutableStateOf(0), d = derivedStateOf { n.value * 10 }
        XCTAssertEqual(d.value, 0)
        n.value = 1; XCTAssertEqual(d.value, 10)
        n.value = 2; XCTAssertEqual(d.value, 20, "the second write went into the same record")
        n.value = 3; XCTAssertEqual(d.value, 30)
    }

    func testTheSameInASnapshot() {
        let n = mutableStateOf(0), d = derivedStateOf { n.value * 10 }
        let s = Snapshot.takeMutableSnapshot()
        s.enter {
            for i in 1...3 { n.value = i; XCTAssertEqual(d.value, i * 10) }
        }
        XCTAssertEqual(d.value, 0)
        XCTAssertTrue(s.apply().succeeded); s.dispose()
        XCTAssertEqual(d.value, 30)
    }

    func testReadersOfADerivedStateRunThoughSomebodyReadItBefore() {
        let n = mutableStateOf(0), d = derivedStateOf { n.value * 10 }
        var seen: [Int] = []
        comp.setContent { Restartable("x") { seen.append(d.value) } }
        n.value = 1
        XCTAssertEqual(d.value, 10)      // an event handler looks before the frame
        settle()
        XCTAssertEqual(seen, [0, 10])
        n.value = 2; XCTAssertEqual(d.value, 20)
        n.value = 3; settle()
        XCTAssertEqual(seen, [0, 10, 30])
    }

    // MARK: Composables.kt, Updater

    func testUpdaterUpdateRunsForANewValueOnly() {
        let tick = mutableStateOf(0), text = mutableStateOf("a")
        var set: [String] = [], updated: [String] = [], made = 0
        comp.setContent {
            _ = tick.value
            let t = text.value
            ComposeNode(factory: { TNode("n") }, update: { u in
                u.initialize { _ in made += 1 }
                u.set(t) { _, v in set.append(v) }
                u.update(t) { _, v in updated.append(v) }
            })
        }
        XCTAssertEqual(set, ["a"]); XCTAssertEqual(updated, [], "the factory has the first value")
        tick.value = 1; settle()
        XCTAssertEqual(set, ["a"]); XCTAssertEqual(updated, [])
        text.value = "b"; settle()
        XCTAssertEqual(set, ["a", "b"]); XCTAssertEqual(updated, ["b"]); XCTAssertEqual(made, 1)
    }

    // MARK: CompositionLocal.kt

    func testReadersSeeANewComputedLocal() {
        let factor = mutableStateOf(2)
        var seen: [Int] = []
        comp.setContent {
            let f = factor.value
            CompositionLocalProvider(LocalMade.providesComputed { $0.currentValue(LocalBase) * f }) {
                Restartable("x") { seen.append(LocalMade.current) }
            }
        }
        factor.value = 5; settle()
        XCTAssertEqual(seen, [2, 5])
    }

    // MARK: SnapshotState.kt, rememberUpdatedState

    func testReadersOfAnUpdatedStateRun() {
        let n = mutableStateOf(1)
        var seen: [Int] = []
        comp.setContent {
            let s = rememberUpdatedState(n.value)
            Restartable("x") { seen.append(s.value) }
        }
        n.value = 2; settle(); settle()
        XCTAssertEqual(seen, [1, 2])
    }

    // MARK: Composition.kt

    func testContentAfterDeactivateStartsAnew() {
        var made = 0, started = 0, stopped = 0
        let content = {
            Restartable("x") {
                _ = remember { made += 1; return made }
                DisposableEffect("k") { started += 1; return { stopped += 1 } }
            }
        }
        comp.setContent(content)
        comp.deactivate()
        XCTAssertEqual(stopped, 1)
        comp.setContent(content)
        XCTAssertEqual(made, 2, "a remembered value outlived deactivate()")
        XCTAssertEqual(started, 2, "the effect wasn't started again")
    }

    func testNothingWaitsForADeactivatedComposition() {
        var scope: RecomposeScope?
        comp.setContent { Restartable("x") { scope = currentRecomposeScope } }
        comp.deactivate()
        scope?.invalidate()
        settle()
        XCTAssertFalse(comp.hasInvalidations)
    }

    // MARK: Effects.kt

    @MainActor func testALaunchAfterTheScopeLeftDoesNotRun() async throws {
        let show = mutableStateOf(true)
        var scope: TaskScope?, ran = false
        comp.setContent { if show.value { Restartable("x") { scope = rememberCoroutineScope() } } }
        show.value = false; settle()
        let job = scope?.launch { if !Task.isCancelled { ran = true } }
        await job?.value
        XCTAssertFalse(ran)
    }

    @MainActor func testACancelledWaitForAFrameEnds() async throws {
        let clock = FrameClock()
        var ended = false
        let t = Task { @MainActor in _ = await clock.awaitFrame(); ended = true }
        while clock.awaiterCount == 0 { await Task.yield() }
        t.cancel()
        for _ in 0..<200 where !ended { await Task.yield() }
        XCTAssertTrue(ended, "waits for a frame that may never come")
        XCTAssertEqual(clock.awaiterCount, 0)
        clock.sendFrame(1)
    }

    // MARK: MonotonicFrameClock.kt

    @MainActor func testAStepRunsInsideItsFrame() async {
        let clock = FrameClock()
        var seen: [Int64] = []
        let t = Task { @MainActor in await clock.frames { now -> String? in seen.append(now); return now == 3 ? "done" : nil } }
        while clock.awaiterCount == 0 { await Task.yield() }
        for i in 1...3 { clock.sendFrame(Int64(i)); XCTAssertEqual(seen.last, Int64(i), "ran after the frame") }
        let r = await t.value
        XCTAssertEqual(r, "done"); XCTAssertEqual(clock.awaiterCount, 0)
    }

    @MainActor func testStepsEndWithTheirTask() async {
        let clock = FrameClock()
        let t = Task { @MainActor in await clock.frames { _ -> Int? in nil } }
        while clock.awaiterCount == 0 { await Task.yield() }
        clock.sendFrame(1)
        XCTAssertEqual(clock.awaiterCount, 1)
        t.cancel()
        let r = await t.value
        XCTAssertNil(r); XCTAssertEqual(clock.awaiterCount, 0)
    }
}
