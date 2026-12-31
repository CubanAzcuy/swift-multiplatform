import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// Shared elements and enter/exit as in Compose 1.13.1.
@MainActor
final class CompareSharedElementTests: XCTestCase {
    private let size = CGSize(width: 300, height: 300)
    private func rect(_ t: ComposeUiTest, _ tag: String) throws -> CGRect {
        try t.onNodeWithTag(tag).fetchSemanticsNode().boundsInRoot
    }

    private struct Off: SharedContentConfig {
        func isEnabled(_ s: SharedContentState) -> Bool { false }
    }

    private struct Elsewhere: SharedContentConfig {
        var asked: (CGRect) -> Void = { _ in }
        func alternativeTargetBoundsInTransitionScopeAfterRemoval(_ s: SharedContentState, targetBoundsBeforeRemoval: CGRect,
                                                                  sharedTransitionLayoutSize: CGSize) -> CGRect? {
            asked(targetBoundsBeforeRemoval)
            return CGRect(x: 200, y: 200, width: 20, height: 20)
        }
    }

    @Composable
    private func Cards(_ big: MutableState<Bool>, config: SharedContentConfig = SharedTransitionDefaults.SharedContentConfig,
                       placeholder: PlaceHolderSize = .contentSize, scope out: @escaping (SharedTransitionScope) -> Void = { _ in }) {
        SharedTransitionLayout(Modifier.size(300, 300)) { scope in
            let _ = out(scope)
            // As large as the layout: a smaller one clips what is offset out of it. Its constraints go on to the contents as they are
            // (AnimatedContent.kt, `measurable.measure(constraints)`), so they let go of the minimum themselves.
            AnimatedContent(big.value, modifier: Modifier.fillMaxSize()) { av, isBig in
                let state = scope.rememberSharedContentState(key: "card", config: config)
                let shared = Modifier.sharedElement(state, animatedVisibilityScope: av, placeHolderSize: placeholder)
                if isBig {
                    Box(Modifier.wrapContentSize(.topStart).offset(x: 60, y: 100).then(shared).size(120, 80).testTag("to"))
                } else {
                    Box(Modifier.wrapContentSize(.topStart).offset(x: 10, y: 10).then(shared).size(40, 40).testTag("from"))
                }
            }
        }
    }

    func testDisabledSharedContentDoesNotAnimate() throws {
        let big = mutableStateOf(false)
        var scope: SharedTransitionScope?
        try runComposeUiTest(size: size) { t in
            try t.setContent { self.Cards(big, config: Off(), scope: { scope = $0 }) }
            t.mainClock.autoAdvance = false
            big.value = true
            t.mainClock.advanceTimeBy(64)
            // In its own place, only as small as AnimatedContent's scaleIn(0.92) has it.
            let r = try rect(t, "to")
            XCTAssertEqual(r.midX, 120, accuracy: 3); XCTAssertEqual(r.midY, 140, accuracy: 3)        // it shrinks about the page's middle
            XCTAssertGreaterThan(r.width, 120 * 0.919)
            XCTAssertFalse(scope?.isTransitionActive ?? true)
        }
    }

    func testInitialVelocityCarriesTheBounds() throws {
        func x(velocity: CGPoint) throws -> CGFloat {
            let big = mutableStateOf(false)
            var state: SharedContentState?
            var at: CGFloat = 0
            try runComposeUiTest(size: size) { t in
                try t.setContent {
                    SharedTransitionLayout(Modifier.size(300, 300)) { scope in
                        AnimatedContent(big.value, modifier: Modifier.fillMaxSize()) { av, isBig in // as large as the layout: a smaller one clips what is offset out of it
                            let s = scope.rememberSharedContentState(key: "v")
                            state = s
                            Box(Modifier.offset(x: isBig ? 100 : 10, y: 10).sharedElement(s, animatedVisibilityScope: av).size(40, 40)
                                    .testTag(isBig ? "to" : "from"))
                        }
                    }
                }
                t.mainClock.autoAdvance = false
                if velocity != .zero { state?.prepareTransitionWithInitialVelocity(velocity) }
                big.value = true
                t.mainClock.advanceTimeBy(64)
                at = try rect(t, "to").minX
                t.mainClock.autoAdvance = true
                try t.waitForIdle()
                XCTAssertEqual(try rect(t, "to").minX, 100, accuracy: 0.5)
            }
            return at
        }
        XCTAssertGreaterThan(try x(velocity: CGPoint(x: 2000, y: 0)), try x(velocity: .zero) + 10)
    }

