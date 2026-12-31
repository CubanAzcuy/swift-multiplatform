import XCTest
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

// androidx.compose.ui.test on SwiftMultiplatform: headless composition, virtual clock, semantics finders.

#if !canImport(UIKit)
/// Cupertino's Button with a title, which Android does not have: Material's, with the same label and action.
@Composable
private func Button(_ label: String, action: @escaping () -> Void) {
    Button(onClick: action) { Text(label) }
}
#endif

@Composable
func CounterUnderTest() {
    let n = remember { mutableStateOf(0) }
    Column(spacing: 8) {
        Text("Count: \(n.value)")
        Button("Increment") { n.value += 1 }
    }
}

@Composable
func VisibilityUnderTest() {
    let shown = remember { mutableStateOf(true) }
    Column {
        Button("Toggle") { shown.value.toggle() }
        AnimatedVisibility(shown.value, enter: fadeIn(), exit: fadeOut(animationSpec: .tween(durationMillis: 300))) { _ in
            Text("Panel")
        }
    }
}

@Composable
func DelayUnderTest() {
    let done = remember { mutableStateOf(false) }
    LaunchedEffect("d") { _ in
        try? await delay(5_000)
        done.value = true
    }
    Text(done.value ? "done" : "waiting")
}

final class ComposeUiTestTests: XCTestCase {
    func testClickUpdatesState() throws {
        try runComposeUiTest { t in
            try t.setContent { CounterUnderTest() }
            try t.onNodeWithText("Count: 0").assertIsDisplayed()
            try t.onNodeWithText("Increment").assertHasClickAction().performClick()
            try t.onNodeWithText("Count: 1").assertExists()
            try t.onNodeWithText("Count: 0").assertDoesNotExist()
        }
    }

    func testMissingNodeThrowsWithTree() throws {
        try runComposeUiTest { t in
            try t.setContent { CounterUnderTest() }
            XCTAssertThrowsError(try t.onNodeWithText("nope").assertExists()) { e in
                XCTAssertTrue("\(e)".contains("Count: 0"), "error should dump the tree: \(e)")
            }
        }
    }

    func testAnimatedVisibilityOnManualClock() throws {
        try runComposeUiTest { t in
            try t.setContent { VisibilityUnderTest() }
            try t.onNodeWithText("Panel").assertExists()
            t.mainClock.autoAdvance = false
            try t.onNodeWithText("Toggle").performClick()
            t.mainClock.advanceTimeBy(100)
            try t.onNodeWithText("Panel").assertExists()          // still fading out
            t.mainClock.advanceTimeBy(400)
            try t.onNodeWithText("Panel").assertDoesNotExist()    // exit finished: disposed
            t.mainClock.autoAdvance = true
            try t.onNodeWithText("Toggle").performClick()
            try t.onNodeWithText("Panel").assertIsDisplayed()
        }
    }

    func testDelayRunsOnVirtualTime() throws {
        let start = Date()
        try runComposeUiTest { t in
            try t.setContent { DelayUnderTest() }
            try t.onNodeWithText("done").assertExists()
        }
        XCTAssertLessThan(Date().timeIntervalSince(start), 3, "a 5 s delay should take virtual time only")
    }

    func testLazyScrollToNode() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                LazyColumn(Modifier.fillMaxSize().testTag("list")) { scope in
                    scope.items(Array(0..<100), key: { $0 }) { i in
                        Text("Item \(i)", modifier: Modifier.fillMaxWidth().height(40))
                    }
                }
            }
            try t.onNodeWithText("Item 0").assertIsDisplayed()
            try t.onNodeWithText("Item 80").assertDoesNotExist()
            try t.onNodeWithTag("list").performScrollToNode(hasText("Item 80"))
            try t.onNodeWithText("Item 80").assertIsDisplayed()
            try t.onNodeWithText("Item 0").assertDoesNotExist()
        }
    }

    func testSwipeScrollsLikeAFinger() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                Column(Modifier.fillMaxSize().testTag("scroller").verticalScroll(rememberScrollState())) {
                    for i in 0..<40 { Text("Row \(i)", modifier: Modifier.fillMaxWidth().height(50)) }
                }
            }
            try t.onNodeWithText("Row 0").assertIsDisplayed()
            try t.onNodeWithTag("scroller").performTouchInput { $0.swipeUp() }
            try t.onNodeWithText("Row 0").assertIsNotDisplayed()
            try t.onNodeWithText("Row 39").assertExists()
        }
    }

    func testTextInput() throws {
        try runComposeUiTest { t in
            try t.setContent {
                let s = rememberTextFieldState("")
                Column {
                    BasicTextField(state: s, modifier: Modifier.fillMaxWidth().testTag("field"))
                    Text("Echo: \(s.text)")
                }
            }
            try t.onNodeWithTag("field").performTextInput("hello")
            try t.onNodeWithTag("field").assertTextEquals("hello")
            try t.onNodeWithText("Echo: hello").assertExists()
            try t.onNodeWithTag("field").performTextClearance()
            try t.onNodeWithText("Echo: ").assertExists()
        }
    }

