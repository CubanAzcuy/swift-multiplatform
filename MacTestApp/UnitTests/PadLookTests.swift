import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// The wide window of an iPad against the places measured on SwiftUI's views (iPadOS 26.5), on any simulator. `IPadPagesUITests` photographs both.
@MainActor
final class PadLookTests: XCTestCase {
    private func pad(_ size: CGSize = CGSize(width: 1180, height: 820), content: @escaping () -> Void, check: @escaping (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: size) { t in
            try t.setContent { Box(Modifier.fillMaxSize(), content: content) }
            try t.waitForIdle()
            try check(t)
        }
    }
    private func settle(_ t: ComposeUiTest) throws { for _ in 0..<3 { t.mainClock.advanceTimeBy(500); try t.waitForIdle() } }

    func testStops() {
        let s = TabStops(edges: [0, 80, 160, 250, 300])
        XCTAssertEqual(s.center(0), 40); XCTAssertEqual(s.center(1.5), (120 + 205) / 2, accuracy: 0.001)
        XCTAssertEqual(s.width(2.5), 70, accuracy: 0.001)
        XCTAssertEqual(s.index(at: -5), 0); XCTAssertEqual(s.index(at: 81), 1); XCTAssertEqual(s.index(at: 900), 3)
        for p in stride(from: CGFloat(0), through: 3, by: 0.1) { XCTAssertEqual(s.position(at: s.center(p)), p, accuracy: 0.001) }
        XCTAssertEqual(s.position(at: 0), 0); XCTAssertEqual(s.position(at: 900), 3)
        XCTAssertEqual(TabStops(count: 1, width: 94).position(at: 60), 0)
    }

    private func tabs(_ sel: MutableState<Int>, placement: AdaptableTabBarPlacement = .automatic) {
        TabView(selection: sel, style: .sidebarAdaptable, defaultPlacement: placement) {
            Tab("Watch", systemImage: "play") { NavigationStack { NavigationTitle("Films"); Box(Modifier.fillMaxSize().testTag("page")) {} } }
            Tab(role: .search) { Text("Find") }
            TabSection("Library") {
                Tab("Albums", systemImage: "square.stack") { Text("All albums") }
                Tab("Artists", systemImage: "person") { Text("All artists") }
            }
        }
    }

    /// A section is one tab, search comes last, and the section opens the tab last used in it.
    func testTopTabs() throws {
        let sel = mutableStateOf(0)
        try pad(content: { self.tabs(sel) }) { t in
            func box(_ s: String) throws -> CGRect { try t.onNodeWithContentDescription(s).getBoundsInRoot() }
            let toggle = try box("Show Sidebar"), watch = try box("Watch"), library = try box("Library"), search = try box("Search")
            XCTAssertEqual(toggle.size, CGSize(width: 56, height: 36))
            XCTAssertEqual(watch.minX, toggle.maxX, accuracy: 0.6); XCTAssertEqual(library.minX, watch.maxX, accuracy: 0.6); XCTAssertEqual(search.minX, library.maxX, accuracy: 0.6)
            XCTAssertEqual((toggle.minX + search.maxX) / 2, 590, accuracy: 0.6, "in the middle of the window")
            try t.onNodeWithContentDescription("Library").performClick(); try self.settle(t)
            XCTAssertEqual(sel.value, 2)
            sel.value = 3; try self.settle(t)
            try t.onNodeWithContentDescription("Watch").performClick(); try self.settle(t)
            XCTAssertEqual(sel.value, 0)
            try t.onNodeWithContentDescription("Library").performClick(); try self.settle(t)
            XCTAssertEqual(sel.value, 3, "Artists was the last one")
        }
    }

