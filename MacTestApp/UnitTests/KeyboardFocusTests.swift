import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// Everything clickable is reached and pressed with a hardware keyboard, as in Compose; a touch ends that.
@MainActor
final class KeyboardFocusTests: XCTestCase {
#if canImport(UIKit)
    private func press(_ t: ComposeUiTest, _ k: Key, shift: Bool = false) throws {
        let o = try XCTUnwrap(t.view).focusOwner
        _ = o.dispatchKey(KeyEvent(key: k, type: .keyDown, shift: shift)); _ = o.dispatchKey(KeyEvent(key: k, type: .keyUp, shift: shift))
        try t.waitForIdle()
    }
    private func page(_ content: @escaping () -> Void, _ check: @escaping (ComposeUiTest) throws -> Void) throws {
        KeyboardNavigation.override = true; defer { KeyboardNavigation.override = nil }
        try runComposeUiTest(size: CGSize(width: 390, height: 600)) { t in
            try t.setContent { Column(Modifier.fillMaxSize(), content: content) }
            try t.waitForIdle(); try check(t)
        }
    }

    func testEveryControl() throws {
        let log = mutableStateOf(""), on = mutableStateOf(false), value = mutableStateOf(0.5), steps = mutableStateOf(0), seg = mutableStateOf(0)
        try page({
            Button("One") { log.value += "1" }
            Button("Off", enabled: false) { log.value += "x" }
            Toggle("Switch", isOn: on)
            Slider(value: value)
            Stepper("Steps", value: steps)
            SegmentedControl(selection: seg, segments: ["A", "B", "C"])
            Text("Link", modifier: Modifier.combinedClickable { log.value += "c" })
        }) { t in
            try self.press(t, .Tab); try self.press(t, .Enter); try self.press(t, .Spacebar)
            XCTAssertEqual(log.value, "11")
            try self.press(t, .Tab); try self.press(t, .Spacebar); XCTAssertTrue(on.value, "the disabled button is passed over")
            try self.press(t, .Tab); try self.press(t, .DirectionRight); XCTAssertEqual(value.value, 0.51, accuracy: 0.0001)
            try self.press(t, .PageDown); XCTAssertEqual(value.value, 0.61, accuracy: 0.0001)
            try self.press(t, .MoveEnd); try self.press(t, .DirectionRight); XCTAssertEqual(value.value, 1)
            try self.press(t, .Tab); try self.press(t, .DirectionUp); try self.press(t, .DirectionUp); try self.press(t, .DirectionDown); XCTAssertEqual(steps.value, 1)
            try self.press(t, .Tab); for _ in 0..<4 { try self.press(t, .DirectionRight) }; XCTAssertEqual(seg.value, 2)
            try self.press(t, .Tab); try self.press(t, .Enter); XCTAssertEqual(log.value, "11c")
            try self.press(t, .Tab); try self.press(t, .Enter); XCTAssertEqual(log.value, "11c1", "from the last to the first")
            try self.press(t, .Tab, shift: true); try self.press(t, .Enter); XCTAssertEqual(log.value, "11c1c")
        }
    }

    /// The app's own source hears of the focus, so that it can draw it; one without the focus, or replaced, hears that it is gone.
    func testTheCallersSourceHearsOfTheFocus() throws {
        let a = MutableInteractionSource(), b = MutableInteractionSource(), c = MutableInteractionSource(), swapped = mutableStateOf(false)
        try page({
            Box(Modifier.size(100, 40).clickable(interactionSource: swapped.value ? c : a, indication: nil) {})
            Box(Modifier.size(100, 40).clickable(interactionSource: b, indication: LocalIndication.current) {})
        }) { t in
            func focus() -> [Bool] { [a, b, c].map(\.focusedState.untrackedValue) }
            XCTAssertEqual(focus(), [false, false, false])
            try self.press(t, .Tab); XCTAssertEqual(focus(), [true, false, false])
            try self.press(t, .Tab); XCTAssertEqual(focus(), [false, true, false])
            try self.press(t, .Tab, shift: true); XCTAssertEqual(focus(), [true, false, false])
            swapped.value = true; try t.waitForIdle(); XCTAssertEqual(focus(), [false, false, true])
        }
    }

