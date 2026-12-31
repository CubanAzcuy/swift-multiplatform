import XCTest
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// Compose 1.13.1's ui-test input: the injection scopes beside touch.
@MainActor
final class CompareUiTestInputTests: XCTestCase {
    private func run(_ content: @escaping () -> Void, _ check: (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent { content() }
            try check(t)
        }
    }

    // InputDispatcher: what is not down cannot move or lift.
    func testAPointerThatIsNotDownFails() throws {
        try run({ Box(Modifier.size(50, 50).testTag("b")) {} }) { t in
            let b = t.onNodeWithTag("b")
            XCTAssertThrowsError(try b.performTouchInput { $0.up() })
            XCTAssertThrowsError(try b.performTouchInput { $0.moveTo(.zero) })
            XCTAssertThrowsError(try b.performTouchInput { $0.cancel() })
            XCTAssertThrowsError(try b.performMouseInput { $0.release() })
            XCTAssertThrowsError(try b.performKeyInput { $0.keyUp(.A) })
            try b.performTouchInput { $0.down(.zero) }
            XCTAssertThrowsError(try b.performTouchInput { $0.down(.zero) })
            let before = t.mainClock.currentTime
            try b.performTouchInput { $0.cancel(delayMillis: 40) }
            XCTAssertEqual(t.mainClock.currentTime - before, 40)
        }
    }

    func testAMouseClicksHoversAndScrolls() throws {
        var clicks = 0, types: [PointerEventType] = [], secondary = false
        let state = LazyListState()
        try run({
            Column {
                Box(Modifier.size(100, 50).testTag("b").clickable { clicks += 1 }.pointerInput(1) { s in
                    try await s.awaitPointerEventScope { a in
                        while true {
                            let e = try await a.awaitPointerEvent()
                            types.append(e.type)
                            if e.buttons.isSecondaryPressed { secondary = true }
                        }
                    }
                }) {}
                LazyColumn(Modifier.size(100, 200).testTag("list"), state: state) { s in s.items(count: 50) { i in Text("Item \(i)", modifier: Modifier.height(40)) } }
            }
        }) { t in
            let b = t.onNodeWithTag("b")
            try b.performMouseInput { $0.moveTo($0.center) }
            XCTAssertEqual(types, [.enter])
            try b.performMouseInput { $0.click() }
            try t.waitForIdle()
            XCTAssertEqual(clicks, 1)
            try b.performMouseInput { $0.rightClick() }
            try t.waitForIdle()
            XCTAssertTrue(secondary)
            XCTAssertEqual(clicks, 1, "a right click is not a click")
            types = []
            try b.performMouseInput { $0.exit() }
            XCTAssertEqual(types, [.exit])
            try t.onNodeWithTag("list").performMouseInput { $0.moveTo($0.center); $0.scroll(2) }
            try t.waitForIdle()
            XCTAssertEqual(state.firstVisibleItemIndex, 3)
            try t.onNodeWithTag("list").performMouseInput { $0.scroll(-2) }
            try t.waitForIdle()
            XCTAssertEqual(state.firstVisibleItemIndex, 0)
        }
    }

    func testATrackpadClicks() throws {
        var clicks = 0
        try run({ Box(Modifier.size(100, 50).testTag("b").clickable { clicks += 1 }) {} }) { t in
            try t.onNodeWithTag("b").performTrackpadInput { $0.click() }
            try t.waitForIdle()
            XCTAssertEqual(clicks, 1)
        }
    }

