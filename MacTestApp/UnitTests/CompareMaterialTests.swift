import XCTest
@testable import SwiftMultiplatform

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
