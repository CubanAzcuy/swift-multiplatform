import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// The zoom transition, page tabs, ViewThatFits, sheets over a usable page, palettes, exported files.
final class NewPartsTests: XCTestCase {
    private let size = CGSize(width: 402, height: 874)

#if canImport(UIKit)
    /// Against a film of SwiftUI's: the cell at 207,262 (179 x 120); width of the page and where its left edge and top are.
    func testZoomFrame() {
        let cell = CGRect(x: 207, y: 262, width: 179, height: 120), page = CGRect(x: 0, y: 0, width: 402, height: 874)
        XCTAssertEqual(ZoomMotion.frame(from: cell, to: page, 0), cell)
        XCTAssertEqual(ZoomMotion.frame(from: cell, to: page, 1), page)
        for (w, x, y, h) in [(348.0, 50.0, 96.0, 630.0), (386, 16, 40, 774), (394, 8, 14, 838)] {
            let r = ZoomMotion.frame(from: cell, to: page, (w - 179) / 223)
            XCTAssertEqual(r.minX, x, accuracy: 3); XCTAssertEqual(r.minY, y, accuracy: 18); XCTAssertEqual(r.height, h, accuracy: 26)
        }
    }

    /// The page in the hand, also from a film: held at 2,500 and moved 106 to the right; at 200,300 and 183 down.
    func testZoomHeld() {
        let across = ZoomMotion.held(size, pull: 106, vertical: false, at: CGPoint(x: 2, y: 500))
        XCTAssertEqual(across.minX, 106, accuracy: 2); XCTAssertEqual(across.minY, 86, accuracy: 2); XCTAssertEqual(across.height, 724, accuracy: 3)
        let down = ZoomMotion.held(size, pull: 183, vertical: true, at: CGPoint(x: 200, y: 300))
        XCTAssertEqual(down.minX, 30, accuracy: 3); XCTAssertEqual(down.minY, 226, accuracy: 3); XCTAssertEqual(down.width, 344, accuracy: 4)
    }

    @MainActor func testZoomPushAndPop() throws {
        try runComposeUiTest(size: size) { t in
            var nav: NavigationController?
            try t.setContent { NavigationStack {
                nav = LocalNavigationController.current
                NavigationTitle("Grid", displayMode: .inline)
                NavigationLink(transition: .zoom(sourceID: 1, in: "g"), modifier: Modifier.size(100, 80).matchedTransitionSource(id: 1, in: "g"), destination: { Text("Page") }) { Text("Cell") }
            } }
            try t.waitForIdle()
            try t.onNodeWithText("Cell").performClick(); try t.waitForIdle()
            try t.onNodeWithText("Page").assertExists()
            XCTAssertNotNil(nav?.moving?.zoom)
            nav?.pop(); try t.waitForIdle()
            try t.onNodeWithText("Cell").assertExists()
            XCTAssertNil(nav?.lifted, "the cell is back in its page")
            XCTAssertEqual(nav?.zoomPull.value, 0)
        }
    }

    /// A tap on the open tab goes back to the tab's first page, a second one to its top; run on an iPhone and an iPad, whose bars differ.
    @MainActor func testTappingTheOpenTabGoesHome() async throws {
        var nav: NavigationController?, list: LazyListState?
        PointerInputExecutor.shared.resetForTests(); PointerInputExecutor.shared.drain()
        let t = ComposeUiTest(size: UIScreen.main.bounds.size)
        defer { t.view?.disposeComposition() }
        try t.setContent { TabView {
            Tab("First", systemImage: "star") { NavigationStack {
                nav = LocalNavigationController.current
                NavigationTitle("Root", displayMode: .inline)
                let s = rememberLazyListState(); list = s
                LazyColumn(Modifier.fillMaxSize(), state: s) { $0.items(Array(0..<60)) { i in Text("Row \(i)", modifier: .height(50)) } }
            } }
            Tab("Second", systemImage: "heart") { Text("Other") }
        } }
        try t.waitForIdle()
        nav?.push(animated: false) { Text("One") }; nav?.push(animated: false) { Text("Two") }
        try t.waitForIdle()
        XCTAssertEqual(nav?.depth, 2)
        // The way back and the scroll run as tasks: give them the main thread between frames.
        func pump(until done: () -> Bool) async throws {
            for _ in 0..<100 where !done() { try await Task.sleep(nanoseconds: 20_000_000); t.mainClock.advanceTimeBy(32); try t.waitForIdle() }
        }
        let tab = t.onAllNodes(SemanticsMatcher("the tab First") { n in n.config.contentDescription == "First" })[0]
        try tab.performSemanticsAction(); try await pump { nav?.depth == 0 && nav?.outgoing.value == nil }
        XCTAssertEqual(nav?.depth, 0)
        list?.scrollToItem(20); try await pump { (list?.firstVisibleItemIndex ?? 0) > 5 }
        XCTAssertGreaterThan(list?.firstVisibleItemIndex ?? 0, 5)
        try tab.performSemanticsAction(); try await pump { list?.firstVisibleItemIndex == 0 }
        XCTAssertEqual(list?.firstVisibleItemIndex, 0)
    }

