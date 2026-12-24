import XCTest
@testable import SwiftMultiplatform

/// What the file by file comparison with Compose 1.13.1 found in foundation/text.
@MainActor
final class CompareTextTests: XCTestCase {
    private func type(_ s: TextFieldState, _ t: String) {
        let b = TextFieldBuffer(text: s.text, selection: s.selection)
        b.replace(b.selection.min, b.selection.max, t)
        s.commit(b, undoable: true, transformation: nil, merge: true)
    }

    // KeyMapping.kt: the shortcuts that were missing.
    func testKeyMapping() {
        func map(_ key: Key, shift: Bool = false, ctrl: Bool = false, alt: Bool = false) -> KeyCommand? {
            defaultKeyMapping.map(KeyEvent(key: key, type: .keyDown, shift: shift, ctrl: ctrl, alt: alt))
        }
        XCTAssertEqual(map(.Insert, ctrl: true), .COPY)
        XCTAssertEqual(map(.Insert, shift: true), .PASTE)
        XCTAssertEqual(map(.Y, ctrl: true), .REDO)
        XCTAssertEqual(map(.H, ctrl: true), .DELETE_PREV_CHAR)
        XCTAssertEqual(map(.Backslash, ctrl: true), .DESELECT)
        XCTAssertEqual(map(.Backspace, ctrl: true), .DELETE_PREV_WORD)
        XCTAssertEqual(map(.DirectionUp, shift: true, ctrl: true), .SELECT_PREV_PARAGRAPH)
        XCTAssertEqual(map(.Delete, alt: true), .DELETE_TO_LINE_END)
        XCTAssertNil(map(.A, alt: true))
    }

    func testParagraphBounds() {
        let t = "ab\ncd\n"
        XCTAssertEqual(t.getParagraphBoundary(4), TextRange(3, 5))
        XCTAssertEqual(t.findParagraphStart(2), 0)
        XCTAssertEqual(t.findParagraphEnd(3), 5)
        XCTAssertEqual(t.findParagraphStart(6), 6)
    }

    // TextUndoManager: typing merges, a new line and a paste elsewhere do not.
    func testUndoSteps() {
        let s = TextFieldState()
        type(s, "a"); type(s, "b"); type(s, "\n"); type(s, "c")
        s.undoState.undo(); XCTAssertEqual(s.text, "ab\n")
        s.undoState.undo(); XCTAssertEqual(s.text, "ab")
        s.undoState.undo(); XCTAssertEqual(s.text, "")
        XCTAssertFalse(s.undoState.canUndo)
        s.undoState.redo(); XCTAssertEqual(s.text, "ab")
        s.edit { $0.selection = TextRange(0) }
        type(s, "x")
        XCTAssertFalse(s.undoState.canRedo)
        s.undoState.undo(); XCTAssertEqual(s.text, "ab")
    }

    func testUndoHoldsAHundredStepsAndIsSaved() {
        let s = TextFieldState()
        for i in 0..<120 { s.edit { $0.append("\(i % 10)") } }
        let restored = TextFieldState()
        restored.restore(from: s.savedValue)
        var steps = 0
        while restored.undoState.canUndo && steps < 200 { restored.undoState.undo(); steps += 1 }
        // The stacks hold a hundred; the step kept aside pushes the oldest out when it joins them.
        XCTAssertEqual(steps, 100)
    }

    // ChangeTracker: a later change earlier in the text moves the ones behind it.
    func testChangesMoveAndMerge() {
        let b = TextFieldBuffer(text: "hello world", selection: TextRange(0))
        b.replace(6, 11, "there")
        b.replace(0, 0, "oh ")
        XCTAssertEqual(b.changes.changeCount, 2)
        XCTAssertEqual(b.changes.getRange(1), TextRange(9, 14))
        XCTAssertEqual(b.changes.getOriginalRange(1), TextRange(6, 11))
        b.replace(9, 10, "T")
        XCTAssertEqual(b.changes.changeCount, 2)
    }

    func testKeyboardActionScope() {
        var asked: [ImeAction] = []
        let actions = KeyboardActions(onDone: { $0.defaultKeyboardAction(.done) })
        KeyboardActionRunner.running({ asked.append($0) }) { actions.onDone?() }
        XCTAssertEqual(asked, [.done])
        XCTAssertNotNil(KeyboardActions(onAny: { _ in }).onSearch)
        XCTAssertEqual(KeyboardOptions.Default.copy(imeAction: .go).imeAction, .go)
    }

    // CodepointTransformation.kt: one dot for one code point, a new line in one line is a space.
    func testCodepointTransformations() {
        let (dots, map) = passwordCodepointTransformation("a\u{1F600}b", "*", reveal: -1)
        XCTAssertEqual(dots, "***")
        XCTAssertEqual(map?.toDisplay(3), 2); XCTAssertEqual(map?.toSource(2), 3); XCTAssertEqual(map?.toDisplay(4), 3)
        XCTAssertNil(passwordCodepointTransformation("abc", "*", reveal: 1).1)
        XCTAssertEqual(passwordCodepointTransformation("abc", "*", reveal: 1).0, "*b*")
        XCTAssertEqual(singleLineCodepointTransformation("a\nb"), "a b")
    }

    // UndoManager.kt and TextUndoManager.kt: a paste is a step of its own.
    func testAnEditThatNeverMerges() {
        let s = TextFieldState()
        type(s, "a")
        let b = TextFieldBuffer(text: s.text, selection: s.selection)
        b.replace(1, 1, "pasted")
        s.commit(b, undoable: true, transformation: nil, merge: false)
        type(s, "c")
        s.undoState.undo(); XCTAssertEqual(s.text, "apasted")
        s.undoState.undo(); XCTAssertEqual(s.text, "a")
    }
}
