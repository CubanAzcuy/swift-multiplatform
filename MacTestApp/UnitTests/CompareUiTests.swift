import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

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

    // The field scrolls, and a scroll area is a focus group: it must not come before the field's own target.
    func testATextFieldHearsThatItHasTheFocus() throws {
        let r = FocusRequester(), state = TextFieldState(initialText: ""); var focused = false
        try run({
            BasicTextField(state: state, modifier: Modifier.testTag("field").focusRequester(r).onFocusChanged { focused = $0.isFocused }.fillMaxWidth())
        }) { t in
            r.requestFocus(); try t.waitForIdle()
            XCTAssertTrue(focused, "the field itself, not something in it")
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
#if canImport(UIKit)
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
#endif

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
#if canImport(UIKit)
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
#endif

    // MARK: the node chain

#if canImport(UIKit)
    /// The colour in the middle of what `tag` shows: red, green, blue.
    private func colour(_ t: ComposeUiTest, _ tag: String) throws -> [UInt8] {
        let image = try t.onNodeWithTag(tag).captureToImage()
        var px: [UInt8] = [0, 0, 0, 0]
        let c = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.draw(image.cgImage!, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return Array(px[0..<3])
    }
#elseif os(Android) || os(Linux)
    private func colour(_ t: ComposeUiTest, _ tag: String) throws -> [UInt8] {
        let image = try t.onNodeWithTag(tag).captureToImage()
        var px = [UInt32](repeating: 0, count: 1)
        image.readPixels(&px, startX: image.width / 2, startY: image.height / 2, width: 1, height: 1)
        return [UInt8(truncatingIfNeeded: px[0] >> 16), UInt8(truncatingIfNeeded: px[0] >> 8), UInt8(truncatingIfNeeded: px[0])]
    }
#endif

    // ZComparator: the child placed last is in front; a new zIndex alone draws again.
#if canImport(UIKit)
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
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
    // LayoutNode.zIndex adds up its coordinators': what a layout modifier gives in its own placement counts.
    func testAZIndexFromAModifiersOwnPlacement() throws {
        let front = mutableStateOf(CGFloat(1))
        try run({
            Box(Modifier.empty.testTag("box")) {
                Box(Modifier.empty.layout { m, c in
                    let p = m.measure(c)
                    return layout(p.width, p.height) { _ in p.place(x: 0, y: 0, zIndex: front.value) }
                }.size(40, 40).background(Color(1, 0, 0))) {}
                Box(Modifier.empty.size(40, 40).background(Color(0, 0, 1))) {}
            }
        }) { t in
            XCTAssertGreaterThan(try colour(t, "box")[0], 200, "red is in front by its own modifier")
            front.value = -1; try t.waitForIdle()
            XCTAssertGreaterThan(try colour(t, "box")[2], 200, "and behind again")
        }
    }
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
    // approachLayout places through a coordinator as Modifier.layout does: the zIndex of its placement counts.
    func testAZIndexFromApproachLayoutsPlacement() throws {
        let front = mutableStateOf(CGFloat(1))
        try run({
            LookaheadScope { _ in
                Box(Modifier.empty.testTag("box")) {
                    Box(Modifier.empty.approachLayout(isMeasurementApproachInProgress: { _ in false }) { s, m, c in
                        let p = m.measure(c)
                        return s.layout(p.width, p.height) { _ in p.place(x: 0, y: 0, zIndex: front.value) }
                    }.size(40, 40).background(Color(1, 0, 0))) {}
                    Box(Modifier.empty.size(40, 40).background(Color(0, 0, 1))) {}
                }
            }
        }) { t in
            XCTAssertGreaterThan(try colour(t, "box")[0], 200, "red is in front by its own modifier")
            front.value = -1; try t.waitForIdle()
            XCTAssertGreaterThan(try colour(t, "box")[2], 200, "and behind again")
        }
    }

    // And the layer of a placeWithLayer there.
    func testALayerFromApproachLayoutsPlacement() throws {
        try run({
            LookaheadScope { _ in
                Box(Modifier.empty.testTag("box")) {
                    Box(Modifier.empty.size(40, 40).background(Color(0, 0, 1))) {}
                    Box(Modifier.empty.approachLayout(isMeasurementApproachInProgress: { _ in false }) { s, m, c in
                        let p = m.measure(c)
                        return s.layout(p.width, p.height) { _ in p.placeWithLayer(x: 0, y: 0) { $0.alpha = 0 } }
                    }.size(40, 40).background(Color(1, 0, 0))) {}
                }
            }
        }) { t in
            XCTAssertGreaterThan(try colour(t, "box")[2], 200, "red is see-through")
            XCTAssertLessThan(try colour(t, "box")[0], 60)
        }
    }
#endif
#if os(Android) || os(Linux)
    // The same for what is inside the slots of a SubcomposeLayout, with nothing placed anew.
    func testAZIndexInsideASlotThatChanges() throws {
        let front = mutableStateOf(CGFloat(1))
        try run({
            SubcomposeLayout(Modifier.empty.testTag("box")) { s, c in
                let a = s.subcompose("a") { Box(Modifier.empty.zIndex(front.value).size(40, 40).background(Color(1, 0, 0))) {} }.map { $0.measure(c) }
                let b = s.subcompose("b") { Box(Modifier.empty.size(40, 40).background(Color(0, 0, 1))) {} }.map { $0.measure(c) }
                return s.layout(40, 40) { _ in for p in a + b { p.place(x: 0, y: 0) } }
            }
        }) { t in
            XCTAssertGreaterThan(try colour(t, "box")[0], 200, "red is in front")
            front.value = -1; try t.waitForIdle()
            XCTAssertGreaterThan(try colour(t, "box")[2], 200, "and behind")
        }
    }
#endif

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
#if canImport(UIKit)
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
#endif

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

    // AspectRatioNode.findSize, ScrollNode.measure
    func testRatioGoesFirstAndScrollKeepsTheLeastSize() throws {
        var ratio = CGRect.zero, short = CGRect.zero
        try run({
            Box(Modifier.empty.size(100, 100).aspectRatio(2).onGloballyPositioned { ratio = $0.boundsInRoot }) {}
            Column(Modifier.empty.size(100, 200).verticalScroll(rememberScrollState()), verticalArrangement: .center) {
                Box(Modifier.empty.size(20, 20).onGloballyPositioned { short = $0.boundsInRoot }) {}
            }
        }) { _ in
            XCTAssertEqual(ratio, CGRect(x: 0, y: 25, width: 100, height: 50))
            XCTAssertEqual(short.minY, 90)
        }
    }

    // HitTestResult.hitInMinimumTouchTarget
    func testAFingerJustBesideASmallButtonPressesIt() throws {
        var small = 0, row = 0, other = 0
        try run({
            Box(Modifier.empty.testTag("row").size(200, 100).clickable { row += 1 }) {
                Box(Modifier.empty.size(20, 20).offset(x: 50, y: 40).clip(.circle).clickable { small += 1 }) {}
                Box(Modifier.empty.size(60, 60).offset(x: 80, y: 20).clickable { other += 1 }) {}
            }
        }) { t in
            func tap(_ x: CGFloat, _ y: CGFloat) throws { try t.onNodeWithTag("row").performTouchInput { $0.click(CGPoint(x: x, y: y)) } }
            try tap(42, 50)
            XCTAssertEqual([small, row, other], [1, 0, 0])
            try tap(20, 50)
            XCTAssertEqual([small, row, other], [1, 1, 0])
            try tap(81, 50)          // right on the other one
            XCTAssertEqual([small, row, other], [1, 1, 1])
        }
    }

    // FlowLayoutBuildingBlocks.getWrapInfo, RowColumnImpl.intrinsicCrossAxisSize, consumeWindowInsets(PaddingValues), ScrollState.canScrollBackward
    func testFlowRowIntrinsicsInsetsAndScrollState() throws {
        var shown = 0, row = CGRect.zero, text = CGRect.zero, top = CGFloat(0), back: [Bool] = []
        let scroll = ScrollState()
        try run({
            FlowRow(Modifier.empty.size(50, 50)) { for _ in 0..<3 { Box(Modifier.empty.size(30, 30).onPlaced { _ in shown += 1 }) {} } }
            Row(Modifier.empty.width(100).height(.min).onGloballyPositioned { row = $0.boundsInRoot }) {
                Box(Modifier.empty.size(60, 5)) {}
                Text("a word and another one", modifier: Modifier.empty.weight(1).onGloballyPositioned { text = $0.boundsInRoot })
            }
            Box(Modifier.empty.windowInsetsPadding(WindowInsets(top: 20)).consumeWindowInsets(EdgeInsets(top: 30))
                    .windowInsetsPadding(WindowInsets(top: 60)).onGloballyPositioned { top = $0.boundsInRoot.minY }) {}
            Column(Modifier.empty.size(50, 50).verticalScroll(scroll)) { Spacer(Modifier.empty.size(10, 500)) }
            Box(Modifier.empty.size(1, 1)) { back.append(scroll.canScrollBackward) }
        }) { t in
            XCTAssertEqual(shown, 1)
            XCTAssertEqual(row.height, text.height)
            XCTAssertGreaterThan(row.height, 60)
            XCTAssertEqual(top, 30)
            XCTAssertEqual(back.last, false)
            scroll.scrollTo(100); try t.waitForIdle()
            XCTAssertEqual(back.last, true)
            let before = back.count
            scroll.scrollTo(120); try t.waitForIdle()
            XCTAssertEqual(back.count, before, "still true: nobody is told")
        }
    }

    // TextFieldBuffer.kt, InputTransformation.byValue, SelectionController.notifySelectableChange
    func testTextFieldBufferAsCompose() {
        let s = TextFieldState(initialText: "abc")
        s.edit { $0.append("!") }
        XCTAssertEqual(s.selection, TextRange(4))
        s.edit { $0.append("x"); $0.selection = TextRange(0); $0.revertAllChanges() }
        XCTAssertEqual(s.text, "abc!")
        XCTAssertEqual(s.selection, TextRange(4))
        s.edit { $0.selection = TextRange(1) }
        let digits = InputTransformations.byValue { old, new in new.contains("z") ? old : new.replacingOccurrences(of: "y", with: "") }
        for (typed, text, at) in [("z", "abc!", 1), ("y", "abc!", 1), ("q", "aqbc!", 2)] {
            let b = TextFieldBuffer(text: s.text, selection: s.selection)
            b.replace(1, 1, typed)
            _ = s.commit(b, undoable: true, transformation: digits)
            XCTAssertEqual(s.text, text); XCTAssertEqual(s.selection, TextRange(at))
        }
        let b = TextFieldBuffer(text: "a\u{1F600}b", selection: TextRange(4))
        b.setTextIfChanged("a\u{1F601}b")
        XCTAssertEqual(b.text, "a\u{1F601}b"); XCTAssertEqual(b.selection, TextRange(4))
    }

    // VisualTransformation, OffsetMapping
    func testAFieldShowsWhatItsVisualTransformationMakes() throws {
        struct Groups: VisualTransformation, OffsetMapping {
            func filter(_ text: AnnotatedString) -> TransformedText {
                var s = ""
                for (i, c) in text.text.enumerated() { if i > 0, i % 4 == 0 { s += "-" }; s.append(c) }
                return TransformedText(AnnotatedString(s), self)
            }
            func originalToTransformed(_ o: Int) -> Int { o + max(0, o - 1) / 4 }
            func transformedToOriginal(_ o: Int) -> Int { o - o / 5 }
        }
        var shown = ""
        try run({ BasicTextField(value: "12345678", onValueChange: { _ in }, visualTransformation: Groups(), onTextLayout: { shown = $0.layoutInput.text.text }) }) { _ in
            XCTAssertEqual(shown, "1234-5678")
        }
    }

    // LayoutUtils.finalMaxLines
    func testOneLineWithDotsWhenTextMayNotWrap() {
        let r = TextLayouter.shared.layout(TextLayoutInput(text: AnnotatedString("a rather long text for such a narrow box"), style: TextStyle(size: 16),
                                                           softWrap: false, overflow: .ellipsis, constraints: Constraints(maxW: 80)))
        XCTAssertEqual(r.lines.count, 1)
        XCTAssertTrue(r.didExceedMaxLines)
    }

    // ShaderBrush.applyTo: the gradient belongs to the drawing, not to the shape
#if canImport(UIKit)
    func testGradientsCountInPointsOfTheWholeDrawing() throws {
        try run({
            Column {
                Box(Modifier.empty.testTag("part").size(100, 20).drawBehind { $0.drawRect(.horizontalGradient([.black, .white]), size: CGSize(width: 50, height: 20)) }) {}
                Box(Modifier.empty.testTag("points").size(100, 20).background(.linearGradient([.black, .white], start: .zero, end: CGPoint(x: 50, y: 0)))) {}
            }
        }) { t in
            func red(_ tag: String, _ x: CGFloat) throws -> UInt8 {
                let image = try t.onNodeWithTag(tag).captureToImage().cgImage!, k = CGFloat(image.width) / 100
                var px: [UInt8] = [0, 0, 0, 0]
                let c = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                c.draw(image, in: CGRect(x: -x * k, y: -CGFloat(image.height) / 2, width: CGFloat(image.width), height: CGFloat(image.height)))
                return px[0]
            }
            XCTAssertEqual(Double(try red("part", 45)), 0.45 * 255, accuracy: 8)
            XCTAssertEqual(Double(try red("points", 25)), 0.5 * 255, accuracy: 8)
            XCTAssertGreaterThan(try red("points", 75), 247)
        }
    }
#endif

    // BorderModifierNode.draw
#if canImport(UIKit)
    func testABorderIsDrawnOverTheBackgroundThatFollows() throws {
        try run({ Box(Modifier.empty.testTag("b").size(20, 20).border(4, .black).background(.white)) {} }) { t in
            let image = try t.onNodeWithTag("b").captureToImage().cgImage!
            var px: [UInt8] = [0, 0, 0, 0]
            let c = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            c.draw(image, in: CGRect(x: -CGFloat(image.width) / 2, y: -1, width: CGFloat(image.width), height: CGFloat(image.height)))
            XCTAssertLessThan(px[0], 40)
        }
    }
#endif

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

/// Compose's animation and ui-text 1.13.1, compared file by file.
@MainActor final class CompareAnimationTests: XCTestCase {
    private func run(_ content: @escaping () -> Void, _ check: (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent { Box(Modifier.empty.fillMaxSize()) { content() } }
            try check(t)
        }
    }

    // Animatable.runAnimation goes on from the last frame's time.
    func testATargetThatChangesEveryFrameStillMovesTheValue() throws {
        let target = mutableStateOf(Float(0)); var value = Float(0)
        try run({ value = animateFloatAsState(target.value, animationSpec: .tween(durationMillis: 300)); Text("\(value)") }) { t in
            t.mainClock.autoAdvance = false
            for i in 1...12 { target.value = Float(i) * 10; t.mainClock.advanceTimeByFrame() }
            XCTAssertGreaterThan(value, 1)
        }
    }

    // Transition.updateTarget
    func testACutShortTransitionStartsFromWhereItWasGoing() throws {
        let target = mutableStateOf("A"); var seen: [String] = []
        try run({
            let tr = updateTransition(target.value)
            let v = tr.animateFloat(transitionSpec: { s in seen.append("\(s.initialState)\(s.targetState)"); return .tween(durationMillis: 300) }) { $0 == "A" ? 0 : 1 }
            Text("\(v.value)")
        }) { t in
            t.mainClock.autoAdvance = false
            target.value = "B"; for _ in 0..<5 { t.mainClock.advanceTimeByFrame() }
            seen = []; target.value = "A"; for _ in 0..<3 { t.mainClock.advanceTimeByFrame() }
            XCTAssertEqual(Set(seen), ["BA"])
        }
    }

    // AnimatedEnterExitImpl: the content enters anew each time.
    func testVisibilityEntersTheSameWayTwice() throws {
        let shown = mutableStateOf(false); var states: [EnterExitState] = []
        try run({ AnimatedVisibility(shown.value) { scope in states.append(scope.transition.currentState); Box(Modifier.empty.size(20, 20)) {} } }) { t in
            shown.value = true; try t.waitForIdle(); XCTAssertEqual(states.first, .preEnter)
            shown.value = false; try t.waitForIdle(); states = []
            shown.value = true; try t.waitForIdle(); XCTAssertEqual(states.first, .preEnter)
        }
    }

    // AnimatedContentImpl: a new state of the same kind replaces the shown one.
    func testContentOfTheSameKindIsUpdated() throws {
        let value = mutableStateOf(1); var got = 0
        try run({ AnimatedContent(value.value, contentKey: { _ in AnyHashable("same") }) { _, v in got = v; Text("\(v)") } }) { t in
            value.value = 2; try t.waitForIdle()
            XCTAssertEqual(got, 2)
        }
    }

    // TextStyle.merge: what a style was not given stays.
    func testAStyleOnlyBringsWhatItWasGiven() {
        let base = TextStyle(size: 24, role: FontRole(weight: .bold))
        let m = base.merge(TextStyle(color: .red))
        XCTAssertEqual(m.size, 24); XCTAssertEqual(m.fontWeight, .bold); XCTAssertEqual(m.color, .red)
        XCTAssertEqual(base.merge(TextStyle(fontSize: .sp(17))).size, 17)
        XCTAssertEqual(base.merge(TextStyle(fontWeight: .normal)).fontWeight, .normal)
    }

    // AnnotatedString.Builder keeps the order in which styles were pushed.
    func testTheInnerStyleWins() {
        let s = buildAnnotatedString { b in b.withStyle(SpanStyle(color: .red)) { $0.withStyle(SpanStyle(color: .blue)) { $0.append("x") } } }
        XCTAssertEqual(s.spanStyles.map(\.item.color), [.red, .blue])
        XCTAssertEqual(s.spanStyles.map(\.end), [1, 1])
    }

    func testTheRightTransitionWins() {
        XCTAssertEqual((fadeIn(initialAlpha: 0.1) + fadeIn(initialAlpha: 0.5)).data.fade?.alpha, 0.5)
    }

    func testEasings() {
        for e in [EaseInOutBounce, EaseOutElastic, EaseInBack, EaseInOutQuart, Ease] { XCTAssertEqual(e.transform(0), 0, accuracy: 1e-4); XCTAssertEqual(e.transform(1), 1, accuracy: 1e-4) }
        XCTAssertLessThan(EaseInBack.transform(0.4), 0); XCTAssertGreaterThan(EaseOutBack.transform(0.6), 1)
        XCTAssertEqual(EaseOutBounce.transform(0.5), 0.765625, accuracy: 1e-5)
        XCTAssertEqual(Easing { $0 * $0 }.transform(0.5), 0.25)
        XCTAssertEqual(FastOutSlowInEasing.transform(0.5), 0.7756, accuracy: 1e-3)
    }
}
