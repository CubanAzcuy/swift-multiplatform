import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// The shared Liquid Glass lens (Switch, Slider, segmented control): which edges move, how far, and how the
/// bounce depends on speed.
final class LiquidLensTests: XCTestCase {
    private let c = LiquidLensConfig.segmentedPill
    private let rest = CGSize(width: 100, height: 28)

    private func rect(_ elongation: CGFloat, lift: CGFloat = 1) -> CGRect {
        c.rect(center: CGPoint(x: 150, y: 16), restSize: rest, lift: lift, elongation: elongation)
    }

    /// Longer = flatter, shorter = taller, same area, and never off its centre in either direction.
    func testTheLensKeepsItsAreaAndItsCentre() {
        let still = rect(0)
        for e in [-0.2, -0.1, 0.1, 0.2] as [CGFloat] {
            let r = rect(e)
            XCTAssertEqual(r.width * r.height, still.width * still.height, accuracy: 0.5)
            XCTAssertEqual(r.midX, 150, accuracy: 0.001)
            XCTAssertEqual(r.midY, 16, accuracy: 0.001)
            XCTAssertEqual(r.width > still.width, e > 0)
        }
    }

    func testOverpullIsARubberBand() {
        XCTAssertEqual(c.overpull(for: 0), 0)
        XCTAssertGreaterThan(c.overpull(for: 5), 1, "the first points show")
        XCTAssertLessThan(c.overpull(for: 5), c.overpull(for: 60))
        XCTAssertLessThan(c.overpull(for: 5000), c.overpull)
        XCTAssertEqual(c.overpull(for: -30), -c.overpull(for: 30), "toward the finger")
    }

    /// 16 pt and 28 % are `InteractiveGlassConfig`'s own (`pressGrowth`): chosen there, not a recorded measurement of a native button.
    func testPressedButtonGrowsByPointsNotByAFixedRatio() {
        let g = InteractiveGlassConfig()
        XCTAssertEqual((g.pressScale(for: CGSize(width: 300, height: 50)) - 1) * 300, 16, accuracy: 0.01)
        XCTAssertEqual(g.pressScale(for: CGSize(width: 20, height: 20)), 1.28, accuracy: 0.001)
    }

