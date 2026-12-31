#if canImport(UIKit) && DEBUG
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// Menus as measured on SwiftUI (iOS 26.5): what the rows of a menu are, and where they stand in the open menu.
@MainActor
final class MenuExtrasTests: XCTestCase {
    private func settle(_ t: ComposeUiTest) throws { for _ in 0..<4 { t.mainClock.advanceTimeBy(500); try t.waitForIdle() } }

    func testSectionsBecomeRows() {
        let a = MenuItem("A") {}, b = MenuItem("B") {}, c = MenuItem("C") {}
        let items: [MenuItem] = [a, .section("Title", items: [b]), c]
        XCTAssertEqual(MenuItem.rows(items, whole: true).map { $0.isDivider ? "-" : $0.title }, ["A", "-", "Title", "B", "-", "C"])
        let flat = MenuItem.rows([a, .menu("Sub", items: [b]), .controlGroup([c])], whole: false)
        XCTAssertEqual(flat.map { $0.isDivider ? "-" : $0.title }, ["A", "-", "B", "-", "C"])
        XCTAssertEqual(MenuItem.rows([.menu("Sub", items: [b])], whole: true).map(\.title), ["Sub"], "a submenu stays one row")
    }

    /// Sliding from one row to another and letting go chooses that one.
    func testSlideAndLetGo() throws {
        let chosen = mutableStateOf("")
        try runComposeUiTest(size: CGSize(width: 402, height: 800)) { t in
            try t.setContent {
                Box(Modifier.fillMaxSize().padding(top: 182), contentAlignment: .topCenter) {
                    Menu("Open menu", items: [MenuItem("First") { chosen.value += "First" }, MenuItem("Second") { chosen.value += "Second" }], menuOrder: .fixed)
                }
            }
            try t.onNodeWithText("Open menu").performClick(); try self.settle(t)
            try t.onNodeWithText("First").performTouchInput { $0.down($0.center); $0.moveBy(CGPoint(x: 0, y: 42)); $0.up() }
            try self.settle(t)
            XCTAssertEqual(chosen.value, "Second")
        }
    }

    func testRowsAndSubmenu() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("sizes for the iPhone's 17 pt text; a Mac's is 13 pt")
        #endif
        let chosen = mutableStateOf("")
        try runComposeUiTest(size: CGSize(width: 402, height: 800)) { t in
            try t.setContent {
                Box(Modifier.fillMaxSize().padding(top: 182), contentAlignment: .topCenter) {
                    Menu("Open menu", items: [MenuItem("Rename", subtitle: "Change the name") {}, MenuItem("Share") { chosen.value = "Share" },
                                              .menu("More", items: [MenuItem("Copy") { chosen.value = "Copy" }])], menuOrder: .fixed)
                }
            }
            try t.onNodeWithText("Open menu").performClick(); try self.settle(t)
            func top(_ s: String) throws -> CGFloat { try t.onNodeWithText(s).getBoundsInRoot().minY }
            // A row with a subtitle is 60.5 high, the others 42.
            XCTAssertEqual(try top("Share") - top("Rename"), 60.5, accuracy: 1.01)
            XCTAssertEqual(try top("More") - top("Share"), 42, accuracy: 1)
            let row = try top("More")
            try t.onNodeWithText("More").performClick(); try self.settle(t)
            XCTAssertEqual(chosen.value, "")
            XCTAssertEqual(try top("Copy") - row, 55, accuracy: 1.5, "the header 8 above the row it came from, then the line")
            try t.onNodeWithText("Copy").performClick(); try self.settle(t)
            XCTAssertEqual(chosen.value, "Copy")
        }
    }

    /// A long press over a clickable opens the menu and does not click it; a short tap clicks and opens nothing; a drag does neither open.
    func testContextMenuOverAClickable() throws {
        for custom in [false, true] {
            let clicks = mutableStateOf(0)
            let preview: (() -> Void)? = custom ? { Box(Modifier.size(100, 100)) {} } : nil
            try runComposeUiTest(size: CGSize(width: 402, height: 800)) { t in
                try t.setContent {
                    CompositionLocalProvider(LocalControlLook.provides(.iOS)) {
                        Box(Modifier.fillMaxSize(), contentAlignment: .center) {
                            ContextMenu(items: [MenuItem("Copy") {}], preview: preview) {
                                Box(Modifier.size(200, 60).testTag("card").clickable { clicks.value += 1 }) {}
                            }
                        }
                    }
                }
                try t.onNodeWithTag("card").performTouchInput { $0.click() }; try self.settle(t)
                XCTAssertEqual(clicks.value, 1)
                try t.onNodeWithText("Copy").assertDoesNotExist()
                try t.onNodeWithTag("card").performTouchInput { $0.swipe(start: $0.center, end: CGPoint(x: $0.center.x + 60, y: $0.center.y), durationMillis: 900) }
                try self.settle(t)
                try t.onNodeWithText("Copy").assertDoesNotExist()
                clicks.value = 0
                try t.onNodeWithTag("card").performTouchInput { $0.longClick(durationMillis: 1200) }; try self.settle(t)
                XCTAssertEqual(clicks.value, 0, "preview: \(custom)")
                try t.onNodeWithText("Copy").assertExists()
            }
        }
    }

    /// What is inside and has a long press of its own keeps it: a `combinedClickable`, or another context menu.
    func testContextMenuLeavesAnInnerLongPress() throws {
        let held = mutableStateOf(0)
        try runComposeUiTest(size: CGSize(width: 402, height: 800)) { t in
            try t.setContent {
                CompositionLocalProvider(LocalControlLook.provides(.iOS)) {
                    Column(Modifier.fillMaxSize().padding(top: 182)) {
                        ContextMenu(items: [MenuItem("Outer") {}]) {
                            Column {
                                Box(Modifier.size(200, 60).testTag("own").combinedClickable(onLongClick: { held.value += 1 }) {}) {}
                                ContextMenu(items: [MenuItem("Inner") {}]) { Box(Modifier.size(200, 60).testTag("inner").clickable {}) {} }
                            }
                        }
                    }
                }
            }
            try t.onNodeWithTag("own").performTouchInput { $0.longClick(durationMillis: 1200) }; try self.settle(t)
            XCTAssertEqual(held.value, 1)
            try t.onNodeWithText("Outer").assertDoesNotExist()
            try t.onNodeWithTag("inner").performTouchInput { $0.longClick(durationMillis: 1200) }; try self.settle(t)
            try t.onNodeWithText("Inner").assertExists()
            try t.onNodeWithText("Outer").assertDoesNotExist()
        }
    }
}
#endif