#if canImport(UIKit)
    func testGeometryAndCapture() throws {
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                Box(Modifier.padding(10).size(100, 50).background(Color(1, 0, 0)).testTag("box"))
            }
            try t.onNodeWithTag("box").assertWidthIsEqualTo(100).assertHeightIsEqualTo(50).assertPositionInRootIsEqualTo(10, 10)
            let img = try t.onNodeWithTag("box").captureToImage()
            XCTAssertEqual(img.size.width, 100, accuracy: 1)
            let px = try XCTUnwrap(pixel(img, img.size.width / 2, img.size.height / 2))
            XCTAssertGreaterThan(px.r, 0.9); XCTAssertLessThan(px.g, 0.1); XCTAssertLessThan(px.b, 0.1)
        }
    }

    func testGraphicsLayerRecordDrawAndReadback() throws {
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            var layerRef: GraphicsLayer?
            try t.setContent {
                let layer = rememberGraphicsLayer()
                layerRef = layer
                Box(Modifier.size(100, 100).testTag("host").drawWithContent { s in
                    layer.record(s) { _ in s.drawContent() }
                    layer.translationX = 50     // drawn shifted right by half
                    layer.alpha = 0.5
                    s.drawLayer(layer)
                }) {
                    Box(Modifier.size(50, 100).background(Color(0, 0, 1)))
                }
            }
            let img = try t.onNodeWithTag("host").captureToImage()
            let left = try XCTUnwrap(pixel(img, 25, 50)), right = try XCTUnwrap(pixel(img, 75, 50))
            // Background is white: the left half must stay white, the right half is blue at 50% alpha.
            XCTAssertGreaterThan(left.r, 0.9, "content moved by translationX")
            XCTAssertGreaterThan(right.r, 0.3); XCTAssertLessThan(right.r, 0.7, "alpha 0.5 blends with the background")
            XCTAssertGreaterThan(right.b, 0.9)
            let layer = try XCTUnwrap(layerRef)
            XCTAssertFalse(layer.isReleased)
            var bitmap: ImageBitmap?
            let done = expectation(description: "readback")
            Task { @MainActor in bitmap = await layer.toImageBitmap(); done.fulfill() }
            try t.waitUntil(timeoutMillis: 2000) { bitmap != nil }
            wait(for: [done], timeout: 2)
            let b = try XCTUnwrap(bitmap)
            XCTAssertEqual(CGFloat(b.width) / b.density, 100, accuracy: 1)   // recorded size
        }
    }

    func testGenericShapeClipIsExact() throws {
        let triangle = GenericShape { p, size, _ in
            p.moveTo(size.width / 2, 0); p.lineTo(size.width, size.height); p.lineTo(0, size.height); p.close()
        }
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                Box(Modifier.size(100, 100).testTag("tri").clip(triangle).background(Color(1, 0, 0)))
            }
            let img = try t.onNodeWithTag("tri").captureToImage()
            let corner = try XCTUnwrap(pixel(img, 8, 8)), inside = try XCTUnwrap(pixel(img, 50, 80))
            XCTAssertGreaterThan(corner.g, 0.9, "outside the triangle stays background")
            XCTAssertGreaterThan(inside.r, 0.9); XCTAssertLessThan(inside.g, 0.1)
        }
    }

    func testDrawScopeClipPathIsExact() throws {
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                Row {
                    Canvas(Modifier.size(100, 100).testTag("in")) { s in
                        let circle = Path(); circle.addOval(CGRect(x: 0, y: 0, width: 100, height: 100))
                        s.clipPath(circle) { s.drawRect(Color(1, 0, 0)) }
                    }
                    Canvas(Modifier.size(100, 100).testTag("out")) { s in
                        let circle = Path(); circle.addOval(CGRect(x: 0, y: 0, width: 100, height: 100))
                        s.clipPath(circle, clipOp: .difference) { s.drawRect(Color(0, 0, 1)) }
                    }
                }
            }
            let a = try t.onNodeWithTag("in").captureToImage()
            XCTAssertGreaterThan(try XCTUnwrap(pixel(a, 6, 6)).g, 0.9, "corner is outside the circle")
            XCTAssertGreaterThan(try XCTUnwrap(pixel(a, 50, 50)).r, 0.9)
            XCTAssertLessThan(try XCTUnwrap(pixel(a, 50, 50)).g, 0.1)
            let b = try t.onNodeWithTag("out").captureToImage()
            XCTAssertGreaterThan(try XCTUnwrap(pixel(b, 6, 6)).b, 0.9)
            XCTAssertLessThan(try XCTUnwrap(pixel(b, 6, 6)).r, 0.1, "difference keeps the corner")
            XCTAssertGreaterThan(try XCTUnwrap(pixel(b, 50, 50)).r, 0.9, "and removes the circle")
        }
    }

    func testDrawBlendModes() throws {
        // Red base, then a green square with each mode; sample the overlap.
        let modes: [(BlendMode, (Float, Float, Float))] = [
            (.srcOver, (0, 1, 0)), (.dstOver, (1, 0, 0)), (.srcIn, (0, 1, 0)), (.dst, (1, 0, 0)),
            (.plus, (1, 1, 0)), (.screen, (1, 1, 0)), (.multiply, (0, 0, 0)),
            (.lighten, (1, 1, 0)), (.darken, (0, 0, 0)),
            // The W3C modes (difference, overlay, hue, ...) use framebuffer fetch: real Apple GPUs only.
            // The simulator falls back, so they're checked on device/Catalyst (Graphics screen, MC_SNAP).
        ]
        try runComposeUiTest(size: CGSize(width: 400, height: 100)) { t in
            try t.setContent {
                Row {
                    for (i, m) in modes.enumerated() {
                        Canvas(Modifier.size(40, 40).testTag("m\(i)")) { s in
                            s.drawRect(Color(1, 0, 0))
                            s.drawRect(Color(0, 1, 0), blendMode: m.0)
                        }
                    }
                }
            }
            for (i, m) in modes.enumerated() {
                let img = try t.onNodeWithTag("m\(i)").captureToImage()
                let p = try XCTUnwrap(pixel(img, 20, 20))
                XCTAssertEqual(Float(p.r), m.1.0, accuracy: 0.1, "\(m.0) r")
                XCTAssertEqual(Float(p.g), m.1.1, accuracy: 0.1, "\(m.0) g")
                XCTAssertEqual(Float(p.b), m.1.2, accuracy: 0.1, "\(m.0) b")
            }
        }
    }

    func testInlineTextContent() throws {
        let text = buildAnnotatedString { b in
            b.append("Go ")
            b.appendInlineContent("dot", alternateText: "[dot]")
            b.append(" now")
        }
        let inline = ["dot": InlineTextContent(Placeholder(width: 20.sp, height: 20.sp, placeholderVerticalAlign: .center)) { alt in
            Box(Modifier.fillMaxSize().background(Color(1, 0, 0)).testTag("dot").semantics { $0.contentDescription = alt })
        }]
        var result: TextLayoutResult?
        try runComposeUiTest(size: CGSize(width: 300, height: 100)) { t in
            try t.setContent {
                Text(text, modifier: Modifier.testTag("text"), size: 17, onTextLayout: { result = $0 }, inlineContent: inline)
            }
            let dot = try t.onNodeWithTag("dot").assertWidthIsEqualTo(20).assertHeightIsEqualTo(20)
            let r = try XCTUnwrap(result?.placeholderRects.first ?? nil)
            XCTAssertEqual(r.width, 20, accuracy: 0.5)
            let goWidth = try XCTUnwrap(result).getHorizontalPosition(3)
            XCTAssertEqual(r.minX, goWidth, accuracy: 0.5, "placeholder starts after 'Go '")
            let b = try dot.fetchSemanticsNode().boundsInRoot
            XCTAssertEqual(b.minX, r.minX, accuracy: 1)
            // The alternate text isn't drawn: the placeholder area is only the red box.
            let img = try t.onNodeWithTag("text").captureToImage()
            let px = try XCTUnwrap(pixel(img, r.midX, r.midY))
            XCTAssertGreaterThan(px.r, 0.9); XCTAssertLessThan(px.g, 0.2)
            // The text continues after the placeholder ('now' is further right than the box).
            XCTAssertGreaterThan(try XCTUnwrap(result).getHorizontalPosition(text.length - 1), r.maxX)
        }
    }