    /// A press is there within 0.1 s, shadow included, and never past its size (the Mac's measured press; iOS not measured yet).
    func testAGlassPressRisesWithinATenthOfASecond() throws {
        var state: InteractiveGlassState!
        try runComposeUiTest(size: CGSize(width: 200, height: 100)) { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                let scope = rememberCoroutineScope()
                state = remember { InteractiveGlassState(config: InteractiveGlassConfig()) }
                state.scope = scope
            }
            let size = CGSize(width: 160, height: 50), full = Float(state.config.pressScale(for: size))
            state.size = size
            state.press(CGPoint(x: 80, y: 25))
            var scales: [Float] = []
            for _ in 0..<8 { t.mainClock.advanceTimeByFrame(); scales.append(state.scale.value) }      // 0.1 s and the frames it takes to start
            XCTAssertGreaterThan(state.scale.value - 1, 0.9 * (full - 1), "\(scales)")
            XCTAssertGreaterThan(state.elevation.value, 0.9)
            XCTAssertGreaterThan(state.pressAnim.value, 0.9)
            for _ in 0..<30 { t.mainClock.advanceTimeByFrame(); scales.append(state.scale.value) }
            XCTAssertLessThanOrEqual(scales.max()!, full + 0.001, "no overshoot")
            state.release()
        }
    }

    /// However wide the button and however far the finger, the near edge reaches a few points (native: about 5).
    func testAButtonReachesAFewPointsWhateverItsSize() {
        let g = InteractiveGlassConfig()
        for size in [CGSize(width: 66, height: 35), CGSize(width: 340, height: 50)] {
            for d in [CGPoint(x: 0, y: -160), CGPoint(x: 0, y: 160), CGPoint(x: 400, y: 0), CGPoint(x: -900, y: 900)] {
                let r = g.reach(d, size: size), m = g.transform(size: size, scale: 1, reach: r)
                let nearX = size.width * (m.scaleX - 1) / 2 + abs(m.shift.x), nearY = size.height * (m.scaleY - 1) / 2 + abs(m.shift.y)
                XCTAssertLessThan(max(nearX, nearY), 6.01)
                XCTAssertGreaterThan(max(nearX, nearY), 2)
                XCTAssertGreaterThanOrEqual(d.x * r.x + d.y * r.y, 0, "toward the finger")
            }
        }
    }

    /// Drives the lens on the manual clock with a finger moving at `speed` pt/s for `points`, then holding still.
    private func swing(_ speed: CGFloat, points: CGFloat = 130) throws -> (moving: [Float], after: [Float], lag: [CGFloat]) {
        var lens: LiquidLensState!
        var moving: [Float] = [], after: [Float] = [], lag: [CGFloat] = []
        try runComposeUiTest { t in
            try t.setContent { lens = rememberLiquidLens(.segmentedPill) }
            t.mainClock.autoAdvance = false
            MainActor.assumeIsolated { lens.press() }
            let step = speed / 60
            for _ in 0..<max(1, Int(points / abs(step))) {
                MainActor.assumeIsolated { lens.moveTarget(by: step) }
                t.mainClock.advanceTimeByFrame()
                moving.append(lens.stretch); lag.append(lens.offset)
            }
            for _ in 0..<240 { t.mainClock.advanceTimeByFrame(); after.append(lens.stretch) }
            XCTAssertEqual(lens.offset, 0, accuracy: 0.001)
            XCTAssertEqual(lens.stretch, 0, accuracy: 0.001, "comes to rest")
        }
        return (moving, after, lag)
    }

    /// Native lens: moving right makes it longer, moving left shorter; faster is more; stopping swings it to the
    /// opposite shape and back.
    func testTheStretchFollowsTheVelocityAndSwingsBack() throws {
        let right = try swing(600), left = try swing(-600), slow = try swing(150)
        XCTAssertGreaterThan(right.moving.max()!, 0.1)
        XCTAssertLessThan(left.moving.min()!, -0.1)
        XCTAssertGreaterThan(right.moving.max()!, slow.moving.max()! * 1.8)
        XCTAssertGreaterThan(slow.moving.max()!, 0.02, "an ordinary slow drag shows too")
        XCTAssertLessThan(right.after.min()!, -0.05, "flips to the other shape")
        let crossings = zip(right.after, right.after.dropFirst()).filter { $0 * $1 < 0 }.count
        XCTAssertGreaterThanOrEqual(crossings, 2, "and swings")
        XCTAssertLessThan(right.after[45...].map(abs).max()!, 0.02, "but not for long: UIKit's is still after about 0.6 s")
        XCTAssertLessThan(right.lag.last!, -5, "the lens trails a moving finger")
    }

    // MARK: Following the finger

    /// A target that changes on every frame (a moving finger) must not hold the value back: `Animatable.animateTo`
    /// restarted per event stood still until the finger paused.
    func testFollowSpringMovesWhileItsTargetMoves() throws {
        var spring: FollowSpring!
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                let scope = rememberCoroutineScope()
                spring = remember { FollowSpring(scope: { scope }) }
            }
            var values: [Float] = []
            for i in 1...20 {
                MainActor.assumeIsolated { spring.follow(Float(i) / 20, .spring(dampingRatio: 0.72, stiffness: 480, visibilityThreshold: 0.001)) }
                t.mainClock.advanceTimeByFrame()
                values.append(spring.value)
            }
            XCTAssertGreaterThan(values[4], 0.02, "already moving on the first frames")
            XCTAssertGreaterThan(values[19], 0.7, "keeps up with the moving target: \(values)")
            for (a, b) in zip(values, values.dropFirst()) { XCTAssertGreaterThan(b, a, "moves on every frame") }
            for _ in 0..<60 { t.mainClock.advanceTimeByFrame() }
            XCTAssertEqual(spring.value, 1, accuracy: 0.001)
        }
    }

    /// Handlers get each event inside its dispatch, from the first one on, not a thread hop later.
    func testHandlersReceiveEventsDuringTheDispatch() throws {
        guard #available(iOS 18, *) else { throw XCTSkip("needs a preferred task executor") }
        nonisolated(unsafe) var seen = 0
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            try t.setContent {
                Box(Modifier.fillMaxSize().pointerInput { s in
                    try await s.awaitEachGesture { g in
                        _ = try await g.awaitFirstDown()
                        while true {
                            let timed = seen % 2 == 0           // both kinds of wait
                            guard let e = timed ? try await g.withTimeoutOrNull(1000, { try await $0.awaitPointerEvent() })
                                                : try await g.awaitPointerEvent() else { continue }
                            seen += 1
                            if !e.changes[0].pressed { break }
                        }
                    }
                })
            }
            let d = try XCTUnwrap(t.view).pointerDispatcher
            func send(_ x: CGFloat, _ uptime: Int64) {
                d.process([.init(id: PointerId(value: -900), position: CGPoint(x: x, y: 50), pressed: true, pressure: 1,
                                 type: .touch, altitude: nil, azimuth: nil)], uptime: uptime, platform: nil)
            }
            send(10, 2000)
            for i in 1...10 {
                send(10 + CGFloat(i) * 5, 2000 + Int64(i) * 8)
                XCTAssertEqual(seen, i, "handled before process() returned")
            }
        }
    }

    /// Once held, dragging off the control in any direction keeps it: nothing scrolls, and the value follows the finger's
    /// side until it lifts. A quick vertical swipe that starts on the control still scrolls.
    func testHeldControlKeepsTheTouchOutsideItself() throws {
        let segment = mutableStateOf(0), on = mutableStateOf(false), volume = mutableStateOf(0.0)
        var scroll: ScrollState!
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                scroll = rememberScrollState()
                Column(Modifier.testTag("page").fillMaxSize().verticalScroll(scroll), spacing: 0) {
                    Spacer(Modifier.height(100))
                    Box(Modifier.testTag("seg")) { SegmentedControl(selection: segment, segments: ["A", "B", "C"]) }
                    Box(Modifier.testTag("switch")) { Switch(checked: on.value, onCheckedChange: { on.value = $0 }) }
                    Box(Modifier.testTag("slider")) { Slider(value: volume, in: 0...1) }
                    Spacer(Modifier.height(900))
                }
            }
            func holdThenLeave(_ tag: String, from: CGFloat, to: CGFloat) throws {
                let b = try t.onNodeWithTag(tag).fetchSemanticsNode().boundsInRoot
                try t.onNodeWithTag("page").performTouchInput { s in
                    s.down(CGPoint(x: b.minX + from, y: b.midY))
                    s.advanceEventTime(220)
                    for i in 1...6 { s.moveTo(CGPoint(x: b.minX + from, y: b.midY - CGFloat(i) * 15), delayMillis: 16) }   // straight up, off it
                    for i in 1...8 { s.moveTo(CGPoint(x: b.minX + from + (to - from) * CGFloat(i) / 8, y: b.midY - 90), delayMillis: 16) }
                    s.up()
                }
                try t.waitForIdle()
                XCTAssertEqual(scroll.value, 0, accuracy: 0.5, "\(tag): the page didn't scroll")
            }
            try holdThenLeave("seg", from: 50, to: 250)
            XCTAssertEqual(segment.value, 2)
            try holdThenLeave("switch", from: 20, to: 60)
            XCTAssertTrue(on.value)
            try holdThenLeave("slider", from: 20, to: 150)
            XCTAssertGreaterThan(volume.value, 0.3)

            let b = try t.onNodeWithTag("seg").fetchSemanticsNode().boundsInRoot
            try t.onNodeWithTag("page").performTouchInput { s in
                s.swipe(start: CGPoint(x: b.midX, y: b.midY), end: CGPoint(x: b.midX, y: b.midY - 80), durationMillis: 100)
            }
            try t.waitForIdle()
            XCTAssertGreaterThan(scroll.value, 30, "a quick swipe over a control scrolls the page")
            XCTAssertEqual(segment.value, 2, "and leaves the selection alone")
        }
    }

    /// The tab bar's lens slides with the finger and the tab under it is chosen on finger-up, also above the bar.
    /// A tap still selects, and nothing changes before the finger lifts.
    func testTabBarSelectsWhereTheFingerLifts() throws {
        let sel = mutableStateOf(0)
        try runComposeUiTest(size: CGSize(width: 400, height: 300)) { t in
            try t.setContent {
                Box(Modifier.testTag("page").fillMaxSize(), contentAlignment: .bottomCenter) {
                    FloatingTabBar(entries: ["A", "B", "C"].map { TabRegistry.Entry(title: $0, systemImage: "star", badge: nil, content: {}) },
                                   selected: sel.value, onSelect: { sel.value = $0 }, modifier: Modifier.testTag("bar"),
                                   file: #fileID, line: #line, column: #column)
                }
            }
            let b = try t.onNodeWithTag("bar").fetchSemanticsNode().boundsInRoot
            func x(_ i: Int) -> CGFloat { b.midX + CGFloat(i - 1) * 94 }
            try t.onNodeWithTag("page").performTouchInput { s in
                s.down(CGPoint(x: x(0), y: b.midY))
                s.advanceEventTime(200)
                for i in 1...10 { s.moveTo(CGPoint(x: x(0) + CGFloat(i) * 18.8, y: b.midY - CGFloat(i) * 9), delayMillis: 16) }
            }
            XCTAssertEqual(sel.value, 0, "not before the finger lifts")
            try t.onNodeWithTag("page").performTouchInput { $0.up() }
            try t.waitForIdle()
            XCTAssertEqual(sel.value, 2)
            try t.onNodeWithTag("page").performTouchInput { $0.click(CGPoint(x: x(1), y: b.midY)) }
            try t.waitForIdle()
            XCTAssertEqual(sel.value, 1, "a tap still works")
        }
    }

    func testHeldSegmentedControlFollowsTheFingerRightToLeft() throws {
        let segment = mutableStateOf(0)
        try runComposeUiTest(size: CGSize(width: 300, height: 100)) { t in
            try t.setContent {
                CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                    Box(Modifier.width(300).testTag("seg")) { SegmentedControl(selection: segment, segments: ["A", "B", "C"]) }
                }
            }
            try t.onNodeWithTag("seg").performTouchInput { s in
                s.down(CGPoint(x: 250, y: s.centerY))
                s.advanceEventTime(220)
                for i in 1...8 { s.moveTo(CGPoint(x: 250 - 200 * CGFloat(i) / 8, y: s.centerY), delayMillis: 16) }
                s.up()
            }
            try t.waitForIdle()
            XCTAssertEqual(segment.value, 2, "the last one is at the left")
        }
    }
}
