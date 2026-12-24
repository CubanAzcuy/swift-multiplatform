import XCTest
@testable import SwiftMultiplatform

/// What the file by file comparison with Compose 1.13.1 found in drawing and text.
@MainActor
final class CompareDrawingTextTests: XCTestCase {
    func testOnlyUnspecifiedIsNotSpecified() {
        XCTAssertTrue(CGPoint(x: CGFloat.nan, y: 1).isSpecified)
        XCTAssertFalse(CGPoint.Unspecified.isSpecified)
        XCTAssertFalse(CGSize.Unspecified.isSpecified)
        XCTAssertTrue(CGSize.Unspecified.isEmpty())
    }

    func testRectsThatDoNotTouchIntersectToAnEmptyOne() {
        let r = CGRect(left: 0, top: 0, right: 10, bottom: 10).intersect(CGRect(left: 20, top: 0, right: 30, bottom: 10))
        XCTAssertTrue(r.isEmpty)
        XCTAssertFalse(r.contains(CGPoint(x: 15, y: 5)))
        XCTAssertEqual(r.left, 20)
        XCTAssertTrue(CGRect(left: 0, top: 0, right: 10, bottom: 10).deflate(8).isEmpty)
    }

    func testRoundRectScalesRadiiLargerThanTheSides() {
        let pill = RoundRect(left: 0, top: 0, right: 100, bottom: 40, radiusX: 50, radiusY: 50)
        // Radius 20 after scaling: inside the circle around (20, 20), outside the unscaled one.
        XCTAssertTrue(pill.contains(CGPoint(x: 7, y: 7)))
        XCTAssertFalse(pill.contains(CGPoint(x: 1, y: 1)))
    }

    func testPixelsRoundHalvesUp() {
        XCTAssertEqual(CGPoint(x: -2.5, y: 2.5).round(), IntOffset(-2, 3))
        XCTAssertEqual(IntRect(left: -3, top: 0, right: 0, bottom: 0).center.x, -2)
        XCTAssertEqual(Density(density: 2).roundToPx(CGFloat.infinity), Int(Int32.max))
    }

    func testTextUnitArithmetic() {
        XCTAssertEqual(16.sp * 1.5, 24.sp)
        XCTAssertEqual(-(1.em) / 2, TextUnit.em(-0.5))
        XCTAssertEqual(lerp(10.sp, 20.sp, 0.5), 15.sp)
        XCTAssertEqual(lerp(0, 10, 0.25), 3)
    }

    func testNonLinearFontScaling() {
        XCTAssertNil(FontScaleConverterFactory.forScale(1))
        XCTAssertEqual(FontScaleConverterFactory.forScale(2)!.convertSpToDp(24), 36)
        XCTAssertEqual(FontScaleConverterFactory.forScale(2)!.convertDpToSp(36), 24)
        XCTAssertEqual(FontScaleConverterFactory.forScale(3)!.convertSpToDp(10), 30)
        // Between the tables of 1.5 and 1.8.
        XCTAssertEqual(FontScaleConverterFactory.forScale(1.65)!.convertSpToDp(8), 13.2, accuracy: 0.001)
    }
}