#endif

    final class FakeClipboard: ClipboardManager {
        var text: String?
        func setText(_ text: String) { self.text = text }
        func getText() -> String? { text }
        func hasText() -> Bool { text != nil }
    }

#if canImport(UIKit)
    func testSelectionContainer() throws {
        let clip = FakeClipboard()
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                CompositionLocalProvider(LocalClipboardManager.provides(clip)) {
                    SelectionContainer(Modifier.testTag("sel")) {
                        Column(spacing: 0) {
                            Text("Hello world", modifier: Modifier.testTag("a"), size: 20)
                            Text("Second line", modifier: Modifier.testTag("b"), size: 20)
                            DisableSelection { Text("not selectable", size: 20) }
                        }
                    }
                }
            }
            let a = try t.onNodeWithTag("a").fetchSemanticsNode().boundsInRoot
            let b = try t.onNodeWithTag("b").fetchSemanticsNode().boundsInRoot
            // Long press on "Hello" selects the word.
            try t.onNodeWithTag("sel").performTouchInput { $0.longClick(CGPoint(x: a.minX + 12, y: a.midY)) }
            try t.onNodeWithTag("sel").performCustomAccessibilityActionWithLabel("Copy")
            XCTAssertEqual(clip.text, "Hello")
            // Long press, then drag into the second text: the selection spans both.
            try t.onNodeWithTag("sel").performTouchInput { s in
                s.down(CGPoint(x: a.minX + 12, y: a.midY))
                s.advanceEventTime(700)
                s.moveTo(CGPoint(x: a.minX + 30, y: a.midY))
                s.moveTo(CGPoint(x: b.minX + 40, y: b.midY))
                s.moveTo(CGPoint(x: b.minX + 41, y: b.midY))
                s.up()
            }
            try t.onNodeWithTag("sel").performCustomAccessibilityActionWithLabel("Copy")
            let spanned = try XCTUnwrap(clip.text)
            XCTAssertTrue(spanned.hasPrefix("Hello world\nSe"), spanned)
            // Select All skips DisableSelection content.
            try t.onNodeWithTag("sel").performCustomAccessibilityActionWithLabel("Select All")
            try t.onNodeWithTag("sel").performCustomAccessibilityActionWithLabel("Copy")
            XCTAssertEqual(clip.text, "Hello world\nSecond line")
            // The highlight is drawn (tint at 25% over the first word).
            try t.onNodeWithTag("sel").performCustomAccessibilityActionWithLabel("Select All")
            try t.waitForIdle()
            let img = try t.onNodeWithTag("a").captureToImage()
            let px = try XCTUnwrap(pixel(img, 2, img.size.height / 2))
            XCTAssertLessThan(px.r, 0.95, "selection highlight")
        }
    }

    func testDynamicTypeScalesExplicitSizes() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("Mac Catalyst has no Dynamic Type: UIFontMetrics doesn't scale with the content size category")
        #endif
        try runComposeUiTest(size: CGSize(width: 400, height: 400)) { t in
            try t.setContent {
                Column {
                    Text("Aa", modifier: Modifier.testTag("normal"), size: 20)
                    var big = LocalConfiguration.current
                    let _ = big.contentSizeCategory = .accessibilityExtraLarge
                    CompositionLocalProvider(LocalConfiguration.provides(big)) {
                        Text("Aa", modifier: Modifier.testTag("big"), size: 20)
                        Text("Aa", modifier: Modifier.testTag("bigSp"), fontSize: 20.sp)
                    }
                }
            }
            let n = try t.onNodeWithTag("normal").fetchSemanticsNode().boundsInRoot.height
            let b = try t.onNodeWithTag("big").fetchSemanticsNode().boundsInRoot.height
            let bs = try t.onNodeWithTag("bigSp").fetchSemanticsNode().boundsInRoot.height
            XCTAssertGreaterThan(b, n * 1.8, "AX XL scales 20 pt like UIFontMetrics (≈ 2.4×)")
            XCTAssertEqual(b, bs, accuracy: 0.5)
        }
    }