    // TrackpadInjectionScope: pan and scale are pointer events; an unconsumed swipe scrolls.
    func testATrackpadSwipesAndPinches() throws {
        var types: [PointerEventType] = [], pan = CGPoint.zero, scale: CGFloat = 1
        let state = LazyListState()
        try run({
            Column {
                Box(Modifier.size(100, 100).testTag("b").pointerInput(1) { s in
                    try await s.awaitPointerEventScope { a in
                        while true {
                            let e = try await a.awaitPointerEvent()
                            types.append(e.type)
                            for c in e.changes { pan.x += c.panOffset.x; pan.y += c.panOffset.y; scale *= c.scaleFactor }
                        }
                    }
                }) {}
                LazyColumn(Modifier.size(100, 200).testTag("list"), state: state) { s in s.items(count: 50) { i in Text("Item \(i)", modifier: Modifier.height(40)) } }
            }
        }) { t in
            let b = t.onNodeWithTag("b")
            try b.performTrackpadInput { $0.pan(CGPoint(x: 10, y: -20)) }
            XCTAssertEqual(types.filter { $0 != .enter && $0 != .exit }, [.panStart, .panMove, .panEnd])
            XCTAssertEqual(pan, CGPoint(x: -10, y: 20), "panOffset goes against the fingers, as on Android")
            types = []
            try b.performTrackpadInput { $0.scale(2) }
            XCTAssertEqual(types.filter { $0 != .enter && $0 != .exit }, [.scaleStart, .scaleChange, .scaleEnd])
            XCTAssertEqual(scale, 2)
            XCTAssertThrowsError(try b.performTrackpadInput { $0.panMoveBy(.zero) })
            XCTAssertThrowsError(try b.performTrackpadInput { $0.scaleEnd() })
            try t.onNodeWithTag("list").performTrackpadInput {
                $0.moveTo($0.center); $0.panStart(); $0.panMoveBy(CGPoint(x: 0, y: -60)); $0.advanceEventTime(100); $0.panMoveBy(CGPoint(x: 0, y: -60))
                $0.advanceEventTime(100); $0.panMoveBy(.zero); $0.panEnd()
            }
            try t.waitForIdle()
            XCTAssertEqual(state.firstVisibleItemIndex, 3)
        }
    }

    // TouchInjectionScope.moveWithHistory: the points of one event.
    func testAMoveCarriesItsHistory() throws {
        var history: [CGPoint] = [], last = CGPoint.zero
        try run({
            Box(Modifier.size(100, 100).testTag("b").pointerInput(1) { s in
                try await s.awaitPointerEventScope { a in
                    while true {
                        let e = try await a.awaitPointerEvent()
                        if e.type == .move, let c = e.changes.first { history = c.historical.map(\.position); last = c.position }
                    }
                }
            }) {}
        }) { t in
            let b = t.onNodeWithTag("b")
            try b.performTouchInput {
                $0.down(CGPoint(x: 10, y: 10))
                $0.updatePointerTo(CGPoint(x: 30, y: 30))
                $0.moveWithHistory(relativeHistoricalTimes: [-8, -4], historicalCoordinates: [CGPoint(x: 15, y: 15), CGPoint(x: 20, y: 20)])
                $0.up()
            }
            XCTAssertEqual(history, [CGPoint(x: 15, y: 15), CGPoint(x: 20, y: 20)])
            XCTAssertEqual(last, CGPoint(x: 30, y: 30))
            XCTAssertThrowsError(try b.performTouchInput { $0.down(.zero); $0.moveWithHistory(relativeHistoricalTimes: [4], historicalCoordinates: [.zero]) })
        }
    }

    func testKeysReachTheFocusAndTheTextField() throws {
        let state = TextFieldState(initialText: "")
        var keys: [Key] = [], shortcut = 0
        try run({
            Column {
                BasicTextField(state: state, modifier: Modifier.testTag("f").onPreviewKeyEvent { e in
                    if e.type == .keyDown { keys.append(e.key) }
                    return false
                })
                Box(Modifier.size(10, 10).keyboardShortcut("s") { shortcut += 1 }) {}
            }
        }) { t in
            let f = t.onNodeWithTag("f")
            try f.requestFocus()
            try f.performKeyInput { k in
                k.pressKey(.H)
                k.withKeyDown(.ShiftLeft) { XCTAssertTrue(k.isShiftDown); k.pressKey(.I) }
                k.pressKey(.X)
                k.pressKey(.Backspace)
            }
            try t.waitForIdle()
            XCTAssertEqual(state.text, "hI")
            XCTAssertEqual(keys, [.H, .ShiftLeft, .I, .X, .Backspace])
            try f.performKeyInput { k in k.withKeyDown(.MetaLeft) { k.pressKey(.S) } }
            XCTAssertEqual(shortcut, 1)
            XCTAssertEqual(state.text, "hI")
            XCTAssertTrue(try f.performKeyPress(KeyEvent(key: .A, type: .keyDown, characters: "a")))
            try t.waitForIdle()
            XCTAssertEqual(state.text, "hIa")
        }
    }

