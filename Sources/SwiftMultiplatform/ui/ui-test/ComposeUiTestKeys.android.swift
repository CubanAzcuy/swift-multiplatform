/*
 * Copyright 2019 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift (from AndroidComposeUiTest.android.kt): keys as Android delivers them; Linux takes the same.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

extension ComposeView {
    /// A key the way the view gets it from Android: KeyEvent's number, meta state and character.
    @discardableResult
    func injectKeyEvent(_ e: KeyEvent) -> Bool {
        let meta: Int32 = (e.isShiftPressed ? 1 : 0) | (e.isAltPressed ? 2 : 0) | (e.isCtrlPressed ? 0x1000 : 0) | (e.isMetaPressed ? 0x10000 : 0)
        let typed = e.characters.isEmpty ? typedCharacters(e.key, shift: e.isShiftPressed, capsLock: false) : e.characters
        var unicode = typed.unicodeScalars.first?.value ?? 0
        if unicode == 13 { unicode = 10 } else if unicode < 32 && unicode != 9 { unicode = 0 }       // KeyCharacterMap's
        var handled = false
        ComposeView.select(number) {
            handled = key(Int32(e.key.nativeKeyCode), meta: meta, unicode: e.isCtrlPressed || e.isMetaPressed ? 0 : unicode, down: e.type == .keyDown)
        }
        return handled
    }
    func dismissPopupIfOutside(_ p: CGPoint) -> Bool { popupsTouched(outside: p) }
    /// Scrollbars that show under a pointer are the Mac's.
    func hoverScrollers(_ p: CGPoint?) {}
}
#endif
