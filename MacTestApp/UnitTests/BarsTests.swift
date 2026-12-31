import XCTest
import UIKit
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// The iOS 26 tab bar, toolbar groups and list metrics, against values measured on SwiftUI (iOS 26.5, 402 pt wide).
@MainActor
final class BarsTests: XCTestCase {
    /// A page that opens again must not draw its icons again: same look, same bitmap; any difference, another one.
    func testSymbolsAreDrawnOnce() throws {
        let a = SymbolPainter(systemName: "star", pointSize: 17), b = SymbolPainter(systemName: "star", pointSize: 17)
        XCTAssertTrue(try XCTUnwrap(a.bitmap) === b.bitmap)
        for other in [SymbolPainter(systemName: "star.fill", pointSize: 17), SymbolPainter(systemName: "star", pointSize: 18),
                      SymbolPainter(systemName: "star", pointSize: 17, weight: .bold), SymbolPainter(systemName: "star", pointSize: 17, scale: .large),
                      SymbolPainter(systemName: "star", pointSize: 17, renderingMode: .multicolor)] { XCTAssertFalse(try XCTUnwrap(other.bitmap) === a.bitmap) }
        let red = SymbolPainter(systemName: "star", renderingMode: .hierarchical(Color(1, 0, 0))), blue = SymbolPainter(systemName: "star", renderingMode: .hierarchical(Color(0, 0, 1)))
        XCTAssertFalse(try XCTUnwrap(red.bitmap) === blue.bitmap)
    }

    private let size = CGSize(width: 402, height: 874)

    private func pixel(_ image: UIImage, _ p: CGPoint) -> [UInt8] {
        var c = [UInt8](repeating: 0, count: 4)
        let ctx = CGContext(data: &c, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let k = image.scale, h = image.size.height * k
        ctx.draw(image.cgImage!, in: CGRect(x: -(p.x * k).rounded(.down), y: -(h - 1 - (p.y * k).rounded(.down)), width: image.size.width * k, height: h))
        return c
    }

    private func tabs(_ sel: MutableState<Int>, _ behavior: TabBarMinimizeBehavior = .onScrollDown, query: MutableState<String>? = nil) {
        TabView(selection: sel, tabBarMinimizeBehavior: behavior, tabViewBottomAccessory: { Text("Song", modifier: .testTag("song")) }) {
            Tab("Home", systemImage: "house") { List { Section { for i in 0..<60 { key(i) { Text("Row \(i)") } } } } }
            Tab("Library", systemImage: "books.vertical") { Text("Library page") }
            Tab("Radio", systemImage: "radio") { Text("Radio page") }
            Tab(role: .search) {
                NavigationStack { NavigationTitle("Find"); if let query { Searchable(text: query) }; Text("Search page") }
            }
        }
    }

    private func page(_ mode: NavigationBarTitleDisplayMode = .automatic, title: String = "Inbox", scroll: ScrollState? = nil, header: String? = nil, _ extra: @escaping () -> Void = {}) {
        NavigationStack {
            NavigationTitle(title, displayMode: mode)
            extra()
            List(state: scroll) { Section(header) { for i in 0..<60 { key(i) { ListRow(title: "Row \(i)") } } } }
        }
    }

    /// Code that scrolls the list collapses the large title too, and a finger can open it again.
    func testTitleFollowsAListScrolledByCode() throws {
        let scroll = ScrollState()
        try runComposeUiTest(size: size) { t in
            try t.setContent { self.page(scroll: scroll) }
            func titles() throws -> [CGRect] { try t.onAllNodesWithText("Inbox").fetchSemanticsNodes().map(\.boundsInRoot).filter { $0.height > 36 } }
            XCTAssertFalse(try titles().isEmpty, "large title at rest")
            let before = try t.onNodeWithText("Row 10").getBoundsInRoot().minY
            scroll.scrollTo(300)
            try t.waitForIdle()
            XCTAssertEqual(before - (try t.onNodeWithText("Row 10").getBoundsInRoot().minY), 352, accuracy: 1, "the list moves up by the title's height as well")
            try t.onRoot().performTouchInput { s in
                s.down(CGPoint(x: 200, y: 300))
                for i in 1...30 { s.moveTo(CGPoint(x: 200, y: 300 + CGFloat(i) * 16), delayMillis: 16) }
                s.advanceEventTime(300); s.up()
            }
            try t.waitForIdle()
            XCTAssertEqual(scroll.value, 0, accuracy: 0.5)
            XCTAssertEqual(try t.onNodeWithText("Row 10").getBoundsInRoot().minY, before, accuracy: 1, "all the way open again")
        }
    }

    /// 35 pt above the rows below a small title; none below a large one or above a header.
    func testSpaceAboveTheFirstRow() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("sizes for the iPhone's 17 pt text; a Mac's is 13 pt")
        #endif
        func firstRow(_ mode: NavigationBarTitleDisplayMode, _ header: String?) throws -> CGFloat {
            var y: CGFloat = 0
            try runComposeUiTest(size: size) { t in
                try t.setContent { self.page(mode, header: header) }
                try t.waitForIdle()
                y = try t.onNodeWithText("Row 0").getBoundsInRoot().minY
            }
            return y
        }
        let small = try firstRow(.inline, nil)
        XCTAssertEqual(try firstRow(.large, nil) - small, 52 - 35, accuracy: 0.5)
        XCTAssertEqual(try firstRow(.inline, "Header") - small, 40.33 - 35, accuracy: 0.5)
    }