    func testRotaryAndMultiModal() throws {
        var turned: Float = 0, clicks = 0
        let focus = FocusRequester()
        try run({
            Box(Modifier.size(100, 100).testTag("r").onRotaryScrollEvent { e in turned += e.verticalScrollPixels; return true }
                .focusRequester(focus).focusable()) {
                Box(Modifier.size(40, 40).clickable { clicks += 1 }) {}
            }
        }) { t in
            try t.runOnIdle { _ = focus.requestFocus() }
            try t.onNodeWithTag("r").performRotaryScrollInput { $0.rotateToScrollVertically(25) }
            XCTAssertEqual(turned, 25)
            try t.onNodeWithTag("r").performMultiModalInput { m in
                m.rotary { $0.rotateToScrollVertically(5) }
                m.touch { $0.click(CGPoint(x: 10, y: 10)) }
                m.mouse { $0.click(CGPoint(x: 10, y: 10)) }
            }
            try t.waitForIdle()
            XCTAssertEqual(turned, 30)
            XCTAssertEqual(clicks, 2)
        }
    }

    // AndroidIndirectPointerEvent.android.kt's LazyHistoricalChangeList: the samples that came with one event.
    func testATouchPadsEarlierSamplesAreItsChangesHistory() {
        var c = IndirectPointerConverter()
        _ = c.convert(0, changed: 0, fingers: [(0, CGPoint(x: 1, y: 1), 1)], uptime: 10, axis: .x)
        let e = c.convert(2, changed: -1, fingers: [(0, CGPoint(x: 9, y: 1), 1)], uptime: 26, axis: .x,
                          history: [(18, [CGPoint(x: 5, y: 1)])])
        XCTAssertEqual(e?.changes.first?.historical.map(\.uptimeMillis), [18])
        XCTAssertEqual(e?.changes.first?.historical.map(\.position), [CGPoint(x: 5, y: 1)])
    }

    // IndirectPointerInjectionScope.kt, Actions.kt's sendIndirectPointerInput
    func testAClickOnATouchPadReachesWhatHasTheFocus() throws {
        var clicks = 0
        let focus = FocusRequester()
        try run({
            Box(Modifier.size(100, 50).testTag("b").focusRequester(focus).then(TouchPadElement { clicks += 1 }).focusable()) {}
        }) { t in
            // (On Apple `clickable` does not listen to touch pads: there are none.)
            XCTAssertThrowsError(try t.sendIndirectPointerInput(.x, inputDeviceSize: CGSize(width: 100, height: 100)) { $0.click() })
            XCTAssertTrue(try t.runOnIdle { focus.requestFocus() }, "\(InputModeManager.shared.current)")
            try t.sendIndirectPointerInput(.x, inputDeviceSize: CGSize(width: 100, height: 100)) { $0.click() }
            try t.waitForIdle()
            XCTAssertEqual(clicks, 1)
            XCTAssertThrowsError(try t.onNodeWithTag("b").performMultiModalInput {
                $0.indirectPointer(.x, inputDeviceSize: CGSize(width: 100, height: 100)) { $0.up() }
            })
        }
    }

