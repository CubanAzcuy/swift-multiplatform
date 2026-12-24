import XCTest
@testable import SwiftMultiplatform
import SwiftMultiplatformRuntime

/// Animation parts of Compose 1.13.1 that were missing: arcs, splines, bounds transforms, deferred targets.
@MainActor final class CompareAnimationCurvesTests: XCTestCase {
    private func value(_ s: AnimationSpec, _ ms: Int, _ a: [Float], _ b: [Float]) -> [Float] {
        s.vectorize().getValueFromNanos(Int64(ms) * 1_000_000, initialValue: a, targetValue: b, initialVelocity: a.map { _ in 0 })
    }

    func testArcs() {
        // A quarter of a circle from (0, 0) to (100, 100): half way it is 45° around, on either side of the line.
        let far = Float(100 * 0.5.squareRoot())
        let below = value(ArcAnimationSpec(mode: .ArcBelow, durationMillis: 1000, easing: .linear), 500, [0, 0], [100, 100])
        let above = value(ArcAnimationSpec(mode: .ArcAbove, durationMillis: 1000, easing: .linear), 500, [0, 0], [100, 100])
        XCTAssertEqual(below[0], 100 - far, accuracy: 0.5); XCTAssertEqual(below[1], far, accuracy: 0.5)
        XCTAssertEqual(above[0], far, accuracy: 0.5); XCTAssertEqual(above[1], 100 - far, accuracy: 0.5)
        // Even speed along the arc, and the ends where they belong.
        let s = ArcAnimationSpec(mode: .ArcBelow, durationMillis: 1000, easing: .linear).vectorize()
        for ms in [100, 400, 900] {
            let v = s.getVelocityFromNanos(Int64(ms) * 1_000_000, initialValue: [0, 0], targetValue: [100, 100], initialVelocity: [0, 0])
            XCTAssertEqual((v[0] * v[0] + v[1] * v[1]).squareRoot(), 157.08, accuracy: 0.5)
        }
        XCTAssertEqual(value(ArcAnimationSpec(durationMillis: 1000), 1000, [0, 0], [100, 100]), [100, 100])
        // An odd number of values: the last one goes straight.
        XCTAssertEqual(value(ArcAnimationSpec(durationMillis: 1000, easing: .linear), 500, [0, 0, 0], [100, 100, 10])[2], 5, accuracy: 0.01)
    }

    func testKeyframesWithArcs() {
        let s = keyframes(durationMillis: 1000, converter: .point) {
            $0.at(0, CGPoint(x: 0, y: 0), arcMode: .ArcBelow)
            $0.at(500, CGPoint(x: 100, y: 100))
        }
        XCTAssertEqual(value(s, 250, [0, 0], [200, 100])[1], 70.7, accuracy: 0.5)
        let straight = value(s, 750, [0, 0], [200, 100])
        XCTAssertEqual(straight[0], 150, accuracy: 0.01); XCTAssertEqual(straight[1], 100, accuracy: 0.01)
    }

    func testSpline() {
        let s = keyframesWithSpline(durationMillis: 1000) { $0.at(250, 10); $0.atFraction(0.5, 100) }
        XCTAssertEqual(value(s, 250, [0], [100])[0], 10, accuracy: 0.001)
        var last: Float = 0
        for ms in stride(from: 0, through: 1000, by: 10) {
            let v = value(s, ms, [0], [100])[0]
            XCTAssertGreaterThanOrEqual(v, last - 0.001); XCTAssertLessThanOrEqual(v, 100.001)     // never past a frame on the way
            last = v
        }
        // A point between, by the formula: tangents 40 and 200 per second there, limits don't apply.
        XCTAssertEqual(value(s, 125, [0], [100])[0], 0.25 * 40 * 0.125 - 0.25 * 200 * 0.125 + 5, accuracy: 0.01)
        // With a bias of 1 it ends as fast as it starts.
        let p = keyframesWithSpline(durationMillis: 1000, periodicBias: 1) { $0.at(300, 50) }.vectorize()
        func speed(_ ms: Int64) -> Float { p.getVelocityFromNanos(ms * 1_000_000, initialValue: [0], targetValue: [10], initialVelocity: [0])[0] }
        XCTAssertEqual(speed(0), speed(1000), accuracy: 0.001)
    }

