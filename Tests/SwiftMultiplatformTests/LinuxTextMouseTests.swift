// SPDX-License-Identifier: Apache-2.0
// The mouse in text, as on a Linux desktop: words and lines, Shift, dragging past an edge, the keys on a selection,
// both clipboards.
#if os(Linux)
import XCTest
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform
import SwiftMultiplatformMaterial3

final class LinuxTextMouseTests: XCTestCase {
    private let ctrl: Int32 = 0x1000, delete: Int32 = 67, a: Int32 = 29, c: Int32 = 31, v: Int32 = 50, x: Int32 = 52
    private func window(_ content: @escaping () -> Void, _ body: @MainActor (Windowed) -> Void) {
        MainActor.assumeIsolated { let w = Windowed { Box(Modifier.empty) { content() } }; body(w); w.host.close() }
    }
    private func single(_ text: String, width: CGFloat = 400, _ body: @MainActor (Windowed, TextFieldState) -> Void) {
        let field = TextFieldState(initialText: text)
        window({ BasicTextField(state: field, modifier: Modifier.empty.size(width, 50), lineLimits: .SingleLine) }) { body($0, field) }
    }
    private func selected(_ f: TextFieldState) -> String {
        String(decoding: Array(f.text.utf16)[f.selection.min..<f.selection.max], as: UTF16.self)
    }

    func testDoubleClickTakesTheWordAndTripleTheLine() {
        single("hello world") { w, f in
            w.click(5, 10); w.click(5, 10)
            XCTAssertEqual(self.selected(f), "hello")
            w.click(5, 10)
            XCTAssertEqual(self.selected(f), "hello world")
        }
    }
    func testShiftClickExtends() {
        single("hello world") { w, f in
            w.click(1, 10)
            w.host.advance(600)
            w.send(.button(down: true, x: 390, y: 10, buttons: 1, meta: 1, time: w.host.now), .button(down: false, x: 390, y: 10, buttons: 0, meta: 1, time: w.host.now + 60))
            XCTAssertEqual(self.selected(f), "hello world")
        }
    }
    func testDragPastTheEdgeReachesWhatWasOutOfSight() {
        single("one two three four five six seven eight nine ten", width: 60) { w, f in
            w.send(.button(down: true, x: 1, y: 10, buttons: 1, meta: 0, time: w.host.now))
            for i in 0..<60 { w.send(.move(x: Float(380 + i % 2), y: 10, buttons: 1, meta: 0, time: w.host.now)) }
            w.send(.button(down: false, x: 390, y: 10, buttons: 0, meta: 0, time: w.host.now))
            XCTAssertEqual(f.selection.max, f.text.utf16.count)
            XCTAssertEqual(f.selection.min, 0)
        }
    }
    func testDragUpwardsInSeveralLines() {
        let f = TextFieldState(initialText: "one\ntwo\nthree")
        window({ BasicTextField(state: f, modifier: Modifier.empty.size(400, 300)) }) { w in
            w.send(.button(down: true, x: 300, y: 290, buttons: 1, meta: 0, time: w.host.now), .move(x: 0, y: 1, buttons: 1, meta: 0, time: w.host.now + 100),
                   .button(down: false, x: 0, y: 1, buttons: 0, meta: 0, time: w.host.now + 200))
            XCTAssertEqual(self.selected(f), f.text)
        }
    }
    func testTypingAndBackspaceReplaceASelection() {
        single("hello world") { w, f in
            w.click(5, 10); w.click(5, 10)
            w.press(self.delete)
            XCTAssertEqual(f.text, " world")
            w.press(self.a, meta: self.ctrl)
            w.send(.text("new"))
            XCTAssertEqual(f.text, "new")
        }
    }
    func testCopyCutPaste() {
        single("hello world") { w, f in
            w.click(5, 10); w.click(5, 10)
            w.press(self.c, meta: self.ctrl)
            XCTAssertEqual(w.window.board, "hello")
            w.press(self.x, meta: self.ctrl)
            XCTAssertEqual(f.text, " world")
            w.press(self.v, meta: self.ctrl); w.press(self.v, meta: self.ctrl)
            XCTAssertEqual(f.text, "hellohello world")
        }
    }
    func testSelectingFillsThePrimaryAndTheMiddleButtonPastesIt() {
        single("hello world") { w, f in
            w.click(5, 10); w.click(5, 10)
            XCTAssertEqual(w.window.primary, "hello")
            XCTAssertNil(w.window.board, "the clipboard is left alone")
            w.host.advance(600)
            w.click(390, 10, buttons: 4)
            XCTAssertEqual(f.text, "hello worldhello")
        }
    }
    func testAPasswordIsNeverCopied() {
        let f = TextFieldState(initialText: "secret")
        window({ BasicSecureTextField(state: f, modifier: Modifier.empty.size(400, 50)) }) { w in
            w.click(5, 10); w.click(5, 10)
            w.press(self.a, meta: self.ctrl)
            w.press(self.c, meta: self.ctrl); w.press(self.x, meta: self.ctrl)
            XCTAssertNil(w.window.board); XCTAssertNil(w.window.primary)
            XCTAssertEqual(f.text, "secret")
            // The clicks and Ctrl+A did reach the field: what is typed replaces everything.
            w.send(.text("new"))
            XCTAssertEqual(f.text, "new")
        }
    }
    func testSelectableText() {
        window({ SelectionContainer(Modifier.empty.size(400, 400)) { SwiftMultiplatformMaterial3.Text("hello world") } }) { w in
            w.click(5, 5); w.click(5, 5)
            w.press(self.c, meta: self.ctrl)
            XCTAssertEqual(w.window.board, "hello")
            XCTAssertEqual(w.window.primary, "hello")
        }
    }
    func testTheCursorIsAnIBeamOverText() {
        single("hello") { w, _ in
            w.send(.move(x: 200, y: 300, buttons: 0, meta: 0, time: w.host.now))
            let beside = w.window.cursor
            w.send(.move(x: 20, y: 10, buttons: 0, meta: 0, time: w.host.now))
            XCTAssertNotEqual(w.window.cursor, beside)
        }
    }
    /// A word beside an emoji, which is two UTF-16 units, and a word of a script read from the right.
    func testDoubleClickTakesWordsOfOtherKinds() {
        single("😀 hello") { w, f in
            w.click(40, 10); w.click(40, 10)
            XCTAssertEqual(self.selected(f), "hello")
            w.host.advance(600)
            w.click(4, 10); w.click(4, 10)
            XCTAssertEqual(self.selected(f), "😀", "never half of it")
        }
        single("שלום עולם") { w, f in
            guard let at = w.host.find("שלום עולם") else { XCTFail("the text is there"); return }
            // Left of the middle is the second word.
            w.click(Float(at.x) - 12, 10); w.click(Float(at.x) - 12, 10)
            XCTAssertEqual(self.selected(f), "עולם")
        }
    }
    /// The second click held and moved on takes whole words.
    func testDraggingAfterADoubleClickExtendsByWords() {
        single("one two three four") { w, f in
            w.click(4, 10)
            w.send(.button(down: true, x: 4, y: 10, buttons: 1, meta: 0, time: w.host.now))
            XCTAssertEqual(self.selected(f), "one")
            for x in stride(from: Float(8), through: 48, by: 4) { w.send(.move(x: x, y: 10, buttons: 1, meta: 0, time: w.host.now)) }
            w.send(.button(down: false, x: 48, y: 10, buttons: 0, meta: 0, time: w.host.now))
            XCTAssertTrue(["one two", "one two three"].contains(self.selected(f)), self.selected(f))
        }
    }
}
#endif
