import XCTest
@testable import SwiftMultiplatform

/// What the file by file comparison with Compose 1.13.1 found in ui: each of these failed before.
@MainActor
final class CompareUiTests: XCTestCase {
    private func run(_ content: @escaping () -> Void, _ check: (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent { Box(Modifier.empty.fillMaxSize()) { content() } }
            try check(t)
        }
    }

    // FocusTargetNode.fetchFocusProperties: up to the next target only.
    func testAGroupsOwnPropertiesDontReachWhatIsInside() throws {
        let r = FocusRequester(), blocked = FocusRequester(); var inside = false, off = false
        try run({
            Column(Modifier.empty.focusGroup()) {
                Box(Modifier.empty.focusRequester(r).onFocusChanged { inside = $0.isFocused }.focusable().size(40, 40)) {}
            }
            Column(Modifier.empty.focusProperties { $0.canFocus = false }) {
                Box(Modifier.empty.focusRequester(blocked).onFocusChanged { off = $0.isFocused }.focusTarget().size(40, 40)) {}
            }
        }) { t in
            r.requestFocus(); try t.waitForIdle(); XCTAssertTrue(inside)
            blocked.requestFocus(); try t.waitForIdle(); XCTAssertFalse(off, "nothing in between: they are its own")
        }
    }

    // BoxWithConstraints: new constraints from the layout phase alone.
    func testContentFollowsConstraintsThatChangeInLayout() throws {
        let width = mutableStateOf(CGFloat(100)); var seen: [CGFloat] = []
        try run({
            Box(Modifier.empty.layout { m, _ in
                let p = m.measure(.fixed(width: width.value, height: 50))
                return layout(p.width, p.height) { _ in p.place(x: 0, y: 0) }
            }) { BoxWithConstraints { c in Text("\(Int(c.maxW))"); seen.append(c.maxW) } }
        }) { t in
            XCTAssertEqual(seen.last, 100)
            let before = seen.count
            width.value = 200; try t.waitForIdle()
            XCTAssertEqual(seen.last, 200)
            try t.onNodeWithText("200").assertExists()
            XCTAssertLessThanOrEqual(seen.count, before + 2, "not composed over and over")
        }
    }

    // NestedScrollNode.onPostScroll: consumed + selfConsumed goes up.
    func testParentsHearWhatInnerOnesConsumedAfterTheScroll() throws {
        final class Taking: NestedScrollConnection {
            let take: CGFloat; var consumed: [CGFloat] = [], available: [CGFloat] = []
            init(_ t: CGFloat) { take = t }
            func onPostScroll(consumed c: CGPoint, available a: CGPoint, source: NestedScrollSource) -> CGPoint {
                consumed.append(c.y); available.append(a.y); return CGPoint(x: 0, y: take)
            }
        }
        let outer = Taking(0), inner = Taking(3), d = NestedScrollDispatcher()
        try run({
            Box(Modifier.empty.nestedScroll(outer)) { Box(Modifier.empty.nestedScroll(inner)) { Box(Modifier.empty.nestedScroll(Taking(0), dispatcher: d).size(20, 20)) {} } }
        }) { _ in
            _ = d.dispatchPostScroll(consumed: CGPoint(x: 0, y: 5), available: CGPoint(x: 0, y: 10), source: .userInput)
            XCTAssertEqual(inner.consumed, [5]); XCTAssertEqual(inner.available, [10])
            XCTAssertEqual(outer.consumed, [8]); XCTAssertEqual(outer.available, [7])
        }
    }

    // MeasurePolicy's default intrinsics ask the children for theirs.
    func testALayoutsNarrowestWidthIsNotItsWidest() throws {
        var narrow = CGFloat(0), wide = CGFloat(0)
        func one(_ width: IntrinsicSize, _ out: @escaping (CGFloat) -> Void) {
            Box(Modifier.empty.width(width).onSizeChanged { out($0.width) }) {
                Layout(content: { Text("Hello wonderful") }) { (s: MeasureScope, m: [Measurable], c: Constraints) in
                    let p = m[0].measure(c)
                    return s.layout(p.width, p.height) { _ in p.place(x: 0, y: 0) }
                }
            }
        }
        try run({ Column { one(.min) { narrow = $0 }; one(.max) { wide = $0 } } }) { _ in
            XCTAssertGreaterThan(narrow, 20); XCTAssertLessThan(narrow, wide - 20)
        }
    }