    /// A lone search field floats at the bottom of the screen; beside a bottom toolbar, or when asked to, it stays under the title.
    func testSearchFieldPosition() throws {
        let q = mutableStateOf("")
        func field(_ extra: @escaping () -> Void) throws -> CGFloat {
            var y: CGFloat = 0
            try runComposeUiTest(size: size) { t in
                try t.setContent { self.page(.automatic, extra) }
                try t.waitForIdle()
                y = try t.onNodeWithText("Search", substring: true).getBoundsInRoot().midY
            }
            return y
        }
        XCTAssertGreaterThan(try field { Searchable(text: q) }, 750)
        XCTAssertLessThan(try field { Searchable(text: q, placement: .navigationBarDrawer) }, 250)
        XCTAssertLessThan(try field { Searchable(text: q); ToolbarItem(placement: .bottomBar) { ToolbarButton("New", systemImage: "plus") {} } }, 250)
        XCTAssertGreaterThan(try field { Searchable(text: q, suggestions: { Text("One") }) }, 750)
        XCTAssertGreaterThan(try field { Searchable(text: q, scopes: (["All", "Unread"], .constant(0))) }, 750)
    }

    /// A long title reaches to 12 pt from the buttons; a short one is centered on the bar.
    func testTitleUsesTheFreeRoom() throws {
        for (title, long) in [("Message", false), ("A rather long title that has no room", true)] {
            try runComposeUiTest(size: size) { t in
                try t.setContent { self.page(.inline, title: title) { ToolbarItem(placement: .topBarLeading) { ToolbarButton(long ? "Edit everything" : "Edit") {} } } }
                try t.waitForIdle()
                let b = try t.onNodeWithText(title).getBoundsInRoot(), edit = try t.onNodeWithContentDescription(long ? "Edit everything" : "Edit").getBoundsInRoot()
                if long { XCTAssertEqual(b.minX - edit.maxX, 12, accuracy: 5); XCTAssertGreaterThan(b.maxX, 360) } else { XCTAssertEqual(b.midX, 201, accuracy: 0.5) }
            }
        }
    }

