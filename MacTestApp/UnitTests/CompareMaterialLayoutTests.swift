import XCTest
@testable import SwiftMultiplatform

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

    @MainActor func testAnInvisibleChildKeepsItsRoom() throws {
        let shown = mutableStateOf(true)
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                Column {
                    Box(Modifier.empty.visible(shown.value)) { Text("first") }
                    Text("second")
                }
            }
            try t.onNodeWithText("first").assertExists()
            shown.value = false; try t.waitForIdle()
            try t.onNodeWithText("first").assertDoesNotExist()
            try t.onNodeWithText("second").assertExists()
        }
    }
}

final class CompareMaterialShapeTests: XCTestCase {
    func testAGenericShapeIsClosed() {
        let shape = GenericShape { path, size, _ in path.moveTo(0, 0); path.lineTo(size.width, 0); path.lineTo(size.width, size.height) }
        guard case .generic(let path) = shape.createOutline(size: CGSize(width: 10, height: 10)) else { return XCTFail("generic") }
        var closed = false
        path.cgPath.applyWithBlock { if $0.pointee.type == .closeSubpath { closed = true } }
        XCTAssertTrue(closed)
    }
}
