import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// Pointer input's hit paths, clicks and indirect pointers, as the comparison with Compose 1.13.1 has them.
@MainActor
final class ComparePointerTests: XCTestCase {
    private func run(_ content: @escaping () -> Void, _ check: (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent { Box(Modifier.empty.fillMaxSize()) { content() } }
            try check(t)
        }
    }

    private final class Log { var lines: [String] = [] }
    private final class Recorder: ModifierNode, PointerInputModifierNode {
        var name = "", log: Log!
        func onPointerEvent(_ event: PointerEvent, pass: PointerEventPass, bounds: CGSize) {
            if pass != .final { log.lines.append("\(name) \(pass) \(event.changes.count)") }
        }
        func onCancelPointerInput() { log.lines.append("\(name) cancel") }
    }
    private struct RecorderElement: ModifierNodeElement {
        let name: String, log: Log
        static func == (a: Self, b: Self) -> Bool { a.name == b.name }
        func hash(into h: inout Hasher) { h.combine(name) }
        func create() -> Recorder { let n = Recorder(); update(n); return n }
        func update(_ n: Recorder) { n.name = name; n.log = log }
    }

    // HitPathTracker.removePointerInputModifierNode
    func testANodeThatLeavesWhileAFingerIsDownIsCancelledAndHearsNoMore() throws {
        let shown = mutableStateOf(true), log = Log()
        try run({
            Box(Modifier.size(100, 100).testTag("box").then(RecorderElement(name: "outer", log: log))) {
                if shown.value { Box(Modifier.size(100, 100).then(RecorderElement(name: "inner", log: log))) {} }
            }
        }) { t in
            try t.onNodeWithTag("box").performTouchInput { $0.down(CGPoint(x: 50, y: 50)) }
            log.lines = []
            shown.value = false; try t.waitForIdle()
            XCTAssertEqual(log.lines, ["inner cancel"])
            log.lines = []
            try t.onNodeWithTag("box").performTouchInput { $0.moveTo(CGPoint(x: 60, y: 50)); $0.up() }
            XCTAssertFalse(log.lines.isEmpty)
            XCTAssertFalse(log.lines.contains { $0.hasPrefix("inner") })
        }
    }

    private final class Work: @unchecked Sendable {
        weak var node: SuspendingPointerInputNode?
        var goOn: CheckedContinuation<Void, Never>?
        var size: CGSize?, slop: CGFloat?
    }

    // Kotlin's scope keeps its node: a handler busy with work that cannot be cancelled may still ask for its size.
    func testAHandlerThatOutlivesItsElementReadsItsScope() throws {
        let shown = mutableStateOf(true), work = Work()
        try run({
            if shown.value {
                Box(Modifier.size(100, 80).testTag("box").pointerInput(0) { scope in
                    work.node = scope.node
                    _ = try await scope.awaitPointerEventScope { try await $0.awaitPointerEvent() }
                    await withCheckedContinuation { work.goOn = $0 }
                    work.slop = scope.viewConfiguration.touchSlop + scope.density.fontScale
                    work.size = scope.size
                }) {}
            }
        }) { t in
            try t.onNodeWithTag("box").performTouchInput { $0.down(CGPoint(x: 50, y: 50)); $0.up() }
            try t.waitUntil { work.goOn != nil }
            shown.value = false; try t.waitForIdle()
            work.goOn?.resume()
            try t.waitUntil { work.size != nil }
            XCTAssertEqual(work.size, CGSize(width: 100, height: 80))
            try t.waitUntil { work.node == nil }      // and lets go of it when it is done
        }
    }

    // NodeParent.dispatchMainEventPass: one branch after the other.
    func testTwoPointersHavePathsOfTheirOwn() throws {
        let log = Log()
        try run({
            Row(Modifier.testTag("row").then(RecorderElement(name: "row", log: log))) {
                Box(Modifier.size(100, 100).then(RecorderElement(name: "a", log: log))) {}
                Box(Modifier.size(100, 100).then(RecorderElement(name: "b", log: log))) {}
            }
        }) { t in
            try t.onNodeWithTag("row").performTouchInput { $0.down(0, CGPoint(x: 50, y: 50)) }
            log.lines = []
            try t.onNodeWithTag("row").performTouchInput { $0.down(1, CGPoint(x: 150, y: 50)) }
            XCTAssertEqual(log.lines, ["row initial 2", "a initial 1", "a main 1", "b initial 1", "b main 1", "row main 2"])
        }
    }

