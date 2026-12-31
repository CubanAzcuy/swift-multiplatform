import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// A plain list's own rows against SwiftUI's (iOS 26.5): default and zero `listRowInsets`, the lowest row, `listRowSeparator`.
@MainActor
final class ListRowTests: XCTestCase {
    func testPlainListRows() throws {
        try runComposeUiTest(size: CGSize(width: 390, height: 844)) { t in
            var tapped = 0
            try t.setContent {
                NavigationStack {
                    NavigationTitle("Plain", displayMode: .inline)
                    List(style: .plain) {
                        Box(Modifier.fillMaxWidth().height(60).testTag("default")) {}
                        Box(Modifier.listRowInsets(EdgeInsets()).listRowSeparator(.hidden).fillMaxWidth().height(60).testTag("full")) {}
                        Box(Modifier.listRowSeparator(.hidden).listRowInsets(EdgeInsets()).fillMaxWidth().height(20).onTap { _ in tapped += 1 }.testTag("low")) {}
                        Box(Modifier.listRowInsets(EdgeInsets(left: 8, top: 4, right: 12, bottom: 6)).fillMaxWidth().height(70).testTag("own")) {}
                    }
                }
            }
            try t.waitForIdle()
            func box(_ tag: String) throws -> CGRect { try t.onNodeWithTag(tag).getBoundsInRoot() }
            let d = try box("default"), full = try box("full"), low = try box("low"), own = try box("own")
            XCTAssertEqual(d.minX, 16); XCTAssertEqual(d.width, 390 - 2 * 16)
            XCTAssertEqual(full.minX, 0); XCTAssertEqual(full.width, 390)
            XCTAssertEqual(low.midY - full.maxY, 26, accuracy: 0.5, "a low row keeps the lowest height")
            XCTAssertEqual(own.minX, 8); XCTAssertEqual(own.width, 370); XCTAssertEqual(own.minY, full.maxY + 52 + 4, accuracy: 0.5)
            try t.onRoot().performTouchInput { s in s.click(CGPoint(x: low.midX, y: low.midY)) }; try t.waitForIdle()
            XCTAssertEqual(tapped, 1)
        }
    }
}
