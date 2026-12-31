import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3
@testable import SwiftMultiplatformLab

/// The TV look against the sizes measured on tvOS 26. Drawn on the iPhone simulator, so text is 17 pt; the remote itself is tested in `TVApp/UITests`.
@MainActor
final class TVLookTests: XCTestCase {
    private func tv(_ content: @escaping () -> Void, check: @escaping (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 1920, height: 1080)) { t in
            try t.setContent { CompositionLocalProvider(LocalControlLook.provides(.tv)) { Column(horizontalAlignment: .start, content: content) } }
            try check(t)
        }
    }

    func testControlSizes() throws {
        let on = mutableStateOf(false), part = mutableStateOf(0)
        try tv({
            Button("Button", modifier: .testTag("button")) {}
            Button("Button", modifier: .testTag("small"), controlSize: .small) {}
            Button("Button", modifier: .testTag("plain"), style: .plain) {}
            Toggle("Subtitles", isOn: on, modifier: .width(700).testTag("toggle"))
            SegmentedControl(selection: part, segments: ["Watch", "Listen", "Read"], modifier: .width(700).testTag("segments"))
            TextField("Name", text: Binding.constant("Text"), modifier: .width(700).testTag("field"))
        }) { t in
            func size(_ tag: String) throws -> CGSize { try t.onNodeWithTag(tag).getBoundsInRoot().size }
            for (tag, h) in [("button", 66), ("small", 50), ("toggle", 66), ("segments", 83), ("field", 72)] as [(String, CGFloat)] {
                XCTAssertEqual(try size(tag).height, h, accuracy: 0.5, tag)
            }
            XCTAssertEqual(try size("button").width - size("plain").width, 60, accuracy: 0.5, "30 pt on both sides; a plain button has none at rest")
            try t.onNodeWithTag("toggle").performClick(); XCTAssertTrue(on.value)
            _ = try t.onNodeWithText("On", useUnmergedTree: true).fetchSemanticsNode()
        }
    }

    /// Rows are 66 high and 80 apart; the header stands right over the first one.
    func testListRows() throws {
        try runComposeUiTest(size: CGSize(width: 1920, height: 1080)) { t in
            try t.setContent {
                CompositionLocalProvider(LocalControlLook.provides(.tv)) {
                    List { Section("Settings") {
                        ListRow(title: "One", modifier: .testTag("0"), onClick: {})
                        Button("Two", modifier: .testTag("1")) {}
                        ListRow(title: "Three", modifier: .testTag("2"), onClick: {})
                    } }
                }
            }
            let y = try (0..<3).map { try t.onNodeWithTag("\($0)").getBoundsInRoot() }
            for r in y { XCTAssertEqual(r.height, 66, accuracy: 0.5) }
            XCTAssertEqual(y[1].minY - y[0].minY, 80, accuracy: 0.5); XCTAssertEqual(y[2].minY - y[1].minY, 80, accuracy: 0.5)
        }
    }

    /// The focus turns a control white and 4 pt larger on every side.
    func testFocusedPlatter() throws {
        let call = Callback {}
        try tv({
            Box(Modifier.testTag("box").size(300, 120).background(.black), contentAlignment: .center) {
                CompositionLocalProvider(LocalColorScheme.provides(.dark)) {
                    TVButton(modifier: .width(200), style: .automatic, role: nil, controlSize: .regular, enabled: true, isLoading: false, callback: call,
                             file: #fileID, line: #line, column: #column) { _, _ in }
                }
            }
        }) { t in
            func gray(_ x: CGFloat, _ y: CGFloat) throws -> Int {
                let (px, w, h) = try XCTUnwrap(GoldenSnapshot.rgba(try t.onNodeWithTag("box").captureToImage()))
                return Int(px[(Int(y / 120 * CGFloat(h)) * w + Int(x / 300 * CGFloat(w))) * 4])
            }
            XCTAssertEqual(try gray(150, 60), 24, accuracy: 3, "at rest"); XCTAssertLessThan(try gray(150, 24.5), 6)
            call.setFocused(true)
            t.mainClock.advanceTimeBy(400); try t.waitForIdle()
            XCTAssertEqual(try gray(150, 60), 199, accuracy: 4, "focused"); XCTAssertGreaterThan(try gray(150, 24.5), 150, "3 pt above its bounds")
            call.setFocused(false); try t.waitForIdle()
            t.mainClock.advanceTimeBy(500); try t.waitForIdle()
            XCTAssertEqual(try gray(150, 60), 24, accuracy: 3); XCTAssertLessThan(try gray(150, 24.5), 6)
        }
    }

    /// Under its button, above it near the bottom edge, never off the screen.
    func testMenuPlace() {
        let window = CGSize(width: 1920, height: 1080), size = CGSize(width: 450, height: 270)
        func at(_ x: CGFloat, _ y: CGFloat, _ s: CGSize? = nil) -> CGPoint { TVMenuLook.origin(CGRect(x: x, y: y, width: 133, height: 66), size: s ?? size, window: window) }
        XCTAssertEqual(at(80, 60), CGPoint(x: 80, y: 138))
        XCTAssertEqual(at(1700, 900), CGPoint(x: 1430, y: 618))
        XCTAssertEqual(at(80, 500, CGSize(width: 450, height: 1000)).y, 40)
    }

    /// Items line up behind the icons and check marks of their own group only.
    func testMenuRowsAndPicker() throws {
        let fruit = mutableStateOf("Pear")
        try tv({
            Picker("Fruit", selection: fruit, options: ["Apple", "Pear", "Plum"], modifier: .testTag("picker")) { $0 }
            Menu("Menu", items: [MenuItem("Copy") {}, MenuItem("Share", systemImage: "square.and.arrow.up") {}, .divider, MenuItem("Delete", role: .destructive) {}], modifier: .testTag("menu"))
        }) { t in
            try t.onNodeWithTag("menu").performClick(); t.mainClock.advanceTimeBy(500); try t.waitForIdle()
            func box(_ s: String) throws -> CGRect { try t.onNodeWithText(s, useUnmergedTree: true).getBoundsInRoot() }
            XCTAssertEqual(try box("Copy").minX, try box("Share").minX, accuracy: 0.5)
            XCTAssertEqual(try box("Share").minX - box("Delete").minX, 48, accuracy: 0.5)
            XCTAssertEqual(try box("Delete").midY - box("Share").midY, 96, accuracy: 1, "a divider takes 30")
            try t.onNodeWithText("Copy").performClick(); t.mainClock.advanceTimeBy(500); try t.waitForIdle()
            try t.onNodeWithTag("picker").performClick(); t.mainClock.advanceTimeBy(500); try t.waitForIdle()
            try t.onNodeWithText("Plum").performClick()
            XCTAssertEqual(fruit.value, "Plum")
        }
    }

    func testAlertOrderAndChoice() throws {
        let shown = mutableStateOf(true)
        var chosen = ""
        try tv({
            Alert("Title", isPresented: shown, message: "Message", actions: [.cancel { chosen = "cancel" }, AlertAction("OK") { chosen = "ok" }, .destructive("Delete") { chosen = "delete" }])
        }) { t in
            t.mainClock.advanceTimeBy(500); try t.waitForIdle()
            let y = try ["OK", "Delete", "Cancel"].map { try t.onNodeWithText($0).getBoundsInRoot() }
            XCTAssertLessThan(y[0].minY, y[1].minY); XCTAssertLessThan(y[1].minY, y[2].minY, "cancel is last")
            XCTAssertEqual(y[0].width, 440, accuracy: 1)
            try t.onNodeWithText("Delete").performClick()
            XCTAssertEqual(chosen, "delete"); XCTAssertFalse(shown.value)
        }
    }
}

