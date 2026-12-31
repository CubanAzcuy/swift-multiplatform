import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// Glass under a rounded clip, a split column's extension clip, bars with nothing in them.
@MainActor
final class PadRound3Tests: XCTestCase {
    /// RGB of the node tagged "host" at a point of it.
    private func pixel(_ t: ComposeUiTest, _ p: CGPoint, width: CGFloat) throws -> (Int, Int, Int) {
        let cg = try XCTUnwrap(t.onNodeWithTag("host").captureToImage().cgImage)
        var data = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
        let ctx = CGContext(data: &data, width: cg.width, height: cg.height, bitsPerComponent: 8, bytesPerRow: cg.width * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        let k = CGFloat(cg.width) / width, i = (Int(p.y * k) * cg.width + Int(p.x * k)) * 4
        return (Int(data[i]), Int(data[i + 1]), Int(data[i + 2]))
    }

    func testGlassIsCutByARoundedClip() throws {
        // `nested`: the glass is in a layer of its own under the clip.
        for nested in [false, true] {
            try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
                try t.setContent {
                    Box(Modifier.testTag("host").fillMaxSize().background(Color(0, 1, 0))) {
                        Box(Modifier.fillMaxSize().graphicsLayer { $0.clip = true; $0.shape = .rounded(60) }) {
                            Box(Modifier.fillMaxSize().then(nested ? Modifier.empty.graphicsLayer { _ in } : .empty).drawBehind { s in
                                s.drawGlass(GlassSpec(rect: CGRect(origin: .zero, size: s.size), radii: .zero, blur: 0, refraction: 0, bezel: 1,
                                                      tint: Color(1, 0, 0, 1), highlight: 0, dispersion: 0, dark: false, highContrast: 0, rimWidth: 1))
                            }) {}
                        }
                    }
                }
                try t.waitForIdle()
                let corner = try self.pixel(t, CGPoint(x: 6, y: 194), width: 200), middle = try self.pixel(t, CGPoint(x: 100, y: 190), width: 200)
                XCTAssertGreaterThan(corner.1, 240, "outside the corner, nested \(nested): \(corner)"); XCTAssertLessThan(corner.0, 20)
                XCTAssertGreaterThan(middle.0, 200, "the glass itself, nested \(nested): \(middle)")
            }
        }
    }

    func testASplitColumnIsOnlyCutWhileAPageMoves() throws {
        let split = MacSplit(isSidebar: false, visibility: Binding(mutableStateOf(NavigationSplitViewVisibility.all)))
        for column in [true, false] {
            let nav = NavigationController()
            try runComposeUiTest(size: CGSize(width: 400, height: 400)) { t in
                // Red reaches 50 pt left of the stack.
                let page: () -> Void = { Box(Modifier.fillMaxSize()) { Box(Modifier.offset(x: -50, y: 200).size(60, 60).background(Color(1, 0, 0))) {} } }
                try t.setContent {
                    Box(Modifier.testTag("host").fillMaxSize().background(Color(0, 1, 0)).padding(start: 100)) {
                        CompositionLocalProvider(LocalMacSplit.provides(column ? split : nil)) { NavigationStack(controller: nav, root: page) }
                    }
                }
                try t.waitForIdle()
                let at = CGPoint(x: 75, y: 0)
                @MainActor func red() throws -> Bool {
                    // Somewhere in the strip beside the stack, whatever the bar above the page takes.
                    try stride(from: CGFloat(205), to: 390, by: 10).contains { try self.pixel(t, CGPoint(x: at.x, y: $0), width: 400).0 > 200 }
                }
                XCTAssertEqual(try red(), column, "at rest, column \(column)")
                t.mainClock.autoAdvance = false
                nav.push { Box(Modifier.fillMaxSize()) {} }
                for _ in 0..<5 { t.mainClock.advanceTimeByFrame() }
                XCTAssertFalse(try red(), "while a page moves, column \(column)")
            }
        }
    }

    func testNoRoomForABarWithNothingInIt() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad)
        func top(_ content: @escaping (@escaping () -> Void) -> Void, title: String? = nil) throws -> [CGFloat] {
            let seen = Ref([CGFloat]())
            try runComposeUiTest(size: CGSize(width: 1180, height: 820)) { t in
                try t.setContent {
                    content {
                        if let title { NavigationTitle(title) }
                        Box(Modifier.size(20, 20).onGloballyPositioned { seen.value.append($0.boundsInRoot.minY) }) {}
                    }
                }
                for _ in 0..<5 { t.mainClock.advanceTimeBy(100); try t.waitForIdle() }
            }
            return seen.value
        }
        let stack: (@escaping () -> Void) -> Void = { page in NavigationStack { page() } }
        let bare = try top(stack), titled = try top(stack, title: "T")
        let status = try XCTUnwrap(bare.last)
        XCTAssertEqual(try XCTUnwrap(titled.last) - status, CupertinoMetrics.navBarHeight + CupertinoMetrics.largeTitleHeight, accuracy: 0.5)
        // The title is written after the first composition: the content must not be laid out without the room first.
        XCTAssertEqual(Set(titled).count, 1, "no jump: \(titled)")
        let detail = try top { page in NavigationSplitView(sidebar: { Text("S") }, detail: page) }
        XCTAssertEqual(try XCTUnwrap(detail.last) - status, CupertinoMetrics.navBarHeight, accuracy: 0.5, "a column keeps the bar's row")
    }

    func testATitleInAFormSheetsSplitViewShows() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad)
        try runComposeUiTest(size: CGSize(width: 1180, height: 820)) { t in
            try t.setContent {
                Sheet(isPresented: mutableStateOf(true)) {
                    TabView {
                        Tab("One", systemImage: "house") { NavigationSplitView(sidebar: { NavigationTitle("Side"); List { ListRow(title: "Row") } }, detail: { Text("Detail") }) }
                    }
                }
            }
            for _ in 0..<8 { t.mainClock.advanceTimeBy(100); try t.waitForIdle() }
            // The bar's inline title and the large one: the large one is the lower.
            let titles = try t.onAllNodesWithText("Side", useUnmergedTree: true).fetchSemanticsNodes().map(\.boundsInRoot)
            let large = try XCTUnwrap(titles.max { $0.height < $1.height })
            XCTAssertGreaterThan(large.height, 30, "\(titles)")
            XCTAssertLessThan(large.maxY, try t.onNodeWithText("Row", useUnmergedTree: true).getBoundsInRoot().minY + 0.5)
        }
    }
}

/// Runs on any device.
@MainActor
final class SheetFirstPresentationTests: XCTestCase {
    func testTheFirstPresentationReachesItsDetent() throws {
        let open = mutableStateOf(false), top = Ref(CGFloat(0))
        try runComposeUiTest(size: CGSize(width: 390, height: 844)) { t in
            try t.setContent {
                Sheet(isPresented: open, detents: [.medium]) { Box(Modifier.size(10, 10).testTag("in")) {} }
            }
            var tops: [CGFloat] = []
            for _ in 0..<2 {
                open.value = true
                for _ in 0..<10 { t.mainClock.advanceTimeBy(100); try t.waitForIdle() }
                tops.append(try t.onNodeWithTag("in").getBoundsInRoot().minY)
                open.value = false
                for _ in 0..<10 { t.mainClock.advanceTimeBy(100); try t.waitForIdle() }
            }
            XCTAssertEqual(tops[0], tops[1], accuracy: 0.5, "the first stops where the later ones do")
        }
    }
}