    func testArrowsRightToLeft() throws {
        let value = mutableStateOf(0.5), seg = mutableStateOf(0)
        try page({
            CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                Slider(value: value)
                SegmentedControl(selection: seg, segments: ["A", "B", "C"])
            }
        }) { t in
            try self.press(t, .Tab); try self.press(t, .DirectionRight)
            XCTAssertEqual(value.value, 0.49, accuracy: 0.0001, "right is towards the start")
            try self.press(t, .Tab); try self.press(t, .DirectionLeft)
            XCTAssertEqual(seg.value, 1)
            try self.press(t, .DirectionRight)
            XCTAssertEqual(seg.value, 0)
        }
    }

    /// The Mac's control is one Tab stop: entered at the selected segment, Left and Right move the focus, Space selects.
    func testMacSegmentsAreOneStopAtTheSelection() throws {
        for rtl in [false, true] {
            let seg = mutableStateOf(1), log = mutableStateOf("")
            let onward: Key = rtl ? .DirectionLeft : .DirectionRight, back: Key = rtl ? .DirectionRight : .DirectionLeft
            try page({
                CompositionLocalProvider(LocalControlLook.provides(.mac), LocalLayoutDirection.provides(rtl ? .rtl : .ltr)) {
                    Button("Before") { log.value += "b" }
                    SegmentedControl(selection: seg, segments: ["Day", "Week", "Month"])
                    Button("After") { log.value += "a" }
                }
            }) { t in
                try self.press(t, .Tab); try self.press(t, .Tab); try self.press(t, onward)
                XCTAssertEqual(seg.value, 1, "the arrows move the focus, not the selection")
                try self.press(t, .Spacebar); XCTAssertEqual(seg.value, 2, "from the selected segment to the next")
                try self.press(t, onward); try self.press(t, .Spacebar); XCTAssertEqual(seg.value, 2, "the last one keeps it")
                try self.press(t, back); try self.press(t, back); try self.press(t, back); try self.press(t, .Enter); XCTAssertEqual(seg.value, 0)
                try self.press(t, .Tab); try self.press(t, .Enter); XCTAssertEqual(log.value, "a", "Tab leaves the control")
                seg.value = 1; try t.waitForIdle()
                try self.press(t, .Tab, shift: true); try self.press(t, onward); try self.press(t, .Spacebar)
                XCTAssertEqual(seg.value, 2, "entered again at the selected one")
                try self.press(t, .Tab, shift: true); try self.press(t, .Enter); XCTAssertEqual(log.value, "ab")
            }
        }
    }

    /// An app can put the focus on the selected segment itself.
    func testSegmentsTakeARequestedFocus() throws {
        for mac in [false, true] {
            let seg = mutableStateOf(1), r = FocusRequester()
            try page({
                CompositionLocalProvider(LocalControlLook.provides(mac ? .mac : .iOS)) {
                    Button("Before") {}
                    SegmentedControl(selection: seg, segments: ["A", "B", "C"], focusRequester: r)
                }
            }) { t in
                _ = InputModeManager.shared.requestInputMode(.keyboard); defer { InputModeManager.shared.set(.touch) }
                XCTAssertTrue(r.requestFocus(), "mac \(mac)"); try t.waitForIdle()
                try self.press(t, .DirectionRight)
                if mac { XCTAssertEqual(seg.value, 1); try self.press(t, .Spacebar) }
                XCTAssertEqual(seg.value, 2, "mac \(mac)")
            }
        }
    }

    /// Held down it is pressed once, on release; leaving it before that is no press.
    func testPressRules() throws {
        let n = mutableStateOf(0)
        try page({ Button("One") { n.value += 1 }; Button("Two") {} }) { t in
            let o = try XCTUnwrap(t.view).focusOwner
            try self.press(t, .Tab)
            for _ in 0..<3 { _ = o.dispatchKey(KeyEvent(key: .Spacebar, type: .keyDown)) }
            XCTAssertEqual(n.value, 0)
            _ = o.dispatchKey(KeyEvent(key: .Spacebar, type: .keyUp)); XCTAssertEqual(n.value, 1)
            _ = o.dispatchKey(KeyEvent(key: .Spacebar, type: .keyDown)); try self.press(t, .Tab); _ = o.dispatchKey(KeyEvent(key: .Spacebar, type: .keyUp))
            XCTAssertEqual(n.value, 1)
            XCTAssertFalse(o.dispatchKey(KeyEvent(key: .Enter, type: .keyDown, meta: true)), "shortcuts pass")
        }
    }

    func testTouchEndsIt() throws {
        let r = FocusRequester()
        try page({ Button("One", modifier: Modifier.focusRequester(r)) {} }) { t in
            let o = try XCTUnwrap(t.view).focusOwner
            XCTAssertFalse(r.requestFocus(), "no focus for a button while touches are in use")
            try self.press(t, .Tab); XCTAssertNotNil(o.focused)
            o.touched(); XCTAssertNil(o.focused)
        }
        try page({ BasicTextField(state: rememberTextFieldState(), modifier: Modifier.focusRequester(r).size(200, 40)) }) { t in
            let o = try XCTUnwrap(t.view).focusOwner
            try self.press(t, .Tab); XCTAssertNotNil(o.focused)
            o.touched(); XCTAssertNotNil(o.focused, "a text field keeps it")
        }
    }

    /// iPad and iPhone: Tab passes buttons over and stops at fields and at what the app made focusable; an app can ask for all.
    func testTabOnATouchScreenDevice() throws {
        try page({
            Button("One") {}
            BasicTextField(state: rememberTextFieldState(), modifier: Modifier.testTag("field").size(200, 40))
            Box(Modifier.testTag("box").size(100, 40).focusable())
        }) { t in
            KeyboardNavigation.override = nil
            let o = try XCTUnwrap(t.view).focusOwner
            try self.press(t, .Tab); try t.onNodeWithTag("field").assertIsFocused()
            o.clearFocus(force: true)
            _ = InputModeManager.shared.requestInputMode(.keyboard); defer { InputModeManager.shared.set(.touch) }
            try self.press(t, .Tab); XCTAssertTrue(o.focused is KeyTargetNode, "the app asked for the keyboard")
            o.touched(); XCTAssertNil(o.focused)
        }
    }

    /// Return: a touch screen's field ends the typing, a Mac's stays and has its text selected.
    func testReturnInAField() throws {
        for mac in [false, true] {
            let state = TextFieldState(initialText: "Hello"), r = FocusRequester()
            try page({ CompositionLocalProvider(LocalControlLook.provides(mac ? .mac : .iOS)) {
                BasicTextField(state: state, modifier: Modifier.testTag("field").focusRequester(r).size(200, 40), keyboardOptions: KeyboardOptions(imeAction: .done), lineLimits: .singleLine)
            } }) { t in
                r.requestFocus(); try t.waitForIdle()
                state.edit { $0.selection = TextRange(2) }; try t.waitForIdle()
                try t.onNodeWithTag("field").performImeAction(); try t.waitForIdle()
                if mac { try t.onNodeWithTag("field").assertIsFocused(); XCTAssertEqual(state.selection, TextRange(0, 5)) } else { try t.onNodeWithTag("field").assertIsNotFocused() }
            }
        }
    }

    /// The bar of a column stands at the end of a line: left in a right-to-left layout.
    func testTheScrollBarsSide() throws {
        for rtl in [false, true] {
            let scroll = ScrollState(initial: 0)
            try page({ CompositionLocalProvider(LocalLayoutDirection.provides(rtl ? .rtl : .ltr)) {
                Column(Modifier.testTag("page").fillMaxSize().verticalScroll(scroll)) { Box(Modifier.fillMaxWidth().height(3000)) }
            } }) { t in
                _ = t.view?.captureImage(redrawAll: true)          // the bar shows once a finger has moved what was drawn
                try t.onNodeWithTag("page").performTouchInput { $0.down(CGPoint(x: 200, y: 400)); $0.moveBy(CGPoint(x: 0, y: -60)); $0.moveBy(CGPoint(x: 0, y: -100)) }
                _ = t.view?.captureImage(redrawAll: true)
                var nodes: [LayoutNode] = [try XCTUnwrap(t.view).rootNode], bar: ScrollIndicatorNode?
                while let n = nodes.popLast() { bar = bar ?? n.allModifierNodes.lazy.compactMap { $0 as? ScrollIndicatorNode }.first; nodes += n.children }
                let thumb = try XCTUnwrap(bar).thumb
                XCTAssertEqual(rtl ? thumb.minX : 390 - thumb.maxX, ScrollIndicatorDefaults.edgeInset, accuracy: 0.5)
                try t.onNodeWithTag("page").performTouchInput { $0.up() }
            }
        }
    }

    /// The Mac's "Keyboard navigation" setting.
    func testMacSetting() throws {
        try page({ CompositionLocalProvider(LocalControlLook.provides(.mac)) { Button("One") {} } }) { t in
            let o = try XCTUnwrap(t.view).focusOwner
            KeyboardNavigation.override = false
            try self.press(t, .Tab); XCTAssertNil(o.focused)
            KeyboardNavigation.override = true
            try self.press(t, .Tab); XCTAssertNotNil(o.focused)
        }
    }

    /// Into an alert and back to the button that opened it.
    func testAlertAndBack() throws {
        let open = mutableStateOf(false), log = mutableStateOf("")
        try page({
            Button("First") { log.value += "f" }
            Button("Open") { open.value = true }
            Alert("Sure?", isPresented: open, actions: [AlertAction("Yes") { log.value += "y" }, .cancel("No")])
        }) { t in
            func settle() throws { for _ in 0..<4 { t.mainClock.advanceTimeBy(400); try t.waitForIdle(); RunLoop.main.run(until: Date().addingTimeInterval(0.02)) } }
            try self.press(t, .Tab); try self.press(t, .Tab); try self.press(t, .Enter); try settle()
            XCTAssertTrue(open.value)
            for _ in 0..<2 where log.value.isEmpty { try self.press(t, .Tab); if t.view?.focusOwner.focused?.owner?.isDescendant(of: t.view!.overlayNodes.last!) != true { XCTFail("the focus stays in the alert") } }
            try self.press(t, .Enter); try settle()
            XCTAssertFalse(open.value)
            try self.press(t, .Enter); try settle()
            XCTAssertTrue(open.value, "back on Open")
        }
    }

    /// Tab goes on past the rows that are on screen.
    func testLongList() throws {
        let log = mutableStateOf(-1)
        KeyboardNavigation.override = true; defer { KeyboardNavigation.override = nil }
        try runComposeUiTest(size: CGSize(width: 390, height: 600)) { t in
            try t.setContent { List { Section("Rows") { for i in 0..<60 { ListRow(title: "Row \(i)", onClick: { log.value = i }) } } } }
            try t.waitForIdle()
            for i in 0..<40 {
                try self.press(t, .Tab); for _ in 0..<2 { t.mainClock.advanceTimeBy(300); try t.waitForIdle() }
                try self.press(t, .Enter); XCTAssertEqual(log.value, i)
                if log.value != i { return }
            }
        }
    }
#endif
}