/// Compose's `Modifier.Node.onAttach` / `onDetach`: once each when content enters and leaves the tree.
@MainActor
final class ModifierNodeLifecycleTests: XCTestCase {
    private final class Log { var made = 0, attached = 0, detached = 0, ownerSeen = true }
    private final class Probe: ModifierNode {
        let log: Log
        init(_ l: Log) { log = l }
        override func onAttach() { log.attached += 1 }
        override func onDetach() { log.detached += 1; log.ownerSeen = log.ownerSeen && owner?.rootOwner != nil }
    }
    private struct Element: ModifierNodeElement {
        let log: Log
        static func == (a: Self, b: Self) -> Bool { a.log === b.log }
        func create() -> Probe { log.made += 1; return Probe(log) }
        func update(_ node: Probe) {}
    }

    func testRemovedContentIsDetached() throws {
        let shown = mutableStateOf(true), log = Log()
        try runComposeUiTest { t in
            try t.setContent { Column { if shown.value { Box { Box(Modifier.size(10, 10).then(Element(log: log))) {} } } } }
            XCTAssertEqual(log.attached, 1); XCTAssertEqual(log.detached, 0)
            shown.value = false; try t.waitForIdle()
            XCTAssertEqual(log.detached, 1); XCTAssertTrue(log.ownerSeen, "it can still reach its owner")
            shown.value = true; try t.waitForIdle()
            XCTAssertEqual(log.attached, 2); XCTAssertEqual(log.detached, 1)
        }
    }

    func testMovedContentStaysAttached() throws {
        let left = mutableStateOf(true), log = Log()
        try runComposeUiTest { t in
            try t.setContent {
                let part = remember { movableContentOf { Box(Modifier.size(10, 10).then(Element(log: log))) {} } }
                Row { Box(Modifier.size(20, 20)) { if left.value { part() } }; Box(Modifier.size(20, 20).testTag("second")) { if !left.value { part() } } }
            }
            left.value = false; try t.waitForIdle()
            XCTAssertEqual(log.attached - log.detached, 1)
            XCTAssertEqual(log.made, 1, "moved, not composed anew")
        }
    }

    /// What had the focus and is gone doesn't keep it.
    func testFocusLeavesWithItsNode() throws {
        let shown = mutableStateOf(true), requester = FocusRequester()
        try runComposeUiTest { t in
            try t.setContent { Column { if shown.value { Box(Modifier.size(10, 10).focusRequester(requester).focusable()) {} } } }
            requester.requestFocus(); try t.waitForIdle()
            XCTAssertNotNil(t.view?.focusOwner.focused)
            shown.value = false; try t.waitForIdle()
            XCTAssertNil(t.view?.focusOwner.focused)
        }
    }
}
