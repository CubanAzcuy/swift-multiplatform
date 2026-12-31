import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

private final class Probe: ModifierNode, UnplacedAwareModifierNode, FocusRequesterModifierNode, FocusPropertiesModifierNode, MeasuredSizeAwareModifierNode {
    var unplaced = 0, sizes: [CGSize] = [], directions = 0, may = true
    func onUnplaced() { unplaced += 1 }
    func onRemeasured(_ size: CGSize) { sizes.append(size) }
    func applyFocusProperties(_ properties: FocusProperties) { properties.canFocus = may }
    override func onLayoutDirectionChange() { directions += 1 }
}
private struct ProbeElement: ModifierNodeElement {
    let node: Probe
    static func == (a: Self, b: Self) -> Bool { a.node === b.node }
    func create() -> Probe { node }
    func update(_ node: Probe) {}
}

/// What nodes of your own can ask and hear (Compose's DelegatableNode and its neighbours).
@MainActor
final class CompareNodeTests: XCTestCase {
    func testScales() {
        XCTAssertTrue(ScaleFactor.Unspecified.isUnspecified)
        XCTAssertEqual(ScaleFactor.Unspecified.takeOrElse { ScaleFactor(1, 2) } * 2, ScaleFactor(2, 4))
        XCTAssertEqual(lerp(ScaleFactor(1, 2), ScaleFactor(3, 6), 0.5), ScaleFactor(2, 4))
        XCTAssertEqual(CGSize(width: 8, height: 9) / ScaleFactor(2, 3), CGSize(width: 4, height: 3))
        XCTAssertEqual(ContentScale.fixedScale(2), ContentScale.fixedScale(2))
        XCTAssertEqual(ContentScale.fixedScale(1), ContentScale.None)          // FixedScale(1.0f)
        let a = ContentScale(name: "mine") { _, _ in ScaleFactor(1, 1) }, b = ContentScale(name: "mine") { _, _ in ScaleFactor(2, 2) }
        XCTAssertEqual(a, a); XCTAssertNotEqual(a, b)
        XCTAssertEqual(ToggleableState(true), .On)
    }

    func testUnplacedAndMeasured() throws {
        let probe = Probe(), shown = mutableStateOf(true), width = mutableStateOf(CGFloat(20)), rtl = mutableStateOf(false)
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                CompositionLocalProvider(LocalLayoutDirection.provides(rtl.value ? .rtl : .ltr)) {
                    Layout(content: { Box(Modifier.size(width.value, 10).then(ProbeElement(node: probe))) }, measurePolicy: { scope, ms, c in
                        let p = ms[0].measure(Constraints(maxW: 100, maxH: 100)), on = shown.value
                        return scope.layout(100, 100) { _ in if on { p.place(x: 0, y: 0) } }
                    })
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(probe.sizes, [CGSize(width: 20, height: 10)])
            width.value = 30; try t.waitForIdle()
            XCTAssertEqual(probe.sizes.last, CGSize(width: 30, height: 10))
            XCTAssertEqual(probe.unplaced, 0)
            rtl.value = true; try t.waitForIdle()
            XCTAssertEqual(probe.directions, 1)
            shown.value = false; try t.waitForIdle()
            XCTAssertEqual(probe.unplaced, 1)
        }
    }

