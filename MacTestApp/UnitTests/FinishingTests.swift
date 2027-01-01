import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// The last differences: zooms by path and pinch, Mac menus by key and by one press, a list under the status bar, tabs made ahead.
@MainActor
final class FinishingTests: XCTestCase {
    private let size = CGSize(width: 402, height: 874)

#if canImport(UIKit)
    func testAPathZooms() throws {
        try runComposeUiTest(size: size) { t in
            var nav: NavigationController?
            let path = mutableStateOf([Int]())
            try t.setContent {
                NavigationStack(path: path, transition: { .zoom(sourceID: $0, in: "g") }, root: {
                    nav = LocalNavigationController.current
                    NavigationTitle("Grid", displayMode: .inline)
                    NavigationLink(value: 1, modifier: Modifier.size(100, 80).matchedTransitionSource(id: 1, in: "g")) { Text("Cell") }
                }, destination: { v in Text("Page \(v)") })
            }
            try t.waitForIdle()
            t.mainClock.autoAdvance = false
            try t.onNodeWithText("Cell").performClick()
            t.mainClock.advanceTimeBy(120)
            XCTAssertEqual(path.value, [1])
            let n = try XCTUnwrap(nav)
            XCTAssertNotNil(n.moving?.zoom); XCTAssertNotNil(n.lifted)
            XCTAssertLessThan(n.zoomFrame.width, 400, "on its way")
            XCTAssertEqual(n.liftedBars.count, 2)
            for bar in n.liftedBars { XCTAssertEqual(bar.isolationLayer?.resolvedProps().scaleX, 1); XCTAssertEqual(bar.frame.minY, 0) }
            t.mainClock.autoAdvance = true; try t.waitForIdle()
            XCTAssertTrue(n.liftedBars.isEmpty, "back in their pages")
            path.value = []; try t.waitForIdle()
            try t.onNodeWithText("Cell").assertExists()
            XCTAssertNil(n.lifted); XCTAssertTrue(n.liftedBars.isEmpty)
        }
    }

    private func pinch(by gap: CGFloat, over content: @escaping () -> Void = { Box(Modifier.fillMaxSize()) {} }) throws -> Int {
        var depth = -1
        try runComposeUiTest(size: size) { t in
            var nav: NavigationController?
            try t.setContent { NavigationStack {
                nav = LocalNavigationController.current
                NavigationLink(transition: .zoom(sourceID: 1, in: "g"), modifier: Modifier.size(100, 80).matchedTransitionSource(id: 1, in: "g"), destination: content) { Text("Cell") }
            } }
            try t.waitForIdle()
            try t.onNodeWithText("Cell").performClick(); try t.waitForIdle()
            XCTAssertEqual(nav?.depth, 1)
            let m = CGPoint(x: 200, y: 450)
            try t.onRoot().performTouchInput {
                $0.pinch(start0: CGPoint(x: m.x, y: m.y - 150), end0: CGPoint(x: m.x, y: m.y - 150 + gap), start1: CGPoint(x: m.x, y: m.y + 150), end1: CGPoint(x: m.x, y: m.y + 150 - gap))
            }
            try t.waitForIdle()
            depth = nav?.depth ?? -1
            XCTAssertEqual(nav?.zoomPull.value, 0); XCTAssertEqual(nav?.dragging.value, false); XCTAssertTrue(nav?.liftedBars.isEmpty == true)
        }
        return depth
    }
    func testAPinchClosesAZoomedPage() throws {
        XCTAssertEqual(try pinch(by: 100), 0)
        XCTAssertEqual(try pinch(by: -60), 1, "spreading does nothing")
        XCTAssertEqual(try pinch(by: 100) { List { ForEachRows() } }, 0, "over a list too")
    }
#endif
#if canImport(UIKit)
    func testAPictureThatZoomsKeepsItsPinch() throws {
        XCTAssertEqual(try pinch(by: 100) { ZoomableBox(minScale: 1, maxScale: 4) { Box(Modifier.size(300, 300)) {} } }, 1)
    }
#endif
#if canImport(UIKit)
    func testPinchedStaysBetweenTheFingers() {
        let s = CGSize(width: 400, height: 800), at = CGPoint(x: 100, y: 300)
        let r = ZoomMotion.pinched(s, pull: ZoomMotion.pull(scale: 0.6, height: 800), at: at)
        XCTAssertEqual(r.width, 240, accuracy: 0.01)
        XCTAssertEqual((at.x - r.minX) / r.width, 0.25, accuracy: 0.001); XCTAssertEqual((at.y - r.minY) / r.height, 0.375, accuracy: 0.001)
    }