    func testSidebarBesideThePage() throws {
        let sel = mutableStateOf(0)
        try pad(content: { self.tabs(sel) }) { t in
            XCTAssertEqual(try t.onNodeWithTag("page").getBoundsInRoot().minX, 0)
            try t.onNodeWithContentDescription("Show Sidebar").performClick(); try self.settle(t)
            XCTAssertEqual(try t.onNodeWithTag("page").getBoundsInRoot().minX, 280, accuracy: 0.5)
            let albums = try t.onNodeWithText("Albums", useUnmergedTree: true).getBoundsInRoot(), artists = try t.onNodeWithText("Artists", useUnmergedTree: true).getBoundsInRoot()
            XCTAssertEqual(artists.minY - albums.minY, 44, accuracy: 0.5); XCTAssertEqual(albums.minX, 80.5, accuracy: 1)
            try t.onNodeWithText("Artists", useUnmergedTree: true).performClick(); try self.settle(t)
            XCTAssertEqual(sel.value, 3)
            try t.onNodeWithContentDescription("Hide Sidebar").performClick(); try self.settle(t)
            _ = try t.onNodeWithContentDescription("Show Sidebar").fetchSemanticsNode()
            XCTAssertThrowsError(try t.onNodeWithText("Artists", useUnmergedTree: true).fetchSemanticsNode(), "the sidebar is gone")
        }
    }

    /// In a narrower window it lies over the page and a tap beside it closes it.
    func testSidebarOverThePage() throws {
        let sel = mutableStateOf(0)
        try pad(CGSize(width: 820, height: 1180), content: { self.tabs(sel, placement: .sidebar) }) { t in
            XCTAssertEqual(try t.onNodeWithTag("page").getBoundsInRoot().minX, 0)
            try t.onNodeWithContentDescription("Dismiss Sidebar").performClick(); try self.settle(t)
            _ = try t.onNodeWithContentDescription("Show Sidebar").fetchSemanticsNode()
            XCTAssertThrowsError(try t.onNodeWithContentDescription("Hide Sidebar").fetchSemanticsNode())
        }
    }

    private func columns(_ v: MutableState<NavigationSplitViewVisibility>) {
        NavigationSplitView(columnVisibility: v, sidebar: { NavigationTitle("Folders"); List { ListRow(title: "Inbox", modifier: .testTag("folder")) } },
                            content: { NavigationTitle("Mail"); List { ListRow(title: "Letter", modifier: .testTag("mail")) } },
                            detail: { NavigationTitle("Text"); Box(Modifier.fillMaxSize().testTag("detail")) {} })
    }

    func testThreeColumns() throws {
        let v = mutableStateOf(NavigationSplitViewVisibility.automatic)
        try pad(content: { self.columns(v) }) { t in
            func x(_ tag: String) throws -> ClosedRange<CGFloat> { let b = try t.onNodeWithTag(tag).getBoundsInRoot(); return b.minX...b.maxX }
            XCTAssertEqual(try x("folder"), 26...274); XCTAssertEqual(try x("mail"), 306...594); XCTAssertEqual(try x("detail"), 610...1180)
            try t.onNodeWithContentDescription("Hide Sidebar").performClick(); try self.settle(t)
            XCTAssertEqual(v.value, .doubleColumn)
            XCTAssertEqual(try x("mail"), 16...304); XCTAssertEqual(try x("detail"), 320...1180)
            v.value = .detailOnly; try self.settle(t)
            XCTAssertEqual(try x("detail"), 0...1180)
            try t.onNodeWithContentDescription("Show Sidebar").performClick(); try self.settle(t)
            XCTAssertEqual(v.value, .all); XCTAssertEqual(try x("folder"), 26...274)
        }
    }

    func testThreeColumnsInANarrowerWindow() throws {
        let v = mutableStateOf(NavigationSplitViewVisibility.all)
        try pad(CGSize(width: 820, height: 1180), content: { self.columns(v) }) { t in
            XCTAssertEqual(try t.onNodeWithTag("mail").getBoundsInRoot().minX, 16)
            try t.onNodeWithContentDescription("Show Sidebar").performClick(); try self.settle(t)
            XCTAssertEqual(try t.onNodeWithTag("folder").getBoundsInRoot().minX, 26); XCTAssertEqual(try t.onNodeWithTag("mail").getBoundsInRoot().minX, 16)
            try t.onNodeWithContentDescription("Dismiss Sidebar").performClick(); try self.settle(t)
            _ = try t.onNodeWithContentDescription("Show Sidebar").fetchSemanticsNode()
        }
    }

    func testPopoverPlace() {
        let window = CGSize(width: 1180, height: 820), card = CGSize(width: 252, height: 106)
        func at(_ x: CGFloat, _ y: CGFloat) -> (x: CGFloat, y: CGFloat, below: Bool) { PadPopoverLook.place(card, at: CGRect(x: x, y: y, width: 40, height: 20), window: window, top: 32) }
        XCTAssertEqual(at(570, 232).x, 464); XCTAssertEqual(at(570, 232).y, 126); XCTAssertFalse(at(570, 232).below)
        XCTAssertEqual(at(570, 60).y, 80); XCTAssertTrue(at(570, 60).below)
        XCTAssertEqual(at(0, 400).x, 10); XCTAssertEqual(at(1140, 400).x, 918)
    }