    func testFocusFromANode() throws {
        let probe = Probe(), inner = mutableStateOf(false)
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                Box(Modifier.size(200, 200).then(ProbeElement(node: probe))) {
                    Box(Modifier.offset(x: 50, y: 60).onFocusChanged { inner.value = $0.isFocused }.focusTarget().size(20, 20))
                }
            }
            try t.waitForIdle()
            XCTAssertTrue(probe.requestFocus()); try t.waitForIdle()
            XCTAssertTrue(inner.value)
            probe.may = false; probe.invalidateFocusProperties(); try t.waitForIdle()
            XCTAssertFalse(inner.value)
            probe.may = true
            XCTAssertFalse(probe.requestFocusForChildInLocalBounds(left: 0, top: 0, right: 40, bottom: 40))
            XCTAssertTrue(probe.requestFocusForChildInLocalBounds(left: 55, top: 65, right: 60, bottom: 70)); try t.waitForIdle()
            XCTAssertTrue(inner.value)
        }
    }

    func testKeysBeforeTheKeyboardAndCrowns() throws {
        XCTAssertEqual(Key.android(66), .Enter); XCTAssertEqual(Key.android(160), .NumPadEnter); XCTAssertEqual(Key.android(4), .Back)
        #if canImport(UIKit)
        XCTAssertEqual(Key.android(29), Key(UIKeyboardHIDUsage.keyboardA)); XCTAssertEqual(Key.F12, Key(UIKeyboardHIDUsage.keyboardF12))
        #endif
        var log: [String] = [], taken = false
        let requester = FocusRequester()
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            var owner: FocusOwner?
            try t.setContent {
                owner = LocalFocusManager.current as? FocusOwner
                Box(Modifier.onPreInterceptKeyBeforeSoftKeyboard { _ in log.append("pre"); return false }.onInterceptKeyBeforeSoftKeyboard { _ in log.append("outer"); return true }
                    .onRotaryScrollEvent { log.append("turn \($0.verticalScrollPixels)"); return true }) {
                    Box(Modifier.onInterceptKeyBeforeSoftKeyboard { _ in log.append("inner"); return taken }.focusRequester(requester).focusTarget().size(20, 20))
                }
            }
            try t.waitForIdle()
            let o = try XCTUnwrap(owner), e = KeyEvent(key: .Back, type: .keyDown), turn = RotaryScrollEvent(verticalScrollPixels: 3, horizontalScrollPixels: 0, uptimeMillis: 0, inputDeviceId: 1)
            XCTAssertFalse(o.interceptBeforeSoftKeyboard(e)); XCTAssertFalse(o.dispatchRotary(turn))
            requester.requestFocus(); try t.waitForIdle()
            XCTAssertTrue(o.interceptBeforeSoftKeyboard(e)); XCTAssertEqual(log, ["pre", "inner", "outer"])
            log = []; taken = true
            XCTAssertTrue(o.interceptBeforeSoftKeyboard(e)); XCTAssertEqual(log, ["pre", "inner"])
            log = []; XCTAssertTrue(o.dispatchRotary(turn)); XCTAssertEqual(log, ["turn 3.0"])
        }
    }

    func testOnFocusChangedHearsOfItsFirstState() throws {
        var log: [Bool] = []
        let requester = FocusRequester()
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            try t.setContent { Box(Modifier.onFocusChanged { log.append($0.isFocused) }.focusRequester(requester).focusTarget().size(20, 20)) }
            try t.waitForIdle()
            XCTAssertEqual(log, [false])
            requester.requestFocus(); try t.waitForIdle()
            XCTAssertEqual(log, [false, true])
        }
    }
    func testAlphaClipsAndDoesNothingAtOne() {
        XCTAssertEqual(Modifier.empty.alpha(1).elements.count, 0)
        guard case .graphicsLayer(let p)? = Modifier.empty.alpha(0.5).elements.first else { return XCTFail("layer") }
        XCTAssertTrue(p.clip)
    }
#if canImport(UIKit)
    func testModifierAndButtonBits() {
        let m = PointerKeyboardModifiers([.shift, .command])
        XCTAssertTrue(m.isShiftPressed && m.isMetaPressed && !m.isCtrlPressed && !m.isAltPressed)
        let b = PointerButtons(packedValue: 0b10010)
        XCTAssertEqual(b.indexOfFirstPressed(), 1); XCTAssertEqual(b.indexOfLastPressed(), 4); XCTAssertTrue(b.isForwardPressed); XCTAssertFalse(b.isPressed(0))
    }
#endif

    func testComposedKeepsItsStateForEachElement() throws {
        var made = 0
        let numbered = Modifier.empty.composed { m in
            let n = remember { made += 1; return made }
            return m.testTag("n\(n)")
        }
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            let round = mutableStateOf(0)
            try t.setContent { Column { _ = round.value; Box(numbered.size(10, 10)); Box(numbered.size(10, 10)) } }
            try t.onNodeWithTag("n1").assertExists(); try t.onNodeWithTag("n2").assertExists()
            round.value = 1; try t.waitForIdle()
            XCTAssertEqual(made, 2)
            try t.onNodeWithTag("n2").assertExists()
        }
    }
    func testModifierLocalsReachTheirReaders() throws {
        let local = modifierLocalOf { 0 }, value = mutableStateOf(1), provided = mutableStateOf(true)
        var seen: [Int] = []
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            try t.setContent {
                Box(provided.value ? Modifier.empty.modifierLocalProvider(local) { value.value } : .empty) {
                    Box { Box(Modifier.modifierLocalConsumer { let v = $0.current(local); if seen.last != v { seen.append(v) } }.size(10, 10)) }
                }
            }
            try t.waitForIdle(); XCTAssertEqual(seen, [1])
            value.value = 2; try t.waitForIdle(); XCTAssertEqual(seen, [1, 2])
            provided.value = false; try t.waitForIdle(); XCTAssertEqual(seen, [1, 2, 0])
        }
    }
    /// A node of its own in the way moves its content itself; what scrolls around it only hears of what it asks for.
    private final class Responder: BringIntoViewResponder {
        var asked: CGRect?
        func calculateRectForParent(_ r: CGRect) -> CGRect { CGRect(x: 0, y: 150, width: 10, height: 10) }
        @MainActor func bringChildIntoView(_ localRect: @escaping () -> CGRect?) async { asked = localRect() }
    }
    @available(*, deprecated) @MainActor func testBringIntoViewStopsAtAResponder() throws {
        let requester = BringIntoViewRequester(), responder = Responder(), scroll = ScrollState(), area = DefaultScrollableState { _ in 0 }
        _ = area
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            try t.setContent {
                Column(Modifier.fillMaxSize().verticalScroll(scroll)) {
                    Column(Modifier.empty.bringIntoViewResponder(responder)) {
                        Box(Modifier.size(10, 300)) {}
                        Box(Modifier.size(10, 10).bringIntoViewRequester(requester)) {}
                        Box(Modifier.size(10, 300)) {}
                    }
                }
            }
            try t.waitForIdle()
            Task { @MainActor in await requester.bringIntoView() }
            RunLoop.main.run(until: Date().addingTimeInterval(0.05)); try t.waitForIdle()
            XCTAssertEqual(responder.asked, CGRect(x: 0, y: 300, width: 10, height: 10))
            XCTAssertEqual(scroll.value, 60, accuracy: 1)
        }
    }
    /// A pen reaches a node beside its bounds, a finger only the least touch target.
    func testAPenReachesAnExpandedNode() throws {
        final class N: ModifierNode, PointerInputModifierNode { var touchBoundsExpansion: TouchBoundsExpansion { TouchBoundsExpansion(start: 40) } }
        struct E: ModifierNodeElement { func create() -> N { N() }; func update(_ node: N) {} }
        var at: LayoutCoordinates?
        try runComposeUiTest(size: CGSize(width: 200, height: 100)) { t in
            try t.setContent { Box(Modifier.padding(start: 100).size(60, 60).onGloballyPositioned { at = $0 }.then(E())) {} }
            try t.waitForIdle()
            let node = try XCTUnwrap(at?.node)
            XCTAssertFalse(node.pointerHitPath(CGPoint(x: 70, y: 30), pen: true).isEmpty)
            XCTAssertTrue(node.pointerHitPath(CGPoint(x: 70, y: 30)).isEmpty)
            XCTAssertTrue(node.pointerHitPath(CGPoint(x: 50, y: 30), pen: true).isEmpty)
        }
        XCTAssertEqual(TouchBoundsExpansion(start: 5, end: 7).computeLeft(.rtl), 7)
        XCTAssertEqual(TouchBoundsExpansion.Absolute(left: 5, right: 7).computeLeft(.rtl), 5)
    }