    @MainActor func testViewThatFits() throws {
        for (width, text) in [(CGFloat(390), "A long text for a wide place"), (90, "Short")] {
            try runComposeUiTest(size: size) { t in
                var shown = ""
                try t.setContent { Box(Modifier.width(width)) {
                    ViewThatFits(in: .horizontal, { Text("A long text for a wide place", modifier: Modifier.onGloballyPositioned { _ in shown = "A long text for a wide place" }, maxLines: 1) },
                                 { Text("Short", modifier: Modifier.onGloballyPositioned { _ in shown = "Short" }, maxLines: 1) })
                } }
                try t.waitForIdle()
                XCTAssertEqual(shown, text)
            }
        }
    }

    @MainActor func testPageTabs() throws {
        try runComposeUiTest(size: size) { t in
            let page = mutableStateOf(0)
            try t.setContent { TabView(selection: page, style: .page()) { for i in 0..<3 { Tab("\(i)", systemImage: "circle") { Text("Page \(i)") } } } }
            try t.waitForIdle()
            page.value = 2; try t.waitForIdle()
            try t.onNodeWithText("Page 2").assertIsDisplayed()
            XCTAssertEqual(page.value, 2)
        }
    }

    @MainActor func testSheetOverUsablePage() throws {
        try runComposeUiTest(size: size) { t in
            let shown = mutableStateOf(true), detent = mutableStateOf(SheetDetent.fraction(0.3))
            var taps = 0
            try t.setContent {
                Box(Modifier.fillMaxSize()) { Button("Behind") { taps += 1 } }      // at the top, above the large sheet
                Sheet(isPresented: shown, detents: [.fraction(0.3), .large], selectedDetent: Binding(detent), presentationBackgroundInteraction: .enabledUpThrough(.fraction(0.3))) { Text("Sheet") }
            }
            try t.waitForIdle()
            try t.onNodeWithText("Behind").performClick(); try t.waitForIdle()
            XCTAssertEqual(taps, 1); XCTAssertTrue(shown.value)
            detent.value = .large; try t.waitForIdle()
            XCTAssertTrue(shown.value)
            // Above the largest detent it is let through, the page is covered again.
            let behind = try t.onNodeWithText("Behind").fetchSemanticsNode().boundsInRoot
            try t.onRoot().performTouchInput { $0.click(CGPoint(x: behind.midX, y: 5)) }; try t.waitForIdle()
            XCTAssertEqual(taps, 1)
        }
    }

    /// SwiftUI's `.plain` has the text's color, `.borderless` the tint.
    @MainActor func testPlainButtonColor() throws {
        try runComposeUiTest(size: size) { t in
            var plain: Color?, borderless: Color?, label: Color?, tint: Color?
            try t.setContent {
                label = LocalColorScheme.current.label; tint = LocalColorScheme.current.tint
                Button(action: {}, style: .plain) { plain = LocalContentColor.current; Text("Plain") }
                Button(action: {}, style: .borderless) { borderless = LocalContentColor.current; Text("Borderless") }
            }
            try t.waitForIdle()
            XCTAssertEqual(plain, label); XCTAssertEqual(borderless, tint); XCTAssertNotEqual(label, tint)
        }
    }

    func testPaletteRows() {
        let chosen = mutableStateOf("b")
        let item = MenuItem.palette("Title", selection: chosen, options: ["a", "b"], systemImage: { $0 }, label: { $0 })
        XCTAssertEqual(MenuItem.rows([item, MenuItem("Other") {}], whole: true).map(\.kind), [.header, .palette, .action])
        XCTAssertEqual(item.children.map(\.isChecked), [false, true])
        item.children[0].action(); XCTAssertEqual(chosen.value, "a")
        XCTAssertFalse(MenuItem.rows([item], whole: false).contains { $0.kind == .palette })
    }
#endif

    #if !os(tvOS)
#if canImport(UIKit)
    func testExportedFile() throws {
        let url = try ExportDelegate.write(Data("x".utf8), name: "Note", type: .plainText)
        XCTAssertEqual(url.lastPathComponent, "Note.txt"); XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "x")
        try FileManager.default.removeItem(at: url.deletingLastPathComponent())
    }
#endif
    #endif
}