    // placeWithLayer in Modifier.layout.
    func testALayoutModifiersLayerIsDrawn() throws {
        try run({
            Box(Modifier.empty.testTag("box").size(40, 40).background(.white)) {
                Box(Modifier.empty.layout { m, c in
                    let p = m.measure(c)
                    return layout(p.width, p.height) { _ in p.placeWithLayer(x: 0, y: 0) { $0.alpha = 0 } }
                }.fillMaxSize().background(.black)) {}
            }
        }) { t in
            let image = try t.onNodeWithTag("box").captureToImage()
            var px: [UInt8] = [0, 0, 0, 0]
            let c = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            c.draw(image.cgImage!, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            XCTAssertGreaterThan(px[0], 240)
        }
    }

    // VelocityTracker: a finger that rested for 40 ms before it left throws nothing.
    func testAFingerThatRestsThrowsNothing() throws {
        var speeds: [CGFloat] = []
        try run({
            Box(Modifier.empty.testTag("drag").draggable(rememberDraggableState { _ in }, orientation: .vertical, onDragStopped: { speeds.append($0) }).fillMaxSize()) {}
        }) { t in
            for rest in [Int64(0), 500] {
                try t.onNodeWithTag("drag").performTouchInput { s in
                    s.down(CGPoint(x: 100, y: 50))
                    for i in 1...10 { s.moveTo(CGPoint(x: 100, y: 50 + CGFloat(i) * 20), delayMillis: 16) }
                    if rest > 0 { s.advanceEventTime(rest) }
                    s.up()
                }
                try t.waitForIdle()
            }
            XCTAssertEqual(speeds.count, 2)
            XCTAssertGreaterThan(speeds.first ?? 0, 800); XCTAssertEqual(speeds.last, 0)
        }
    }

    // lastLocalKeyInputNode: key modifiers after the focused target.
    func testKeysReachAModifierAfterTheTarget() throws {
        let r = FocusRequester(); var keys = 0
        try run({
            Box(Modifier.empty.focusRequester(r).focusable().onKeyEvent { _ in keys += 1; return true }.size(40, 40)) {}
        }) { t in
            r.requestFocus(); try t.waitForIdle()
            XCTAssertTrue(try XCTUnwrap(t.view).focusOwner.dispatchKey(KeyEvent(key: .A, type: .keyDown)))
            XCTAssertEqual(keys, 1)
        }
    }

    // MARK: the node chain

    /// The colour in the middle of what `tag` shows: red, green, blue.
    private func colour(_ t: ComposeUiTest, _ tag: String) throws -> [UInt8] {
        let image = try t.onNodeWithTag(tag).captureToImage()
        var px: [UInt8] = [0, 0, 0, 0]
        let c = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.draw(image.cgImage!, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return Array(px[0..<3])
    }

    // ZComparator: the child placed last is in front; a new zIndex alone draws again.
    func testTheOneThatIsPlacedLastIsInFront() throws {
        let front = mutableStateOf(CGFloat(0))
        try run({
            Layout(Modifier.empty.testTag("box"), content: {
                Box(Modifier.empty.size(40, 40).background(Color(1, 0, 0))) {}
                Box(Modifier.empty.size(40, 40).background(Color(0, 0, 1))) {}
            }) { (s: MeasureScope, m: [Measurable], c: Constraints) in
                let a = m[0].measure(c), b = m[1].measure(c)
                return s.layout(40, 40) { _ in b.place(x: 0, y: 0, zIndex: front.value); a.place(x: 0, y: 0) }
            }
        }) { t in
            XCTAssertGreaterThan(try colour(t, "box")[0], 200, "red was placed last")
            front.value = 1; try t.waitForIdle()
            XCTAssertGreaterThan(try colour(t, "box")[2], 200, "blue has the higher zIndex now")
        }
    }

    private final class Paint: ModifierNode, DrawModifierNode, CompositionLocalConsumerModifierNode {
        func draw(_ s: ContentDrawScope) { s.drawRect(currentValueOf(LocalTestInk)); s.drawContent() }
    }
    private final class Delegating: DelegatingNode {
        override init() { super.init(); delegate(Paint()) }
    }
    private struct DelegatingElement: ModifierNodeElement {
        func create() -> Delegating { Delegating() }
        func update(_ n: Delegating) {}
    }
    // DelegatingNode.delegate, and LayoutNode.compositionLocalMap's setter.
    func testADelegateDrawsWithTheLocalOfNow() throws {
        let ink = mutableStateOf(Color(1, 0, 0))
        try run({
            CompositionLocalProvider(LocalTestInk.provides(ink.value)) { Box(Modifier.empty.testTag("box").size(40, 40).then(DelegatingElement())) {} }
        }) { t in
            XCTAssertGreaterThan(try colour(t, "box")[0], 200)
            ink.value = Color(0, 0, 1); try t.waitForIdle()
            XCTAssertGreaterThan(try colour(t, "box")[2], 200); XCTAssertLessThan(try colour(t, "box")[0], 60)
        }
    }

    // MyersDiff: what stands between two changes keeps its node.
    func testANodeBetweenTwoChangesStays() throws {
        let on = mutableStateOf(false), r = FocusRequester(); var focused = false
        try run({
            Box((on.value ? Modifier.empty.testTag("a") : .empty).then(Modifier.empty.focusRequester(r).onFocusChanged { focused = $0.isFocused }.focusable())
                .then(on.value ? Modifier.empty.semantics { $0.contentDescription = "b" } : .empty).size(40, 40)) {}
        }) { t in
            r.requestFocus(); try t.waitForIdle(); XCTAssertTrue(focused)
            on.value = true; try t.waitForIdle(); XCTAssertTrue(focused)
        }
    }
}

private let LocalTestInk = compositionLocalOf { Color.white }

final class CompareUiSizesTests: XCTestCase {
    func testRoundingNeverFails() {
        XCTAssertEqual(CGPoint(x: CGFloat.nan, y: .infinity).round(), IntOffset(0, 2147483647))
        XCTAssertTrue(CGSize.Unspecified.isEmpty())
    }
}

/// Taps, screen readers, callbacks and popups (parts 022 to 025).
@MainActor
final class CompareUiTreeTests: XCTestCase {
    private func run(_ content: @escaping () -> Void, _ check: (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent { Box(Modifier.empty.fillMaxSize()) { content() } }
            try check(t)
        }
    }

    // NodeCoordinator.isInLayer
    func testTheCornerOfACircleTakesNoTaps() throws {
        var taps = 0
        try run({ Box(Modifier.empty.testTag("c").size(100, 100).clip(CircleShape).clickable { taps += 1 }) {} }) { t in
            try t.onNodeWithTag("c").performTouchInput { $0.click(CGPoint(x: 4, y: 4)) }
            XCTAssertEqual(taps, 0)
            try t.onNodeWithTag("c").performTouchInput { $0.click(CGPoint(x: 50, y: 50)) }
            XCTAssertEqual(taps, 1)
        }
    }

    // LayoutNode.calculateSemanticsConfiguration
    func testTheOuterModifiersWordsCount() throws {
        try run({ Box(Modifier.empty.testTag("s").semantics { $0.contentDescription = "a" }.semantics { $0.contentDescription = "b"; $0.stateDescription = "on" }.size(20, 20)) {} }) { t in
            let c = try t.onNodeWithTag("s").fetchSemanticsNode().config
            XCTAssertEqual(c.contentDescription, "a"); XCTAssertEqual(c.stateDescription, "on")
        }
    }

    // SemanticsConfiguration.mergeChild, clearAndSetSemantics
    func testAButtonSaysWhatIsInIt() throws {
        try run({
            Column(Modifier.empty.testTag("b").clickable {}) {
                Text("5", modifier: Modifier.empty.clearAndSetSemantics { $0.contentDescription = "five items" })
                Text("Title", modifier: Modifier.empty.semantics { $0.heading(); $0.customActions = [CustomAccessibilityAction(label: "x") { true }] })
            }
        }) { t in
            let n = try t.onNodeWithTag("b").fetchSemanticsNode()
            XCTAssertEqual(n.config.contentDescription, "five items"); XCTAssertEqual(n.config.text, ["Title"])
            XCTAssertTrue(n.config.isHeading); XCTAssertEqual(n.config.customActions.count, 1); XCTAssertTrue(n.children.isEmpty)
        }
    }

    // OnPositionedDispatcher.dispatchHierarchy, onRemeasured
    func testAParentHearsItsPlaceFirstAndItsSizeLast() throws {
        var log: [String] = []
        try run({
            Box(Modifier.empty.onSizeChanged { _ in log.append("size out") }.onGloballyPositioned { _ in log.append("out") }) {
                Box(Modifier.empty.onSizeChanged { _ in log.append("size in") }.onGloballyPositioned { _ in log.append("in") }.size(10, 10)) {}
            }
        }) { _ in XCTAssertEqual(log, ["size in", "size out", "out", "in"]) }
    }

    // LayoutModifierNodeCoordinator: Placeable.apparentToRealOffset
    func testATooLargeModifierIsCentred() throws {
        var at = CGPoint(x: 9, y: 9)
        try run({
            Box(Modifier.empty.requiredSize(100, 100)) {
                Box(Modifier.empty.layout { m, _ in let p = m.measure(.fixed(width: 200, height: 200)); return layout(200, 200) { _ in p.place(x: 0, y: 0) } }
                    .onGloballyPositioned { at = $0.positionInRoot }) {}
            }
        }) { _ in XCTAssertEqual(at, CGPoint(x: -50, y: -50)) }
    }

    // FocusEventModifierNode.getFocusState
    func testAGroupInBetweenOnlyHasTheFocus() throws {
        var outer = FocusState.inactive, near = FocusState.inactive; let r = FocusRequester()
        try run({
            Box(Modifier.empty.onFocusChanged { outer = $0 }) {
                Box(Modifier.empty.focusGroup()) { Box(Modifier.empty.onFocusChanged { near = $0 }) { Box(Modifier.empty.size(20, 20).focusRequester(r).focusable()) {} } }
            }
        }) { t in
            r.requestFocus(); try t.waitForIdle()
            XCTAssertTrue(outer.hasFocus); XCTAssertFalse(outer.isFocused); XCTAssertTrue(near.isFocused)
        }
    }

    // PopupProperties.focusable
    func testAFocusablePopupKeepsTapsFromWhatIsUnder() throws {
        let focusable = mutableStateOf(true), closes = mutableStateOf(false); var dismissed = 0
        try run({
            Popup(onDismissRequest: { dismissed += 1 }, properties: PopupProperties(focusable: focusable.value, dismissOnClickOutside: closes.value)) { Box(Modifier.empty.size(20, 20)) {} }
        }) { t in
            // The view asks this before it gives a touch to the content.
            let view = try XCTUnwrap(t.view), outside = CGPoint(x: 150, y: 300)
            XCTAssertTrue(view.dismissPopupIfOutside(outside)); XCTAssertEqual(dismissed, 0)
            XCTAssertFalse(view.dismissPopupIfOutside(CGPoint(x: 10, y: 10)))
            focusable.value = false; closes.value = true; try t.waitForIdle()
            XCTAssertFalse(view.dismissPopupIfOutside(outside)); XCTAssertEqual(dismissed, 1)
        }
    }
}
