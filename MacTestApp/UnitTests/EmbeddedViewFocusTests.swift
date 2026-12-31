#if os(Android) || os(Linux)
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// What Android's views tell the content: where in an embedded view the focus was, and which view the kept values belong to.
@MainActor
final class EmbeddedViewFocusTests: XCTestCase {
    /// The tall target stands for an embedded list. Leaving it from an item near its end goes to the neighbour beside that item.
    func testLeavesFromTheFocusedItem() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            let list = FocusRequester()
            var on = ""
            try t.setContent {
                Row(Modifier.empty.size(300, 300)) {
                    Box(Modifier.empty.focusRequester(list).onFocusChanged { if $0.isFocused { on = "list" } }.size(100, 300).focusable())
                    Column(Modifier.empty.size(100, 300)) {
                        Box(Modifier.empty.onFocusChanged { if $0.isFocused { on = "top" } }.size(100, 100).focusable())
                        Box(Modifier.empty.size(100, 100))
                        Box(Modifier.empty.onFocusChanged { if $0.isFocused { on = "bottom" } }.size(100, 100).focusable())
                    }
                }
            }
            let view = try XCTUnwrap(t.view), right: Int32 = 66          // View.FOCUS_RIGHT
            for (y, wanted) in [(CGFloat(10), "top"), (250, "bottom")] {
                _ = list.requestFocus()
                try t.waitForIdle()
                XCTAssertEqual(on, "list")
                let from = CGRect(x: 0, y: y * view.scale, width: 100 * view.scale, height: 40 * view.scale)
                // Only asked, as a text field does while it opens the keyboard: nothing moves.
                for direction: Int32 in [1, 2, 17, 33, right, 130] { _ = view.searchFocusFromView(direction, focused: from) }
                XCTAssertEqual(view.searchFocusFromView(right, focused: from), .content)
                try t.waitForIdle()
                XCTAssertEqual(on, "list", "a search moved the focus")
                let item = CGRect(x: 0, y: y * view.scale, width: 100 * view.scale, height: 40 * view.scale)
                XCTAssertTrue(view.moveFocusFromView(right, focused: item))
                try t.waitForIdle()
                XCTAssertEqual(on, wanted, "from the item at \(y)")
            }
        }
    }

    /// Two views of an activity made again in the other order get their own values, not each other's.
    func testKeptValuesGoByTheViewsId() {
        let owner = LifecycleRetainedValuesStoreOwner()
        let a = owner.getOrCreateRetainedValuesStoreEntry(viewId: 1), b = owner.getOrCreateRetainedValuesStoreEntry(viewId: 2)
        a.release(); b.release()
        XCTAssertTrue(owner.getOrCreateRetainedValuesStoreEntry(viewId: 2) === b)
        XCTAssertTrue(owner.getOrCreateRetainedValuesStoreEntry(viewId: 1) === a)
        XCTAssertFalse(owner.getOrCreateRetainedValuesStoreEntry(viewId: 1) === a, "one that is in use isn't shared")
        // Views without an id: in the order they are made.
        let c = owner.getOrCreateRetainedValuesStoreEntry(viewId: -1), d = owner.getOrCreateRetainedValuesStoreEntry(viewId: -1)
        c.release(); d.release()
        XCTAssertTrue(owner.getOrCreateRetainedValuesStoreEntry(viewId: -1) === c)
        XCTAssertTrue(owner.getOrCreateRetainedValuesStoreEntry(viewId: -1) === d)
    }
}
#endif
