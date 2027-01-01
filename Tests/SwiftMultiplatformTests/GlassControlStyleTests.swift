#if !os(WASI)
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformGlass
#if os(Linux)
// XCTest brings Foundation's types of the same names.
import SwiftMultiplatformFoundation
private typealias CGFloat = SwiftMultiplatformFoundation.CGFloat
private typealias CGRect = SwiftMultiplatformFoundation.CGRect
#endif

/// The logic of the glass controls' touch and TV versions.
final class GlassControlStyleTests: XCTestCase {
    func testTheStyleFollowsThePlatform() {
        #if os(tvOS)
        XCTAssertEqual(GlassControlStyle.platform, .tv)
        #else
        XCTAssertEqual(GlassControlStyle.platform, .touch)
        #endif
    }

    func testFocusLiftsAndCastsAShadow() {
        XCTAssertEqual(GlassTVMetrics.scale(focus: 0, press: 0, width: 200), 1)
        XCTAssertEqual(GlassTVMetrics.scale(focus: 1, press: 0, width: 200), 1.1, accuracy: 0.001)
        XCTAssertEqual(GlassTVMetrics.scale(focus: 1, press: 1, width: 200), 1.04, accuracy: 0.001, "a press sinks it")
        XCTAssertEqual(GlassTVMetrics.scale(focus: 1, press: 0, width: 960), 1.05, accuracy: 0.001, "a wide one grows 48 pt")
        XCTAssertEqual(GlassTVMetrics.elevation(focus: 0), 0)
        XCTAssertEqual(GlassTVMetrics.elevation(focus: 0.5), 8)
        XCTAssertEqual(GlassTVMetrics.elevation(focus: 1), 16)
    }

    func testLeftAndRightMoveASliderByItsStep() {
        XCTAssertEqual(GlassSliderSteps.moved(10, left: false, rtl: false, in: 0...40, step: 2), 12)
        XCTAssertEqual(GlassSliderSteps.moved(10, left: true, rtl: false, in: 0...40, step: 2), 8)
        XCTAssertEqual(GlassSliderSteps.moved(10, left: true, rtl: true, in: 0...40, step: 2), 12)
        XCTAssertEqual(GlassSliderSteps.moved(40, left: false, rtl: false, in: 0...40, step: 2), 40)
        XCTAssertEqual(GlassSliderSteps.moved(0, left: true, rtl: false, in: 0...40, step: 2), 0)
        XCTAssertEqual(GlassSliderSteps.moved(0.5, left: false, rtl: false, in: 0...1, step: nil), 0.55, accuracy: 0.0001)
        XCTAssertEqual(GlassSliderSteps.snapped(5.2, in: 1...10, step: 3), 4)
    }

    func testTheTabsPillLiesBetweenTwoTabs() {
        let tabs: [Int: CGRect] = [0: CGRect(x: 0, y: 0, width: 60, height: 30), 1: CGRect(x: 70, y: 0, width: 100, height: 30)]
        XCTAssertEqual(glassTVPill(at: 0, tabs: tabs, count: 2), tabs[0])
        XCTAssertEqual(glassTVPill(at: 0.5, tabs: tabs, count: 2), CGRect(x: 35, y: 0, width: 80, height: 30))
        XCTAssertEqual(glassTVPill(at: 7, tabs: tabs, count: 2), tabs[1])
        XCTAssertNil(glassTVPill(at: 0, tabs: [:], count: 2))
        XCTAssertNil(glassTVPill(at: 0, tabs: tabs, count: 0))
    }
}
#endif
