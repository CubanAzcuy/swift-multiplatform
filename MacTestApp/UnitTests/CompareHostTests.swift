import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// Host, focus, input and foundation basics, as the comparison with Compose 1.13.1 has them.
@MainActor
final class CompareHostTests: XCTestCase {
    /// An effect that takes all of a scroll and draws with a node of its own.
    private final class Taking: OverscrollEffect {
        var scrolls = 0
        let drawing = DrawingNode()
        func applyToScroll(_ delta: CGFloat, source: NestedScrollSource, performScroll: (CGFloat) -> CGFloat) -> CGFloat { scrolls += 1; return delta }
        func applyToFling(_ velocity: CGFloat, performFling: @MainActor (CGFloat) async -> CGFloat) async { _ = await performFling(velocity) }
        var isInProgress: Bool { false }
        var displacement: CGFloat { 7 }
        var node: ModifierNode? { drawing }
    }
    private final class DrawingNode: ModifierNode {}
    private struct TakingFactory: OverscrollFactory {
        let effect: Taking
        static func == (a: Self, b: Self) -> Bool { a.effect === b.effect }
        func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(effect)) }
        func createOverscrollEffect() -> OverscrollEffect { effect }
    }

    func testAFactorysEffectWithANodeIsDrawnByListsAndVerticalScroll() throws {
        let listed = Taking(), scrolled = Taking()
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                Column {
                    CompositionLocalProvider(LocalOverscrollFactory.provides(TakingFactory(effect: listed))) {
                        LazyColumn(Modifier.size(100)) { $0.items(count: 3) { _ in Box(Modifier.size(50)) {} } }
                    }
                    CompositionLocalProvider(LocalOverscrollFactory.provides(TakingFactory(effect: scrolled))) {
                        Box(Modifier.size(100).verticalScroll(rememberScrollState())) {}
                    }
                }
            }
            try t.waitForIdle()
            XCTAssertTrue(listed.drawing.isAttached)
            XCTAssertTrue(scrolled.drawing.isAttached)
        }
    }

    func testAnOverscrollEffectCanBeHeardWithoutBeingShownAndShownWithoutHearing() {
        let effect = Taking()
        var passed: [CGFloat] = []
        let unseen = effect.withoutVisualEffect()
        XCTAssertEqual(unseen.applyToScroll(5, source: .userInput) { passed.append($0); return 0 }, 5)
        XCTAssertEqual(effect.scrolls, 1)
        XCTAssertEqual(unseen.displacement, 0)
        XCTAssertNil(unseen.node)
        let deaf = effect.withoutEventHandling()
        XCTAssertEqual(deaf.applyToScroll(5, source: .userInput) { passed.append($0); return 3 }, 3)
        XCTAssertEqual(effect.scrolls, 1)
        XCTAssertEqual(passed, [5])
        XCTAssertEqual(deaf.displacement, 7)
        XCTAssertTrue(deaf.node === effect.drawing)
        XCTAssertTrue(isSameOverscroll(effect.withoutVisualEffect(), unseen))
        XCTAssertFalse(isSameOverscroll(deaf, unseen))
    }

    func testTheNodeOfAnEffectIsAttachedToTheElementOfModifierOverscroll() throws {
        let effect = Taking(), shown = mutableStateOf(true)
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent { Box(Modifier.size(100, 100).overscroll(shown.value ? effect : effect.withoutVisualEffect())) {} }
            try t.waitForIdle()
            XCTAssertTrue(effect.drawing.isAttached)
            shown.value = false
            try t.waitForIdle()
            XCTAssertFalse(effect.drawing.isAttached)
        }
    }

    func testFontSynthesisGoesOverTheClipboardWithItsSpanStyle() {
        let kinds: [FontSynthesis] = [.None, .Weight, .Style, .All]
        for kind in kinds {
            var e = EncodeHelper()
            e.encode(SpanStyle(fontFeatureSettings: "smcp", fontSynthesis: kind))
            var d = DecodeHelper(e.encodedString())
            let style = d.decodeSpanStyle()
            XCTAssertEqual(style.fontSynthesis, kind)
            XCTAssertEqual(style.fontFeatureSettings, "smcp")
        }
    }

    func testLazyListsAndPagersDrawAnEffectWithANodeOfItsOwn() throws {
        let effect = Taking()
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent { LazyColumn(overscrollEffect: effect) { $0.items(count: 3) { _ in Box(Modifier.size(50)) {} } } }
            try t.waitForIdle()
            XCTAssertTrue(effect.drawing.isAttached)
        }
        XCTAssertFalse(effect.drawing.isAttached)
        let paged = Taking()
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            let state = PagerState(pageCount: { 2 })
            try t.setContent { HorizontalPager(state: state, overscrollEffect: paged) { _ in Box(Modifier.size(50)) {} } }
            try t.waitForIdle()
            XCTAssertTrue(paged.drawing.isAttached)
        }
    }
}

/// Where a host view that is scaled puts its content in the window.
@MainActor
final class CompareHostTransformTests: XCTestCase {
#if canImport(UIKit)
    func testAScaledHostViewScalesWindowPositions() throws {
        var coordinates: LayoutCoordinates?
        let host = try XCTUnwrap(ComposeView(frame: CGRect(x: 0, y: 0, width: 200, height: 200), content: {
            Box(Modifier.padding(20).size(50, 50).onGloballyPositioned { coordinates = $0 }) {}
        }))
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 400))
        window.addSubview(host)
        host.layoutIfNeeded()
        defer { host.disposeComposition(); host.removeFromSuperview() }
        let c = try XCTUnwrap(coordinates)
        let plain = c.boundsInWindow(clipBounds: false)
        host.transform = CGAffineTransform(scaleX: 0.5, y: 0.5)
        let scaled = c.boundsInWindow(clipBounds: false)
        XCTAssertEqual(scaled.width, plain.width / 2, accuracy: 0.01)
        let back = c.windowToLocal(c.localToWindow(CGPoint(x: 10, y: 10)))
        XCTAssertEqual(back.x, 10, accuracy: 0.01)
    }

    func testAViewThatMovesWithoutALayoutTellsThePositionListeners() throws {
        var global: [CGFloat] = [], rects: [CGFloat] = []
        let host = try XCTUnwrap(ComposeView(frame: CGRect(x: 0, y: 0, width: 200, height: 200), content: {
            Box(Modifier.size(50, 50)
                .onGloballyPositioned { global.append($0.positionInWindow.y) }
                .onLayoutRectChanged(throttleMillis: 0, debounceMillis: 0) { rects.append($0.positionInWindow.y) }) {}
        }))
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 400))
        let around = UIView(frame: CGRect(x: 0, y: 0, width: 400, height: 400))
        window.addSubview(around)
        around.addSubview(host)
        host.layoutIfNeeded()
        defer { host.disposeComposition(); host.removeFromSuperview() }
        let first = try XCTUnwrap(global.last)
        // What scrolling a UIScrollView around it does.
        around.bounds.origin.y = 30
        host.runTestFrame(nanos: 16_000_000)
        XCTAssertEqual(try XCTUnwrap(global.last), first - 30, accuracy: 0.01)
        XCTAssertEqual(try XCTUnwrap(rects.last), first - 30, accuracy: 0.01)
    }
#endif
}
