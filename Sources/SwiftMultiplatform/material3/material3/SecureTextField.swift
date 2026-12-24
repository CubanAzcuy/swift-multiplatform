/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. A label is a plain closure: the original's TextFieldLabelScope and the scroll state are not here yet.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// A field for a password with a filled background and a line below.
public func SecureTextField(state: TextFieldState, modifier: Modifier = .empty, enabled: Bool = true, textStyle: TextStyle? = nil, labelPosition: TextFieldLabelPosition = .inside(), label: (() -> Void)? = nil,
        placeholder: (() -> Void)? = nil, leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil,
        prefix: (() -> Void)? = nil, suffix: (() -> Void)? = nil, supportingText: (() -> Void)? = nil, isError: Bool = false, inputTransformation: InputTransformation? = nil, textObfuscationMode: TextObfuscationMode = .Default, textObfuscationCharacter: Character = "\u{2022}",
        keyboardOptions: KeyboardOptions = .Default, onKeyboardAction: KeyboardActionHandler? = nil, onTextLayout: ((TextLayoutResult) -> Void)? = nil,
        shape: Shape? = nil, colors: TextFieldColors? = nil, contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [state, modifier, enabled, textStyle as Any, labelPosition, SameClosure(f: label), SameClosure(f: placeholder), SameClosure(f: leadingIcon), SameClosure(f: trailingIcon), SameClosure(f: prefix), SameClosure(f: suffix), SameClosure(f: supportingText), isError, inputTransformation as Any, textObfuscationMode, textObfuscationCharacter, keyboardOptions, SameFunction(onKeyboardAction), SameFunction(onTextLayout), shape as Any, colors as Any, contentPadding as Any, interactionSource as Any]) {
        decoratedField(state, modifier, enabled, false, textStyle, labelPosition, TextFieldSlots(label, placeholder, leadingIcon, trailingIcon, prefix, suffix, supportingText), isError, inputTransformation, nil, nil, keyboardOptions, onKeyboardAction,
                       .singleLine, onTextLayout, (textObfuscationMode, textObfuscationCharacter), nil, outlined: false, shape ?? TextFieldDefaults.shape, colors ?? TextFieldDefaults.colors(), contentPadding, interactionSource, file, line, column)
    }
}

/// A field for a password with an outline that the label cuts into.
public func OutlinedSecureTextField(state: TextFieldState, modifier: Modifier = .empty, enabled: Bool = true, textStyle: TextStyle? = nil, labelPosition: TextFieldLabelPosition = .cutout(), label: (() -> Void)? = nil,
        placeholder: (() -> Void)? = nil, leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil,
        prefix: (() -> Void)? = nil, suffix: (() -> Void)? = nil, supportingText: (() -> Void)? = nil, isError: Bool = false, inputTransformation: InputTransformation? = nil, textObfuscationMode: TextObfuscationMode = .Default, textObfuscationCharacter: Character = "\u{2022}",
        keyboardOptions: KeyboardOptions = .Default, onKeyboardAction: KeyboardActionHandler? = nil, onTextLayout: ((TextLayoutResult) -> Void)? = nil,
        shape: Shape? = nil, colors: TextFieldColors? = nil, contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [state, modifier, enabled, textStyle as Any, labelPosition, SameClosure(f: label), SameClosure(f: placeholder), SameClosure(f: leadingIcon), SameClosure(f: trailingIcon), SameClosure(f: prefix), SameClosure(f: suffix), SameClosure(f: supportingText), isError, inputTransformation as Any, textObfuscationMode, textObfuscationCharacter, keyboardOptions, SameFunction(onKeyboardAction), SameFunction(onTextLayout), shape as Any, colors as Any, contentPadding as Any, interactionSource as Any]) {
        decoratedField(state, modifier, enabled, false, textStyle, labelPosition, TextFieldSlots(label, placeholder, leadingIcon, trailingIcon, prefix, suffix, supportingText), isError, inputTransformation, nil, nil, keyboardOptions, onKeyboardAction,
                       .singleLine, onTextLayout, (textObfuscationMode, textObfuscationCharacter), nil, outlined: true, shape ?? OutlinedTextFieldDefaults.shape, colors ?? OutlinedTextFieldDefaults.colors(), contentPadding, interactionSource, file, line, column)
    }
}
#endif