    // Node.buildCache: a mouse that is held makes Enter and Exit as it is dragged out and back.
    func testAHeldMouseExitsAndEnters() throws {
        var types: [PointerEventType] = []
        try run({
            Box(Modifier.size(100, 100).pointerInput(0) { s in
                try await s.awaitPointerEventScope { a in while true { types.append(try await a.awaitPointerEvent().type) } }
            }) {}
        }) { t in
            let d = t.view!.pointerDispatcher
            func mouse(_ x: CGFloat, _ pressed: Bool, _ time: Int64) {
                d.process([.init(id: PointerId(value: 1), position: CGPoint(x: x, y: 50), pressed: pressed, pressure: 1, type: .mouse, altitude: nil, azimuth: nil)],
                          uptime: time, platform: nil, buttons: PointerButtons(packedValue: pressed ? 1 : 0))
            }
            d.hover(at: CGPoint(x: 50, y: 50), uptime: 0)
            mouse(50, true, 1); mouse(150, true, 2); mouse(160, true, 3); mouse(50, true, 4); mouse(50, false, 5)
            try t.waitForIdle()
            XCTAssertEqual(types, [.enter, .press, .exit, .move, .enter, .release])
        }
    }

    // FocusOwnerImpl.dispatchIndirectPointerEvent and Draggable's IndirectPointerInputDragCycleDetector.
    func testAnIndirectPointerDragsWhatIsAroundTheFocus() throws {
        let focus = FocusRequester()
        var moved: CGFloat = 0
        let state = DefaultDraggableState { moved += $0 }
        try run({
            Box(Modifier.size(100, 100).testTag("box").draggable(state, orientation: .horizontal)) {
                Box(Modifier.size(50, 50).focusRequester(focus).focusTarget()) {}
            }
        }) { t in
            try t.onNodeWithTag("box").performTouchInput { $0.down(CGPoint(x: 80, y: 80)); $0.up() }
            XCTAssertTrue(focus.requestFocus())
            var time: Int64 = 0, was = CGPoint.zero
            func send(_ type: IndirectPointerEventType, _ x: CGFloat, pressed: Bool, before: Bool) -> Bool {
                let at = CGPoint(x: x, y: 0)
                let c = IndirectPointerInputChange(id: PointerId(value: 0), uptimeMillis: time + 10, position: at, pressed: pressed, pressure: 1,
                                                   previousUptimeMillis: time, previousPosition: before ? was : at, previousPressed: before)
                time += 10; was = at
                return t.view!.focusOwner.dispatchIndirectPointerEvent(AndroidIndirectPointerEvent(changes: [c], type: type, primaryDirectionalMotionAxis: .x))
            }
            _ = send(.press, 0, pressed: true, before: false)
            XCTAssertTrue(send(.move, 300, pressed: true, before: true))
            let first = moved
            XCTAssertGreaterThan(first, 0)
            XCTAssertTrue(send(.move, 330, pressed: true, before: true))
            XCTAssertEqual(moved - first, 30 / PixelGrid.scale, accuracy: 0.01)
            _ = send(.release, 330, pressed: false, before: true)
        }
    }

    // NestedScrollDispatcher.lastKnownParentNode.
    func testAFlingThatEndsAfterTheDispatcherLeftReachesItsLastParent() async throws {
        final class Parent: NestedScrollConnection {
            var flung = 0
            func onPostFling(consumed: Velocity, available: Velocity) async -> Velocity { flung += 1; return .Zero }
        }
        final class Child: NestedScrollConnection {}
        let parent = Parent(), dispatcher = NestedScrollDispatcher(), shown = mutableStateOf(true)
        try run({
            Box(Modifier.size(100, 100).nestedScroll(parent)) {
                if shown.value { Box(Modifier.size(50, 50).nestedScroll(Child(), dispatcher: dispatcher)) {} }
            }
        }) { t in
            _ = dispatcher.dispatchPreScroll(CGPoint(x: 0, y: 1), source: .userInput)
            shown.value = false; try t.waitForIdle()
        }
        _ = await dispatcher.dispatchPostFling(consumed: .Zero, available: Velocity(0, 100))
        XCTAssertEqual(parent.flung, 1)
    }

