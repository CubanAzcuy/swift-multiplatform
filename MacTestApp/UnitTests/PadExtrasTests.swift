import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// The iPad's sheets, popover sides, many tabs, hover, button shapes and shortcuts bar.
@MainActor
final class PadExtrasTests: XCTestCase {
    private func run(_ size: CGSize = CGSize(width: 1180, height: 820), content: @escaping () -> Void, check: @escaping (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: size) { t in
            try t.setContent { Box(Modifier.fillMaxSize(), content: content) }
            try t.waitForIdle()
            try check(t)
        }
    }
    private func settle(_ t: ComposeUiTest) throws { for _ in 0..<4 { t.mainClock.advanceTimeBy(500); try t.waitForIdle() } }
    private func pane(_ t: ComposeUiTest, _ title: String) throws -> CGRect {
        try t.onNode(SemanticsMatcher(title) { $0.config.paneTitle == title }).getBoundsInRoot()
    }
    private func assertNoPane(_ t: ComposeUiTest, _ title: String) {
        XCTAssertThrowsError(try t.onNode(SemanticsMatcher(title) { $0.config.paneTitle == title }).fetchSemanticsNode())
    }
    private func equal(_ a: CGRect, _ b: CGRect, _ message: String = "", line: UInt = #line) {
        for (x, y) in [(a.minX, b.minX), (a.minY, b.minY), (a.width, b.width), (a.height, b.height)] { XCTAssertEqual(x, y, accuracy: 0.5, "\(a) \(message)", line: line) }
    }

    // MARK: Sheets

    func testFormSheet() throws {
        let open = mutableStateOf(true), taps = mutableStateOf(0)
        func page() {
            Sheet(isPresented: open) { Box(Modifier.fillMaxSize(), contentAlignment: .center) { Button("Inside") { taps.value += 1 } } }
        }
        try run(content: page) { t in
            try self.settle(t)
            self.equal(try self.pane(t, "Sheet"), CGRect(x: 300, y: 80, width: 580, height: 650))
            try t.onNodeWithText("Inside", useUnmergedTree: true).performClick(); try self.settle(t)
            XCTAssertEqual(taps.value, 1); XCTAssertTrue(open.value, "a tap on the card keeps it")
            try t.onRoot().performTouchInput { $0.click(CGPoint(x: 100, y: 400)) }; try self.settle(t)
            XCTAssertFalse(open.value); self.assertNoPane(t, "Sheet")
            open.value = true; try self.settle(t)
            try t.onRoot().performTouchInput { $0.swipe(start: CGPoint(x: 590, y: 120), end: CGPoint(x: 590, y: 700), durationMillis: 100) }; try self.settle(t)
            XCTAssertFalse(open.value, "dragged down")
        }
        open.value = true
        try run(CGSize(width: 820, height: 1180), content: page) { t in
            try self.settle(t)
            self.equal(try self.pane(t, "Sheet"), CGRect(x: 120, y: 260, width: 580, height: 650))
        }
        open.value = true
        try run(CGSize(width: 390, height: 844), content: page) { t in
            try self.settle(t)
            let p = try self.pane(t, "Sheet")
            XCTAssertEqual(p.width, 390, accuracy: 0.5); XCTAssertEqual(p.maxY, 844, accuracy: 0.5, "the iPhone's sheet in a narrow window")
        }
    }