    // SemanticsNodeInteraction.kt's assertIsDeactivated
    func testAnItemThatLeftIsDeactivated() throws {
        let count = mutableStateOf(4)
        try run({
            LazyColumn(Modifier.size(200, 300)) { s in
                s.items((0..<count.value).map { $0 }) { i in Box(Modifier.size(200, 50).testTag("item \(i)")) {} }
            }
        }) { t in
            XCTAssertThrowsError(try t.onNodeWithTag("item 2").assertIsDeactivated(), "it is shown")
            _ = try t.runOnIdle { count.value = 1 }
            try t.waitForIdle()
            try t.onNodeWithTag("item 2").assertDoesNotExist()
            try t.onNodeWithTag("item 2").assertIsDeactivated()
        }
    }

    // CompositionContext.kt: subcompositions go on from the key hash
    func testKeyHashesInSubcompositionsTellThePlacesApart() throws {
        var boxes: [Int: Int] = [:], items: [Int: Int] = [:]
        try run({
            Column {
                for n in 0..<2 {
                    key(n) { BoxWithConstraints { _ in boxes[n] = Composer.current!.currentCompositeKeyHash } }
                }
                LazyColumn(Modifier.size(200, 100)) { s in
                    s.items([0, 1]) { i in items[i] = Composer.current!.currentCompositeKeyHash; Box(Modifier.size(10, 10)) {} }
                }
            }
        }) { _ in
            XCTAssertEqual(boxes.count, 2)
            XCTAssertNotEqual(boxes[0], boxes[1])
            XCTAssertNotEqual(items[0], items[1])
        }
    }

    // ComposeUiTest.kt, DeviceConfigurationOverride.android.kt
    func testAnEnvironmentRunsATestOnceAndAConfigurationCanBeOverridden() throws {
        let environment = ComposeUiTestEnvironment(size: CGSize(width: 300, height: 400))
        var seen = (uiMode: 0, keyboard: 0)
        let ran: Int = try environment.runTest { t in
            try t.setContent {
                DeviceConfigurationOverride.UiMode(4).then(.Keyboard(2)).Override {
                    seen = (LocalConfiguration.current.uiMode, LocalConfiguration.current.keyboard)
                }
            }
            XCTAssertEqual(t.mainClock.currentTime, 0)
            return 7
        }
        XCTAssertEqual(ran, 7)
        #if os(Android)
        // DeviceConfigurationOverride.android.kt, UiMode: only the type bits change, the night bits (16, not night) stay.
        XCTAssertEqual([seen.uiMode, seen.keyboard], [16 | 4, 2])
        #else
        XCTAssertEqual([seen.uiMode, seen.keyboard], [4, 2])
        #endif
        XCTAssertThrowsError(try environment.runTest { _ in })
    }
}

/// Compose 1.13.1's DeviceConfigurationOverride.
@MainActor
final class CompareUiTestOverrideTests: XCTestCase {
#if canImport(UIKit)
    func testOverrides() throws {
        var direction = LayoutDirection.ltr, night = false, scale: CGFloat = 1, round = false, top: CGFloat = 0, width: CGFloat = 0
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                DeviceConfigurationOverride.LayoutDirection(.rtl).then(.DarkMode(true)).then(.FontScale(2)).then(.RoundScreen(true))
                    .then(.WindowInsets(WindowInsets(top: 33))).Override {
                        direction = LocalLayoutDirection.current
                        night = LocalConfiguration.current.isNightMode
                        scale = LocalDensity.current.fontScale
                        round = LocalConfiguration.current.isScreenRound
                        top = WindowInsets.safeDrawing.top
                    }
                DeviceConfigurationOverride.WindowSize(CGSize(width: 600, height: 800)).Override {
                    width = LocalWindowInfo.current.containerSize.width
                    Box(Modifier.fillMaxSize().testTag("forced")) {}
                }
            }
            XCTAssertEqual(direction, .rtl)
            XCTAssertTrue(night && round)
            XCTAssertEqual(scale, 2)
            XCTAssertEqual(top, 33)
            XCTAssertEqual(width, 600)
            try t.onNodeWithTag("forced").assertIsDisplayed().assertWidthIsEqualTo(600).assertHeightIsEqualTo(800)
        }
    }
