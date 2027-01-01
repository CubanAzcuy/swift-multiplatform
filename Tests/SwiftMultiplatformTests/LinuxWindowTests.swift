// SPDX-License-Identifier: Apache-2.0
// The window's events through LinuxInput into the real ComposeView, without a window.
#if os(Linux)
import XCTest
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformMaterial3

final class FakeWindow: WindowSystem {
    var cursor: Int32 = 0, texting = false, caret = CGRect.zero, primary: String?, board: String?, opened: [String] = []
    var focused = true
    func setCursor(_ icon: Int32) { cursor = icon }
    func textInput(_ on: Bool) { texting = on }
    var resets = 0
    func resetComposition() { resets += 1 }
    func textArea(_ caret: CGRect) { self.caret = caret }
    func clipboard(primary: Bool) -> String? { primary ? self.primary : board }
    func setClipboard(_ text: String, primary: Bool) { if primary { self.primary = text } else { board = text } }
    var picture: Int32?, pictureAt: (x: Float, y: Float) = (0, 0)
    func dragPicture(_ image: Int32?) { picture = image }
    func moveDragPicture(x: Float, y: Float) { pictureAt = (x, y) }
    func openUri(_ uri: String) -> Bool { opened.append(uri); return true }
    func describe() -> AndroidWindow {
        var w = AndroidWindow(width: 400, height: 400, density: 1, fontScale: 1)
        w.isFocused = focused
        return w
    }
}

/// A 400 dp window with input wired as LinuxWindow wires it.
@MainActor
struct Windowed {
    let host: HeadlessHost, window: FakeWindow, input: LinuxInput
    init(saved: [UInt8] = [], _ content: @escaping () -> Void) {
        host = HeadlessHost(width: 400, height: 400, saved: saved, content: content)
        window = FakeWindow()
        input = LinuxInput(view: host.view, system: window)
    }
    func send(_ events: WindowEvent...) { for e in events { input.handle(e); frame() }; host.settle(); input.placeInput() }
    /// As LinuxWindow draws one.
    func frame() { host.frame(); input.placeInput() }
    func click(_ x: Float, _ y: Float, buttons: Int = 1) {
        send(.move(x: x, y: y, buttons: 0, meta: 0, time: host.now),
             .button(down: true, x: x, y: y, buttons: buttons, meta: 0, time: host.now),
             .button(down: false, x: x, y: y, buttons: 0, meta: 0, time: host.now + 60))
    }
    func wheel(_ notches: CGFloat, x: CGFloat = 0, meta: Int32 = 0) { input.handle(.wheel(x: 200, y: 200, notchesX: x, notchesY: notches, meta: meta)) }
    func press(_ code: Int32, meta: Int32 = 0, unicode: UInt32 = 0) {
        send(.key(down: true, code: code, meta: meta, unicode: unicode), .key(down: false, code: code, meta: meta, unicode: unicode))
    }
}

final class LinuxWindowTests: XCTestCase {
    private func window(_ content: @escaping () -> Void, _ body: @MainActor (Windowed) -> Void) {
        MainActor.assumeIsolated { let w = Windowed(content); body(w); w.host.close() }
    }
    private func rows() { for i in 0..<40 { Box(Modifier.empty.size(400, 50)) { SwiftMultiplatformMaterial3.Text("Row \(i)") } } }