    func testSheetDetentsAndSizing() throws {
        let open = mutableStateOf(true), sizing = mutableStateOf(PresentationSizing.automatic), detents = mutableStateOf([SheetDetent.medium, .large])
        try run(content: {
            Sheet(isPresented: open, detents: detents.value, presentationSizing: sizing.value) { Box(Modifier.size(300, 200)) {} }
        }) { t in
            try self.settle(t)
            self.equal(try self.pane(t, "Sheet"), CGRect(x: 300, y: 366, width: 580, height: 364), "medium")
            try t.onRoot().performTouchInput { $0.swipe(start: CGPoint(x: 590, y: 400), end: CGPoint(x: 590, y: 100), durationMillis: 100) }; try self.settle(t)
            self.equal(try self.pane(t, "Sheet"), CGRect(x: 300, y: 80, width: 580, height: 650), "large")
            for (s, r) in [(PresentationSizing.page, CGRect(x: 122, y: 42, width: 936, height: 726)), (.fitted, CGRect(x: 440, y: 305, width: 300, height: 200))] {
                open.value = false; try self.settle(t)
                sizing.value = s; detents.value = [.large]; open.value = true; try self.settle(t)
                // A fitted card's semantics are its content; the card reaches 5 above and below.
                self.equal(try self.pane(t, "Sheet"), r, "\(s)")
            }
        }
    }

    // MARK: Popover

    func testPopoverSides() {
        let window = CGSize(width: 1180, height: 820), card = CGSize(width: 252, height: 93)
        func at(_ x: CGFloat, _ y: CGFloat, _ edge: Edge? = nil, _ size: CGSize? = nil) -> (arrow: Edge, origin: CGPoint, tip: CGFloat) {
            PadPopoverLook.placement(size ?? card, at: CGRect(x: x, y: y, width: 40, height: 20), window: window, top: 32, edge: edge)
        }
        // As SwiftUI's: beside the anchor where the card cannot stand centred over it, or is too high.
        XCTAssertEqual(at(500, 300, .leading).origin, CGPoint(x: 540, y: 263.5)); XCTAssertEqual(at(500, 300, .leading).arrow, .leading)
        XCTAssertEqual(at(500, 300, .trailing).origin.x, 500 - 265); XCTAssertEqual(at(500, 400).arrow, .bottom)
        XCTAssertEqual(at(100, 390).arrow, .leading)
        XCTAssertEqual(at(700, 390, nil, CGSize(width: 252, height: 600)).arrow, .leading)
        XCTAssertEqual(at(1100, 390).arrow, .trailing)
        XCTAssertEqual(at(1120, 40).arrow, .top, "a button in the bar")
        XCTAssertEqual(at(570, 232).tip, 126)
    }

    func testSidePopover() throws {
        let open = mutableStateOf(true), taps = mutableStateOf(0), edge = mutableStateOf(Edge.leading)
        try run(content: {
            // The popover's place is its node's in the layout: put there by a box around it.
            Box(Modifier.padding(start: 500, top: 300)) {
                Popover(isPresented: open, arrowEdge: edge.value, anchor: { Box(Modifier.size(40, 20)) {} }) { Button("Inside") { taps.value += 1 } }
            }
        }) { t in
            for side in [Edge.leading, .trailing] {
                edge.value = side; open.value = true; try self.settle(t)
                let p = try self.pane(t, "Popover")
                if side == .leading { XCTAssertEqual(p.minX, 540 + 13, accuracy: 0.5) } else { XCTAssertEqual(p.maxX, 500 - 13, accuracy: 0.5) }
                XCTAssertEqual(p.midY, 310, accuracy: 0.5)
                let before = taps.value
                try t.onNodeWithText("Inside", useUnmergedTree: true).performClick(); try self.settle(t)
                XCTAssertEqual(taps.value, before + 1); XCTAssertTrue(open.value)
                try t.onRoot().performTouchInput { $0.click(CGPoint(x: 20, y: 700)) }; try self.settle(t)
                XCTAssertFalse(open.value)
            }
        }
    }