#endif

    func testTheContentSeesTheInsetsItIsGiven() throws {
        var bars = WindowInsets.zero, status = WindowInsets.zero, ime = WindowInsets.zero, drawing = WindowInsets.zero
        try runComposeUiTest { t in
            try t.setContent {
                DeviceConfigurationOverride.WindowInsets(WindowInsets(left: 4, top: 33, right: 0, bottom: 20), imeHeight: 300).Override {
                    bars = WindowInsets.systemBars; status = WindowInsets.statusBars; ime = WindowInsets.ime; drawing = WindowInsets.safeDrawing
                }
            }
            try t.waitForIdle()
            XCTAssertEqual([bars.left, bars.top, bars.bottom], [4, 33, 20])
            XCTAssertEqual([status.top, status.bottom], [33, 0])
            XCTAssertEqual(ime.bottom, 300)
            XCTAssertEqual([drawing.top, drawing.bottom], [33, 300])
        }
    }
}

/// Compose 1.13.1's test configuration, suspending body and frame clock.
@MainActor
final class CompareUiTestConfigTests: XCTestCase {
    private final class Handler: TestFailureHandler {
        var context: FailureContext?
        func onTestFailed(_ context: FailureContext) throws { self.context = context }
    }

#if canImport(UIKit)
    func testAFailureKeepsAPictureAndTheHierarchy() throws {
        let handler = Handler()
        let config = ComposeUiTestConfig(failurePolicy: TestFailurePolicy(screenshotCaptureMode: .Enabled, uiHierarchyCaptureMode: .Enabled,
                                                                           failureHandlers: [handler]))
        XCTAssertThrowsError(try runComposeUiTest(config, size: CGSize(width: 100, height: 100)) { t in
            try t.setContent { Text("here") }
            try t.onNodeWithText("not here").assertExists()
        })
        let artifacts = try XCTUnwrap(handler.context?.artifacts)
        XCTAssertEqual(artifacts.map(\.type), [.screenshot, .uiHierarchy])
        XCTAssertTrue(try String(contentsOf: artifacts[1].url, encoding: .utf8).contains("here"))
    }
#endif

    func testASuspendingBody() async throws {
        let shown = mutableStateOf(0)
        try await runSuspendingComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            try t.setContent {
                let v = animateFloatAsState(Float(shown.value), animationSpec: .tween(durationMillis: 100))
                Text("\(Int(v))", modifier: Modifier.testTag("v"))
            }
            shown.value = 5
            try await t.awaitIdle()
            try t.onNodeWithTag("v").assertTextEquals("5")
        }
    }

    func testAFrameClockOfItsOwn() async {
        let clock = TestMonotonicFrameClock()
        let times = await clock.run { () -> [Int64] in [await withFrameNanos(), await withFrameNanos()] }
        XCTAssertEqual(times, [16_000_000, 32_000_000])
    }
}

/// Compose 1.13.1's finders, matchers and tree dump.
@MainActor
final class CompareUiTestSemanticsTests: XCTestCase {
    func testKeysListsAndTheDump() throws {
        var clicked = 0
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                Column(Modifier.testTag("c").semantics(mergeDescendants: true) { _ in }) {
                    Box(Modifier.size(10, 10).semantics { $0.contentDescription = "a, b" }) {}
                    Box(Modifier.size(10, 10).semantics { $0.contentDescription = "c" }) {}
                }
                Box(Modifier.size(20, 20).testTag("k").clickable { clicked += 1 }) {}
            }
            let c = t.onNodeWithTag("c")
            try c.assertContentDescriptionEquals("c", "a, b")
            XCTAssertThrowsError(try c.assertContentDescriptionEquals("a", "b", "c"))
            try c.assert(keyIsDefined(SemanticsProperties.ContentDescription)).assert(keyNotDefined(SemanticsActions.OnClick))
            try t.onNodeWithTag("k").performSemanticsAction(SemanticsActions.OnClick)
            XCTAssertEqual(clicked, 1)
            let dump = try t.onRoot().printToString()
            XCTAssertTrue(dump.contains("ContentDescription = '[a, b, c]'"), dump)
            XCTAssertTrue(dump.contains("Tag: 'k'"), dump)
            XCTAssertTrue(dump.contains("Actions = [OnClick"), dump)
        }
    }

    // ComposeRootRegistry: a second view on screen is searched too.