    func testSeekMovesTheSharedBounds() throws {
        let state = SeekableTransitionState(false)
        var scope: SharedTransitionScope?
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                SharedTransitionLayout(Modifier.size(300, 300)) { s in
                    let _ = { scope = s }()
                    rememberTransition(state).AnimatedContent(modifier: Modifier.size(300, 300), contentKey: { AnyHashable($0) }) { av, isBig in        // a smaller one clips what is offset out of it
                        let shared = Modifier.sharedElement(s.rememberSharedContentState(key: "k"), animatedVisibilityScope: av,
                                                            boundsTransform: BoundsTransform { _, _ in .tween(durationMillis: 1000, easing: .linear) })
                        Box(Modifier.offset(x: isBig ? 100 : 0, y: 0).then(shared).size(40, 40).testTag(isBig ? "to" : "from"))
                    }
                }
            }
            @MainActor func seek(_ f: Float) throws -> CGFloat {
                Task { @MainActor in await state.seekTo(f, targetState: true) }
                t.mainClock.advanceTimeBy(64)
                return try rect(t, "to").minX
            }
            t.mainClock.autoAdvance = false
            _ = try seek(0.2)
            let half = try seek(0.5)
            XCTAssertGreaterThan(half, 30); XCTAssertLessThan(half, 70)
            t.mainClock.advanceTimeBy(500)
            XCTAssertEqual(try rect(t, "to").minX, half, accuracy: 0.5, "it stays where it was sought to")
            XCTAssertLessThan(try seek(0.3), half - 5, "and goes back")
            XCTAssertTrue(scope?.isTransitionActive ?? false)
            Task { @MainActor in await state.snapTo(true) }
            t.mainClock.advanceTimeBy(64)
            XCTAssertEqual(try rect(t, "to").minX, 100, accuracy: 0.5)
            XCTAssertFalse(scope?.isTransitionActive ?? true)
        }
    }

    func testRemovedTargetGoesOnToTheAlternativeBounds() throws {
        let big = mutableStateOf(false), present = mutableStateOf(true)
        var scope: SharedTransitionScope?, before: CGRect?
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                SharedTransitionLayout(Modifier.size(300, 300)) { s in
                    let _ = { scope = s }()
                    AnimatedContent(big.value) { av, isBig in
                        if !isBig || present.value {
                            let shared = Modifier.sharedElement(s.rememberSharedContentState(key: "a", config: Elsewhere(asked: { before = $0 })), animatedVisibilityScope: av,
                                                                boundsTransform: BoundsTransform { _, _ in .tween(durationMillis: 1000, easing: .linear) })
                            Box(Modifier.offset(x: isBig ? 100 : 0, y: 0).then(shared).size(40, 40).testTag(isBig ? "to" : "from"))
                        }
                    }
                }
            }
            t.mainClock.autoAdvance = false
            big.value = true
            t.mainClock.advanceTimeBy(48)
            present.value = false
            t.mainClock.advanceTimeBy(48)
            XCTAssertTrue(scope?.isTransitionActive ?? false, "the bounds go on without the element they went to")
            XCTAssertEqual(before?.size, CGSize(width: 40, height: 40), "asked where to go, with where they were going")
            XCTAssertEqual(before?.minX, 100)
        }
    }

    func testSharedBoundsWithoutAMatchNeitherEntersNorExits() throws {
        let shown = mutableStateOf(true)
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                SharedTransitionLayout(Modifier.size(300, 300)) { s in
                    AnimatedVisibility(shown.value, enter: EnterTransition.None, exit: fadeOut(animationSpec: .tween(durationMillis: 500))) { av in
                        Box(Modifier.sharedBounds(s.rememberSharedContentState(key: "only"), animatedVisibilityScope: av,
                                                  exit: scaleOut(animationSpec: .tween(durationMillis: 500)))
                                .size(50, 50).testTag("only"))
                    }
                }
            }
            t.mainClock.autoAdvance = false
            shown.value = false
            t.mainClock.advanceTimeBy(200)
            let node = try XCTUnwrap(t.onNodeWithTag("only").fetchSemanticsNode().node.layoutNode)
            XCTAssertEqual(node.isolationLayer?.props.scaleX ?? 1, 1, accuracy: 0.001)
            XCTAssertEqual(try rect(t, "only").width, 50, accuracy: 0.001)
        }
    }

    func testSkipToLookaheadPositionIsAtTheEndAtOnce() throws {
        let right = mutableStateOf(false), big = mutableStateOf(false)
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                SharedTransitionLayout(Modifier.size(300, 300)) { s in
                    AnimatedContent(big.value) { av, isBig in
                        Box(Modifier.offset(x: isBig ? 100 : 0, y: 0).sharedElement(s.rememberSharedContentState(key: "m"), animatedVisibilityScope: av)
                                .size(40, 40))
                    }
                    Box(Modifier.offset(x: 0, y: 100).animateBounds(s).size(right.value ? 100 : 20, 20)) {}
                    Row(Modifier.offset(x: 0, y: 200)) {
                        Box(Modifier.animateBounds(s).size(right.value ? 100 : 20, 20)) {}
                        Box(Modifier.skipToLookaheadPosition(s).size(20, 20).testTag("after")) {}
                    }
                }
            }
            t.mainClock.autoAdvance = false
            big.value = true; right.value = true
            t.mainClock.advanceTimeBy(64)
            XCTAssertEqual(try rect(t, "after").minX, 100, accuracy: 0.5)
        }
    }

    func testCalculatedPlaceholderSize() throws {
        let big = mutableStateOf(false)
        try runComposeUiTest(size: size) { t in
            var reported = CGSize.zero
            try t.setContent {
                SharedTransitionLayout(Modifier.size(300, 300)) { s in
                    AnimatedContent(big.value) { av, isBig in
                        let shared = Modifier.sharedElement(s.rememberSharedContentState(key: "p"), animatedVisibilityScope: av,
                                                            placeHolderSize: .calculated { _, _ in CGSize(width: 7, height: 9) })
                        Box(Modifier.onSizeChanged { if isBig { reported = $0 } }.then(shared).size(isBig ? 100 : 40, 40))
                    }
                }
            }
            t.mainClock.autoAdvance = false
            big.value = true
            t.mainClock.advanceTimeBy(64)
            XCTAssertEqual(reported, CGSize(width: 7, height: 9))
        }
    }

    func testScrollingDuringASharedTransitionIsNotAnimated() throws {
        let big = mutableStateOf(false)
        var scroll: ScrollState?
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                let s0 = rememberScrollState()
                scroll = s0
                SharedTransitionLayout(Modifier.size(300, 300)) { s in
                    Column(Modifier.size(300, 300).verticalScroll(s0)) {
                        AnimatedContent(big.value, modifier: Modifier.size(300, 300)) { av, isBig in // as large as the layout: a smaller one clips what is offset out of it
                            let shared = Modifier.sharedElement(s.rememberSharedContentState(key: "s"), animatedVisibilityScope: av,
                                                                boundsTransform: BoundsTransform { _, _ in .tween(durationMillis: 1000, easing: .linear) })
                            Box(Modifier.offset(x: 0, y: isBig ? 200 : 100).then(shared).size(40, 40).testTag(isBig ? "to" : "from"))
                        }
                        Box(Modifier.size(10, 600)) {}
                    }
                }
            }
            t.mainClock.autoAdvance = false
            big.value = true
            t.mainClock.advanceTimeBy(496)
            let before = try rect(t, "to").minY
            Task { @MainActor in await scroll?.scrollTo(50) }
            t.mainClock.advanceTimeBy(16)
            XCTAssertEqual(try rect(t, "to").minY, before - 50 + 1.6, accuracy: 3)
        }
    }

    func testAVeilComesOverWhatLeaves() throws {
        let shown = mutableStateOf(true)
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                AnimatedVisibility(shown.value, enter: EnterTransition.None,
                                   exit: veilOut(animationSpec: .tween(durationMillis: 200), targetColor: Color(0, 0, 0))) { _ in
                    Box(Modifier.size(50, 50).background(Color(1, 1, 1)).testTag("v"))
                }
            }
            t.mainClock.autoAdvance = false
            shown.value = false
            t.mainClock.advanceTimeBy(100)
            try t.onNodeWithTag("v").assertExists()
            t.mainClock.advanceTimeBy(300)
            try t.onNodeWithTag("v").assertDoesNotExist()
        }
    }

    func testAnimatableTakesAFloatAnimationSpec() throws {
        let value = Animatable(Float(0))
        try runComposeUiTest(size: size) { t in
            var result: AnimationResult<Float>?
            let start = mutableStateOf(false)
            try t.setContent {
                Box(Modifier.size(10, 10)) {}
                if start.value { LaunchedEffect(true) { _ in result = await value.animateTo(100, animationSpec: FloatTweenSpec(duration: 160, easing: LinearEasing)) } }
            }
            t.mainClock.autoAdvance = false
            start.value = true
            t.mainClock.advanceTimeBy(96)
            XCTAssertGreaterThan(value.value, 20); XCTAssertLessThan(value.value, 80)
            t.mainClock.advanceTimeBy(128)
            XCTAssertEqual(value.value, 100)
            XCTAssertTrue(result?.endReason == .finished)
        }
    }

    func testIntOffsetAsStateAndInfiniteAnimations() throws {
        let big = mutableStateOf(false)
        try runComposeUiTest(size: size) { t in
            var seen = IntOffset(0, 0)
            var infinite: InfiniteTransition?
            try t.setContent {
                seen = animateIntOffsetAsState(big.value ? IntOffset(100, 50) : IntOffset(0, 0))
                let i = rememberInfiniteTransition()
                infinite = i
                let _ = i.animateFloat(initialValue: 0, targetValue: 1, animationSpec: infiniteRepeatable(tween()), label: "a")
            }
            XCTAssertEqual(infinite?.animations.map(\.label), ["a"])
            big.value = true
            t.mainClock.advanceTimeBy(2000)
            XCTAssertEqual(seen, IntOffset(100, 50))
        }
    }

    func testVectorizedDecayStopsWhereTheFloatsDo() {
        let decay = exponentialDecay().vectorize(TwoWayConverter<Float>.float)
        let d = decay.getDurationNanos(initialValue: [0], initialVelocity: [1000])
        XCTAssertEqual(decay.getValueFromNanos(d, initialValue: [0], initialVelocity: [1000])[0],
                       decay.getTargetValue(initialValue: [0], initialVelocity: [1000])[0], accuracy: 1)
    }

    // Scrolling is taken out of animateBounds in grids, pagers and right-to-left lists too: what scrolls moves at once.
    private func assertScrollIsNotAnimated(by expected: CGPoint, _ content: @escaping (LookaheadScopeRef) -> (() -> Void),
                                           line: UInt = #line) throws {
        var scroll: (() -> Void)?
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                LookaheadScope { scope in scroll = content(scope) }
            }
            try t.waitForIdle()
            let before = try rect(t, "item").origin
            t.mainClock.autoAdvance = false
            scroll?()
            t.mainClock.advanceTimeBy(32)
            let after = try rect(t, "item").origin
            XCTAssertEqual(after.x, before.x + expected.x, accuracy: 1, line: line)
            XCTAssertEqual(after.y, before.y + expected.y, accuracy: 1, line: line)
        }
    }

    private func item(_ scope: LookaheadScopeRef, _ i: Int, tagged: Int = 1) -> Modifier {
        let slow = Modifier.animateBounds(scope, boundsTransform: BoundsTransform { _, _ in .tween(durationMillis: 1000, easing: .linear) })
        return i == tagged ? slow.testTag("item") : slow
    }

    func testScrollingARightToLeftListIsNotAnimated() throws {
        try assertScrollIsNotAnimated(by: CGPoint(x: 30, y: 0)) { scope in
            let state = rememberLazyListState()
            CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                LazyRow(Modifier.size(200, 50), state: state) { $0.items(count: 30) { i in Box(self.item(scope, i).size(60, 40)) } }
            }
            return { state.scrollBy(30) }
        }
    }

    func testScrollingAGridIsNotAnimated() throws {
        try assertScrollIsNotAnimated(by: CGPoint(x: 0, y: -30)) { scope in
            let state = rememberLazyGridState()
            LazyVerticalGrid(columns: .Fixed(2), Modifier.size(200, 100), state: state) { $0.items(count: 40) { i in Box(self.item(scope, i, tagged: 3).size(60, 40)) } }
            return { state.scrollBy(30) }
        }
    }

    func testScrollingAPagerIsNotAnimated() throws {
        try assertScrollIsNotAnimated(by: CGPoint(x: -30, y: 0)) { scope in
            let state = rememberPagerState(pageCount: { 5 })
            HorizontalPager(state: state, Modifier.size(200, 50)) { i in
                Box(Modifier.fillMaxSize()) { Box(Modifier.offset(x: 100, y: 0).then(self.item(scope, i, tagged: 0)).size(60, 40)) }
            }
            return { _ = state.dispatchRawDelta(30) }
        }
    }
}

