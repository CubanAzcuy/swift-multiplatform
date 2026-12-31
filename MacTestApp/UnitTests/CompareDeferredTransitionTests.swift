import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// Deferred transitions (DeferredTransitionState, mutableTransform) as in Compose 1.13.1.
@MainActor
final class CompareDeferredTransitionTests: XCTestCase {
    private let size = CGSize(width: 300, height: 300)
    private func rect(_ t: ComposeUiTest, _ tag: String) throws -> CGRect {
        try t.onNodeWithTag(tag).fetchSemanticsNode().boundsInRoot
    }

    @Composable
    private func Panel(_ state: DeferredTransitionState<Bool>, _ move: MutableTransform?) {
        let transition = rememberDeferredTransition(state)
        Box(Modifier.size(300, 300)) {
            transition.DeferredAnimatedVisibility(visible: { $0 }, enter: slideInHorizontally { $0 }, exit: slideOutHorizontally { $0 },
                                                  mutableTransform: move) { _ in
                Box(Modifier.size(100, 100).testTag("panel"))
            }
        }
    }

    private func drag(_ by: MutableState<CGFloat>) -> MutableTransform {
        MutableTransform { scope, _ in scope.offset = CGPoint(x: by.value, y: 0) }
    }

    func testAGestureMovesTheDeferredContentAndGoingBackReturnsIt() throws {
        try goBack(rested: false)
    }

    func testAGestureThatRestedBeforeItWasLetGoHasNoSpeed() throws {
        try goBack(rested: true)
    }

    /// Drags a shown panel to 40, to 60 one frame later, and lets go: at once, or after half a second.
    private func goBack(rested: Bool) throws {
        let state = DeferredTransitionState(true), by = mutableStateOf(CGFloat(0)), move = drag(by)
        var now = 1000.0
        transformTestTimeSource = { now }
        defer { transformTestTimeSource = nil }
        try runComposeUiTest(size: size) { t in
            try t.setContent { self.Panel(state, move) }
            try t.waitForIdle()
            state.defer(false)
            // Three places at three times: Compose's VelocityTracker fits a curve, which two don't settle.
            by.value = 20
            try t.waitForIdle()
            now += 16
            by.value = 40
            try t.waitForIdle()
            XCTAssertEqual(try rect(t, "panel").minX, 40, accuracy: 0.5)
            XCTAssertTrue(state.targetState)
            now += 16
            by.value = 60
            try t.waitForIdle()
            XCTAssertEqual(try rect(t, "panel").minX, 60, accuracy: 0.5)
            t.mainClock.autoAdvance = false
            now += rested ? 500 : 16
            state.defer(true)
            t.mainClock.advanceTimeBy(48)
            let x = try rect(t, "panel").minX
            XCTAssertGreaterThan(x, 0.5)                    // from where the gesture left it, not at once
            #if os(Android) || os(Linux)
            // Compose has no sample at the release, so a rest changes nothing: the last movement is carried on
            // (DeferredEnterExitTransition.kt, `offsetVelocityTracker?.calculateVelocity()`).
            let carried = true
            #else
            // A stated Apple difference: the gestures' feel is hand-tuned, so a rested finger has no speed here.
            let carried = !rested
            #endif
            if !carried {
                XCTAssertLessThan(x, 60.5)
            } else {
                XCTAssertGreaterThan(x, 60.5)               // the speed of the gesture carries it on, then back
            }
            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            XCTAssertEqual(try rect(t, "panel").minX, 0, accuracy: 0.5)
        }
    }

    func testAnimateToGoesOnFromTheGesture() throws {
        let state = DeferredTransitionState(true), by = mutableStateOf(CGFloat(0)), move = drag(by)
        try runComposeUiTest(size: size) { t in
            try t.setContent { self.Panel(state, move) }
            try t.waitForIdle()
            state.defer(false)
            by.value = 50
            try t.waitForIdle()
            t.mainClock.autoAdvance = false
            state.animateTo(false)
            t.mainClock.advanceTimeBy(48)
            XCTAssertGreaterThanOrEqual(try rect(t, "panel").minX, 49)      // on to the exit's 100, never back to 0
            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            try t.onNodeWithTag("panel").assertDoesNotExist()
        }
    }

