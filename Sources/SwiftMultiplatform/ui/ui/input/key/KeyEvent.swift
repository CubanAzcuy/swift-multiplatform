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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public enum KeyEventType: Equatable {
    case keyDown, keyUp, unknown
    public static let KeyDown = KeyEventType.keyDown, KeyUp = KeyEventType.keyUp, Unknown = KeyEventType.unknown
}

/// Compose's KeyEvent (from a UIPress).
public struct KeyEvent {
    public let key: Key
    public let type: KeyEventType
    public let characters: String
    public let isShiftPressed: Bool
    public let isCtrlPressed: Bool
    public let isAltPressed: Bool
    public let isMetaPressed: Bool
    /// How often a key held down has come again: 0 the first time. As Android's `nativeKeyEvent.repeatCount`, up to 3; always 0 on Apple.
    public let repeatCount: Int
    public let nativeKeyEvent: UIKey?

    init(_ k: UIKey, type: KeyEventType) {
        key = Key(k.keyCode); self.type = type; characters = k.characters
        isShiftPressed = k.modifierFlags.contains(.shift); isCtrlPressed = k.modifierFlags.contains(.control)
        isAltPressed = k.modifierFlags.contains(.alternate); isMetaPressed = k.modifierFlags.contains(.command)
        nativeKeyEvent = k; repeatCount = 0
    }
    public init(key: Key, type: KeyEventType, characters: String = "", shift: Bool = false, ctrl: Bool = false,
                alt: Bool = false, meta: Bool = false, repeatCount: Int = 0) {
        self.key = key; self.type = type; self.characters = characters; isShiftPressed = shift; isCtrlPressed = ctrl
        isAltPressed = alt; isMetaPressed = meta; nativeKeyEvent = nil; self.repeatCount = repeatCount
    }
    /// The character typed (Compose's `utf16CodePoint`).
    public var utf16CodePoint: Int { Int(characters.unicodeScalars.first?.value ?? 0) }
}
#endif
