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
// Modified for SwiftMultiplatform: translated to Swift. Compose's deprecated TextInputSession is not told.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Applies a keyboard's commands to a TextFieldValue.
public final class EditProcessor {
    private var bufferState = TextFieldValue()
    private(set) var buffer = EditingBuffer(text: "", selection: .Zero)
    public init() {}

    /// Takes a value the app set.
    public func reset(_ value: TextFieldValue) {
        var textChanged = false, selectionChanged = false
        let compositionChanged = value.composition != buffer.composition
        if !bufferState.text.sameCharacters(value.text) {
            buffer = EditingBuffer(text: value.text, selection: value.selection)
            textChanged = true
        } else if bufferState.selection != value.selection {
            buffer.setSelection(value.selection.min, value.selection.max)
            selectionChanged = true
        }
        if value.composition == nil { buffer.commitComposition() }
        else if let c = value.composition, !c.collapsed { buffer.setComposition(c.min, c.max) }
        if textChanged || (!selectionChanged && compositionChanged) {
            buffer.commitComposition()
            bufferState = value.copy(composition: .some(nil))
        } else {
            bufferState = value
        }
    }

    public func apply(_ editCommands: [any EditCommand]) -> TextFieldValue {
        for c in editCommands { c.applyTo(buffer) }
        let s = buffer.selection
        let state = TextFieldValue(text: buffer.description,
                                   selection: bufferState.selection.reversed ? TextRange(s.max, s.min) : s,
                                   composition: buffer.composition)
        bufferState = state
        return state
    }

    public func toTextFieldValue() -> TextFieldValue { bufferState }
}
#endif