/// Transition's lists for tools.
@MainActor
final class CompareTransitionListsTests: XCTestCase {
    func testATransitionListsItsAnimationsAndChildren() throws {
        var transition: Transition<Bool>?
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            try t.setContent {
                let tr = updateTransition(false, label: "t")
                transition = tr
                let _ = tr.animateFloat(label: "a") { $0 ? 1 : 0 }
                let _ = tr.animateFloat(label: "b") { $0 ? 1 : 0 }
                let _ = tr.createChildTransition(label: "child") { !$0 }
            }
            try t.waitForIdle()
            XCTAssertEqual(transition?.animations.map(\.label), ["a", "b"])
            XCTAssertEqual(transition?.transitions.count, 1)
        }
    }
}

extension CompareSharedElementTests {
    // obtainBoundsFromLastTarget: with no element visible before, the bounds start where the first one of the key is laid out.
    func testAMatchStartsFromAnElementThatWasNeverTheVisibleOne() throws {
        let shown = mutableStateOf(false)
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                let on = shown.value
                SharedTransitionLayout(Modifier.size(300, 300)) { scope in
                    let a = scope.rememberSharedContentState(key: "k"), b = scope.rememberSharedContentState(key: "k")
                    Box(Modifier.offset(x: 0, y: 200).sharedElementWithCallerManagedVisibility(b, visible: false).size(40, 40).testTag("b"))
                    Box(Modifier.offset(x: 0, y: 0).sharedElementWithCallerManagedVisibility(a, visible: on).size(40, 40).testTag("a"))
                }
            }
            t.mainClock.autoAdvance = false
            shown.value = true
            t.mainClock.advanceTimeBy(64)
            let y = try rect(t, "a").minY
            XCTAssertGreaterThan(y, 0)
            XCTAssertLessThan(y, 200)
            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            XCTAssertEqual(try rect(t, "a").minY, 0, accuracy: 0.5)
        }
    }
}
