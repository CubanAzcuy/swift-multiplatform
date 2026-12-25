import XCTest
@testable import SwiftMultiplatform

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