    private func menu(_ body: (ComposeUiTest, FocusOwner, CGRect, @escaping () -> [String], @escaping () -> Bool) throws -> Void) throws {
        let done = Ref([String]())
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                CompositionLocalProvider(LocalControlLook.provides(.mac)) {
                    Box(Modifier.fillMaxSize().padding(40)) {
                        Menu("Actions", items: [MenuItem("Copy") { done.value.append("copy") }, .divider, MenuItem("Paste", isDisabled: true) {}, MenuItem("Move") { done.value.append("move") }, MenuItem("Delete") { done.value.append("delete") }], modifier: .testTag("menu"))
                    }
                }
            }
            try t.waitForIdle()
            let r = try t.onNodeWithTag("menu").getBoundsInRoot()
            try body(t, try XCTUnwrap(t.view).focusOwner, r, { done.value }, { (try? t.onNode(SemanticsMatcher("menu") { $0.config.paneTitle == "Menu" }).fetchSemanticsNode()) != nil })
        }
    }
    func testAMacMenuByKeyboard() throws {
        try menu { t, o, _, done, isOpen in
            func press(_ k: Key, _ s: String = "") throws { _ = o.dispatchKey(KeyEvent(key: k, type: .keyDown, characters: s)); _ = o.dispatchKey(KeyEvent(key: k, type: .keyUp, characters: s)); try t.waitForIdle() }
            func open() throws { try t.onNodeWithTag("menu").performClick(); try t.waitForIdle(); XCTAssertTrue(isOpen()) }
            try open(); try press(.DirectionDown); try press(.DirectionDown); try press(.Enter)
            XCTAssertEqual(done(), ["move"], "over the line and the item that is off"); XCTAssertFalse(isOpen())
            try open(); try press(.DirectionUp); try press(.Spacebar); XCTAssertEqual(done(), ["move", "delete"])
            try open(); try press(Key(.keyboardC), "c"); try press(.Enter); XCTAssertEqual(done().last, "copy")
            try open(); try press(.Escape); XCTAssertFalse(isOpen()); XCTAssertEqual(done().count, 3)
        }
    }
#endif
#if canImport(UIKit)
    func testOnePressChoosesFromAMacMenu() throws {
        try menu { t, _, r, done, isOpen in
            let from = CGPoint(x: r.midX, y: r.midY)
            func drag(to p: CGPoint) throws {
                try t.onRoot().performTouchInput { s in s.down(from); s.advanceEventTime(50); s.moveTo( CGPoint(x: from.x, y: from.y + 10)); s.advanceEventTime(200); s.moveTo( p); s.advanceEventTime(200); s.up() }
                try t.waitForIdle()
            }
            try drag(to: CGPoint(x: r.minX + 20, y: r.maxY + 5 + 5 + 12)); XCTAssertEqual(done(), ["copy"]); XCTAssertFalse(isOpen())
            try drag(to: CGPoint(x: 380, y: 800)); XCTAssertEqual(done().count, 1); XCTAssertFalse(isOpen(), "let go outside")
            try drag(to: CGPoint(x: from.x + 3, y: from.y + 1)); XCTAssertTrue(isOpen(), "let go on the button")
        }
    }
#endif

