import XCTest
import SwiftMultiplatform

final class CompareMaterialLayoutTests: XCTestCase {
    func testSpacedByNeverStartsBeforeZeroWhenItemsOverflow() {
        XCTAssertEqual(Arrangement.spacedBy(10, alignment: HAlign.end).arrange(100, [60, 60]), [0, 40])
        XCTAssertEqual(Arrangement.spacedBy(10, alignment: HAlign.center).arrange(100, [60, 60]), [0, 40])
        XCTAssertEqual(Arrangement.spacedBy(10, alignment: HAlign.end).arrange(100, [20, 20]), [50, 80])
    }

    func testSpaceBetweenOverlapsWhatDoesNotFit() {
        XCTAssertEqual(Arrangement.spaceBetween.arrange(100, [60, 60]), [0, 40])
        XCTAssertEqual(Arrangement.spaceEvenly.arrange(100, [65, 65]), [-10, 45])
    }

    func testPaddingValuesSides() {
        let a = EdgeInsets(left: 4, top: 1, right: 2, bottom: 3)
        XCTAssertEqual(a.calculateStartPadding(.rtl), 2)
        XCTAssertEqual(a.calculateEndPadding(.rtl), 4)
        XCTAssertEqual(a + a, EdgeInsets(left: 8, top: 2, right: 4, bottom: 6))
        XCTAssertEqual(a - EdgeInsets(all: 2), EdgeInsets(left: 2, top: 0, right: 0, bottom: 1))
    }
}
