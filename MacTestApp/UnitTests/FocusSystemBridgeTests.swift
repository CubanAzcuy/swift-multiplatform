import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// 6.5.6: Compose focus targets are UIFocusItems of the ComposeView; system focus moves focus Compose's
/// target and Compose focus is the preferred environment.
@MainActor
final class FocusSystemBridgeTests: XCTestCase {
    func testFocusItemsAndBothDirections() throws {
        var focused: [String: Bool] = [:]
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                Column(spacing: 10) {
                    for name in ["a", "b", "c"] {
                        Box(Modifier.size(80, 40).onFocusChanged { focused[name] = $0.isFocused }.focusable().testTag(name)) {}
                    }
                    Box(Modifier.size(80, 40).focusable(false)) {}
                }
            }
            let view = try XCTUnwrap(t.view)
            let items = view.focusItems(in: view.bounds).compactMap { $0 as? ComposeFocusItem }
            XCTAssertEqual(items.count, 3, "only focusable targets")
            XCTAssertTrue(items.allSatisfy(\.canBecomeFocused))
            let b = try t.onNodeWithTag("b").fetchSemanticsNode().boundsInRoot
            XCTAssertEqual(items[1].frame, b, "frames in the view's coordinates")
            XCTAssertTrue(items[1].coordinateSpace === view)
            let inTop = view.focusItems(in: CGRect(x: 0, y: 0, width: 300, height: 30)).compactMap { $0 as? ComposeFocusItem }
            XCTAssertEqual(inTop.map(\.frame), [items[0].frame], "rect filter; frames: \(items.map(\.frame))")
            XCTAssertTrue(view.focusItems(in: view.bounds).first === items[0], "stable identity")

            // System → Compose.
            view.focusSystemBridge.systemFocusMoved(to: items[1], from: nil)
            try t.waitForIdle()
            XCTAssertEqual(focused["b"], true)
            XCTAssertTrue(view.preferredFocusEnvironments.first === items[1])
            view.focusSystemBridge.systemFocusMoved(to: items[2], from: items[1])
            try t.waitForIdle()
            XCTAssertEqual(focused["b"], false); XCTAssertEqual(focused["c"], true)
            // Focus leaving the view to some other item clears Compose focus.
            view.focusSystemBridge.systemFocusMoved(to: nil, from: items[2])
            try t.waitForIdle()
            XCTAssertEqual(focused["c"], false)

            // Compose → preferred environment (Tab).
            XCTAssertTrue(view.focusOwner.moveFocus(.next))
            try t.waitForIdle()
            XCTAssertTrue(view.preferredFocusEnvironments.first === items[0])

            // With a live focus engine (Catalyst / iPad keyboard), the real system follows Compose focus.
            // Skipped where there is none, so it is seen: everything above has run.
            guard let fs = UIFocusSystem.focusSystem(for: view) else { throw XCTSkip("no focus system here: what follows Compose is not checked") }
            XCTAssertTrue(view.focusOwner.moveFocus(.next))
            try t.waitForIdle()
            try XCTSkipIf(fs.focusedItem == nil, "the focus system focuses nothing here")
            XCTAssertTrue(fs.focusedItem === items[1])
        }
    }
}
