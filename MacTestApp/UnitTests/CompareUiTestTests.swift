import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// What the file by file comparison with Compose 1.13.1 found in androidx.compose.ui.test, and in indication, hover and focus.
@MainActor
final class CompareUiTestTests: XCTestCase {
    private func run(_ content: @escaping () -> Void, _ check: (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent { content() }
            try check(t)
        }
    }

    // InfiniteAnimationPolicy: animations that never end stand still while the clock runs by itself.
    func testAnInfiniteAnimationDoesNotKeepATestBusy() throws {
        try run({
            let v = rememberInfiniteTransition().animateFloat(initialValue: 0, targetValue: 1, animationSpec: infiniteRepeatable(.tween(durationMillis: 100)))
            Text("\(v.value)", modifier: Modifier.testTag("v"))
            LaunchedEffect(1) { _ in while !Task.isCancelled { _ = await withInfiniteAnimationFrameNanos() } }
        }) { t in XCTAssertNoThrow(try t.onNodeWithTag("v").assertTextEquals("0.0")) }
        do { try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                let v = rememberInfiniteTransition().animateFloat(initialValue: 0, targetValue: 1, animationSpec: infiniteRepeatable(.tween(durationMillis: 100)))
                Box(Modifier.size(10 + CGFloat(v.value) * 10).testTag("v")) {}
            }
            t.mainClock.advanceTimeBy(48)
            XCTAssertGreaterThan(try t.onNodeWithTag("v").getUnclippedBoundsInRoot().width, 10)
        } } catch { XCTFail("second: \(error)") }
    }

    func testAStepFromNoNodeFails() throws {
        try run({ Column { Text("a"); Text("b") } }) { t in
            XCTAssertThrowsError(try t.onNodeWithTag("none").onChildren().assertCountEquals(0))
            XCTAssertThrowsError(try t.onNodeWithTag("none").onChild().assertDoesNotExist())
            XCTAssertThrowsError(try t.onNode(hasText("a") || hasText("b")).onParent().assertDoesNotExist())
            XCTAssertThrowsError(try t.onNode(hasText("a") || hasText("b")).assertIsNotDisplayed())
            try t.onNodeWithText("a").onChildren().assertCountEquals(0)
        }
    }

    // The set of texts, in any order.
    func testTextsInAnyOrder() throws {
        try run({ Column(Modifier.testTag("c").semantics(mergeDescendants: true) { _ in }) { Text("a"); Text("b") } }) { t in
            try t.onNodeWithTag("c").assertTextEquals("b", "a")
            try t.onNode(hasTextExactly("b", "a")).assertExists()
            XCTAssertThrowsError(try t.onNodeWithTag("c").assertTextEquals("a"))
        }
    }

    func testSizesOfWhatIsCutOff() throws {
        try run({
            Box(Modifier.size(100, 100).clip(.rectangle)) { Box(Modifier.offset(x: 60, y: 0).size(80, 20).testTag("b")) {} }
            Box(Modifier.size(20, 20).clickable {}.testTag("small")) {}
        }) { t in
            try t.onNodeWithTag("b").assertWidthIsEqualTo(80).assertLeftPositionInRootIsEqualTo(60)
            try t.onNodeWithTag("small").assertWidthIsEqualTo(20).assertTouchWidthIsEqualTo(ViewConfiguration().minimumTouchTargetSize.width)
        }
    }

    func testPerformScrollToNode() throws {
        let state = LazyListState()
        try run({
            Column {
                Text("Item 90 outside")
                LazyRow(Modifier.fillMaxWidth().height(50).testTag("row"), state: state) { s in s.items(count: 100) { i in Text("Item \(i)", modifier: Modifier.width(60)) } }
            }
        }) { t in
            let row = t.onNodeWithTag("row")
            try row.performScrollToNode(hasText("Item 80")); try t.onNodeWithText("Item 80").assertIsDisplayed()
            try row.performScrollToNode(hasText("Item 3")); try t.onNodeWithText("Item 3").assertIsDisplayed()
            XCTAssertThrowsError(try row.performScrollToNode(hasText("Item 90 outside")), "only what is in the list")
            XCTAssertThrowsError(try t.onNodeWithText("Item 90 outside").performScrollTo(), "nothing scrolls it")
        }
    }

    func testTextGoesWhereTheCaretIs() throws {
        let state = TextFieldState(initialText: "hello"); var done = 0
        try run({
            BasicTextField(state: state, modifier: Modifier.testTag("f"), keyboardOptions: KeyboardOptions(imeAction: .done), onKeyboardAction: { _ in done += 1 })
            BasicTextField(state: TextFieldState(initialText: "off"), modifier: Modifier.testTag("off"), enabled: false)
        }) { t in
            let f = t.onNodeWithTag("f")
            try f.performTextInputSelection(0, 2); try f.performTextInput("J")
            XCTAssertEqual(state.text, "Jllo"); XCTAssertEqual(state.selection, TextRange(1, 1))
            try f.performTextInput("e"); XCTAssertEqual(state.text, "Jello")
            try f.performImeAction(); XCTAssertEqual(done, 1)
            XCTAssertThrowsError(try t.onNodeWithTag("off").performTextInput("x"))
        }
    }

    func testSwipes() throws {
        var times: [Int64] = [], speeds: [CGFloat] = [], end = CGPoint.zero
        try run({
            Box(Modifier.size(300, 300).pointerInput(1) { scope in
                try await scope.awaitEachGesture { s in
                    let down = try await s.awaitFirstDown(), tracker = VelocityTracker()
                    tracker.addPosition(timeMillis: Double(down.uptimeMillis), position: down.position)
                    while true {
                        let c = try await s.awaitPointerEvent().changes[0]
                        if !c.pressed { times.append(c.uptimeMillis - down.uptimeMillis); speeds.append(tracker.calculateVelocity().x); break }
                        tracker.addPosition(timeMillis: Double(c.uptimeMillis), position: c.position); end = c.position
                    }
                }
            }.testTag("b")) {}
        }) { t in
            try t.onNodeWithTag("b").performTouchInput { p in
                p.swipe(start: CGPoint(x: 10, y: 10), end: CGPoint(x: 210, y: 10)); XCTAssertEqual(end, CGPoint(x: 210, y: 10))
                p.swipeWithVelocity(start: CGPoint(x: 10, y: 10), end: CGPoint(x: 210, y: 10), endVelocity: 500)
                p.swipeWithVelocity(start: CGPoint(x: 10, y: 10), end: CGPoint(x: 210, y: 10), endVelocity: 3000)
            }
            XCTAssertEqual(times[0], 200)
            XCTAssertEqual(speeds[1], 500, accuracy: 100); XCTAssertEqual(speeds[2], 3000, accuracy: 600)
        }
    }

    // IndicationModifierElement.update: a new source or indication gets a new node.
    func testANewIndication() throws {
        final class Node: IndicationNode { let name: String; init(_ n: String, _ s: InteractionSource) { name = n; super.init(source: s) }
            override func onAttach() { super.onAttach(); Self.log.append("+" + name) }
            override func onDetach() { super.onDetach(); Self.log.append("-" + name) }
            static var log: [String] = [] }
        struct Named: Indication { let name: String; func create(_ s: InteractionSource) -> IndicationNode { Node(name, s) }; var indicationKey: AnyHashable { name } }
        let name = mutableStateOf("a"), source = MutableInteractionSource(); Node.log = []
        try run({ Box(Modifier.size(50, 50).indication(source, Named(name: name.value))) {} }) { t in
            name.value = "b"; try t.waitForIdle()
            XCTAssertEqual(Node.log, ["+a", "-a", "+b"])
        }
    }

    // FocusableNode: the old source hears that the focus is gone, the new one that it is there.
    func testFocusMovesToANewSource() throws {
        let one = MutableInteractionSource(), two = MutableInteractionSource(), second = mutableStateOf(false), there = mutableStateOf(true)
        try run({ if there.value { Box(Modifier.size(50, 50).focusable(interactionSource: second.value ? two : one).testTag("b")) {} } }) { t in
            try t.onNodeWithTag("b").requestFocus(); try t.waitForIdle(); XCTAssertTrue(one.focusedState.value)
            second.value = true; try t.waitForIdle()
            XCTAssertFalse(one.focusedState.value); XCTAssertTrue(two.focusedState.value)
            there.value = false; try t.waitForIdle(); XCTAssertFalse(two.focusedState.value)
        }
    }
}