    func testPathEasing() {
        let line = Path(); line.lineTo(1, 1)
        XCTAssertEqual(PathEasing(line).transform(0.3), 0.3, accuracy: 0.0001)
        let c = Path(); c.cubicTo(0.4, 0, 0.2, 1, 1, 1)
        for f in stride(from: Float(0), through: 1, by: 0.05) {
            XCTAssertEqual(PathEasing(c).transform(f), FastOutSlowInEasing.transform(f), accuracy: 0.001)
        }
        let two = Path(); two.quadraticTo(0.25, 1, 0.5, 0); two.lineTo(1, 1)
        XCTAssertEqual(PathEasing(two).transform(0.25), 0.5, accuracy: 0.001)
        XCTAssertEqual(PathEasing(two).transform(0.75), 0.5, accuracy: 0.001)
    }

    func testBoundsTransformBySpec() {
        let a = BoundsAnimation()
        a.reset(to: CGRect(x: 0, y: 0, width: 10, height: 10))
        a.targetPosition = CGPoint(x: 100, y: 0); a.targetSize = CGSize(width: 10, height: 10)
        var asked: (CGRect, CGRect)?
        let t = BoundsTransform { asked = ($0, $1); return .tween(durationMillis: 100, easing: .linear) }
        var now = 1.0
        XCTAssertTrue(a.step(t, now: now))
        XCTAssertEqual(asked?.1.minX, 100)
        for _ in 0..<5 { now += 0.01; _ = a.step(t, now: now) }
        XCTAssertEqual(a.position!.x, 50, accuracy: 0.5)
        // A target that changes at every frame still moves.
        for i in 1...5 { a.targetPosition = CGPoint(x: 100 + i, y: 0); now += 0.01; _ = a.step(t, now: now) }
        XCTAssertGreaterThan(a.position!.x, 60)
        for _ in 0..<20 { now += 0.01; _ = a.step(t, now: now) }
        XCTAssertEqual(a.position!.x, 105); XCTAssertFalse(a.step(t, now: now))
    }

    func testDefaultsInRowsAndColumns() throws {
        for row in [true, false] {
            try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
                t.mainClock.autoAdvance = false
                let shown = mutableStateOf(true)
                try t.setContent {
                    let inside = { AnimatedVisibility(shown.value, modifier: Modifier.testTag("v")) { _ in Box(Modifier.size(80)) {} } }
                    if row { Row { inside() } } else { Column { inside() } }
                }
                shown.value = false
                t.mainClock.advanceTimeBy(80)
                let b = try t.onNodeWithTag("v").getUnclippedBoundsInRoot()
                XCTAssertEqual(row ? b.height : b.width, 80)
                XCTAssertLessThan(row ? b.width : b.height, 79)
            }
        }
    }

    func testKeptUntilAllHasFinished() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            t.mainClock.autoAdvance = false
            let page = mutableStateOf(0)
            try t.setContent {
                AnimatedContent(page.value, transitionSpec: { _ in
                    fadeIn(animationSpec: .tween(durationMillis: 500)).togetherWith(ExitTransition.KeepUntilTransitionsFinished)
                }) { _, p in Box(Modifier.size(50).testTag("p\(p)")) {} }
            }
            page.value = 1
            t.mainClock.advanceTimeBy(300)
            XCTAssertNoThrow(try t.onNodeWithTag("p0").assertExists())
            t.mainClock.advanceTimeBy(400)
            XCTAssertNoThrow(try t.onNodeWithTag("p0").assertDoesNotExist())
        }
    }

    func testASharedElementThatLeavesEndsTheTransition() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            t.mainClock.autoAdvance = false
            let page = mutableStateOf(0)
            var scope: SharedTransitionScope!
            try t.setContent {
                SharedTransitionLayout(Modifier.fillMaxSize()) { s in
                    scope = s
                    if page.value < 2 {
                        AnimatedContent(page.value) { v, p in
                            Box(Modifier.offset(x: CGFloat(p * 150), y: 0).sharedElement(s.rememberSharedContentState(key: "k"), animatedVisibilityScope: v)
                                .size(CGFloat(50 + p * 50)).testTag("e\(p)")) {}
                        }
                    }
                }
            }
            page.value = 1
            t.mainClock.advanceTimeBy(64)
            XCTAssertTrue(scope.isTransitionActive)
            page.value = 2
            t.mainClock.advanceTimeBy(64)
            XCTAssertFalse(scope.isTransitionActive)
        }
    }
}