    /// Compose for desktop on Linux: a notch is √height × 3, smoothed over at most 100 ms.
    func testWheelNotch() {
        let state = ScrollState()
        window({ Column(Modifier.empty.fillMaxSize().verticalScroll(state)) { self.rows() } }) { w in
            w.wheel(1)
            XCTAssertEqual(state.value, 6, accuracy: 1, "6 dp at once")
            w.host.frame(); w.host.frame()
            XCTAssertLessThan(state.value, 59, "the rest over 100 ms")
            w.host.settle()
            XCTAssertEqual(state.value, 60, accuracy: 1)
            w.wheel(1); w.wheel(1); w.host.settle()
            XCTAssertEqual(state.value, 180, accuracy: 2, "notches that come together add up")
            w.wheel(-3); w.host.settle()
            XCTAssertEqual(state.value, 0, accuracy: 1)
        }
    }
    /// A touchpad's parts of a notch move the list at once, and it stays where they end.
    func testTouchpadScroll() {
        let state = ScrollState()
        window({ Column(Modifier.empty.fillMaxSize().verticalScroll(state)) { self.rows() } }) { w in
            w.wheel(0.25)
            XCTAssertEqual(state.value, 15, accuracy: 1)
            w.wheel(0.25)
            XCTAssertEqual(state.value, 30, accuracy: 1)
            w.host.settle()
            XCTAssertEqual(state.value, 30, accuracy: 1, "no fling")
        }
    }
    /// One finger along a line, a frame each step, as SDL says it.
    @MainActor private func swipe(_ w: Windowed, from: (Float, Float), to: (Float, Float), steps: Int = 6) {
        func finger(_ action: AndroidTouch, _ x: Float, _ y: Float) {
            w.input.handle(.finger(action, id: 3, x: x, y: y, pressure: 1, time: w.host.now))
            w.host.frame()
        }
        finger(.down, from.0, from.1)
        for i in 1...steps { let t = Float(i) / Float(steps); finger(.move, from.0 + (to.0 - from.0) * t, from.1 + (to.1 - from.1) * t) }
        finger(.up, to.0, to.1)
    }
    func testFingerFlingsAList() {
        let state = ScrollState()
        window({ Column(Modifier.empty.fillMaxSize().verticalScroll(state)) { self.rows() } }) { w in
            self.swipe(w, from: (200, 300), to: (200, 150))
            let lifted = state.value
            w.host.settle()
            XCTAssertGreaterThan(state.value, lifted + 100, "it goes on after the finger is up")
        }
    }
    func testFingerOpensAndClosesTheDrawer() {
        var drawer: DrawerState?
        window({
            let state = rememberDrawerState(.closed)
            drawer = state
            ModalNavigationDrawer(drawerContent: { ModalDrawerSheet(state) { SwiftMultiplatformMaterial3.Text("Menu") } }, drawerState: state) { Box(Modifier.empty.fillMaxSize()) {} }
        }) { w in
            self.swipe(w, from: (10, 200), to: (380, 200)); w.host.settle()
            XCTAssertEqual(drawer?.currentValue, .open)
            self.swipe(w, from: (330, 200), to: (20, 200)); w.host.settle()
            XCTAssertEqual(drawer?.currentValue, .closed)
        }
    }
    func testShiftTurnsTheWheelSideways() {
        let row = ScrollState()
        window({ Row(Modifier.empty.fillMaxSize().horizontalScroll(row)) { for _ in 0..<20 { Box(Modifier.empty.size(100, 400)) {} } } }) { w in
            w.wheel(1, meta: 1); w.host.settle()
            XCTAssertEqual(row.value, 60, accuracy: 1)
        }
    }
    func testClickScrollAndDrag() {
        let state = ScrollState(); var clicks = 0
        window({
            Column(Modifier.empty.fillMaxSize().verticalScroll(state)) {
                Box(Modifier.empty.size(400, 100).clickable { clicks += 1 }) {}
                self.rows()
            }
        }) { w in
            w.click(200, 50)
            XCTAssertEqual(clicks, 1)
            w.click(200, 50, buttons: 2)
            XCTAssertEqual(clicks, 1, "the other button doesn't click")
            w.send(.button(down: true, x: 200, y: 300, buttons: 1, meta: 0, time: w.host.now), .move(x: 200, y: 100, buttons: 1, meta: 0, time: w.host.now + 100),
                   .button(down: false, x: 200, y: 100, buttons: 0, meta: 0, time: w.host.now + 300))
            XCTAssertEqual(state.value, 0, "a mouse drag doesn't scroll")
            w.send(.finger(.down, id: 7, x: 200, y: 300, pressure: 1, time: w.host.now), .finger(.move, id: 7, x: 200, y: 200, pressure: 1, time: w.host.now + 100),
                   .finger(.up, id: 7, x: 200, y: 200, pressure: 1, time: w.host.now + 500))
            XCTAssertGreaterThan(state.value, 50, "a finger drag does")
        }
    }
    func testTextInputAndClipboard() {
        let field = TextFieldState(initialText: "")
        window({ BasicTextField(state: field, modifier: Modifier.empty.size(400, 50), lineLimits: .SingleLine) }) { w in
            XCTAssertFalse(w.window.texting)
            w.click(200, 25)
            XCTAssertTrue(w.window.texting, "the field has the input method")
            // A letter's key goes by without typing: the text comes as text.
            w.press(36, unicode: 104)
            w.send(.text("hi "))
            XCTAssertEqual(field.text, "hi ")
            w.send(.editing("に"), .editing("にほ"))
            XCTAssertEqual(field.text, "hi にほ")
            w.send(.editing(""), .text("日本"))
            XCTAssertEqual(field.text, "hi 日本")
            XCTAssertGreaterThan(w.window.caret.height, 0, "the candidates have the caret's place")
            w.press(29, meta: 0x1000, unicode: 97)       // Ctrl+A
            w.press(31, meta: 0x1000, unicode: 99)       // Ctrl+C
            XCTAssertEqual(w.window.board, "hi 日本")
            w.press(123)
            w.press(50, meta: 0x1000, unicode: 118)      // Ctrl+V
            XCTAssertEqual(field.text, "hi 日本hi 日本")
        }
    }
    /// Plasma's input method answers every move of the caret with an empty composing text.
    func testSelectingWithTheMouseKeepsTheText() {
        let field = TextFieldState(initialText: "hello world")
        window({ BasicTextField(state: field, modifier: Modifier.empty.size(400, 50), lineLimits: .SingleLine) }) { w in
            w.click(2, 10)
            w.send(.editing(""))
            w.send(.button(down: true, x: 2, y: 10, buttons: 1, meta: 0, time: w.host.now + 1000))
            for x in stride(from: Float(10), through: 200, by: 10) {
                w.send(.move(x: x, y: 10, buttons: 1, meta: 0, time: w.host.now), .editing(""), .text(""))
            }
            w.send(.button(down: false, x: 200, y: 10, buttons: 0, meta: 0, time: w.host.now), .editing(""))
            XCTAssertEqual(field.text, "hello world")
            XCTAssertGreaterThan(field.selection.max - field.selection.min, 5, "the drag selected")
            w.send(.text("x"))
            XCTAssertLessThan(field.text.count, 7, "typing replaces what is selected")
            // A composition that is given up goes away, and only it.
            let before = field.text
            w.send(.editing("に"), .editing(""))
            XCTAssertEqual(field.text, before)
        }
    }

