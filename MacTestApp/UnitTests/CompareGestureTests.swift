import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// What the file by file comparison with Compose 1.13.1 found in androidx.compose.foundation.gestures.
@MainActor
final class CompareGestureTests: XCTestCase {
    private func run(_ content: @escaping () -> Void, _ check: (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent { content() }
            try check(t)
        }
    }

    // calculateCentroid counts only pointers that were down before and still are.
    func testASecondFingerMovesNothingWhenItLandsOrLifts() throws {
        var pan = CGPoint.zero, zoom: CGFloat = 1
        let state = TransformableState { z, p, _ in zoom *= z; pan.x += p.x; pan.y += p.y }
        try run({ Box(Modifier.size(300, 300).transformable(state).testTag("b")) {} }) { t in
            try t.onNodeWithTag("b").performTouchInput { p in
                p.down(0, CGPoint(x: 50, y: 50))
                p.moveTo(0, CGPoint(x: 80, y: 50)); p.moveTo(0, CGPoint(x: 100, y: 50))
                XCTAssertTrue(state.isTransformInProgress)
                let before = pan
                p.down(1, CGPoint(x: 200, y: 250))
                XCTAssertEqual(pan, before); XCTAssertEqual(zoom, 1)
                p.up(1)
                XCTAssertEqual(pan, before); XCTAssertEqual(zoom, 1)
                p.up(0)
            }
            try t.waitForIdle()
            XCTAssertFalse(state.isTransformInProgress)
        }
    }

    // canPan: a pan that isn't taken goes to what is around it.
    func testCanPanLeavesThePanToTheParent() throws {
        var panned = false, dragged: CGFloat = 0
        let state = TransformableState { _, p, _ in if p != .zero { panned = true } }
        try run({
            Box(Modifier.size(300, 300).draggable(rememberDraggableState { dragged += $0 }, orientation: .horizontal)) {
                Box(Modifier.fillMaxSize().transformable(state, canPan: { _ in false }).testTag("b")) {}
            }
        }) { t in
            try t.onNodeWithTag("b").performTouchInput { p in p.swipe(start: CGPoint(x: 50, y: 50), end: CGPoint(x: 200, y: 50)) }
            try t.waitForIdle()
            XCTAssertFalse(panned); XCTAssertGreaterThan(dragged, 100)
        }
    }

