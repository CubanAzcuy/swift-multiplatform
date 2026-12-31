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
// Modified for SwiftMultiplatform: translated to Swift. A label is a plain closure and reads LocalTextFieldLabelScope where the original has a receiver.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// A field for a password with a filled background and a line below.
public func SecureTextField(state: TextFieldState, modifier: Modifier = .empty, enabled: Bool = true, textStyle: TextStyle? = nil, labelPosition: TextFieldLabelPosition = .inside(), label: (() -> Void)? = nil,
        placeholder: (() -> Void)? = nil, leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil,
        prefix: (() -> Void)? = nil, suffix: (() -> Void)? = nil, supportingText: (() -> Void)? = nil, isError: Bool = false, inputTransformation: InputTransformation? = nil, textObfuscationMode: TextObfuscationMode = .Default, textObfuscationCharacter: Character = "\u{2022}",
        keyboardOptions: KeyboardOptions = .Default, onKeyboardAction: KeyboardActionHandler? = nil, onTextLayout: ((TextLayoutResult) -> Void)? = nil, scrollState: ScrollState? = nil,
        shape: Shape? = nil, colors: TextFieldColors? = nil, contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [state, modifier, enabled, textStyle as Any, labelPosition, SameClosure(f: label), SameClosure(f: placeholder), SameClosure(f: leadingIcon), SameClosure(f: trailingIcon), SameClosure(f: prefix), SameClosure(f: suffix), SameClosure(f: supportingText), isError, inputTransformation as Any, textObfuscationMode, textObfuscationCharacter, keyboardOptions, SameFunction(onKeyboardAction), SameFunction(onTextLayout), shape as Any, colors as Any, contentPadding as Any, interactionSource as Any, scrollState as Any]) {
        decoratedField(state, modifier, enabled, false, textStyle, labelPosition, TextFieldSlots(label, placeholder, leadingIcon, trailingIcon, prefix, suffix, supportingText), isError, inputTransformation, nil, nil, keyboardOptions, onKeyboardAction,
                       .singleLine, onTextLayout, (textObfuscationMode, textObfuscationCharacter), nil, outlined: false, shape ?? TextFieldDefaults.shape, colors ?? TextFieldDefaults.colors(), contentPadding, interactionSource, file, line, column, scrollState: scrollState)
    }
}

/// A field for a password with an outline that the label cuts into.
public func OutlinedSecureTextField(state: TextFieldState, modifier: Modifier = .empty, enabled: Bool = true, textStyle: TextStyle? = nil, labelPosition: TextFieldLabelPosition = .cutout(), label: (() -> Void)? = nil,
        placeholder: (() -> Void)? = nil, leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil,
        prefix: (() -> Void)? = nil, suffix: (() -> Void)? = nil, supportingText: (() -> Void)? = nil, isError: Bool = false, inputTransformation: InputTransformation? = nil, textObfuscationMode: TextObfuscationMode = .Default, textObfuscationCharacter: Character = "\u{2022}",
        keyboardOptions: KeyboardOptions = .Default, onKeyboardAction: KeyboardActionHandler? = nil, onTextLayout: ((TextLayoutResult) -> Void)? = nil, scrollState: ScrollState? = nil,
        shape: Shape? = nil, colors: TextFieldColors? = nil, contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [state, modifier, enabled, textStyle as Any, labelPosition, SameClosure(f: label), SameClosure(f: placeholder), SameClosure(f: leadingIcon), SameClosure(f: trailingIcon), SameClosure(f: prefix), SameClosure(f: suffix), SameClosure(f: supportingText), isError, inputTransformation as Any, textObfuscationMode, textObfuscationCharacter, keyboardOptions, SameFunction(onKeyboardAction), SameFunction(onTextLayout), shape as Any, colors as Any, contentPadding as Any, interactionSource as Any, scrollState as Any]) {
        decoratedField(state, modifier, enabled, false, textStyle, labelPosition, TextFieldSlots(label, placeholder, leadingIcon, trailingIcon, prefix, suffix, supportingText), isError, inputTransformation, nil, nil, keyboardOptions, onKeyboardAction,
                       .singleLine, onTextLayout, (textObfuscationMode, textObfuscationCharacter), nil, outlined: true, shape ?? OutlinedTextFieldDefaults.shape, colors ?? OutlinedTextFieldDefaults.colors(), contentPadding, interactionSource, file, line, column, scrollState: scrollState)
    }
}

