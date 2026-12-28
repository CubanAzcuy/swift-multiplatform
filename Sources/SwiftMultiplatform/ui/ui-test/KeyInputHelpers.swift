/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; with what a ComposeView does with a key.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif
import SwiftMultiplatformRuntime

#if !os(Linux)
public extension SemanticsNodeInteraction {
    /// Sends one key event to the content's root; true if something handled it.
    @discardableResult
    func performKeyPress(_ keyEvent: KeyEvent) throws -> Bool {
        let n = try fetchSemanticsNode("Failed to send key Event (\(keyEvent.key))")
        guard let v = test.host(of: n) else { throw ComposeTestAssertionError("Failed to find owner") }
        let handled = v.injectKeyEvent(keyEvent)
        test.pump()
        return handled
    }
}
#endif

/// What a US keyboard types with `key`; empty for keys that type nothing.
func typedCharacters(_ key: Key, shift: Bool, capsLock: Bool) -> String {
    let code = key.keyCode
    if (4...29).contains(code), let u = Unicode.Scalar(97 + code - 4) {
        let s = String(Character(u))
        return shift != capsLock ? s.uppercased() : s
    }
    let pairs: [Int: (String, String)] = [
        30: ("1", "!"), 31: ("2", "@"), 32: ("3", "#"), 33: ("4", "$"), 34: ("5", "%"), 35: ("6", "^"), 36: ("7", "&"), 37: ("8", "*"),
        38: ("9", "("), 39: ("0", ")"), 40: ("\r", "\r"), 41: ("\u{1B}", "\u{1B}"), 42: ("\u{8}", "\u{8}"), 43: ("\t", "\t"),
        44: (" ", " "), 45: ("-", "_"), 46: ("=", "+"), 47: ("[", "{"), 48: ("]", "}"), 49: ("\\", "|"), 51: (";", ":"), 52: ("'", "\""),
        53: ("`", "~"), 54: (",", "<"), 55: (".", ">"), 56: ("/", "?"), 84: ("/", "/"), 85: ("*", "*"), 86: ("-", "-"), 87: ("+", "+"),
        88: ("\r", "\r"), 89: ("1", "1"), 90: ("2", "2"), 91: ("3", "3"), 92: ("4", "4"), 93: ("5", "5"), 94: ("6", "6"), 95: ("7", "7"),
        96: ("8", "8"), 97: ("9", "9"), 98: ("0", "0"), 99: (".", "."),
        103: ("=", "="), 133: (",", ","), Key.Plus.keyCode: ("+", "+"), Key.At.keyCode: ("@", "@"), Key.Pound.keyCode: ("#", "#"),
        Key.NumPadLeftParenthesis.keyCode: ("(", "("), Key.NumPadRightParenthesis.keyCode: (")", ")"),
    ]
    guard let p = pairs[code] else { return "" }
    return shift ? p.1 : p.0
}

#if canImport(UIKit)
extension ComposeView {
    var isShownForTest: Bool { window != nil }
    /// A hardware key as UIKit would deliver it: a shortcut the content declares, else the focused path, then Escape closing what is
    /// on top, then the focused text field.
    @discardableResult
    func injectKeyEvent(_ e: KeyEvent) -> Bool {
        if e.type == .keyDown, runShortcut(for: e) { return true }
        var handled = focusOwner.dispatchKey(e)
        if e.type == .keyDown {
            if !handled, e.key == .Escape { handled = dismissTopOverlay() }
            if !handled { handled = typeIntoTextField(e) }
        }
        return handled
    }

    private func runShortcut(for e: KeyEvent) -> Bool {
        var flags: UIKeyModifierFlags = []
        if e.isShiftPressed { flags.insert(.shift) }
        if e.isCtrlPressed { flags.insert(.control) }
        if e.isAltPressed { flags.insert(.alternate) }
        if e.isMetaPressed { flags.insert(.command) }
        let input: String
        switch e.key {
        case .DirectionUp: input = UIKeyCommand.inputUpArrow
        case .DirectionDown: input = UIKeyCommand.inputDownArrow
        case .DirectionLeft: input = UIKeyCommand.inputLeftArrow
        case .DirectionRight: input = UIKeyCommand.inputRightArrow
        case .Escape: input = UIKeyCommand.inputEscape
        default: input = typedCharacters(e.key, shift: false, capsLock: false)
        }
        guard !input.isEmpty, let s = focusOwner.shortcuts().first(where: {
            $0.input.lowercased() == input.lowercased() && $0.modifiers.intersection([.shift, .control, .alternate, .command]) == flags
        }) else { return false }
        s.action()
        return true
    }

    private func typeIntoTextField(_ e: KeyEvent) -> Bool {
        guard focusOwner.focused != nil, !e.isCtrlPressed, !e.isMetaPressed, textInputService.host.client != nil else { return false }
        if e.key == .Backspace { textInputService.host.deleteBackward(); return true }
        let s = e.characters.isEmpty ? typedCharacters(e.key, shift: e.isShiftPressed, capsLock: false) : e.characters
        guard let first = s.unicodeScalars.first, s == "\r" || first.value >= 32 else { return false }
        textInputService.host.insertText(s == "\r" ? "\n" : s)
        return true
    }
}
#endif
#endif