    /// Sheets as measured on SwiftUI: partly open 8 pt from the edges and scaled to fit, the bar 16 pt down, the grabber over the content.
    func testSheetGeometry() throws {
        func top(_ detents: [SheetDetent], bar: Bool = false) throws -> CGRect {
            var r = CGRect.zero
            try runComposeUiTest(size: size) { t in
                try t.setContent {
                    Sheet(isPresented: mutableStateOf(true), detents: detents) {
                        if bar { NavigationStack { NavigationTitle("Options", displayMode: .inline); List { Section { Text("Row", modifier: .testTag("x")) } } } }
                        else { Box(Modifier.fillMaxWidth().height(20).testTag("x")) {} }
                    }
                }
                try t.waitForIdle()
                r = try t.onNodeWithTag("x").getUnclippedBoundsInRoot()      // as it shows, with the sheet's scale
            }
            return r
        }
        let medium = try top([.medium])
        XCTAssertEqual(medium.minY, 415.7, accuracy: 1)
        XCTAssertEqual(medium.minX, 8, accuracy: 0.1); XCTAssertEqual(medium.width, 386, accuracy: 0.1)
        XCTAssertEqual(try top([.medium, .large]), medium, "the grabber takes no room")
        let large = try top([.large])
        XCTAssertEqual(large.width, 402, accuracy: 0.1)
        let row = try top([.large], bar: true)      // the text's own height: 20.33 on an iPhone, less with the Mac's 13 pt
        XCTAssertEqual(row.minY - large.minY, 16 + 54 + 35 + (52 - row.height) / 2, accuracy: 1, "bar, space, and the text in the middle of its row")
    }

    /// Menus as measured on SwiftUI: 250 pt wide over their button, 42 pt rows, turned around when they open upwards.
    func testMenuGeometry() throws {
        let window = CGSize(width: 402, height: 874), size = CGSize(width: 250, height: 146), safe = EdgeInsets(top: 70, bottom: 42)
        func place(_ b: CGRect) -> CGRect { MenuMotion.rect(size: size, button: b, in: window, safe: safe) }
        XCTAssertEqual(place(CGRect(x: 172, y: 494, width: 58, height: 20)), CGRect(x: 76, y: 368, width: 250, height: 146), "upwards from its bottom edge, centered")
        XCTAssertEqual(place(CGRect(x: 304, y: 177, width: 66, height: 34)), CGRect(x: 120, y: 177, width: 250, height: 146), "downwards from its top edge, ends with the button")
        XCTAssertEqual(place(CGRect(x: 16, y: 100, width: 40, height: 20)).minX, 16, "starts with the button")
        XCTAssertEqual(place(CGRect(x: 172, y: 840, width: 58, height: 20)).maxY, 832, "stays in the safe area")
    }