    /// Right to left `.leading` puts the card left of the anchor, `.trailing` right of it.
    func testSidePopoverRightToLeft() throws {
        let open = mutableStateOf(true), edge = mutableStateOf(Edge.leading)
        try run(content: {
            CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                Box(Modifier.fillMaxSize()) {
                    Box(Modifier.padding(start: 500, top: 300)) {
                        Popover(isPresented: open, arrowEdge: edge.value, anchor: { Box(Modifier.size(40, 20).testTag("anchor")) {} }) { Text("Inside") }
                    }
                }
            }
        }) { t in
            let anchor = try t.onNodeWithTag("anchor").fetchSemanticsNode().boundsInRoot
            for side in [Edge.leading, .trailing] {
                edge.value = side; open.value = true; try self.settle(t)
                let p = try self.pane(t, "Popover")
                if side == .leading { XCTAssertEqual(p.maxX, anchor.minX - 13, accuracy: 0.5) } else { XCTAssertEqual(p.minX, anchor.maxX + 13, accuracy: 0.5) }
                open.value = false; try self.settle(t)
            }
        }
    }

    // MARK: Many tabs

    func testTabPages() {
        XCTAssertEqual(PadTabLook.page([100, 100], room: 300, first: 0, keep: nil), 0...1)
        XCTAssertEqual(PadTabLook.page([100, 100, 100, 100], room: 250, first: 0, keep: nil), 0...1)
        XCTAssertEqual(PadTabLook.page([100, 100, 100, 100], room: 250, first: 0, keep: 3), 2...3)
        XCTAssertEqual(PadTabLook.page([100, 100, 100, 100], room: 250, first: 9, keep: nil), 2...3)
        XCTAssertEqual(PadTabLook.page([100, 100, 100, 100], room: 250, first: -2, keep: nil), 0...1, "the page before the third tab")
        struct Seeded: RandomNumberGenerator { var s: UInt64; mutating func next() -> UInt64 { s = s &* 6364136223846793005 &+ 1442695040888963407; return s ^ (s >> 29) } }
        var g = Seeded(s: 11)
        for _ in 0..<5000 {
            let w = (0..<Int.random(in: 1...12, using: &g)).map { _ in CGFloat(Int.random(in: 30...140, using: &g)) }
            let room = CGFloat(Int.random(in: 200...900, using: &g)), first = Int.random(in: -14...14, using: &g)
            let keep = Bool.random(using: &g) ? Int.random(in: 0..<w.count, using: &g) : nil
            let p = PadTabLook.page(w, room: room, first: first, keep: keep)
            if let keep { XCTAssertTrue(p.contains(keep), "\(w) \(room) \(first) \(keep): \(p)") }
            let chevrons = (p.lowerBound > 0 ? 30.0 : 0) + (p.upperBound < w.count - 1 ? 30.0 : 0)
            XCTAssertLessThanOrEqual(w[p].reduce(0, +) + chevrons, room, "\(w) \(room) \(first): \(p)")
        }
    }

    func testManyTabs() throws {
        let sel = mutableStateOf(0)
        let names = ["Home", "Watch Now", "Library", "Downloads", "Favorites", "Playlists", "Podcasts", "Audiobooks", "Settings"]
        try run(CGSize(width: 820, height: 1180), content: {
            TabView(selection: sel, style: .sidebarAdaptable) { for n in names { Tab(n, systemImage: "star") { Text("Page " + n) } } }
        }) { t in
            try self.settle(t)
            func box(_ s: String) throws -> CGRect { try t.onNodeWithContentDescription(s).getBoundsInRoot() }
            XCTAssertNoThrow(try box("Downloads"))
            XCTAssertThrowsError(try box("Favorites"), "four fit, as in SwiftUI's"); XCTAssertThrowsError(try box("Previous Tabs"))
            XCTAssertEqual((try box("Show Sidebar").minX + box("More Tabs").maxX) / 2, 410, accuracy: 0.6)
            try t.onNodeWithContentDescription("More Tabs").performClick(); try self.settle(t)
            XCTAssertThrowsError(try box("Home"))
            try t.onNodeWithContentDescription("Favorites").performClick(); try self.settle(t)
            XCTAssertEqual(sel.value, 4)
            try t.onNodeWithContentDescription("Previous Tabs").performClick(); try self.settle(t)
            XCTAssertNoThrow(try box("Home")); XCTAssertEqual(sel.value, 4, "paging keeps the choice")
            sel.value = 8; try self.settle(t)
            XCTAssertNoThrow(try box("Settings"), "a chosen tab comes into view")
        }
    }

    // MARK: Hover, button shapes, shortcuts bar

    func testHoverTargets() throws {
        let off = mutableStateOf(false)
        try run(content: {
            Column {
                Box(Modifier.size(100, 40).hoverEffect(.lift)) {}
                Box(Modifier.size(100, 40).clickable {}) {}
                Box(Modifier.hoverEffectDisabled(off.value)) { Box(Modifier.size(100, 40).hoverEffect()) {} }
                Box(Modifier.size(100, 40).hoverEffect(isEnabled: false)) {}
            }
        }) { t in
            let root = try XCTUnwrap(t.view).rootNode
            func at(_ y: CGFloat) -> HoverTarget? { root.hoverTarget(at: CGPoint(x: 50, y: y)) }
            XCTAssertEqual(at(20)?.effect, .lift); XCTAssertEqual(at(20)?.rect, CGRect(x: 0, y: 0, width: 100, height: 40))
            XCTAssertEqual(at(60)?.icon, .hand); XCTAssertNil(at(60)?.effect)
            XCTAssertEqual(at(100)?.effect, .automatic)
            XCTAssertNil(at(140))
            off.value = true; try self.settle(t)
            XCTAssertNil(at(100))
        }
    }

    func testButtonBorderShapes() throws {
        let taps = mutableStateOf(0)
        try run(content: {
            Column(spacing: 10) {
                Button("Go", systemImage: "play", modifier: .testTag("circle"), style: .bordered, borderShape: .circle) { taps.value += 1 }
                CompositionLocalProvider(LocalButtonBorderShape.provides(.circle)) {
                    Button("Large", systemImage: "play", modifier: .testTag("large"), style: .glass, controlSize: .large) { taps.value += 1 }
                }
                Button("Rounded", modifier: .testTag("rounded"), style: .bordered, borderShape: .roundedRectangle(radius: 4)) { taps.value += 1 }
            }
        }) { t in
            for (tag, d) in [("circle", CGFloat(30)), ("large", 46)] {
                let b = try t.onNodeWithTag(tag).getBoundsInRoot()
                XCTAssertEqual(b.width, d, accuracy: 0.5); XCTAssertEqual(b.height, d, accuracy: 0.5)
            }
            for tag in ["circle", "large", "rounded"] { try t.onNodeWithTag(tag).performClick() }
            try self.settle(t)
            XCTAssertEqual(taps.value, 3)
        }
    }

    #if !os(tvOS)
    func testShortcutsBarButtons() throws {
        let taps = mutableStateOf(0), text = TextFieldState()
        let options = PlatformImeOptions(leading: [KeyboardToolbarItem(systemImage: "bold") { taps.value += 1 }], trailing: [KeyboardToolbarItem(title: "Send") { taps.value += 10 }])
        try run(content: {
            BasicTextField(state: text, modifier: Modifier.size(200, 40).testTag("field"), keyboardOptions: KeyboardOptions(platformImeOptions: options))
        }) { t in
            try t.onNodeWithTag("field").performClick(); try self.settle(t)
            let item = try XCTUnwrap(t.view).textInputService.host.inputAssistantItem
            XCTAssertEqual(item.leadingBarButtonGroups.first?.barButtonItems.count, 1)
            XCTAssertEqual(item.trailingBarButtonGroups.first?.barButtonItems.first?.title, "Send")
            for b in [item.leadingBarButtonGroups, item.trailingBarButtonGroups].joined().flatMap(\.barButtonItems) { b.primaryAction?.performWithSender(nil, target: nil) }
            XCTAssertEqual(taps.value, 11)
        }
    }
    #endif
}