    // The offset itself is animated, so the end is exact to a hundredth.
    func testAnimatePanByEndsWhereItShould() throws {
        var way: CGFloat = 0, steps: [CGFloat] = [], done = false
        let state = TransformableState { _, p, _ in way += p.x; steps.append(p.x) }
        try run({ Box(Modifier.size(300, 300).transformable(state)) {} }) { t in
            Task { @MainActor in await state.animatePanBy(CGPoint(x: 5000, y: 0)); done = true }
            for _ in 0..<600 where !done { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.001)); t.mainClock.advanceTimeByFrame(); t.pump() }
            XCTAssertTrue(done); XCTAssertEqual(way, 5000, accuracy: 0.02)
            XCTAssertLessThan(abs(steps.last ?? 0), 1, "no jump at the end")
            XCTAssertFalse(state.isTransformInProgress)
        }
    }

    // DragGestureNode tracks the finger on the screen, not inside an element that follows it.
    func testTheSpeedOfAnElementThatFollowsTheFinger() throws {
        let x = mutableStateOf(CGFloat(0)); var speed: CGFloat = 0
        try run({
            Box(Modifier.fillMaxSize()) {
                Box(Modifier.offset { CGPoint(x: x.value, y: 0) }.size(100, 100)
                    .draggable(rememberDraggableState { x.value += $0 }, orientation: .horizontal, onDragStopped: { speed = $0 }).testTag("b")) {}
            }
        }) { t in
            try t.onNodeWithTag("b").performTouchInput { p in
                p.down(CGPoint(x: 50, y: 50))
                for i in 1...10 { p.moveTo(CGPoint(x: 50 + CGFloat(i) * 16, y: 50)) }
                p.up()
            }
            try t.waitForIdle()
            XCTAssertEqual(speed, 1000, accuracy: 150)
        }
    }

    func testStartDragImmediately() throws {
        var way: CGFloat = 0, started = 0
        try run({
            Box(Modifier.size(200, 200).draggable(rememberDraggableState { way += $0 }, orientation: .vertical, startDragImmediately: true, onDragStarted: { _ in started += 1 }).testTag("b")) {}
        }) { t in
            try t.onNodeWithTag("b").performTouchInput { p in
                p.down(CGPoint(x: 50, y: 50)); XCTAssertEqual(started, 1)
                p.moveBy(CGPoint(x: 0, y: 3)); XCTAssertEqual(way, 3)
                p.up()
            }
        }
    }

    // processDragGesture waits until a child lets go.
    func testADragGoesOnWhenAChildLetsGo() throws {
        var way: CGFloat = 0, take = true
        try run({
            Box(Modifier.size(300, 300).draggable(rememberDraggableState { way += $0 }, orientation: .horizontal)) {
                Box(Modifier.fillMaxSize().pointerInput(1) { scope in
                    try await scope.awaitPointerEventScope { s in
                        while true { let e = try await s.awaitPointerEvent(); if take { for c in e.changes where c.positionChanged() { c.consume() } } }
                    }
                }.testTag("b")) {}
            }
        }) { t in
            try t.onNodeWithTag("b").performTouchInput { p in
                p.down(CGPoint(x: 20, y: 50))
                for i in 1...5 { p.moveTo(CGPoint(x: 20 + CGFloat(i) * 10, y: 50)) }
                XCTAssertEqual(way, 0)
                take = false
                for i in 6...15 { p.moveTo(CGPoint(x: 20 + CGFloat(i) * 10, y: 50)) }
                p.up()
            }
            try t.waitForIdle()
            XCTAssertGreaterThan(way, 60)
        }
    }

    // A new interaction source is used from then on.
    func testANewInteractionSource() throws {
        let one = MutableInteractionSource(), two = MutableInteractionSource(), second = mutableStateOf(false)
        try run({
            Box(Modifier.size(200, 200).draggable(rememberDraggableState { _ in }, orientation: .horizontal, interactionSource: second.value ? two : one).testTag("b")) {}
        }) { t in
            second.value = true; try t.waitForIdle()
            var seen = false
            try t.onNodeWithTag("b").performTouchInput { p in
                p.down(CGPoint(x: 20, y: 50)); p.moveTo(CGPoint(x: 60, y: 50)); p.moveTo(CGPoint(x: 80, y: 50))
                seen = two.draggedState.untrackedValue && !one.draggedState.untrackedValue
                p.up()
            }
            XCTAssertTrue(seen)
        }
    }
}
extension CompareGestureTests {
    // awaitEachGesture: a CancellationException of the block (awaitRelease) ends that gesture, not the handler.
    func testAwaitEachGestureGoesOnAfterACancelledGesture() throws {
        var gestures = 0
        try run({
            Box(Modifier.size(300, 300).pointerInput(0) { scope in
                try await scope.awaitEachGesture { s in
                    _ = try await s.awaitFirstDown()
                    gestures += 1
                    throw GestureCancellationException()
                }
            }.testTag("b")) {}
        }) { t in
            for _ in 0..<2 { try t.onNodeWithTag("b").performTouchInput { p in p.click(CGPoint(x: 10, y: 10)) }; try t.waitForIdle() }
            XCTAssertEqual(gestures, 2)
        }
    }

    // anchoredDraggable: horizontal follows the layout direction when not told.
    func testAHorizontalAnchoredDraggableIsReversedInRightToLeft() throws {
        let state = AnchoredDraggableState(initialValue: 0, anchors: DraggableAnchors { $0.at(0, 0); $0.at(1, 200) })
        try run({
            CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                Box(Modifier.size(300, 300).anchoredDraggable(state, orientation: .horizontal).testTag("b")) {}
            }
        }) { t in
            try t.onNodeWithTag("b").performTouchInput { p in p.swipe(start: CGPoint(x: 250, y: 50), end: CGPoint(x: 40, y: 50)) }
            try t.waitForIdle()
            XCTAssertEqual(state.currentValue, 1)
        }
    }

    // DraggableState: one drags at a time.
    @MainActor func testDraggableStateTakesTurns() async {
        var at: CGFloat = 0, ran = false
        let state = DefaultDraggableState { at += $0 }
        let turn = state.dragMutex.take(.userInput)
        await state.drag { dragBy in ran = true; dragBy(5) }
        XCTAssertFalse(ran)
        state.dragMutex.end(turn)
        await state.drag { dragBy in ran = true; dragBy(5) }
        XCTAssertTrue(ran); XCTAssertEqual(at, 5)
    }
}
extension CompareGestureTests {
    // Modifier.scrollable: the scrollBy action services use, toward the end with a positive amount.
    func testAScrollableScrollsForServices() throws {
        var moved: CGFloat = 0
        let state = DefaultScrollableState { moved += $0; return $0 }
        try run({ Box(Modifier.size(300, 300).scrollable(state, orientation: .vertical).testTag("s")) {} }) { t in
            let scroll = try XCTUnwrap(t.onNodeWithTag("s").fetchSemanticsNode().config.scrollBy)
            XCTAssertTrue(scroll.action?(0, 50) ?? false)
            XCTAssertEqual(moved, 50)        // as given, whatever reverseDirection is
        }
    }