    func testMenuOrderAndHeight() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("sizes for the iPhone's 17 pt text; a Mac's is 13 pt")
        #endif
        for low in [false, true] {
            try runComposeUiTest(size: size) { t in
                try t.setContent {
                    Box(Modifier.fillMaxSize(), contentAlignment: low ? .bottomCenter : .topCenter) {
                        Menu("Open", items: [MenuItem("One") {}, .divider, MenuItem("Two") {}, MenuItem("Three") {}])
                    }
                }
                try t.onNodeWithText("Open").performClick()
                try t.waitForIdle()
                let y = try ["One", "Two", "Three"].map { try t.onNodeWithText($0).getBoundsInRoot().midY }
                XCTAssertEqual(abs(y[1] - y[0]), 42 + 21, accuracy: 0.5)
                XCTAssertEqual(abs(y[2] - y[1]), 42, accuracy: 0.5)
                XCTAssertEqual(y[0] > y[2], low, "the first item is next to the button")
                try t.onNodeWithText("Two").performClick()
                try t.waitForIdle()
                try t.onNodeWithText("Two").assertDoesNotExist()
            }
        }
    }

    func testInlinePickerIsRowsOfItsSection() throws {
        let flavor = mutableStateOf("Vanilla")
        try runComposeUiTest(size: size) { t in
            try t.setContent { List { Section { Picker("Flavor", selection: flavor, options: ["Vanilla", "Chocolate"], style: .inline) { $0 } } } }
            let y = try ["Flavor", "Vanilla", "Chocolate"].map { try t.onNodeWithText($0).getBoundsInRoot().midY }
            XCTAssertEqual(y[1] - y[0], 52, accuracy: 0.5); XCTAssertEqual(y[2] - y[1], 52, accuracy: 0.5)
            try t.onNodeWithText("Chocolate").performClick()
            try t.waitForIdle()
            XCTAssertEqual(flavor.value, "Chocolate")
        }
    }

    /// Searching in the docked field takes the bar away and brings the list up; the X brings both back and empties the field.
    func testSearchTakesTheBarAway() throws {
        let query = mutableStateOf("")
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                NavigationStack {
                    NavigationTitle("Inbox")
                    Searchable(text: query)
                    List { Section { ListRow(title: "First"); ListRow(title: "Second") } }
                }
            }
            func shown(_ text: String) throws -> CGRect {
                let n = try t.onNodeWithText(text).fetchSemanticsNode()
                return try XCTUnwrap(n.node.layoutNode).shownRect(n.boundsInRoot)
            }
            let rest = try shown("First")
            try t.onNodeWithContentDescription("Search").performClick()
            try t.waitForIdle()
            XCTAssertEqual(rest.minY - (try shown("First").minY), 54 + 52 - 35, accuracy: 0.5)
            try t.onNodeWithText("Inbox").assertDoesNotExist()
            let close = try t.onNodeWithContentDescription("Close").getBoundsInRoot()
            XCTAssertEqual(close.maxX, size.width - 12, accuracy: 0.5); XCTAssertEqual(close.width, 48, accuracy: 0.5)
            query.value = "First"
            try t.waitForIdle()
            try t.onNodeWithContentDescription("Close").performClick()
            try t.waitForIdle()
            XCTAssertEqual(query.value, "")
            XCTAssertEqual(try shown("First"), rest)
            try t.onNodeWithContentDescription("Close").assertDoesNotExist()
        }
    }

    func testTabBarGeometry() {
        let l = TabBarLayout(width: 402, tabs: 3, hasSearch: true, hasAccessory: true), y = l.center
        XCTAssertEqual(l.platter(0), CGRect(x: 21, y: y - 31, width: 290, height: 62))
        XCTAssertEqual(l.search(0, field: 0), CGRect(x: 319, y: y - 31, width: 62, height: 62))
        XCTAssertEqual(l.accessory(0, inline: 0), CGRect(x: 21, y: y - 87, width: 360, height: 48))
        XCTAssertEqual(l.platter(1), CGRect(x: 28, y: y - 24, width: 48, height: 48))
        XCTAssertEqual(l.accessory(1, inline: 1), CGRect(x: 84, y: y - 24, width: 234, height: 48))
        XCTAssertEqual(l.search(1, field: 0), CGRect(x: 326, y: y - 24, width: 48, height: 48))
        XCTAssertEqual(l.search(1, field: 1), CGRect(x: 88, y: y - 24, width: 286, height: 48))
    }

    func testMinimizesOnScrollAndExpandsOnTapOrAtTheTop() throws {
        let sel = mutableStateOf(0)
        try runComposeUiTest(size: size) { t in
            try t.setContent { self.tabs(sel) }
            func swipe(_ dy: CGFloat) throws {
                try t.onRoot().performTouchInput { s in
                    s.down(CGPoint(x: 200, y: 450))
                    for i in 1...20 { s.moveTo(CGPoint(x: 200, y: 450 + dy * CGFloat(i) / 20), delayMillis: 16) }
                    s.advanceEventTime(300); s.up()
                }
                try t.waitForIdle()
            }
            func song() throws -> CGRect { try t.onNodeWithTag("song").getUnclippedBoundsInRoot() }
            let rest = try song().midY
            try swipe(-60)
            XCTAssertEqual(try song().midY, rest, accuracy: 3, "a short scroll leaves it, a little smaller: the bar gives")
            try swipe(-300)
            XCTAssertEqual(try song().midY, rest + 63, accuracy: 1, "the accessory sits between the buttons")
            try swipe(80)
            XCTAssertEqual(try song().midY, rest + 63, accuracy: 1, "scrolling back up isn't enough")
            try t.onRoot().performTouchInput { s in s.down(CGPoint(x: 52, y: rest + 63)); s.advanceEventTime(60); s.up() }
            try t.waitForIdle()
            XCTAssertEqual(try song().midY, rest, accuracy: 1, "a tap brings it back")
            try swipe(-300)
            XCTAssertEqual(try song().midY, rest + 63, accuracy: 1)
            try swipe(400); try swipe(400)
            XCTAssertEqual(try song().midY, rest, accuracy: 1, "so does the top of the page")
        }
    }

    func testSearchTabOpensTheFieldInTheBar() throws {
        let sel = mutableStateOf(1), query = mutableStateOf("")
        try runComposeUiTest(size: size) { t in
            try t.setContent { self.tabs(sel, query: query) }
            try t.onNodeWithContentDescription("Search").performClick(); try t.waitForIdle()
            XCTAssertEqual(sel.value, 3)
            let f = try t.onNode(hasSetTextAction()).fetchSemanticsNode().boundsInRoot
            XCTAssertGreaterThan(f.minX, 88); XCTAssertLessThan(f.maxX, 374)
            XCTAssertGreaterThan(f.minY, 780, "in the bar, not under the title")
            try t.onRoot().performTouchInput { s in s.click(CGPoint(x: 52, y: f.midY)) }; try t.waitForIdle()
            XCTAssertEqual(sel.value, 1, "the round button goes back to the last tab")
        }
    }

    func testToolbarPartsGroupNeighbours() {
        let e = ToolbarEntries()
        for (i, k) in [ToolbarEntry.Kind.items({}), .items({}), .spacer(.fixed), .prominent({}), .items({})].enumerated() { e.upsert(ToolbarEntry(key: i, kind: k)) }
        let names = ToolbarEntry.parts(e.list).map { p -> String in
            switch p { case let .group(g): return "group\(g.count)"; case .prominent: return "prominent"; case .search: return "search"; case .spacer: return "space" }
        }
        XCTAssertEqual(names, ["group2", "space", "prominent", "group1"])
        e.remove(2); XCTAssertEqual(e.list.count, 4)
    }

    func testListRowsScrollUnderTheBar() throws {
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                NavigationStack {
                    NavigationTitle("Rows")
                    List { Section("First") { for i in 0..<60 { key(i) { ListRow(title: "Row \(i)", modifier: .testTag("r\(i)")) } } } }
                }
            }
            func row(_ i: Int) throws -> CGRect { try t.onNodeWithTag("r\(i)").getUnclippedBoundsInRoot() }
            let first = try row(0)
