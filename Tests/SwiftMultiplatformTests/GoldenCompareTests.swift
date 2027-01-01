import XCTest
@testable import SwiftMultiplatform

final class GoldenCompareTests: XCTestCase {
    private let red: [UInt8] = [255, 0, 0, 255], blue: [UInt8] = [0, 0, 255, 255]

    func testEqualPicturesHaveNoDifference() {
        let difference = GoldenDifference(red + blue, red + blue, pixelTolerance: 0)
        XCTAssertEqual(difference.count, 0)
        XCTAssertEqual(difference.fraction, 0)
    }

    func testAChangedPixelIsCountedAndMarked() {
        let difference = GoldenDifference(red + blue, red + red, pixelTolerance: 3)
        XCTAssertEqual(difference.count, 1)
        XCTAssertEqual(difference.fraction, 0.5)
        XCTAssertEqual(difference.picture, [28, 28, 28, 255, 255, 0, 255, 255])     // red dimmed, then magenta
    }

    func testTheToleranceIsForEachChannel() {
        let a: [UInt8] = [10, 10, 10, 255]
        XCTAssertEqual(GoldenDifference(a, [13, 7, 13, 252], pixelTolerance: 3).count, 0)
        XCTAssertEqual(GoldenDifference(a, [10, 14, 10, 255], pixelTolerance: 3).count, 1)
        XCTAssertEqual(GoldenDifference(a, [10, 10, 10, 251], pixelTolerance: 3).count, 1)
    }

    func testOptionsAsGiven() {
        XCTAssertEqual(GoldenOptions().pixelTolerance, 3)
        XCTAssertEqual(GoldenOptions().maxDifferentFraction, 0.001)
    }
}