    /// With an arrow in a wide window, a sheet in a narrow one.
    func testPopover() throws {
        let open = mutableStateOf(true)
        func body() { Box(Modifier.fillMaxSize(), contentAlignment: .center) { Popover(isPresented: open, anchor: { Box(Modifier.size(40, 20).testTag("anchor")) {} }) { Box(Modifier.size(200, 80).testTag("card")) {} } } }
        try pad(content: { body() }) { t in
            try self.settle(t)
            let a = try t.onNodeWithTag("anchor").getBoundsInRoot(), c = try t.onNodeWithTag("card").getBoundsInRoot()
            XCTAssertEqual(c.maxY, a.minY - 13, accuracy: 0.5); XCTAssertEqual(c.midX, a.midX, accuracy: 0.5)
            try t.onRoot().performTouchInput { $0.click(CGPoint(x: 20, y: 700)) }; try self.settle(t)
            XCTAssertFalse(open.value)
        }
        open.value = true
        try runComposeUiTest(size: CGSize(width: 390, height: 844)) { t in
            try t.setContent { body() }; try self.settle(t)
            XCTAssertGreaterThan(try t.onNodeWithTag("card").getBoundsInRoot().minY, 0)
            XCTAssertThrowsError(try t.onNode(SemanticsMatcher("popover") { $0.config.paneTitle == "Popover" }).fetchSemanticsNode())
        }
    }

    /// Split View: the window's class changes while the app runs, and the layout follows it both ways.
    func testWindowClassChanges() throws {
        let sel = mutableStateOf(0)
        try pad(content: { self.tabs(sel) }) { t in
            let v = try XCTUnwrap(t.view)
            _ = try t.onNodeWithContentDescription("Show Sidebar").fetchSemanticsNode()
            v.traitOverrides.horizontalSizeClass = .compact
            v.updateTraitsIfNeeded(); try self.settle(t)
            XCTAssertThrowsError(try t.onNodeWithContentDescription("Show Sidebar").fetchSemanticsNode())
            v.traitOverrides.horizontalSizeClass = .regular
            v.updateTraitsIfNeeded(); try self.settle(t)
            _ = try t.onNodeWithContentDescription("Show Sidebar").fetchSemanticsNode()
        }
    }

    func testTableWidths() {
        XCTAssertEqual(TableLook.widths([.flexible(), .flexible(), .fixed(100)], total: 716), [300, 300, 100])
        XCTAssertEqual(TableLook.widths([.flexible(max: 50), .flexible(), .flexible()], total: 666), [50, 300, 300])
        XCTAssertEqual(TableLook.widths([.flexible(min: 400), .flexible()], total: 508), [400, 100])
        struct Seeded: RandomNumberGenerator { var s: UInt64; mutating func next() -> UInt64 { s = s &* 6364136223846793005 &+ 1442695040888963407; return s ^ (s >> 29) } }
        var g = Seeded(s: 7)
        for _ in 0..<5000 {
            let c = (0..<Int.random(in: 1...6, using: &g)).map { _ -> TableColumnWidth in
                let lo = CGFloat(Int.random(in: 10...200, using: &g)); return Bool.random(using: &g) ? .fixed(lo) : .flexible(min: lo, max: Bool.random(using: &g) ? .infinity : lo + 100) }
            let total = CGFloat(Int.random(in: 100...1500)), w = TableLook.widths(c, total: total), sum = w.reduce(0, +) + 8 * CGFloat(c.count - 1)
            var atMin = true, atMax = true
            for (x, k) in zip(w, c) {
                switch k {
                case .fixed(let f): XCTAssertEqual(x, f)
                case .flexible(let lo, let hi):
                    XCTAssertGreaterThanOrEqual(x, lo - 0.01); XCTAssertLessThanOrEqual(x, hi + 0.01)
                    if x > lo + 0.01 { atMin = false }; if x < hi - 0.01 { atMax = false }
                }
            }
            // Fills the room unless every column is at its limit.
            if sum > total + 0.1 { XCTAssertTrue(atMin, "\(c) in \(total): \(w)") }
            if sum < total - 0.1 { XCTAssertTrue(atMax, "\(c) in \(total): \(w)") }
        }
    }