#if canImport(UIKit)
    /// What the modifiers around a text add to its menu and leave out of it, nearest first.
    func testItemsOfYourOwnInTheTextMenu() throws {
        var at: LayoutCoordinates?, clicked = 0, closed = 0
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            try t.setContent {
                Box(Modifier.appendTextContextMenuComponents { $0.separator(); $0.item(key: "far", label: "Far") { _ in } }) {
                    Box(Modifier.filterTextContextMenuComponents { $0.key != TextContextMenuKeys.CutKey }) {
                        Box(Modifier.size(10, 10).onGloballyPositioned { at = $0 }.appendTextContextMenuComponents { s in
                            s.separator(); s.separator()
                            s.item(key: "near", label: "Near") { clicked += 1; $0.close() }
                        }) {}
                    }
                }
            }
            try t.waitForIdle()
            let node = try XCTUnwrap(at?.node)
            let keys = node.collectTextContextMenuData(own: [.cut, .copy]).components.map(\.key)
            XCTAssertEqual(keys, [TextContextMenuKeys.CopyKey, "separator", "near", "separator", "far"])
            XCTAssertTrue(LayoutNode(kind: .box(.topStart, propagateMin: false)).collectTextContextMenuData(own: []).components.isEmpty)
            let copy = UIAction(title: "Copy") { _ in }, cut = UIAction(title: "Cut") { _ in }, other = UIAction(title: "Look Up") { _ in }
            let menu = node.editMenu([(.cut, cut), (.copy, copy), (nil, other)]) { closed += 1 }
            XCTAssertEqual(menu.compactMap { ($0 as? UIAction)?.title }, ["Copy", "Look Up"])
            XCTAssertEqual(menu.compactMap { ($0 as? UIMenu)?.children.map(\.title) }, [["Near"], ["Far"]])
            _ = clicked
        }
    }
#endif
    func testAPinnedItemStaysComposed() throws {
        var container: PinnableContainer?, disposed = false
        let state = LazyListState()
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            try t.setContent {
                LazyColumn(state: state) { s in
                    s.items(count: 100) { i in
                        if i == 0 {
                            container = LocalPinnableContainer.current
                            DisposableEffect(0) { { disposed = true } }
                        }
                        Box(Modifier.size(100, 50))
                    }
                }
            }
            try t.waitForIdle()
            let handle = try XCTUnwrap(container).pin()
            try t.runOnIdle { state.requestScrollToItem(60) }; try t.waitForIdle()
            XCTAssertFalse(disposed)
            handle.release(); try t.waitForIdle()
            try t.runOnIdle { state.requestScrollToItem(90) }; try t.waitForIdle()
            XCTAssertTrue(disposed)
        }
    }
    func testContentTypeReachesUIKit() {
        #if canImport(UIKit)
        XCTAssertEqual(ContentType.EmailAddress.uiTextContentType, .emailAddress)
        XCTAssertEqual((ContentType("unknown") + .NewPassword).uiTextContentType, .newPassword)
        #endif
    }
}