#if canImport(UIKit)
    func testAListWithoutABarStartsBelowTheStatusBar() throws {
        try runComposeUiTest(size: size) { t in
            let holder = WindowInsetsHolder(); holder.safeArea.value = WindowInsets(top: 62); holder.statusBar.value = WindowInsets(top: 62)
            try t.setContent { CompositionLocalProvider(LocalWindowInsetsHolder.provides(holder)) { Column { List(modifier: .weight(1)) { Text("First", modifier: .testTag("first")) }; List(modifier: .weight(1)) { Text("Second", modifier: .testTag("second")) } } } }
            try t.waitForIdle()
            let a = try t.onNodeWithTag("first").getBoundsInRoot(), b = try t.onNodeWithTag("second").getBoundsInRoot()
            XCTAssertEqual(a.minY - (b.minY - 437), 62, accuracy: 2, "only the one that reaches up there")
        }
    }

    func testTabsAheadOfTheirFirstVisit() async throws {
        for ahead in [true, false] {
            let made = Ref(Set<Int>())
            PointerInputExecutor.shared.resetForTests(); PointerInputExecutor.shared.drain()
            let t = ComposeUiTest(size: size)
            defer { t.view?.disposeComposition() }
            try t.setContent { TabView(preloadsTabs: ahead) { for i in 0..<3 { Tab("T\(i)", systemImage: "star") { made.value.insert(i); Text("Page \(i)") } } } }
            try t.waitForIdle()
            XCTAssertEqual(made.value, [0])
            for _ in 0..<20 { try await Task.sleep(nanoseconds: 120_000_000); t.mainClock.advanceTimeBy(32); try t.waitForIdle() }
            XCTAssertEqual(made.value, ahead ? [0, 1, 2] : [0])
        }
    }

    func testLettersOfOtherLanguages() {
        XCTAssertEqual(TVLetters.rows(["en-US"]).map(\.name), ["ABC", "123"])
        XCTAssertEqual(TVLetters.rows(["en-US"])[0].keys.joined(), "abcdefghijklmnopqrstuvwxyz")
        let ru = TVLetters.rows(["ru-RU", "de-DE"])
        XCTAssertEqual(ru.map(\.name), ["АБВ", "AÄB", "123"]); XCTAssertEqual(ru[0].keys.count, 33); XCTAssertTrue(ru[1].keys.contains("ß"))
        XCTAssertEqual(TVLetters.rows(["ja-JP"]).map(\.name), ["ABC", "123"])
    }
    func testNeighbouringMacToolbarItemsShareTheirGlass() throws {
        let done = Ref([String]())
        try runComposeUiTest(size: CGSize(width: 800, height: 600)) { t in
            try t.setContent { CompositionLocalProvider(LocalControlLook.provides(.mac)) { NavigationStack {
                NavigationTitle("Mail")
                ToolbarItems(trailing: { ToolbarButton("One", systemImage: "star") { done.value.append("one") }; ToolbarButton("Two", systemImage: "heart") { done.value.append("two") } })
                Text("Page")
            } } }
            try t.waitForIdle()
            func item(_ n: String) -> SemanticsNodeInteraction { t.onNode(SemanticsMatcher(n) { $0.config.contentDescription == n }) }
            let a = try item("One").getBoundsInRoot(), b = try item("Two").getBoundsInRoot()
            XCTAssertEqual(a.size, CGSize(width: 36, height: 36)); XCTAssertEqual(b.minX, a.maxX, accuracy: 0.5)
            // Near the top of the seam: inside one shared capsule, outside two circles, where the page would show.
            let image = try XCTUnwrap(try t.onRoot().captureToImage().cgImage), scale = CGFloat(image.width) / 800
            func pixel(_ x: CGFloat, _ y: CGFloat) throws -> [Int] {
                var px = [UInt8](repeating: 0, count: 4)
                let g = try XCTUnwrap(CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
                g.draw(try XCTUnwrap(image.cropping(to: CGRect(x: (x * scale).rounded(), y: (y * scale).rounded(), width: 1, height: 1))), in: CGRect(x: 0, y: 0, width: 1, height: 1))
                return px[0..<3].map { Int($0) }
            }
            // Down the seam and down the middle of an item the same is seen: the page above, then the glass.
            for y in stride(from: a.minY - 4, to: a.minY + 6, by: 1) {
                let seam = try pixel(a.maxX, y), middle = try pixel(a.midX, y)
                for (s, m) in zip(seam, middle) { XCTAssertEqual(s, m, accuracy: 4, "\(y - a.minY) from the top: \(seam), \(middle)") }
            }
            try item("One").performClick(); try item("Two").performClick(); XCTAssertEqual(done.value, ["one", "two"])
        }
    }

    /// The window server's numbers for a real sheet: opacity and way at 0.1 s steps of 0.25 s.
    func testAMacSheetMovesAsAppKits() {
        for (t, y, a) in [(0.24, -28.0, 0.478), (0.44, -20, 0.863), (0.6, -10, 1), (0.8, -3, 1)] as [(CGFloat, CGFloat, CGFloat)] {
            XCTAssertEqual(MacCard.sheetOffset(t), y, accuracy: 3); XCTAssertEqual(MacCard.sheetAlpha(t, leaving: false), a, accuracy: 0.06)
        }
        XCTAssertEqual(MacCard.sheetAlpha(0.523, leaving: true), 0.523)
    }

    /// SwiftUI's materials over plain colours, sampled on iOS 26.5 (the `native-matsweep` page): light, then dark.
    func testMaterialsHaveSwiftUIsColours() throws {
        let backs: [Color] = [Color(0, 0, 0), Color(0.5, 0.5, 0.5), Color(1, 1, 1), Color(1, 0, 0)]
        let want: [(SwiftMultiplatformCupertino.Material, Bool, [[Int]])] = [
            (.ultraThin, false, [[88, 88, 88], [170, 170, 170], [245, 245, 245], [234, 93, 93]]), (.regular, false, [[197, 198, 197], [224, 225, 224], [245, 246, 245], [255, 186, 186]]),
            (.thick, false, [[233, 233, 233], [242, 242, 242], [245, 245, 245], [255, 226, 226]]), (.bar, false, [[178, 179, 178], [239, 240, 239], [247, 248, 247], [255, 191, 191]]),
            (.thin, true, [[31, 31, 31], [76, 76, 76], [125, 125, 125], [159, 22, 22]]), (.thick, true, [[31, 31, 31], [42, 42, 42], [37, 37, 37], [75, 29, 29]]), (.bar, true, [[18, 19, 19], [74, 75, 74], [87, 88, 87], [156, 28, 28]])]
        for (material, dark, colours) in want {
            for (back, rgb) in zip(backs, colours) {
                try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
                    try t.setContent { ComposeTheme(colorScheme: dark ? .dark : .light) { Box(Modifier.fillMaxSize().background(back)) { Box(Modifier.fillMaxSize().background(material).testTag("m")) {} } } }
                    try t.waitForIdle()
                    let image = try XCTUnwrap(try t.onNodeWithTag("m").captureToImage().cgImage), at = CGRect(x: image.width / 2, y: image.height / 2, width: 1, height: 1)
                    var px = [UInt8](repeating: 0, count: 4)
                    let g = try XCTUnwrap(CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
                    g.draw(try XCTUnwrap(image.cropping(to: at)), in: CGRect(x: 0, y: 0, width: 1, height: 1))
                    for (a, b) in zip(px, rgb) { XCTAssertEqual(Double(a), Double(b), accuracy: 3, "\(material) dark \(dark) over \(back)") }
                }
            }
        }
    }

    /// The first header of a plain list stands 22 lower below a small title, and right below a large one (SwiftUI, iOS 26.5).
    func testAPlainListsFirstHeader() throws {
        try XCTSkipUnless(CupertinoMetrics.isGlass, "measured on iOS 26")
        var y: [CGFloat] = []
        for mode in [NavigationBarTitleDisplayMode.inline, .large] {
            try runComposeUiTest(size: CGSize(width: 400, height: 700)) { t in
                try t.setContent { NavigationStack { NavigationTitle("Plain", displayMode: mode); List(style: .plain) { Section("First") { ListRow(title: "One") } } } }
                try t.waitForIdle(); y.append(try t.onNodeWithText("First").getBoundsInRoot().minY)
            }
        }
        XCTAssertEqual(y[0] - 54, 22 + 10, accuracy: 1.5); XCTAssertEqual(y[1] - 54 - CupertinoMetrics.largeTitleHeight, 10, accuracy: 1.5)
    }
#endif
}

private func ForEachRows() { for i in 0..<40 { key(i) { Text("Row \(i)") } } }