    func testWhatIsDeferredIsComposedBeforeItEnters() throws {
        let state = DeferredTransitionState(false)
        try runComposeUiTest(size: size) { t in
            try t.setContent { self.Panel(state, MutableTransform { scope, full in scope.offset = CGPoint(x: full.width - 25, y: 0) }) }
            try t.waitForIdle()
            try t.onNodeWithTag("panel").assertDoesNotExist()
            state.defer(true)
            try t.waitForIdle()
            XCTAssertEqual(try rect(t, "panel").minX, 75, accuracy: 0.5)
            state.animateTo(true)
            try t.waitForIdle()
            XCTAssertEqual(try rect(t, "panel").minX, 0, accuracy: 0.5)
        }
    }

    func testDeferredAnimatedContentMovesBothContents() throws {
        let state = DeferredTransitionState(1), by = mutableStateOf(CGFloat(0))
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                let transition = rememberDeferredTransition(state)
                transition.DeferredAnimatedContent(
                    modifier: Modifier.size(300, 300),
                    transitionSpec: { _ in slideInHorizontally { $0 }.togetherWith(slideOutHorizontally { -$0 }) },
                    contentKey: { AnyHashable($0) },
                    mutableTransformSpec: { _ in
                        MutableContentTransform { c in
                            c.initialContentTransform { s, _ in s.offset = CGPoint(x: -by.value, y: 0) }
                            c.targetContentTransform { s, full in s.offset = CGPoint(x: full.width - by.value, y: 0) }
                        }
                    }) { _, page in
                    Box(Modifier.size(100, 100).testTag("page\(page)"))
                }
            }
            try t.waitForIdle()
            state.defer(2)
            by.value = 30
            try t.waitForIdle()
            XCTAssertEqual(try rect(t, "page1").minX, -30, accuracy: 0.5)
            XCTAssertEqual(try rect(t, "page2").minX, 270, accuracy: 0.5)     // of the 300 that it is measured with
            state.animateTo(2)
            try t.waitForIdle()
            XCTAssertEqual(try rect(t, "page2").minX, 0, accuracy: 0.5)
            try t.onNodeWithTag("page1").assertDoesNotExist()
        }
    }

    func testSharedElementGoesOnFromWhereTheGestureLeftIt() throws {
        let state = DeferredTransitionState(false), by = mutableStateOf(CGFloat(0))
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                let transition = rememberDeferredTransition(state)
                SharedTransitionLayout(Modifier.size(300, 300)) { scope in
                    transition.DeferredAnimatedContent(
                        modifier: Modifier.size(300, 300),        // a smaller one clips what is offset out of it
                        contentKey: { AnyHashable($0) },
                        mutableTransformSpec: { _ in
                            MutableContentTransform { c in c.initialContentTransform { s, _ in s.offset = CGPoint(x: by.value, y: 0) } }
                        }) { av, isBig in
                        let shared = Modifier.sharedElement(scope.rememberSharedContentState(key: "card"), animatedVisibilityScope: av)
                        Box(Modifier.offset(x: isBig ? 100 : 0, y: isBig ? 100 : 0).then(shared).size(40, 40).testTag(isBig ? "to" : "from"))
                    }
                }
            }
            try t.waitForIdle()
            state.defer(true)
            by.value = 50
            try t.waitForIdle()
            XCTAssertEqual(try rect(t, "from").minX, 50, accuracy: 0.5)
            t.mainClock.autoAdvance = false
            state.animateTo(true)
            t.mainClock.advanceTimeBy(48)
            let start = try rect(t, "to")
            XCTAssertGreaterThan(start.minX, 40)            // from the gesture's 50, not from 0
            XCTAssertLessThan(start.minY, 60)
            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            XCTAssertEqual(try rect(t, "to").minX, 100, accuracy: 0.5)
            XCTAssertEqual(try rect(t, "to").minY, 100, accuracy: 0.5)
        }
    }

    func testCapturedAnimatedVisibilityKeepsOnlyAPictureWhileItLeaves() throws {
        let visible = mutableStateOf(true)
        var composed = 0
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                CapturedAnimatedVisibility(visible.value, modifier: Modifier.testTag("card")) {
                    DisposableEffect(true) { composed += 1; return { composed -= 1 } }
                    Box(Modifier.size(100, 100).background(Color(1, 0, 0)).testTag("content"))
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(composed, 1)
            t.mainClock.autoAdvance = false
            visible.value = false
            t.mainClock.advanceTimeBy(48)
            XCTAssertEqual(composed, 0)                     // the content has left, its picture has not
            try t.onNodeWithTag("content").assertDoesNotExist()
            XCTAssertGreaterThan(try rect(t, "card").height, 1)
            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            try t.onNodeWithTag("card").assertDoesNotExist()
        }
    }