    // Compose's animateScrollBy(value, spec) returns what was consumed.
    @MainActor func testAnimateScrollByTellsWhatWasScrolled() async {
        let clock = FrameClock()
        var at: CGFloat = 0
        let state = DefaultScrollableState { d in let n = min(max(at + d, 0), 30), used = n - at; at = n; return used }
        state.clock = clock
        var consumed: CGFloat?
        let run = Task { @MainActor in consumed = await state.animateScrollBy(100, animationSpec: .spring()) }
        var time: Int64 = 0
        for _ in 0..<2000 where consumed == nil { await Task.yield(); time += 16_666_667; clock.sendFrame(time) }
        await run.value
        XCTAssertEqual(consumed, 30)
    }
}

extension CompareGestureTests {
    // TransformableState.transform: one session at a time, with a centroid; animateBy moves all three together.
    func testTransformSessions() {
        var zoom: CGFloat = 1, pan = CGPoint.zero, turned: CGFloat = 0, centroids: [CGPoint] = []
        let state = TransformableState { c, z, p, r in zoom *= z; pan.x += p.x; pan.y += p.y; turned += r; centroids.append(c) }
        let done = expectation(description: "done")
        Task { @MainActor in
            await state.transform { s in
                XCTAssertTrue(state.isTransformInProgress)
                s.transformByWithCentroid(centroid: CGPoint(x: 3, y: 4), zoomChange: 2, panChange: .zero)
                state.zoomBy(3)                      // the same priority takes over
                s.transformByWithCentroid(centroid: .zero, zoomChange: 1, panChange: .zero)
            }
            XCTAssertEqual(zoom, 6)
            XCTAssertEqual(centroids.first, CGPoint(x: 3, y: 4))
            XCTAssertFalse(state.isTransformInProgress)
            await state.animateBy(zoomFactor: 2, panOffset: CGPoint(x: 10, y: 20), rotationDegrees: 30)
            XCTAssertEqual(zoom, 12, accuracy: 0.05)
            XCTAssertEqual(pan.y, 20, accuracy: 0.05)
            XCTAssertEqual(turned, 30, accuracy: 0.05)
            done.fulfill()
        }
        wait(for: [done], timeout: 10)
    }

    /// What still glides when it leaves the page stops there: its state stays where it was, and nothing waits for frames any more.
    func testAFlingEndsWhenItsElementLeaves() throws {
        for lazy in [false, true] {
            let shown = mutableStateOf(true), column = ScrollState(), list = LazyListState()
            try run({
                Box(Modifier.size(300, 300).testTag("o")) {
                    if shown.value, lazy { LazyColumn(Modifier.fillMaxSize(), state: list) { s in s.items(count: 500) { _ in Box(Modifier.size(100, 50)) {} } } }
                    if shown.value, !lazy { Column(Modifier.fillMaxSize().verticalScroll(column)) { Box(Modifier.size(100, 25_000)) {} } }
                }
            }) { t in
                func place() -> CGFloat { lazy ? CGFloat(list.firstVisibleItemIndex) * 50 + list.firstVisibleItemScrollOffset : column.value }
                t.mainClock.autoAdvance = false
                try t.onNodeWithTag("o").performTouchInput { $0.swipeUp(durationMillis: 80) }
                t.mainClock.advanceTimeBy(80)
                let gliding = place()
                t.mainClock.advanceTimeBy(48)
                XCTAssertGreaterThan(place(), gliding, "lazy \(lazy): it glides")
                XCTAssertFalse(ScrollChain.running.isEmpty)
                shown.value = false
                t.mainClock.advanceTimeBy(32)
                let left = place()
                t.mainClock.advanceTimeBy(160)
                XCTAssertEqual(place(), left, accuracy: 0.01, "lazy \(lazy)")
                XCTAssertTrue(ScrollChain.running.isEmpty, "lazy \(lazy)")
                XCTAssertFalse(lazy ? list.isScrollInProgress : column.isScrollInProgress, "lazy \(lazy)")
            }
        }
    }

    /// An element that leaves in the middle of its drag ends the drag: the source is not left dragged.
    func testADragEndsWhenItsElementLeaves() throws {
        let shown = mutableStateOf(true), source = MutableInteractionSource()
        var dragged = false, moved: CGFloat = 0
        try run({
            dragged = source.collectIsDraggedAsState().value
            Box(Modifier.size(300, 300).testTag("o")) {
                if shown.value { Box(Modifier.size(200, 200).draggable(rememberDraggableState { moved += $0 }, orientation: .horizontal, interactionSource: source)) {} }
            }
        }) { t in
            try t.onNodeWithTag("o").performTouchInput { p in p.down(CGPoint(x: 20, y: 50)); p.moveTo(CGPoint(x: 80, y: 50)) }
            try t.waitForIdle()
            XCTAssertTrue(dragged)
            XCTAssertGreaterThan(moved, 0)
            shown.value = false
            try t.waitForIdle()
            XCTAssertFalse(dragged)
            try t.onNodeWithTag("o").performTouchInput { $0.up() }
        }
    }
}