    /// Offsets are UTF-16; the input method's caret counts code points.
    func testComposition() {
        let field = TextFieldState(initialText: "ab")
        window({ BasicTextField(state: field, modifier: Modifier.empty.size(400, 50), lineLimits: .SingleLine) }) { w in
            w.click(390, 25)
            w.send(.editing("にほん"))
            XCTAssertEqual(field.text, "abにほん")
            XCTAssertEqual(field.composition, TextRange(2, 5))
            XCTAssertEqual(field.selection, TextRange(5), "no caret said: at the end")
            let atEnd = w.window.caret
            w.send(.editing("にほん", cursor: 1))
            XCTAssertEqual(field.composition, TextRange(2, 5))
            XCTAssertEqual(field.selection, TextRange(3))
            XCTAssertLessThan(w.window.caret.minX, atEnd.minX, "the candidates follow the caret")
            XCTAssertEqual(w.window.caret.minY, atEnd.minY)
            w.send(.editing("𠮷野", cursor: 1))
            XCTAssertEqual(field.composition, TextRange(2, 5))
            XCTAssertEqual(field.selection, TextRange(4), "one code point, two units")
            w.send(.editing(""), .text("吉野"))
            XCTAssertEqual(field.text, "ab吉野")
            XCTAssertNil(field.composition)
            XCTAssertEqual(field.selection, TextRange(4))
            XCTAssertEqual(w.window.resets, 0)
        }
    }
    /// Enter, Escape and the arrows are the input method's while it composes.
    func testKeysWhileComposing() {
        var seen = 0
        let field = TextFieldState(initialText: "")
        window({ BasicTextField(state: field, modifier: Modifier.empty.size(400, 100).onPreviewKeyEvent { _ in seen += 1; return false }) }) { w in
            w.click(200, 25)
            w.send(.editing("か"))
            w.press(66); w.press(111); w.press(67); w.press(21)
            XCTAssertEqual(seen, 0)
            XCTAssertEqual(field.text, "か")
            XCTAssertEqual(field.selection, TextRange(1))
            // Given up between a key's press and its release: the release is kept too.
            w.send(.key(down: true, code: 111, meta: 0, unicode: 0), .editing(""), .key(down: false, code: 111, meta: 0, unicode: 0))
            XCTAssertEqual(seen, 0)
            w.press(66)
            XCTAssertEqual(seen, 2)
            XCTAssertEqual(field.text, "\n")
        }
    }
    func testAPressKeepsTheComposition() {
        let field = TextFieldState(initialText: "")
        window({ BasicTextField(state: field, modifier: Modifier.empty.size(400, 50), lineLimits: .SingleLine) }) { w in
            w.click(200, 25)
            w.send(.editing("にほ"))
            w.click(1, 25)
            XCTAssertEqual(field.text, "にほ")
            XCTAssertNil(field.composition)
            XCTAssertEqual(w.window.resets, 1)
            w.send(.text("x"))
            XCTAssertEqual(field.text, "xにほ")
        }
    }
    /// On with a field's focus, off when it goes. Done alone, which would hide a phone's keyboard, keeps it.
    func testTextInputGoesWithTheFocus() {
        let field = TextFieldState(initialText: "")
        let shown = mutableStateOf(true)
        window({
            if shown.value {
                BasicTextField(state: field, modifier: Modifier.empty.size(400, 50),
                               keyboardOptions: KeyboardOptions(imeAction: .done), lineLimits: .SingleLine)
            }
        }) { w in
            XCTAssertFalse(w.window.texting)
            w.click(200, 25)
            XCTAssertTrue(w.window.texting)
            w.press(66)
            XCTAssertTrue(w.window.texting)
            shown.value = false
            Snapshot.sendApplyNotifications()
            w.host.settle()
            XCTAssertFalse(w.window.texting)
        }
    }

