/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Only Android and Linux fields read it; Apple's keys are UIKit's.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

protocol KeyMapping { func map(_ event: KeyEvent) -> KeyCommand? }
private struct KeyMappingOf: KeyMapping {
    let block: (KeyEvent) -> KeyCommand?
    func map(_ event: KeyEvent) -> KeyCommand? { block(event) }
}

/// Copy, paste, select all, undo and the plain keys, with `systemShortcutModifiers` for the shortcuts.
func commonKeyMapping(_ systemShortcutModifiers: KeyModifiers) -> KeyMapping {
    KeyMappingOf { event in
        switch event.modifiers {
        case systemShortcutModifiers + .Shift:
            return event.key == .Z ? .REDO : nil
        case systemShortcutModifiers:
            switch event.key {
            case .C, .Insert, .NumPadInsert: return .COPY
            case .V: return .PASTE
            case .X: return .CUT
            case .A: return .SELECT_ALL
            case .Y: return .REDO
            case .Z: return .UNDO
            default: return nil
            }
        case .Shift:
            switch event.key {
            case .DirectionLeft, .NumPadDirectionLeft: return .SELECT_LEFT_CHAR
            case .DirectionRight, .NumPadDirectionRight: return .SELECT_RIGHT_CHAR
            case .DirectionUp, .NumPadDirectionUp: return .SELECT_UP
            case .DirectionDown, .NumPadDirectionDown: return .SELECT_DOWN
            case .PageUp, .NumPadPageUp: return .SELECT_PAGE_UP
            case .PageDown, .NumPadPageDown: return .SELECT_PAGE_DOWN
            case .MoveHome, .NumPadMoveHome: return .SELECT_LINE_START
            case .MoveEnd, .NumPadMoveEnd: return .SELECT_LINE_END
            case .Insert, .NumPadInsert: return .PASTE
            default: return nil
            }
        case .None:
            switch event.key {
            case .DirectionLeft, .NumPadDirectionLeft: return .LEFT_CHAR
            case .DirectionRight, .NumPadDirectionRight: return .RIGHT_CHAR
            case .DirectionUp, .NumPadDirectionUp: return .UP
            case .DirectionDown, .NumPadDirectionDown: return .DOWN
            case .DirectionCenter: return .CENTER
            case .PageUp, .NumPadPageUp: return .PAGE_UP
            case .PageDown, .NumPadPageDown: return .PAGE_DOWN
            case .MoveHome, .NumPadMoveHome: return .LINE_START
            case .MoveEnd, .NumPadMoveEnd: return .LINE_END
            case .Enter, .NumPadEnter: return .NEW_LINE
            case .Backspace: return .DELETE_PREV_CHAR
            case .Delete: return .DELETE_NEXT_CHAR
            case .Paste: return .PASTE
            case .Cut: return .CUT
            case .Copy: return .COPY
            case .Tab: return .TAB
            default: return nil
            }
        default: return nil
        }
    }
}

let defaultKeyMapping: KeyMapping = {
    let common = commonKeyMapping(.Ctrl)
    return KeyMappingOf { event in
        let keyModifiers = event.modifiers
        switch event.key {
        case .Backspace:
            switch keyModifiers {
            case .None, .Shift, .ShiftMeta: return .DELETE_PREV_CHAR
            case .Ctrl, .CtrlShift: return .DELETE_PREV_WORD
            default: break
            }
        case .Enter, .NumPadEnter:
            switch keyModifiers {
            case .None, .Shift, .Ctrl, .CtrlShift: return .NEW_LINE
            default: break
            }
        default: break
        }
        var command: KeyCommand?
        switch keyModifiers {
        case .CtrlShift:
            switch event.key {
            case .DirectionLeft, .NumPadDirectionLeft: command = .SELECT_LEFT_WORD
            case .DirectionRight, .NumPadDirectionRight: command = .SELECT_RIGHT_WORD
            case .DirectionUp, .NumPadDirectionUp: command = .SELECT_PREV_PARAGRAPH
            case .DirectionDown, .NumPadDirectionDown: command = .SELECT_NEXT_PARAGRAPH
            default: break
            }
        case .Ctrl:
            switch event.key {
            case .DirectionLeft, .NumPadDirectionLeft: command = .LEFT_WORD
            case .DirectionRight, .NumPadDirectionRight: command = .RIGHT_WORD
            case .DirectionUp, .NumPadDirectionUp: command = .PREV_PARAGRAPH
            case .DirectionDown, .NumPadDirectionDown: command = .NEXT_PARAGRAPH
            case .H: command = .DELETE_PREV_CHAR
            case .Delete: command = .DELETE_NEXT_WORD
            case .Backslash: command = .DESELECT
            default: break
            }
        case .Shift:
            switch event.key {
            case .MoveHome, .NumPadMoveHome: command = .SELECT_LINE_START
            case .MoveEnd, .NumPadMoveEnd: command = .SELECT_LINE_END
            default: break
            }
        case .Alt:
            if event.key == .Delete { command = .DELETE_TO_LINE_END }
        default: break
        }
        return command ?? common.map(event)
    }
}()
#endif