#if canImport(UIKit)
    func testLookaheadVisualDebuggingDrawsOverTheLayoutOnlyWhenEnabled() throws {
        func corner(_ enabled: Bool) throws -> [UInt8] {
            let big = mutableStateOf(false)
            var pixel: [UInt8] = []
            try runComposeUiTest(size: size) { t in
                try t.setContent {
                    LookaheadAnimationVisualDebugging(isEnabled: enabled) {
                        SharedTransitionLayout(Modifier.size(300, 300).background(Color(1, 1, 1))) { scope in
                            AnimatedContent(big.value) { av, isBig in
                                Box(Modifier.offset(x: isBig ? 100 : 20, y: isBig ? 100 : 20)
                                        .sharedElement(scope.rememberSharedContentState(key: "d"), animatedVisibilityScope: av).size(40, 40))
                            }
                        }
                    }
                }
                t.mainClock.autoAdvance = false
                big.value = true
                t.mainClock.advanceTimeBy(64)
                let image = try t.onRoot().captureToImage().cgImage!
                var data = [UInt8](repeating: 0, count: 4)
                let context = CGContext(data: &data, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                context.draw(image.cropping(to: CGRect(x: image.width - 60, y: image.height / 2, width: 1, height: 1))!,
                             in: CGRect(x: 0, y: 0, width: 1, height: 1))
                pixel = data
            }
            return pixel
        }
        XCTAssertGreaterThan(Int(try corner(false)[0]), 240)          // white
        XCTAssertLessThan(Int(try corner(true)[0]), 220)              // under the green overlay
    }
#endif

    func testSeekingToAnotherTargetBlendsFromTheSegmentItCutsOff() throws {
        let state = SeekableTransitionState(0), step = mutableStateOf(0)
        var value: Float = 0
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                let transition = rememberTransition(state)
                let v = transition.animateFloat(transitionSpec: { _ in .tween(durationMillis: 1000, easing: .linear) }) { [0, 100, -100][$0] }
                value = v.value
                LaunchedEffect(step.value) { _ in
                    if step.value == 1 { await state.seekTo(0.5, targetState: 1) }
                    if step.value == 2 { await state.seekTo(0, targetState: 2) }
                }
            }
            t.mainClock.autoAdvance = false
            step.value = 1
            t.mainClock.advanceTimeBy(64)
            XCTAssertEqual(value, 50, accuracy: 0.5)
            step.value = 2
            t.mainClock.advanceTimeBy(48)
            XCTAssertGreaterThan(value, 45)                 // not back at 0: the cut off segment runs on to 100
            #if os(Android) || os(Linux)
            XCTAssertEqual(state.currentState, 1)           // Compose's updateTarget: the segment starts at the old target
            #else
            XCTAssertEqual(state.currentState, 0)
            #endif
            t.mainClock.advanceTimeBy(1000)
            XCTAssertEqual(value, 100, accuracy: 1)
        }
    }

    func testAFloatAnimationSpecRunsInATransition() throws {
        let on = mutableStateOf(false)
        var value: Float = 0
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                let v = updateTransition(on.value).animateFloat(transitionSpec: { _ in .of(FloatTweenSpec(duration: 1000, easing: .linear)) }) { $0 ? 100 : 0 }
                value = v.value
            }
            t.mainClock.autoAdvance = false
            on.value = true
            t.mainClock.advanceTimeBy(528)
            XCTAssertEqual(value, 50, accuracy: 4)
            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            XCTAssertEqual(value, 100)
        }
    }

    func testScrollingALazyListIsNotAnimatedByAnimateBounds() throws {
        var list: LazyListState?
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                let state = rememberLazyListState()
                list = state
                LookaheadScope { scope in
                    LazyColumn(Modifier.size(300, 300), state: state) { items in
                        items.items(count: 30) { i in Box(Modifier.animateBounds(scope).size(300, 50).testTag("row\(i)")) {} }
                    }
                }
            }
            try t.waitForIdle()
            let before = try rect(t, "row3").minY
            t.mainClock.autoAdvance = false
            list?.scrollBy(40)
            t.mainClock.advanceTimeBy(32)
            XCTAssertEqual(try rect(t, "row3").minY, before - 40, accuracy: 0.5)
        }
    }
}