    private struct Person: Identifiable { let id: Int, name: String, age: Int }

    func testTable() throws {
        let order = mutableStateOf([KeyPathComparator(\Person.name)]), picked = mutableStateOf(Set<Int>())
        let people = (0..<5).map { Person(id: $0, name: "P\($0)", age: 40 - $0) }
        func table() {
            SwiftMultiplatformCupertino.Table(people.sorted(using: order.value), selection: Binding(picked), sortOrder: Binding(order)) {
                SwiftMultiplatformCupertino.TableColumn("Name", value: \.name)
                SwiftMultiplatformCupertino.TableColumn("Age", value: \.age, width: .fixed(100)) { Text("\($0.age)") }
            }
        }
        try pad(content: table) { t in
            func box(_ s: String) throws -> CGRect { try t.onNodeWithText(s, useUnmergedTree: true).getBoundsInRoot() }
            XCTAssertEqual(try box("Name").minX, 24, accuracy: 0.5); XCTAssertEqual(try box("P0").minX, 28, accuracy: 0.5)
            XCTAssertEqual(try box("Age").minX, 1180 - 24 - 100, accuracy: 0.5); XCTAssertEqual(try box("40").minX, try box("Age").minX - 4, accuracy: 0.5)
            XCTAssertEqual(try box("P1").midY - box("P0").midY, 52, accuracy: 0.5)
            XCTAssertEqual(try box("P0").midY - box("Name").midY, 46, accuracy: 0.8)
            try t.onNodeWithText("Name", useUnmergedTree: true).performClick(); try self.settle(t)
            XCTAssertEqual(order.value.first?.order, .reverse); XCTAssertLessThan(try box("P4").minY, try box("P0").minY)
            try t.onNodeWithText("Age", useUnmergedTree: true).performClick(); try self.settle(t)
            XCTAssertEqual(order.value.count, 2); XCTAssertEqual(order.value.first?.keyPath, \Person.age); XCTAssertEqual(order.value.first?.order, .forward)
            try t.onNodeWithText("P3", useUnmergedTree: true).performClick(); try self.settle(t)
            XCTAssertEqual(picked.value, [3])
        }
        try pad(CGSize(width: 390, height: 800), content: table) { t in
            XCTAssertEqual(try t.onNodeWithText("P0", useUnmergedTree: true).getBoundsInRoot().minX, 16, accuracy: 0.5)
            XCTAssertThrowsError(try t.onNodeWithText("Age", useUnmergedTree: true).fetchSemanticsNode(), "only the first column, no titles")
            XCTAssertThrowsError(try t.onNodeWithText("40", useUnmergedTree: true).fetchSemanticsNode())
        }
    }

    func testInspector() throws {
        let on = mutableStateOf(false)
        func page() {
            Inspector(isPresented: on, content: { Box(Modifier.fillMaxSize().testTag("page")) {} }) { Box(Modifier.fillMaxSize().testTag("panel")) { Text("Info") } }
        }
        try pad(content: page) { t in
            XCTAssertEqual(try t.onNodeWithTag("page").getBoundsInRoot().width, 1180)
            on.value = true; try self.settle(t)
            XCTAssertEqual(try t.onNodeWithTag("page").getBoundsInRoot().width, 900, accuracy: 0.5)
            let p = try t.onNodeWithTag("panel").getBoundsInRoot()
            XCTAssertEqual(p.minX, 900, accuracy: 0.5); XCTAssertEqual(p.width, 280, accuracy: 0.5); XCTAssertEqual(p.height, 820, accuracy: 0.5)
            on.value = false; try self.settle(t)
            XCTAssertThrowsError(try t.onNodeWithTag("panel").fetchSemanticsNode())
        }
        try pad(CGSize(width: 390, height: 800), content: page) { t in
            on.value = true; try self.settle(t)
            XCTAssertEqual(try t.onNodeWithTag("page").getBoundsInRoot().width, 390, "a sheet over the page")
            _ = try t.onNodeWithText("Info", useUnmergedTree: true).fetchSemanticsNode()
            on.value = false; try self.settle(t)
        }
    }
}
