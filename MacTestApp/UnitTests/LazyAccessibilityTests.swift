import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// 6.6.7: lazy lists expose the next offscreen item to assistive tech (beyond-bounds items), and focusing
/// it scrolls it in, like UITableView. Elements keep their identity across rebuilds.
@MainActor
final class LazyAccessibilityTests: XCTestCase {
    override func tearDown() { LazyListHost.beyondBoundsLinesOverride = nil }

    private func items(_ view: ComposeView) -> [SemanticsAccessibilityElement] {
        let all = (view.accessibilityElements as? [SemanticsAccessibilityElement]) ?? []
        return all.first { $0.accessibilityContainerType == .list }?.children ?? []
    }

    func testOffscreenNeighbourIsAnElementAndFocusScrollsIt() throws {
        LazyListHost.beyondBoundsLinesOverride = 1
        var state: LazyListState?
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                let s = rememberLazyListState()
                let _ = { state = s }()
                LazyColumn(Modifier.fillMaxSize().testTag("list"), state: s) { scope in
                    scope.items(Array(0..<100), key: { $0 }) { i in
                        Text("Item \(i)", modifier: Modifier.fillMaxWidth().height(40).testTag("i\(i)"))
                    }
                }
            }
            let view = try XCTUnwrap(t.view)
            var els = items(view)
            let labels = els.compactMap(\.accessibilityLabel)
            XCTAssertTrue(labels.contains("Item 10"), "the first offscreen item is an element: \(labels)")
            XCTAssertFalse(labels.contains("Item 11"))
            XCTAssertEqual(state?.layoutInfo.visibleItemsInfo.last?.index, 9, "beyond-bounds items aren't visible items")

            let next = try XCTUnwrap(els.first { $0.accessibilityLabel == "Item 10" })
            XCTAssertTrue(next.scrollIntoContainer())
            try t.waitForIdle()
            try t.onNodeWithTag("i10").assertIsDisplayed()
            XCTAssertEqual(state?.firstVisibleItemIndex, 1)
            els = items(view)
            XCTAssertTrue(els.contains { $0 === next }, "same element object after the rebuild (focus is kept)")
            XCTAssertTrue(els.contains { $0.accessibilityLabel == "Item 11" }, "the new neighbour is exposed")
            XCTAssertTrue(els.contains { $0.accessibilityLabel == "Item 0" }, "and the one that scrolled out above")
            // Already fully visible: nothing to do.
            XCTAssertFalse(try XCTUnwrap(els.first { $0.accessibilityLabel == "Item 5" }).scrollIntoContainer())
        }
    }

    func testNoBeyondBoundsItemsWithoutAssistiveTech() throws {
        LazyListHost.beyondBoundsLinesOverride = 0
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                LazyColumn(Modifier.fillMaxSize()) { scope in
                    scope.items(Array(0..<100), key: { $0 }) { i in
                        Text("Item \(i)", modifier: Modifier.fillMaxWidth().height(40))
                    }
                }
            }
            let shown = items(try XCTUnwrap(t.view))
            XCTAssertTrue(shown.contains { $0.accessibilityLabel == "Item 0" }, "the items on screen are there")
            XCTAssertFalse(shown.contains { $0.accessibilityLabel == "Item 10" })
        }
    }
}
