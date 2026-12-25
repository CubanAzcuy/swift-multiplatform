/*
 * Copyright 2023 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift, with the common handler. Dead keys are combined by the Kotlin side.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation

extension AndroidTextField {
    /// `code` and `meta` are Android's; `unicode` is what the key types, 0 for none.
    func key(_ code: Int32, meta: Int32, unicode: UInt32, down: Bool = true) -> Bool {
        let event = KeyEvent(key: .android(code), type: down ? .keyDown : .keyUp, shift: meta & 1 != 0, ctrl: meta & 0x1000 != 0,
                             alt: meta & 2 != 0, meta: meta & 0x10000 != 0)
        // KeyEvent.cancelsTextSelection: Back, when it is let go.
        if !down && code == 4 && !state.selection.collapsed { ui.deselect(); return true }
        if !down { return consumedDownKeys.remove(code) != nil }
        // interceptDPadAndMoveFocus, the value-based field's: a D-pad leaves the field instead of moving its cursor.
        if meta & 0x20000000 != 0 && state.undoState.legacy != nil && (19...22).contains(code) {
            let to: FocusDirection = code == 19 ? .up : code == 20 ? .down : code == 21 ? .left : .right
            if focusManager?.moveFocus(to) == true { consumedDownKeys.insert(code); return true }
        }
        fromHardwareKeyboard = meta & 0x08000000 != 0
        defer { fromHardwareKeyboard = false }
        var consumed = processKeyDown(event, unicode: unicode, soft: meta & 0x10000000 != 0)
        // Arrows and Tab that the field has no use for go to the next field.
        if !consumed && [19, 20, 21, 22, 61].contains(code) && !event.isCtrlPressed && !event.isAltPressed && (singleLine || code != 61) {
            let to: FocusDirection = code == 19 ? .up : code == 20 ? .down : code == 21 ? .left : code == 22 ? .right : event.isShiftPressed ? .previous : .next
            consumed = focusManager?.moveFocus(to) ?? false
        }
        if consumed { consumedDownKeys.insert(code) }
        return consumed
    }

    private func processKeyDown(_ event: KeyEvent, unicode: UInt32, soft: Bool) -> Bool {
        if unicode >= 32, !(127..<160).contains(unicode), !event.isCtrlPressed, let u = UnicodeScalar(unicode) {
            // What a soft keyboard types leaves the touch interaction as it is.
            if !soft { ui.hardwareKey() }
            guard editable else { return false }
            // A soft keyboard knows what it typed: it isn't restarted (restartImeIfContentChanges).
            replaceSelection(String(Character(u)), restart: !soft)
            preparedSelectionState.resetCachedX()
            return true
        }
        guard let command = platformDefaultKeyMapping.map(event), !command.editsText || editable else { return false }
        ui.hardwareKey()
        var consumed = true
        let c = SelectionMovementDeletionContext(self, soft: soft)
        switch command {
        case .COPY: copy()
        case .PASTE: paste()
        case .CUT: cut()
        case .LEFT_CHAR: c.collapseLeftOr { c.moveCursorLeftByChar() }
        case .RIGHT_CHAR: c.collapseRightOr { c.moveCursorRightByChar() }
        case .LEFT_WORD: c.moveCursorLeftByWord()
        case .RIGHT_WORD: c.moveCursorRightByWord()
        case .PREV_PARAGRAPH: c.moveCursorPrevByParagraph()
        case .NEXT_PARAGRAPH: c.moveCursorNextByParagraph()
        case .UP: c.moveCursorUpByLine()
        case .DOWN: c.moveCursorDownByLine()
        case .PAGE_UP: c.moveCursorUpByPage()
        case .PAGE_DOWN: c.moveCursorDownByPage()
        case .LINE_START: c.moveCursorToLineStart()
        case .LINE_END: c.moveCursorToLineEnd()
        case .LINE_LEFT: c.moveCursorToLineLeftSide()
        case .LINE_RIGHT: c.moveCursorToLineRightSide()
        case .HOME: c.moveCursorToHome()
        case .END: c.moveCursorToEnd()
        case .DELETE_PREV_CHAR: c.moveCursorPrevByCodePointOrEmoji().deleteMovement()
        case .DELETE_NEXT_CHAR: c.moveCursorNextByChar().deleteMovement()
        case .DELETE_PREV_WORD: c.moveCursorPrevByWord().deleteMovement()
        case .DELETE_NEXT_WORD: c.moveCursorNextByWord().deleteMovement()
        case .DELETE_FROM_LINE_START: c.moveCursorToLineStart().deleteMovement()
        case .DELETE_TO_LINE_END: c.moveCursorToLineEnd().deleteMovement()
        case .NEW_LINE:
            if !singleLine { replaceSelection("\n", restart: !soft) } else {
                // Compose's onSubmit: with nothing to run, Enter goes on to what is around the field.
                switch effectiveAction {
                case .next, .previous, .done: break
                case .go, .search, .send: consumed = onImeAction != nil
                default: consumed = false
                }
                imeAction(.unspecified)
            }
        case .TAB: if !singleLine { replaceSelection("\t", restart: !soft) } else { consumed = false }
        case .SELECT_ALL: c.selectAll()
        case .SELECT_LEFT_CHAR: c.moveCursorLeftByChar().selectMovement()
        case .SELECT_RIGHT_CHAR: c.moveCursorRightByChar().selectMovement()
        case .SELECT_LEFT_WORD: c.moveCursorLeftByWord().selectMovement()
        case .SELECT_RIGHT_WORD: c.moveCursorRightByWord().selectMovement()
        case .SELECT_PREV_PARAGRAPH: c.moveCursorPrevByParagraph().selectMovement()
        case .SELECT_NEXT_PARAGRAPH: c.moveCursorNextByParagraph().selectMovement()
        case .SELECT_LINE_START: c.moveCursorToLineStart().selectMovement()
        case .SELECT_LINE_END: c.moveCursorToLineEnd().selectMovement()
        case .SELECT_LINE_LEFT: c.moveCursorToLineLeftSide().selectMovement()
        case .SELECT_LINE_RIGHT: c.moveCursorToLineRightSide().selectMovement()
        case .SELECT_UP: c.moveCursorUpByLine().selectMovement()
        case .SELECT_DOWN: c.moveCursorDownByLine().selectMovement()
        case .SELECT_PAGE_UP: c.moveCursorUpByPage().selectMovement()
        case .SELECT_PAGE_DOWN: c.moveCursorDownByPage().selectMovement()
        case .SELECT_HOME: c.moveCursorToHome().selectMovement()
        case .SELECT_END: c.moveCursorToEnd().selectMovement()
        case .DESELECT: c.deselect()
        case .UNDO, .REDO:
            if command == .UNDO { state.undoState.undo() } else { state.undoState.redo() }
            notifyKeyboard(restart: true); onValueChange?(state)
            return true
        case .CHARACTER_PALETTE: break      // showCharacterPalette does nothing on Android
        case .CENTER: host?.ime(.showKeyboard)
        }
        if command == .UP || command == .DOWN || command == .LEFT_CHAR || command == .RIGHT_CHAR { consumed = c.initialValue != c.selection }
        if c.selection != c.initialValue { select(valueBased ? c.selection : TextRange(s(c.selection.start), s(c.selection.end))) }
        if let end = c.wedgeEnd { setWedge(end: end) }
        return consumed
    }
}
#endif
