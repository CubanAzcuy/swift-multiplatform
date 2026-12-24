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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

struct KeyModifiers: Hashable {
    private let flags: Int
    private init(flags: Int) { self.flags = flags }
    init(isAltPressed: Bool = false, isCtrlPressed: Bool = false, isMetaPressed: Bool = false, isShiftPressed: Bool = false) {
        flags = (isAltPressed ? 1 : 0) | (isCtrlPressed ? 2 : 0) | (isMetaPressed ? 4 : 0) | (isShiftPressed ? 8 : 0)
    }
    static func + (a: KeyModifiers, b: KeyModifiers) -> KeyModifiers { KeyModifiers(flags: a.flags | b.flags) }

    static let None = KeyModifiers(), Alt = KeyModifiers(isAltPressed: true), Ctrl = KeyModifiers(isCtrlPressed: true)
    static let Meta = KeyModifiers(isMetaPressed: true), Shift = KeyModifiers(isShiftPressed: true)
    static let AltShift = Alt + Shift, CtrlShift = Ctrl + Shift, ShiftMeta = Meta + Shift
    static let CtrlAlt = Ctrl + Alt, CtrlMeta = Ctrl + Meta, AltMeta = Meta + Shift
}

extension KeyEvent {
    var modifiers: KeyModifiers {
        KeyModifiers(isAltPressed: isAltPressed, isCtrlPressed: isCtrlPressed, isMetaPressed: isMetaPressed, isShiftPressed: isShiftPressed)
    }
}
#endif