#if !targetEnvironment(macCatalyst)     // the Mac scales the header's font
            XCTAssertEqual(first.minY, CupertinoMetrics.navBarHeight + 52 + 40.33, accuracy: 0.5, "bar, large title, header")
#endif
            XCTAssertEqual(first.height, 52, accuracy: 0.5); XCTAssertEqual(first.minX, 16, accuracy: 0.5)
            try t.onRoot().performTouchInput { s in
                s.down(CGPoint(x: 200, y: 500))
                for i in 1...20 { s.moveTo(CGPoint(x: 200, y: 500 - CGFloat(i) * 10), delayMillis: 16) }
                s.advanceEventTime(300); s.up()
            }
            try t.waitForIdle()
            let moved = first.minY - (try row(0)).minY
            XCTAssertGreaterThan(moved, 180, "the rows follow the finger while the title collapses")
        }
    }

    func testSliderDots() throws {
        // Dots sit where the thumb stops; the neutral fill runs between two thumb centers.
        try runComposeUiTest(size: CGSize(width: 300, height: 100)) { t in
            let v = mutableStateOf(0.6)
            try t.setContent { Slider(value: v, step: 0.2, modifier: .testTag("s")) }
            let image = try t.onRoot().captureToImage()
            let px = { (p: CGPoint) in self.pixel(image, p) }
            let w = 300.0 - 37
            let y = try t.onNodeWithTag("s").fetchSemanticsNode().boundsInRoot.midY + 8.3
            for i in 0...5 where i != 3 {
                let x = 18.5 + w * Double(i) / 5
                XCTAssertNotEqual(px(CGPoint(x: x, y: y)), px(CGPoint(x: x + 8, y: y)), "dot \(i)")
            }
        }
    }

    /// Colors of hierarchical styles over a backdrop, fitted to SwiftUI's on its materials.
    func testVibrantStylesFollowTheBackdrop() throws {
        #if targetEnvironment(simulator)
        let color = false                                   // no framebuffer reads: grays only
        #else
        let color = true
        #endif
        for dark in [true, false] {
            let gray = Color(0.4, 0.4, 0.4), tan = Color(0.6, 0.4, 0.3)
            try runComposeUiTest(size: CGSize(width: 90, height: 60)) { t in
                try t.setContent {
                    ComposeTheme(colorScheme: ColorScheme.resolve(UITraitCollection(userInterfaceStyle: dark ? .dark : .light))) {
                        Column {
                            for (i, back) in [gray, tan].enumerated() {
                                key(i) {
                                    Row(Modifier.background(back)) {
                                        for (n, s) in [HierarchicalShapeStyle.primary, .secondary, .tertiary].enumerated() {
                                            key(n) { Box(Modifier.size(30).foregroundStyle(s).background(Color(1, 1, 1))) {} }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                let image = try t.onRoot().captureToImage()
                let k: [(Double, Double, Double)] = dark ? [(-1.301, 1.811, 0.492), (-0.557, 1.385, 0.175), (-0.123, 1.095, 0.118)]
                                                         : [(-1.605, 2.003, 0.040), (-0.535, 1.398, -0.013), (-0.232, 1.246, -0.090)]
                for (row, c) in [(0, [0.4, 0.4, 0.4]), (1, [0.6, 0.4, 0.3])] where row == 0 || color {
                    let l = 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
                    for (n, m) in k.enumerated() {
                        let got = self.pixel(image, CGPoint(x: 15 + 30 * n, y: 15 + 30 * row))
                        for i in 0..<3 {
                            let want = max(0, min(1, m.0 * l + m.1 * c[i] + m.2)) * 255
                            XCTAssertEqual(Double(got[i]), want, accuracy: color ? 3 : 15, "dark \(dark) style \(n) channel \(i)")
                        }
                    }
                }
            }
        }
    }

    /// A button over another keeps its taps: neither the click nor the highlight reaches the one below.
    func testTopmostClickableGetsTheTap() throws {
        var below = 0, above = 0
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            try t.setContent {
                Box(Modifier.fillMaxSize()) {
                    Box(Modifier.fillMaxSize().clickable { below += 1 }) {}
                    Box(Modifier.size(50).clickable { above += 1 }) {}
                }
            }
            try t.onRoot().performTouchInput { s in s.click(CGPoint(x: 25, y: 25)) }; try t.waitForIdle()
            XCTAssertEqual([below, above], [0, 1])
            try t.onRoot().performTouchInput { s in s.click(CGPoint(x: 75, y: 75)) }; try t.waitForIdle()
            XCTAssertEqual([below, above], [1, 1])
        }
    }
}
