import XCTest
import UIKit
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// The bars' extras, at the places measured on SwiftUI (iPadOS 26.5). Every tap goes to a point of the window, as a finger does.
@MainActor
final class BarExtrasTests: XCTestCase {
    private let wide = CGSize(width: 1180, height: 820), narrow = CGSize(width: 390, height: 844)

    private func page(_ size: CGSize, content: @escaping () -> Void, check: @escaping (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: size) { t in
            try t.setContent { NavigationStack(root: content) }
            try self.settle(t)
            try check(t)
        }
    }
    private func settle(_ t: ComposeUiTest) throws { for _ in 0..<3 { t.mainClock.advanceTimeBy(500); try t.waitForIdle() } }
    private func tap(_ t: ComposeUiTest, _ r: CGRect) throws {
        try t.onRoot().performTouchInput { s in s.click(CGPoint(x: r.midX, y: r.midY)) }
        try self.settle(t)
    }
    private func box(_ t: ComposeUiTest, _ label: String) throws -> CGRect { try t.onNodeWithContentDescription(label).getBoundsInRoot() }
    private func text(_ t: ComposeUiTest, _ s: String) throws -> CGRect { try t.onNodeWithText(s, useUnmergedTree: true).getBoundsInRoot() }

    /// A phone: the bottom bar's field in use takes the bar, with an X beside it; closing brings the items back.
    func testBottomBarSearchInUse() throws {
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom != .phone, "an iPhone's bottom bar")
        let text = mutableStateOf("")
        try page(narrow, content: {
            NavigationTitle("Mail")
            Searchable(text: Binding(text))
            DefaultToolbarItem(kind: .search, placement: .bottomBar)
            ToolbarItem(placement: .bottomBar) { ToolbarButton("Add", systemImage: "square.and.pencil") {} }
        }) { t in
            try t.onNodeWithContentDescription("Add").assertExists()
            try self.tap(t, try self.text(t, "Search"))
            try t.onNodeWithContentDescription("Add").assertDoesNotExist()
            let close = try self.box(t, "Close")
            XCTAssertEqual(close.maxX, 390 - 12, accuracy: 1)
            try self.tap(t, close)
            try t.onNodeWithContentDescription("Add").assertExists()
        }
    }

    /// A menu in a bar button is the symbol alone; it opens over its capsule, to the screen's margin, and can be used again.
    func testBarButtonMenu() throws {
        var chosen = 0
        try page(wide, content: {
            NavigationTitle("Page", displayMode: .inline)
            ToolbarItem(placement: .primaryAction) { Menu("Sort", systemImage: "arrow.up.arrow.down", items: [MenuItem("Name") { chosen += 1 }]) }
        }) { t in
            XCTAssertEqual(try t.onAllNodesWithText("Sort", useUnmergedTree: true).fetchSemanticsNodes().count, 0, "no title in a bar")
            for n in 1...2 {
                try self.tap(t, try self.box(t, "Sort"))
                let row = try self.text(t, "Name")
                XCTAssertGreaterThan(row.midX, 900)
                try self.tap(t, row)
                XCTAssertEqual(chosen, n)
            }
        }
    }

    func testTitleMenu() throws {
        var renamed = 0
        try page(wide, content: {
            NavigationTitle("Letter", displayMode: .inline)
            ToolbarTitleMenu(items: [MenuItem("Rename") { renamed += 1 }, MenuItem("Move") {}])
        }) { t in
            let title = try self.box(t, "Letter, Actions Menu")
            XCTAssertEqual(title.midX, 590, accuracy: 1, "title and chevron are centered together")
            XCTAssertEqual(title.width, try self.text(t, "Letter").width + 7.5 + 17.5, accuracy: 0.6)
            try self.tap(t, title)
            try self.tap(t, try self.text(t, "Rename"))
            XCTAssertEqual(renamed, 1)
        }
    }

    func testSecondaryActions() throws {
        var flagged = 0, added = 0
        for size in [wide, narrow] {
            try page(size, content: {
                NavigationTitle("Page", displayMode: .inline)
                ToolbarItem(placement: .secondaryAction) { ToolbarButton("Flag", systemImage: "flag") { flagged += 1 } }
                ToolbarItem(placement: .primaryAction) { ToolbarButton("Add", systemImage: "plus") { added += 1 } }
            }) { t in
                XCTAssertThrowsError(try self.text(t, "Flag"), "behind the ellipsis")
                let more = try self.box(t, "More"), add = try self.box(t, "Add")
                XCTAssertLessThan(add.midX, more.midX)
                try self.tap(t, add)
                try self.tap(t, more)
                try self.tap(t, try self.text(t, "Flag"))
            }
        }
        XCTAssertEqual(flagged, 2); XCTAssertEqual(added, 2)
    }

    func testSecondaryActionsRightToLeft() throws {
        try page(wide, content: {
            CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                NavigationStack {
                    NavigationTitle("Page", displayMode: .inline)
                    ToolbarItem(placement: .secondaryAction) { ToolbarButton("Flag", systemImage: "flag") {} }
                    ToolbarItem(placement: .primaryAction) { ToolbarButton("Add", systemImage: "plus") {} }
                }
            }
        }) { t in
            let more = try self.box(t, "More"), add = try self.box(t, "Add")
            XCTAssertGreaterThan(add.midX, more.midX, "the trailing items are on the left, the ellipsis inmost")
            XCTAssertLessThan(more.midX, self.wide.width / 2)
        }
    }

    func testPrincipalAndHiddenBackground() throws {
        var flagged = 0, title = 0
        try page(wide, content: {
            NavigationTitle("Unseen", displayMode: .inline)
            ToolbarItem(placement: .principal) { ToolbarButton("Own") { title += 1 } }
            ToolbarItem(placement: .topBarTrailing, sharedBackgroundVisibility: .hidden) { ToolbarButton("Flag", systemImage: "flag") { flagged += 1 } }
            ToolbarItem(placement: .topBarTrailing) { ToolbarButton("Add", systemImage: "plus") {} }
            ToolbarItem(placement: .topBarTrailing) { ToolbarButton("Pin", systemImage: "pin") {} }
        }) { t in
            XCTAssertThrowsError(try self.text(t, "Unseen"), "the principal item stands in its place")
            let flag = try self.box(t, "Flag"), own = try self.box(t, "Own")
            XCTAssertEqual(flag.midX, 1036, accuracy: 1); XCTAssertEqual(own.midX, 590, accuracy: 1)
            try self.tap(t, flag); try self.tap(t, own)
            XCTAssertEqual(flagged, 1); XCTAssertEqual(title, 1)
        }
    }

    func testSearchStandsInTheBarOfAWideWindow() throws {
        let query = mutableStateOf("")
        var added = 0
        let content = {
            NavigationTitle("Mail")
            Searchable(text: Binding(query))
            ToolbarItem(placement: .primaryAction) { ToolbarButton("Add", systemImage: "plus") { added += 1 } }
            List { ListRow(title: "First", modifier: .testTag("row")) }
        }
        try page(wide, content: content) { t in
            let field = try self.text(t, "Search"), add = try self.box(t, "Add")
            XCTAssertLessThan(field.midY, 80, "in the bar")
            XCTAssertEqual(field.minX, 965, accuracy: 1.5, "the placeholder")
            XCTAssertEqual(add.midX, 888, accuracy: 1, "12 before the 248 pt field, which ends 10 from the edge")
            try self.tap(t, add)
            XCTAssertEqual(added, 1)
            try self.tap(t, field)
            XCTAssertEqual(try self.box(t, "Add").midX, 848, accuracy: 1, "the field grows to 288 pt while typing")
            try t.onNode(hasSetTextAction()).performTextInput("abc"); try self.settle(t)
            XCTAssertEqual(query.value, "abc")
        }
        query.value = ""
        try page(narrow, content: content) { t in
            XCTAssertGreaterThan(try self.text(t, "Search").midY, 80, "a narrow window keeps the iPhone's place")
        }
    }

    private func rows() { List { for i in 0..<40 { key(i) { ListRow(title: "Row \(i)", modifier: .testTag("r\(i)")) } } } }

    func testSafeAreaBars() throws {
        var top = 0, bottom = 0
        var plain = CGFloat(0)
        try page(narrow, content: { NavigationTitle("Bars", displayMode: .inline); self.rows() }) { t in plain = try t.onNodeWithTag("r0").getBoundsInRoot().minY }
        try page(narrow, content: {
            NavigationTitle("Bars", displayMode: .inline)
            SafeAreaBar(edge: .top) { Box(Modifier.fillMaxWidth().height(44), contentAlignment: .center) { ToolbarButton("Upper") { top += 1 } } }
            SafeAreaBar(edge: .bottom) { Box(Modifier.fillMaxWidth().height(44), contentAlignment: .center) { ToolbarButton("Lower") { bottom += 1 } } }
            ScrollEdgeEffect(.hard, for: .top)
            self.rows()
        }) { t in
            XCTAssertEqual(try t.onNodeWithTag("r0").getBoundsInRoot().minY, plain + 44, accuracy: 0.5, "rows start below the bar")
            let upper = try self.box(t, "Upper"), lower = try self.box(t, "Lower")
            XCTAssertGreaterThan(lower.midY, 750)
            try self.tap(t, upper); try self.tap(t, lower)
            XCTAssertEqual(top, 1); XCTAssertEqual(bottom, 1)
            // Scrolled beneath the bar, a tap on the bar still reaches the bar.
            try t.onRoot().performTouchInput { s in s.swipe(start: CGPoint(x: 195, y: 600), end: CGPoint(x: 195, y: 300)) }; try self.settle(t)
            try self.tap(t, upper); try self.tap(t, lower)
            XCTAssertEqual(top, 2); XCTAssertEqual(bottom, 2)
        }
    }
}