    func testEscapeGoesBackAndTabMovesFocus() {
        var backs = 0, focused: [Int] = []
        window({
            BackHandler { backs += 1 }
            Column { for i in 0..<2 { Box(Modifier.empty.size(100, 50).onFocusChanged { if $0.isFocused { focused.append(i) } }.clickable {}) {} } }
        }) { w in
            w.press(111)
            XCTAssertEqual(backs, 1)
            w.press(61); w.press(61)
            XCTAssertEqual(focused, [0, 1])
        }
    }
    func testFrameTimesReachTheApp() {
        var seen: [FrameTimings] = []
        let count = mutableStateOf(0)
        window({ SwiftMultiplatformMaterial3.Text("Count \(count.value)") }) { w in
            w.host.view.onFrame = { seen.append($0) }
            count.value = 1
            Snapshot.sendApplyNotifications()
            w.host.frame()
            // The host draws at its hand clock's time.
            let start = w.host.now * 1_000_000
            w.host.view.windowFrameShown(start: start, end: start + 30_000_000, waited: 4_000_000, gpu: 2_000_000, refresh: 50)
            XCTAssertEqual(seen.count, 1)
            guard let t = seen.first else { return }
            XCTAssertEqual(t.totalMs, 26, accuracy: 0.001); XCTAssertEqual(t.gpuMs, 2, accuracy: 0.001)
            XCTAssertEqual(t.targetInterval, 0.02, accuracy: 0.0001); XCTAssertTrue(t.isLate)
            XCTAssertGreaterThan(t.recomposedScopes, 0); XCTAssertGreaterThan(t.recomposeMs, 0)
        }
    }
    func testFocusAndMinimiseMoveTheLifecycle() {
        window({ SwiftMultiplatformMaterial3.Text("x") }) { w in
            w.window.focused = false
            w.send(.focus(false))
            XCTAssertEqual(w.host.view.lifecycle.currentState, .started)
            w.send(.minimized(true))
            XCTAssertEqual(w.host.view.lifecycle.currentState, .created)
            w.window.focused = true
            w.send(.minimized(false), .focus(true))
            XCTAssertEqual(w.host.view.lifecycle.currentState, .resumed)
        }
    }
    /// What the window writes when it loses the focus or closes comes back the next time.
    func testSavedStateOverARestart() {
        var count: MutableState<Int>!
        let content = { let c = rememberSaveable { mutableStateOf(0) }; count = c; SwiftMultiplatformMaterial3.Text("\(c.value)") }
        let path = "/tmp/compose-saved-state-\(getpid())"
        window(content) { w in
            count.value = 7; w.host.settle()
            SavedStateFile.write(w.host.view.save(), to: path)
        }
        MainActor.assumeIsolated {
            let w = Windowed(saved: SavedStateFile.read(path), content)
            XCTAssertEqual(count.value, 7)
            w.host.close()
        }
        unlink(path)
        XCTAssertEqual(SavedStateFile.read(path), [])
    }