    // PointerInputChange.historical and copy().
    func testHistoryIsInTheHandlersCoordinatesAndACopyConsumesItsOriginal() throws {
        var seen: [PointerInputChange] = []
        try run({
            Box(Modifier.padding(start: 20).size(100, 100).pointerInput(0) { s in
                try await s.awaitPointerEventScope { a in while true { seen += try await a.awaitPointerEvent().changes } }
            }) {}
        }) { t in
            let d = t.view!.pointerDispatcher
            d.process([.init(id: PointerId(value: 1), position: CGPoint(x: 30, y: 50), pressed: true, pressure: 1, type: .touch, altitude: nil, azimuth: nil)],
                      uptime: 0, platform: nil)
            d.process([.init(id: PointerId(value: 1), position: CGPoint(x: 60, y: 50), pressed: true, pressure: 1, type: .touch, altitude: nil, azimuth: nil,
                             historical: [HistoricalChange(uptimeMillis: 8, position: CGPoint(x: 45, y: 50))])], uptime: 16, platform: nil)
            try t.waitForIdle()
            XCTAssertEqual(seen.last?.historical.map(\.position), [CGPoint(x: 25, y: 50)])
            let change = try XCTUnwrap(seen.last)
            let copy = change.copy(currentPosition: CGPoint(x: 1, y: 2))
            XCTAssertEqual(copy.position, CGPoint(x: 1, y: 2))
            XCTAssertEqual(copy.historical, change.historical)
            copy.consume()
            XCTAssertTrue(change.isConsumed)
        }
    }

    // Lsq2VelocityTracker.addPointerInputChange: held still for over 40 ms before the lift, no speed.
    func testAPointerThatRestedBeforeItIsLiftedHasNoSpeed() {
        func change(_ time: Int64, _ x: CGFloat, pressed: Bool, before: Bool) -> PointerInputChange {
            PointerInputChange(id: PointerId(value: 1), uptimeMillis: time, position: CGPoint(x: x, y: 0), pressed: pressed,
                               previousUptimeMillis: time, previousPosition: CGPoint(x: x, y: 0), previousPressed: before, isInitiallyConsumed: false)
        }
        for (lift, moving) in [(Int64(50), true), (200, false)] {
            let tracker = VelocityTracker()
            tracker.addPointerInputChange(change(0, 0, pressed: true, before: false))
            for i in 1...4 { tracker.addPointerInputChange(change(Int64(i * 10), CGFloat(i * 10), pressed: true, before: true)) }
            tracker.addPointerInputChange(change(lift, 40, pressed: false, before: true))
            XCTAssertEqual(tracker.calculateVelocity().x > 0, moving)
        }
    }

    // ScrollState.animateScrollTo with a spec, and scrollTo's answer.
    func testScrollToSaysHowFarItWent() throws {
        let state = ScrollState()
        try run({
            Column(Modifier.size(100, 100).verticalScroll(state, overscrollEffect: nil)) { Box(Modifier.size(100, 300)) {} }
        }) { t in
            XCTAssertEqual(state.scrollTo(50), 50)
            XCTAssertEqual(state.scrollTo(500), 150)
            XCTAssertNil(state.activeOverscroll)
        }
    }

    // MotionEventAdapter: a pen held over the screen hovers, as itself.
    func testAHoveringPenEntersAsAPen() throws {
        var seen: [String] = []
        try run({
            Box(Modifier.size(100, 100).pointerInput(0) { s in
                try await s.awaitPointerEventScope { a in while true { let e = try await a.awaitPointerEvent(); seen.append("\(e.type) \(e.changes[0].type)") } }
            }) {}
        }) { t in
            t.view!.pointerDispatcher.hover(at: CGPoint(x: 50, y: 50), uptime: 0, type: .stylus)
            try t.waitForIdle()
            XCTAssertEqual(seen, ["enter stylus"])
        }
    }

    // Draggable's onDragStarted and onDragStopped suspend in Compose; both forms exist here.
    func testDraggableTakesSuspendingCallbacks() throws {
        var started: [CGPoint] = [], stopped = 0, moved: CGFloat = 0
        let state = DefaultDraggableState { moved += $0 }
        try run({
            Box(Modifier.size(100, 100).testTag("box").draggable(state, orientation: .horizontal,
                                                                onDragStarted: { p in await Task.yield(); started.append(p) },
                                                                onDragStopped: { _ in await Task.yield(); stopped += 1 })) {}
        }) { t in
            try t.onNodeWithTag("box").performTouchInput { $0.down(CGPoint(x: 10, y: 50)); $0.moveTo(CGPoint(x: 80, y: 50)); $0.up() }
            try t.waitUntil { stopped == 1 }
            XCTAssertEqual(started.count, 1)
            XCTAssertGreaterThan(moved, 0)
        }
    }

