import XCTest
@testable import SwiftMultiplatform

/// Drawing's defaults on Apple as Compose 1.13.1's.
@MainActor
final class GoogleDrawingDefaultsTests: XCTestCase {
    // Color.kt
    func testAZeroAlphaByteIsSeeThrough() {
        XCTAssertEqual(Color(0xFFFFFFFF).alpha, 1)
        XCTAssertEqual(Color(0x112233).alpha, 0)
        XCTAssertEqual(Color(0x00000000).alpha, 0)
        XCTAssertEqual(Color(Color(0, 0, 0, 0).toArgb()).alpha, 0)
    }

    func testNamedColoursAreComposes() {
        XCTAssertEqual(Color.Red.toArgb(), 0xFFFF0000)
        XCTAssertEqual(Color.Green.toArgb(), 0xFF00FF00)
        XCTAssertEqual(Color.Blue.toArgb(), 0xFF0000FF)
        XCTAssertEqual(Color.Yellow.toArgb(), 0xFFFFFF00)
        XCTAssertEqual(Color.Gray.toArgb(), 0xFF888888)
        XCTAssertEqual(Color.Black.toArgb(), 0xFF000000)
        XCTAssertEqual(Color.White.toArgb(), 0xFFFFFFFF)
        XCTAssertEqual(Color.Transparent.toArgb(), 0)
        XCTAssertFalse(Color.Unspecified.isSpecified)
    }
}
extension GoogleDrawingDefaultsTests {
    // AndroidPaint.android.kt: the paint's alpha is its colour's; whichever was set last holds.
    func testPaintAlphaIsTheColoursAlpha() {
        let paint = Paint()
        paint.alpha = 0.5
        XCTAssertEqual(paint.color.a, 0.5)
        paint.color = Color(1, 0, 0)
        XCTAssertEqual(paint.alpha, 1)
        paint.color = Color(1, 0, 0, 0.25)
        XCTAssertEqual(paint.alpha, 0.25)
        paint.alpha = 0.75
        XCTAssertEqual(paint.color, Color(1, 0, 0, 0.75))
    }
}