    /// The pointer events an element hears: what they are and whose.
    private final class Heard { var events: [(type: PointerEventType, id: Int)] = [] }
    private func listening(_ heard: Heard) -> Modifier {
        Modifier.empty.size(400, 100).pointerInput("heard") { scope in
            try await scope.awaitPointerEventScope { s in
                while true {
                    let e = try await s.awaitPointerEvent()
                    for c in e.changes { heard.events.append((e.type, c.id.value)) }
                }
            }
        }
    }
    func testTheMouseHoversAndPressesAsOnePointer() {
        let heard = Heard()
        window({ Box(self.listening(heard)) {} }) { w in
            w.click(200, 50)
            XCTAssertEqual(Set(heard.events.map(\.id)), [0], "\(heard.events)")
        }
    }
    func testWhatIsUnderTheMouseAfterADragIsHovered() {
        let above = Heard(), below = Heard()
        window({ Column { Box(self.listening(above)) {}; Box(self.listening(below)) {} } }) { w in
            w.send(.move(x: 200, y: 50, buttons: 0, meta: 0, time: w.host.now), .button(down: true, x: 200, y: 50, buttons: 1, meta: 0, time: w.host.now),
                   .move(x: 200, y: 150, buttons: 1, meta: 0, time: w.host.now + 50))
            XCTAssertTrue(below.events.isEmpty, "the drag belongs to where it began")
            w.send(.button(down: false, x: 200, y: 150, buttons: 0, meta: 0, time: w.host.now + 100))
            XCTAssertTrue(below.events.contains { $0.type == .enter }, "\(below.events)")
        }
    }
    /// A compositor may say the window is covered and never that it is back.
    func testInputShowsThatAHiddenWindowIsSeen() {
        window({ SwiftMultiplatformMaterial3.Text("x") }) { w in
            w.send(.hidden(true))
            XCTAssertEqual(w.host.view.lifecycle.currentState, .created)
            w.send(.move(x: 10, y: 10, buttons: 0, meta: 0, time: w.host.now))
            XCTAssertFalse(w.input.hidden)
            XCTAssertEqual(w.host.view.lifecycle.currentState, .resumed)
        }
    }
    func testLosingTheFocusLetsGoOfAFinger() {
        var clicks = 0
        window({ Box(Modifier.empty.fillMaxSize().clickable { clicks += 1 }) {} }) { w in
            w.send(.finger(.down, id: 5, x: 100, y: 100, pressure: 1, time: w.host.now))
            w.window.focused = false
            w.send(.focus(false))
            w.window.focused = true
            w.send(.focus(true), .finger(.up, id: 5, x: 100, y: 100, pressure: 1, time: w.host.now + 100))
            XCTAssertEqual(clicks, 0, "the finger's touch ended with the focus")
            w.send(.finger(.down, id: 6, x: 100, y: 100, pressure: 1, time: w.host.now), .finger(.up, id: 6, x: 100, y: 100, pressure: 1, time: w.host.now + 60))
            XCTAssertEqual(clicks, 1)
        }
    }

