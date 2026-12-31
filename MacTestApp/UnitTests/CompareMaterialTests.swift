import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

final class CompareMaterialRippleTests: XCTestCase {
    func testRippleRadii() {
        XCTAssertEqual(getRippleStartRadius(CGSize(width: 80, height: 40)), 24, accuracy: 0.001)
        XCTAssertEqual(getRippleEndRadius(bounded: false, CGSize(width: 80, height: 60)), 50, accuracy: 0.001)
        XCTAssertEqual(getRippleEndRadius(bounded: true, CGSize(width: 80, height: 60)), 60, accuracy: 0.001)
    }

    func testRippleStartsAtThePressAndShowsInFullWhenReleasedEarly() {
        let ripple = RippleAnimation(origin: CGPoint(x: 10, y: 5), radius: 60, bounded: true)
        let first = ripple.frame(CGSize(width: 80, height: 40))
        XCTAssertEqual(first.center, CGPoint(x: 10, y: 5))
        XCTAssertEqual(first.radius, 24, accuracy: 0.001)
        XCTAssertEqual(first.alpha, 0)
        ripple.finish()
        XCTAssertEqual(ripple.frame(CGSize(width: 80, height: 40)).alpha, 1)
    }

    func testDefaultRippleAlphaByTheme() {
        XCTAssertEqual(RippleThemeDefaults.defaultRippleAlpha(contentColor: .black, lightTheme: true).pressedAlpha, 0.12)
        XCTAssertEqual(RippleThemeDefaults.defaultRippleAlpha(contentColor: .white, lightTheme: true).pressedAlpha, 0.24)
        XCTAssertEqual(RippleThemeDefaults.defaultRippleAlpha(contentColor: .white, lightTheme: false).pressedAlpha, 0.10)
        XCTAssertEqual(RippleThemeDefaults.defaultRippleColor(contentColor: .black, lightTheme: false), .white)
    }
}

final class CompareMaterialColorTests: XCTestCase {
    func testRedInCam16() {
        let red = Cam.fromInt(0xFFFF0000)
        XCTAssertEqual(red.hue, 27.4, accuracy: 0.2)
        XCTAssertEqual(red.chroma, 113.4, accuracy: 0.5)
        XCTAssertEqual(CamUtils.lstarFromInt(0xFFFF0000), 53.23, accuracy: 0.05)
    }

    func testHctSolverGivesTheToneAsked() {
        XCTAssertEqual(Cam.getInt(hue: 200, chroma: 40, lstar: 100), 0xFFFFFFFF)
        XCTAssertEqual(Cam.getInt(hue: 200, chroma: 40, lstar: 0), 0xFF000000)
        for tone: Float in [6, 24, 50, 87, 98] {
            XCTAssertEqual(CamUtils.lstarFromInt(Cam.getInt(hue: 270, chroma: 36, lstar: tone)), tone, accuracy: 0.6)
        }
        let red = Cam.fromInt(0xFFFF0000)
        let back = Cam.getInt(hue: red.hue, chroma: red.chroma, lstar: 53.23)
        XCTAssertGreaterThan(back >> 16 & 255, 250)
        XCTAssertLessThan(back >> 8 & 255, 6)
    }
}

final class CompareMaterialDragToResizeTests: XCTestCase {
    func testBottomDockedPaneGrowsWhenDraggedUpAndStopsAtTheEnds() {
        let s = DragToResizeState(.Bottom, .ltr)
        XCTAssertEqual(s.getDraggedHeight(measuringHeight: 300, defaultMinHeight: 48, scaffoldHeight: 800), 300)
        s.dispatchRawDelta(-100)
        XCTAssertEqual(s.size, 400)
        s.dispatchRawDelta(-1000)
        XCTAssertEqual(s.size, 800)
        XCTAssertEqual(s.nextState, .Collapsed)
        s.dispatchRawDelta(2000)
        XCTAssertEqual(s.size, 48)
        XCTAssertEqual(s.nextState, .Default)
    }

    func testStartEdgeIsTheRightSideInRtl() {
        let s = DragToResizeState(.Start, .rtl)
        _ = s.getDraggedWidth(measuringWidth: 200, defaultMinWidth: 48, scaffoldWidth: 500)
        s.dispatchRawDelta(-20)
        XCTAssertEqual(s.size, 220)
    }

    func testDragStateIsPartOfTheStrategy() {
        let a = DragToResizeState(.Bottom, .ltr)
        XCTAssertEqual(AdaptStrategy.Levitate(dragToResizeState: a), .Levitate(dragToResizeState: a))
        XCTAssertNotEqual(AdaptStrategy.Levitate(dragToResizeState: a), .Levitate(dragToResizeState: DragToResizeState(.Bottom, .ltr)))
    }
}

final class CompareMaterialFlowOverflowTests: XCTestCase {
    @MainActor func testExpandIndicatorTakesTheRoomOfTheLastItem() throws {
        var counted = 0
        var scope: FlowRowOverflowScope?
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                FlowRow(Modifier.empty.width(100), maxLines: 1, overflow: .expandIndicator { s in
                    scope = s
                    Box(Modifier.empty.size(30)) {}
                }) {
                    for _ in 0..<10 { Box(Modifier.empty.size(30)) {} }
                }
            }
            try t.waitForIdle()
            counted = scope?.totalItemCount ?? 0
        }
        XCTAssertEqual(counted, 10)
        XCTAssertEqual(scope?.shownItemCount, 2)
    }
}

final class CompareMaterialCornerSizeTests: XCTestCase {
    func testEachCornerHasItsOwnSize() {
        let size = CGSize(width: 100, height: 40)
        XCTAssertEqual(CornerSize(percent: 50).toPx(shapeSize: size, density: 2), 20)
        XCTAssertEqual(CornerSize(size: 8).toPx(shapeSize: size, density: 2), 16)
        XCTAssertEqual(ZeroCornerSize.toPx(shapeSize: size, density: 2), 0)
        let shape = RoundedCornerShape(topStart: CornerSize(percent: 25), topEnd: CornerSize(size: 4), bottomEnd: ZeroCornerSize,
                                       bottomStart: CornerSize(size: 10))
        XCTAssertEqual(shape.radii(for: size), SIMD4<Float>(10, 4, 0, 10))
        XCTAssertEqual(shape.radii(for: size, .rtl), SIMD4<Float>(4, 10, 10, 0))
    }
}

final class CompareMaterialPaneMarginsTests: XCTestCase {
    @MainActor func testPaneStaysInsideTheFixedMarginsAndTheRulers() throws {
        let rulers = RectRulers(); var got = CGRect.zero
        let margins = PaneMarginsImpl(fixed: EdgeInsets(left: 8, top: 0, right: 0, bottom: 30), rulers: [rulers])
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                Box(Modifier.empty.layout { m, c in
                    let p = m.measure(c)
                    return layout(p.width, p.height, rulers: { $0.provides(rulers.top, 20); $0.provides(rulers.right, 90) }) { _ in p.place(x: 0, y: 0) }
                }.size(100, 100)) {
                    Layout(content: {}) { _, _, _ in layout(100, 100) { s in got = margins.apply(CGRect(x: 0, y: 0, width: 100, height: 100), parent: CGSize(width: 100, height: 100), .ltr, s) } }
                }
            }
            XCTAssertEqual(got, CGRect(x: 8, y: 20, width: 82, height: 50))
        }
    }
}