#if canImport(UIKit)
    func testAnotherViewOnScreen() throws {
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent { Text("one") }
            let other = try XCTUnwrap(ComposeView(frame: CGRect(x: 0, y: 0, width: 100, height: 100), content: { Text("two") }))
            let window = UIWindow(frame: CGRect(x: -10_000, y: 0, width: 100, height: 100))
            window.addSubview(other)
            defer { other.disposeComposition(); other.removeFromSuperview() }
            try t.onNodeWithText("two").assertExists()
            try t.onAllNodes(isRoot()).assertCountEquals(2)
        }
    }
#endif
}

@MainActor
final class CompareUiTestTraceTests: XCTestCase {
    func testTraceReturnsWhatTheBlockDoes() {
        XCTAssertEqual(trace("section") { 3 }, 3)
        traceValue("counter", 1)
    }
}

/// Actions and assertions of ui-test that came later.
@MainActor
final class CompareUiTestActionTests: XCTestCase {
    func testLinksCustomActionsAndNoImplicitWait() throws {
        var opened = 0, ran = 0
        let word = mutableStateOf("old")
        let text = AnnotatedString("go here now", linkAnnotations: [.init(LinkAnnotation.Clickable("here", linkInteractionListener: { _ in opened += 1 }), start: 3, end: 7)])
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                Column {
                    BasicText(text, modifier: Modifier.testTag("t"))
                    Text(word.value)
                    Box(Modifier.size(100, 40).testTag("a").semantics { $0.customActions = [CustomAccessibilityAction(label: "Delete") { ran += 1; return true }] }) {}
                }
            }
            let n = t.onNodeWithTag("t")
            let bounds = try XCTUnwrap(n.getFirstLinkBounds())
            XCTAssertGreaterThan(bounds.minX, 0)
            XCTAssertGreaterThan(bounds.width, 0)
            try n.performFirstLinkClick()
            XCTAssertEqual(opened, 1)
            XCTAssertThrowsError(try n.performFirstLinkClick { $0.start == 0 })
            XCTAssertNotNil(try n.getAlignmentLinePosition(FirstBaseline))
            try t.onNodeWithTag("a").performCustomAccessibilityActionWithLabelMatching { $0.hasPrefix("Del") }
            XCTAssertEqual(ran, 1)
            try t.runWithoutImplicitWait { _ = try t.onNodeWithTag("a").assertExists() }
            XCTAssertFalse(t.hasPendingWork())
            // A change nothing has waited for yet: the finder sees the tree as it is, and with the wait the new one.
            word.value = "new"
            try t.runWithoutImplicitWait { _ = try t.onNodeWithText("old").assertExists() }
            try t.onNodeWithText("new").assertExists()
        }
    }
}

private final class TouchPadNode: ModifierNode, IndirectPointerInputModifierNode {
    var onUp: () -> Void = {}
    func onIndirectPointerEvent(_ event: IndirectPointerEvent, pass: PointerEventPass) {
        if pass == .main, event.changes.allSatisfy(\.changedToUp) { onUp() }
    }
    func onCancelIndirectPointerInput() {}
}
private struct TouchPadElement: ModifierNodeElement {
    let onUp: () -> Void
    static func == (a: Self, b: Self) -> Bool { true }
    func create() -> TouchPadNode { let n = TouchPadNode(); n.onUp = onUp; return n }
    func update(_ node: TouchPadNode) {}
}