    func testDesktopSettings() {
        XCTAssertEqual(LinuxDesktop("ubuntu:GNOME").kind, .gnome)
        XCTAssertEqual(LinuxDesktop("KDE").kind, .kde)
        XCTAssertEqual(LinuxDesktop("COSMIC").kind, .cosmic)
        XCTAssertEqual(LinuxDesktop("X-Cinnamon").kind, .cinnamon)
        let color = "   variant       variant          struct {\n         double 0.2\n         double 0.5\n         double 0.9\n      }\n"
        XCTAssertEqual(LinuxDesktop.parseColor(color), [0.2, 0.5, 0.9])
        XCTAssertNil(LinuxDesktop.parseColor("variant variant struct { double -1 double -1 double -1 }"))
        XCTAssertEqual(LinuxDesktop.parseNumber("   variant       variant          double 1.25\n"), 1.25)
        XCTAssertNil(LinuxDesktop.parseNumber(""))
        XCTAssertEqual(LinuxDesktop.parseText("   variant       variant          Cantarell 11\n"), "Cantarell 11")
        XCTAssertEqual(LinuxDesktop.parseText(LinuxPortal.plain("(<<'Cantarell 11'>>,)\n")), "Cantarell 11")
        XCTAssertEqual(LinuxPortal.plain("   variant       variant          uint32 1\n"), "   variant       variant          uint32 1\n")
        XCTAssertTrue(LinuxDesktop.closeIsLeft("close,minimize,maximize:"))
        XCTAssertFalse(LinuxDesktop.closeIsLeft("appmenu:close"))
        let desktop = LinuxDesktop("")
        XCTAssertTrue(desktop.apply(.init(accent: [1, 0, 0], highContrast: true, fontScale: 1.25, fontName: "A 11", buttonsOnLeft: true)))
        XCTAssertEqual(desktop.fontScale, 1.25)
        XCTAssertNotNil(desktop.accentColor)
        XCTAssertTrue(desktop.isHighContrast && desktop.buttonsOnLeft)
        XCTAssertFalse(desktop.apply(.init(fontScale: 1.25, fontName: "A 11")))
        XCTAssertNil(desktop.accentColor)
        XCTAssertTrue(desktop.apply(.init(fontScale: 1.25, fontName: "B 11")), "another font")
        XCTAssertEqual(desktop.fontFamily, "B")
    }
    /// A cancelled finger clicks nothing, and the next tap works.
    func testACancelledFingerClicksNothing() {
        var clicks = 0
        window({ Box(Modifier.empty.size(400, 400).clickable { clicks += 1 }) {} }) { w in
            w.host.touch(.down, 100, 100); w.host.frame()
            w.host.touch(.cancel, 100, 100); w.host.settle()
            XCTAssertEqual(clicks, 0)
            w.host.tap(100, 100)
            XCTAssertEqual(clicks, 1)
        }
    }
    /// What was touched leaves while the finger is down: no click, and what took its place is free for the next tap.
    func testAnElementThatLeavesUnderTheFinger() {
        var first = 0, second = 0
        let there = mutableStateOf(true)
        window({
            if there.value { Box(Modifier.empty.size(400, 400).clickable { first += 1 }) {} } else { Box(Modifier.empty.size(400, 400).clickable { second += 1 }) {} }
        }) { w in
            w.host.touch(.down, 100, 100); w.host.frame()
            there.value = false; w.host.settle()
            w.host.touch(.up, 100, 100); w.host.settle()
            XCTAssertEqual(first, 0); XCTAssertEqual(second, 0)
            w.host.tap(100, 100)
            XCTAssertEqual(first, 0); XCTAssertEqual(second, 1)
        }
    }
}
#endif