    // AnchoredDraggable's flingBehavior and overscrollEffect parameters, lastVelocity and Saver.
    func testAnchoredDraggableTakesAFlingBehaviorAndKeepsItsValue() throws {
        let state = AnchoredDraggableState(initialValue: 0, anchors: DraggableAnchors { $0.at(0, 0); $0.at(1, 100) })
        try run({
            Box(Modifier.size(100, 100).testTag("box").anchoredDraggable(state, orientation: .horizontal,
                                                                        flingBehavior: AnchoredDraggableDefaults.flingBehavior(state))) {}
        }) { t in
            try t.onNodeWithTag("box").performTouchInput { $0.down(CGPoint(x: 5, y: 50)); $0.moveTo(CGPoint(x: 95, y: 50)); $0.up() }
            try t.waitForIdle()
            XCTAssertEqual(state.currentValue, 1)
            XCTAssertEqual(state.offset, 100)
        }
        let saver = AnchoredDraggableState<Int>.Saver()
        XCTAssertEqual(saver.save(state), 1)
        XCTAssertEqual(saver.restore(1)?.currentValue, 1)
    }

    private final class BothWays: OverscrollEffect {
        var scrolled = CGPoint.zero, flings = 0
        func applyToScroll(_ delta: CGFloat, source: NestedScrollSource, performScroll: (CGFloat) -> CGFloat) -> CGFloat { performScroll(delta) }
        @MainActor func applyToFling(_ velocity: CGFloat, performFling: @MainActor (CGFloat) async -> CGFloat) async { _ = await performFling(velocity) }
        func applyToScroll(_ delta: CGPoint, source: NestedScrollSource, performScroll: (CGPoint) -> CGPoint) -> CGPoint {
            scrolled.x += delta.x; scrolled.y += delta.y
            return performScroll(delta)
        }
        @MainActor func applyToFling(_ velocity: Velocity, performFling: @MainActor (Velocity) async -> Velocity) async { flings += 1; _ = await performFling(velocity) }
        var isInProgress: Bool { false }
        var displacement: CGFloat { 0 }
    }

    // Scrollable2D's overscrollEffect hears both axes.
    func testScrollable2DGivesItsEffectBothAxes() throws {
        let effect = BothWays()
        var total = CGPoint.zero
        let state = DefaultScrollable2DState { d in total.x += d.x; total.y += d.y; return d }
        try run({ Box(Modifier.size(200, 200).testTag("box").scrollable2D(state, overscrollEffect: effect)) {} }) { t in
            try t.onNodeWithTag("box").performTouchInput { $0.down(CGPoint(x: 10, y: 10)); $0.moveTo(CGPoint(x: 100, y: 120)); $0.up() }
            try t.waitForIdle()
            XCTAssertGreaterThan(effect.scrolled.x, 0)
            XCTAssertGreaterThan(effect.scrolled.y, 0)
            XCTAssertGreaterThan(total.x, 0)
            XCTAssertEqual(effect.flings, 1)
        }
    }

    // ScrollExtensions.kt and TransformableState.kt: the suspending forms beside the immediate ones.
    func testSuspendingScrollByAndZoomByReportAndTransform() async {
        var used: CGFloat = 0, zoom: CGFloat = 1
        let scroll = DefaultScrollableState { d in let c = min(d, 30); used += c; return c }
        let consumed = await scroll.scrollBy(value: 50)
        XCTAssertEqual(consumed, 30)
        XCTAssertEqual(used, 30)
        scroll.scrollBy(1)          // the immediate one needs no await
        XCTAssertEqual(used, 31)
        let transform = TransformableState { z, _, _ in zoom *= z }
        await transform.zoomBy(zoomFactor: 2)
        XCTAssertEqual(zoom, 2)
    }
    // Scroll.kt: the suspending scrollTo waits its turn and says how far it went.
    func testSuspendingScrollToReportsHowFarItWent() async {
        let state = ScrollState()
        let moved = await state.scrollTo(value: 50)
        XCTAssertEqual(moved, 50)
        XCTAssertEqual(state.value, 50)
        let back = await state.scrollTo(value: 20)
        XCTAssertEqual(back, -30)
    }
    func testScrollable2DAnimatesByAnOffset() async {
        var moved = CGPoint.zero
        let state = DefaultScrollable2DState { d in moved = CGPoint(x: moved.x + d.x, y: moved.y + d.y); return d }
        let used = await state.animateScrollBy(value: CGPoint(x: 30, y: -40))
        XCTAssertEqual(moved.x, 30, accuracy: 0.5)
        XCTAssertEqual(used.y, -40, accuracy: 0.5)
    }
}