#endif

    func testCollectionsAndNavigation() throws {
        try runComposeUiTest { t in
            try t.setContent {
                Column(Modifier.testTag("col")) {
                    for i in 0..<3 { Text("t\(i)", modifier: Modifier.testTag("child")) }
                }
            }
            try t.onAllNodesWithTag("child").assertCountEquals(3).assertAll(hasText("t", substring: true))
            try t.onAllNodesWithTag("child").onLast().assertTextEquals("t2")
            try t.onNodeWithText("t1").onParent().assert(hasTestTag("col"))
        }
    }

#if canImport(UIKit)
    func testGoldenSnapshot() throws {
        try runComposeUiTest(size: CGSize(width: 240, height: 120)) { t in
            try t.setContent {
                Box(Modifier.fillMaxSize().background(Color(0.1, 0.1, 0.12)).padding(16).testTag("card")) {
                    Column(spacing: 6) {
                        Text("Golden card", color: .white)
                        Box(Modifier.size(80, 24).background(Color(0.2, 0.5, 1), cornerRadius: 12))
                    }
                }
            }
            #if targetEnvironment(macCatalyst)
            let golden = "golden_card_catalyst"     // Mac renders at 2×; goldens are per platform and scale
            #else
            let golden = UIScreen.main.scale == 3 ? "golden_card" : "golden_card_2x"     // iPhone, iPad
            #endif
            // A missing golden is recorded and fails: comparing with what was just written proves nothing.
            try t.onNodeWithTag("card").assertAgainstGolden(golden)
        }
    }

    private func pixel(_ img: UIImage, _ x: CGFloat, _ y: CGFloat) -> (r: CGFloat, g: CGFloat, b: CGFloat)? {
        guard let cg = img.cgImage else { return nil }
        var data = [UInt8](repeating: 0, count: 4)
        let ctx = CGContext(data: &data, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let s = img.scale
        ctx.draw(cg, in: CGRect(x: -x * s, y: -(CGFloat(cg.height) - y * s), width: CGFloat(cg.width), height: CGFloat(cg.height)))
        return (CGFloat(data[0]) / 255, CGFloat(data[1]) / 255, CGFloat(data[2]) / 255)
    }
#endif
}