/// The same with Compose's `onTextLayout`: it gets the density and reads the result when it wants it.
public func SecureTextField(state: TextFieldState, modifier: Modifier = .empty, enabled: Bool = true, textStyle: TextStyle? = nil, labelPosition: TextFieldLabelPosition = .inside(), label: (() -> Void)? = nil,
        placeholder: (() -> Void)? = nil, leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil,
        prefix: (() -> Void)? = nil, suffix: (() -> Void)? = nil, supportingText: (() -> Void)? = nil, isError: Bool = false, inputTransformation: InputTransformation? = nil, textObfuscationMode: TextObfuscationMode = .Default, textObfuscationCharacter: Character = "\u{2022}",
        keyboardOptions: KeyboardOptions = .Default, onKeyboardAction: KeyboardActionHandler? = nil, onTextLayout: @escaping (Density, () -> TextLayoutResult?) -> Void, scrollState: ScrollState? = nil,
        shape: Shape? = nil, colors: TextFieldColors? = nil, contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let density = LocalDensity.current
    SecureTextField(state: state, modifier: modifier, enabled: enabled, textStyle: textStyle, labelPosition: labelPosition, label: label, placeholder: placeholder, leadingIcon: leadingIcon, trailingIcon: trailingIcon, prefix: prefix, suffix: suffix, supportingText: supportingText, isError: isError, inputTransformation: inputTransformation, textObfuscationMode: textObfuscationMode, textObfuscationCharacter: textObfuscationCharacter, keyboardOptions: keyboardOptions, onKeyboardAction: onKeyboardAction, onTextLayout: { l in onTextLayout(density, { l }) }, scrollState: scrollState, shape: shape, colors: colors, contentPadding: contentPadding, interactionSource: interactionSource, file: file, line: line, column: column)
}

/// The same with Compose's `onTextLayout`: it gets the density and reads the result when it wants it.
public func OutlinedSecureTextField(state: TextFieldState, modifier: Modifier = .empty, enabled: Bool = true, textStyle: TextStyle? = nil, labelPosition: TextFieldLabelPosition = .cutout(), label: (() -> Void)? = nil,
        placeholder: (() -> Void)? = nil, leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil,
        prefix: (() -> Void)? = nil, suffix: (() -> Void)? = nil, supportingText: (() -> Void)? = nil, isError: Bool = false, inputTransformation: InputTransformation? = nil, textObfuscationMode: TextObfuscationMode = .Default, textObfuscationCharacter: Character = "\u{2022}",
        keyboardOptions: KeyboardOptions = .Default, onKeyboardAction: KeyboardActionHandler? = nil, onTextLayout: @escaping (Density, () -> TextLayoutResult?) -> Void, scrollState: ScrollState? = nil,
        shape: Shape? = nil, colors: TextFieldColors? = nil, contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let density = LocalDensity.current
    OutlinedSecureTextField(state: state, modifier: modifier, enabled: enabled, textStyle: textStyle, labelPosition: labelPosition, label: label, placeholder: placeholder, leadingIcon: leadingIcon, trailingIcon: trailingIcon, prefix: prefix, suffix: suffix, supportingText: supportingText, isError: isError, inputTransformation: inputTransformation, textObfuscationMode: textObfuscationMode, textObfuscationCharacter: textObfuscationCharacter, keyboardOptions: keyboardOptions, onKeyboardAction: onKeyboardAction, onTextLayout: { l in onTextLayout(density, { l }) }, scrollState: scrollState, shape: shape, colors: colors, contentPadding: contentPadding, interactionSource: interactionSource, file: file, line: line, column: column)
}
#endif
