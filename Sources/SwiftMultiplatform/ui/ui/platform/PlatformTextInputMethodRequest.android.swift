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
// Modified for SwiftMultiplatform: translated to Swift. InputConnection and EditorInfo are what Kotlin's StatelessInputConnection asks of Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

#if os(Android) || os(Linux)
/// What an editor gives the keyboard when a session starts.
public protocol PlatformTextInputMethodRequest: AnyObject {
    /// Fill `outAttributes` and return what the keyboard talks to.
    func createInputConnection(_ outAttributes: EditorInfo) -> any InputConnection
}

/// android.view.inputmethod.EditorInfo, the part Swift sets. The numbers are Android's (InputType, EditorInfo.IME_*).
public final class EditorInfo {
    public var inputType = 1        // TYPE_CLASS_TEXT
    public var imeOptions = 0
    public var privateImeOptions: String?
    public var initialSelStart = -1, initialSelEnd = -1
    public init() {}
}

/// android.view.inputmethod.InputConnection, the calls that reach Swift. Offsets are UTF-16.
public protocol InputConnection: AnyObject {
    /// What the keyboard reads: getTextBeforeCursor and the like are cut from these two.
    var text: String { get }
    var selection: TextRange { get }
    func beginBatchEdit() -> Bool
    func endBatchEdit() -> Bool
    func closeConnection()
    func commitText(_ text: String, _ newCursorPosition: Int) -> Bool
    func setComposingRegion(_ start: Int, _ end: Int) -> Bool
    func setComposingText(_ text: String, _ newCursorPosition: Int) -> Bool
    func deleteSurroundingText(_ beforeLength: Int, _ afterLength: Int) -> Bool
    func deleteSurroundingTextInCodePoints(_ beforeLength: Int, _ afterLength: Int) -> Bool
    func setSelection(_ start: Int, _ end: Int) -> Bool
    func finishComposingText() -> Bool
    func performEditorAction(_ editorAction: Int) -> Bool
}

/// android.view.inputmethod.InputConnectionWrapper: passes every call on; override what should differ.
open class InputConnectionWrapper: InputConnection {
    public let target: any InputConnection
    public init(_ target: any InputConnection) { self.target = target }
    open var text: String { target.text }
    open var selection: TextRange { target.selection }
    open func beginBatchEdit() -> Bool { target.beginBatchEdit() }
    open func endBatchEdit() -> Bool { target.endBatchEdit() }
    open func closeConnection() { target.closeConnection() }
    open func commitText(_ text: String, _ newCursorPosition: Int) -> Bool { target.commitText(text, newCursorPosition) }
    open func setComposingRegion(_ start: Int, _ end: Int) -> Bool { target.setComposingRegion(start, end) }
    open func setComposingText(_ text: String, _ newCursorPosition: Int) -> Bool { target.setComposingText(text, newCursorPosition) }
    open func deleteSurroundingText(_ beforeLength: Int, _ afterLength: Int) -> Bool { target.deleteSurroundingText(beforeLength, afterLength) }
    open func deleteSurroundingTextInCodePoints(_ beforeLength: Int, _ afterLength: Int) -> Bool { target.deleteSurroundingTextInCodePoints(beforeLength, afterLength) }
    open func setSelection(_ start: Int, _ end: Int) -> Bool { target.setSelection(start, end) }
    open func finishComposingText() -> Bool { target.finishComposingText() }
    open func performEditorAction(_ editorAction: Int) -> Bool { target.performEditorAction(editorAction) }
}

extension ComposeView {
    /// Starts the keyboard for `request`; the result stops it.
    func startInput(_ request: any PlatformTextInputMethodRequest) -> () -> Void {
        inputRequest = request
        ime(.start)
        return { [weak self] in
            guard let self, inputRequest === request else { return }
            inputRequest = nil
            ime(.stop)
        }
    }
}
#endif
#endif