final class ToolingTests: XCTestCase {
#if canImport(UIKit)
    func testInspectorJSON() throws {
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                Column(Modifier.padding(8).testTag("col")) { Text("hello") }
            }
            let json = try XCTUnwrap(t.view?.inspectorJSON())
            let obj = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
            XCTAssertNotNil(obj["root"])
            XCTAssertTrue(json.contains("\"testTag\" : \"col\""), json)
            XCTAssertTrue(json.contains("\"text\" : \"hello\""), json)
        }
    }
#endif
}

/// Benchmarks (Compose's Macrobenchmark/Microbenchmark analogue): XCTest metrics on the virtual-clock
/// host. Baselines can be set in Xcode's test report.
final class BenchmarkTests: XCTestCase {
#if canImport(UIKit)
    func testFirstCompositionOf500Rows() throws {
        let opts = XCTMeasureOptions(); opts.iterationCount = 5
        measure(metrics: [XCTClockMetric(), XCTMemoryMetric()], options: opts) {
            do { try runComposeUiTest(size: CGSize(width: 390, height: 844)) { t in
                try t.setContent {
                    Column(Modifier.verticalScroll(rememberScrollState())) {
                        for i in 0..<500 { Text("Row \(i)", modifier: Modifier.fillMaxWidth().height(40)) }
                    }
                }
            } } catch { XCTFail("\(error)") }
        }
    }

    func testLazyScrollFrames() throws {
        let opts = XCTMeasureOptions(); opts.iterationCount = 5
        measure(metrics: [XCTClockMetric()], options: opts) {
            do { try runComposeUiTest(size: CGSize(width: 390, height: 844)) { t in
                try t.setContent {
                    LazyColumn(Modifier.fillMaxSize().testTag("list")) { scope in
                        scope.items(Array(0..<2_000), key: { $0 }) { i in
                            Row(spacing: 8) { Text("Item \(i)"); Text("detail", color: .gray) }
                        }
                    }
                }
                for _ in 0..<10 { try t.onNodeWithTag("list").performTouchInput { $0.swipeUp(durationMillis: 100) } }
                try t.onNodeWithText("Item 0").assertDoesNotExist()
            } } catch { XCTFail("\(error)") }
        }
    }
#endif

    func testRecompositionOfOneChangedRow() throws {
        try runComposeUiTest { t in
            let counter = RecompositionCounter()
            Composer.tracer = counter
            defer { Composer.tracer = nil }
            try t.setContent { CounterUnderTest() }
            counter.reset()
            try t.onNodeWithText("Increment").performClick()
            try t.waitForIdle()
            let total = counter.counts.values.reduce(0, +)
            XCTAssertLessThanOrEqual(total, 6, "one click should recompose only the counter scope: \(counter.counts)")
            XCTAssertGreaterThan(total, 0, "nothing was counted")
            try t.onNodeWithText("Count: 1").assertExists()
        }
    }
}
