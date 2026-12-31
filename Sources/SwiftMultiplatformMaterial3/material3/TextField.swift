/*
 * Copyright 2022 The Android Open Source Project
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

/// A field to type in with a filled background and a line below.
public func TextField(state: TextFieldState, modifier: Modifier = .empty, enabled: Bool = true, readOnly: Bool = false, textStyle: TextStyle? = nil, labelPosition: TextFieldLabelPosition = .inside(), label: (() -> Void)? = nil,
        placeholder: (() -> Void)? = nil, leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil,
        prefix: (() -> Void)? = nil, suffix: (() -> Void)? = nil, supportingText: (() -> Void)? = nil, isError: Bool = false, inputTransformation: InputTransformation? = nil, outputTransformation: OutputTransformation? = nil,
        keyboardOptions: KeyboardOptions = .Default, onKeyboardAction: KeyboardActionHandler? = nil, lineLimits: TextFieldLineLimits = .Default, onTextLayout: ((TextLayoutResult) -> Void)? = nil, scrollState: ScrollState? = nil,
        shape: Shape? = nil, colors: TextFieldColors? = nil, contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [state, modifier, enabled, readOnly, textStyle as Any, labelPosition, SameClosure(f: label), SameClosure(f: placeholder), SameClosure(f: leadingIcon), SameClosure(f: trailingIcon), SameClosure(f: prefix), SameClosure(f: suffix), SameClosure(f: supportingText), isError, inputTransformation as Any, outputTransformation as Any, keyboardOptions, SameFunction(onKeyboardAction), lineLimits, SameFunction(onTextLayout), shape as Any, colors as Any, contentPadding as Any, interactionSource as Any, scrollState as Any]) {
        decoratedField(state, modifier, enabled, readOnly, textStyle, labelPosition, TextFieldSlots(label, placeholder, leadingIcon, trailingIcon, prefix, suffix, supportingText), isError, inputTransformation, outputTransformation, nil, keyboardOptions, onKeyboardAction,
                       lineLimits, onTextLayout, nil, nil, outlined: false, shape ?? TextFieldDefaults.shape, colors ?? TextFieldDefaults.colors(), contentPadding, interactionSource, file, line, column, scrollState: scrollState)
    }
}

/// The same with its text kept by the caller.
public func TextField(value: String, onValueChange: @escaping (String) -> Void, modifier: Modifier = .empty, enabled: Bool = true, readOnly: Bool = false, textStyle: TextStyle? = nil, label: (() -> Void)? = nil,
        placeholder: (() -> Void)? = nil, leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil,
        prefix: (() -> Void)? = nil, suffix: (() -> Void)? = nil, supportingText: (() -> Void)? = nil, isError: Bool = false, visualTransformation: VisualTransformation? = nil, keyboardOptions: KeyboardOptions = .Default,
        keyboardActions: KeyboardActions = .Default, singleLine: Bool = false, maxLines: Int = .max, minLines: Int = 1, interactionSource: MutableInteractionSource? = nil, shape: Shape? = nil, colors: TextFieldColors? = nil,
        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let inputs = TextFieldInputs(text: value, calls: SameClosures(.init(text: onValueChange)), slots: SameClosures(TextFieldSlots(label, placeholder, leadingIcon, trailingIcon, prefix, suffix, supportingText)),
        actions: SameClosures(keyboardActions), modifier: modifier, enabled: enabled, readOnly: readOnly, isError: isError, style: textStyle, keyboard: keyboardOptions,
        numbers: [singleLine ? 1 : 0, maxLines, minLines], shape: SameValue(shape), colors: colors, source: interactionSource.map { ObjectIdentifier($0) }, rest: [SameValue(visualTransformation)])
    restartable(siteKey(file, line, column &+ 29), [inputs]) {
        let state = remember(file: file, line: line, column: column) { TextFieldState(initialText: value, initialSelection: TextRange(0)) }
        // A new value from outside keeps the selection, as far as the text goes.
        state.take(value)
        // What was last reported: two edits without a frame between are both told.
        let last = remember(file: file, line: line, column: column &+ 57) { Ref<String?>(nil) }
        last.value = value
        // A one line field with no action of its own has Done, as in BasicTextField.
        let done = keyboardActions.handler(for: singleLine && keyboardOptions.imeAction == .unspecified ? .done : keyboardOptions.imeAction)
        decoratedField(state, modifier, enabled, readOnly, textStyle, .inside(), TextFieldSlots(label, placeholder, leadingIcon, trailingIcon, prefix, suffix, supportingText), isError, nil, nil, visualTransformation, keyboardOptions, done.map { h in { _ in h() } },
                       singleLine ? .singleLine : .multiLine(minHeightInLines: minLines, maxHeightInLines: maxLines), nil, (visualTransformation as? PasswordVisualTransformation).map { (.hidden, $0.mask) }, { s in if !s.text.sameCharacters(last.value ?? value) { last.value = s.text; onValueChange(s.text) } },
                       outlined: false, shape ?? TextFieldDefaults.shape, colors ?? TextFieldDefaults.colors(), nil, interactionSource, file, line, column &+ 1)
    }
}

/// The same with its text and selection kept by the caller.
public func TextField(value: TextFieldValue, onValueChange: @escaping (TextFieldValue) -> Void, modifier: Modifier = .empty, enabled: Bool = true, readOnly: Bool = false, textStyle: TextStyle? = nil, label: (() -> Void)? = nil,
        placeholder: (() -> Void)? = nil, leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil,
        prefix: (() -> Void)? = nil, suffix: (() -> Void)? = nil, supportingText: (() -> Void)? = nil, isError: Bool = false, visualTransformation: VisualTransformation? = nil, keyboardOptions: KeyboardOptions = .Default,
        keyboardActions: KeyboardActions = .Default, singleLine: Bool = false, maxLines: Int = .max, minLines: Int = 1, interactionSource: MutableInteractionSource? = nil, shape: Shape? = nil, colors: TextFieldColors? = nil,
        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let inputs = TextFieldInputs(value: value, calls: SameClosures(.init(value: onValueChange)), slots: SameClosures(TextFieldSlots(label, placeholder, leadingIcon, trailingIcon, prefix, suffix, supportingText)),
        actions: SameClosures(keyboardActions), modifier: modifier, enabled: enabled, readOnly: readOnly, isError: isError, style: textStyle, keyboard: keyboardOptions,
        numbers: [singleLine ? 1 : 0, maxLines, minLines], shape: SameValue(shape), colors: colors, source: interactionSource.map { ObjectIdentifier($0) }, rest: [SameValue(visualTransformation)])
    restartable(siteKey(file, line, column &+ 29), [inputs]) {
        let state = remember(file: file, line: line, column: column) { TextFieldState(initialText: value.text, initialSelection: value.selection) }
        state.take(value)
        // What was last reported: two edits without a frame between are both told.
        let last = remember(file: file, line: line, column: column &+ 57) { Ref<TextFieldValue?>(nil) }
        last.value = value
        // A one line field with no action of its own has Done, as in BasicTextField.
        let done = keyboardActions.handler(for: singleLine && keyboardOptions.imeAction == .unspecified ? .done : keyboardOptions.imeAction)
        decoratedField(state, modifier, enabled, readOnly, textStyle, .inside(), TextFieldSlots(label, placeholder, leadingIcon, trailingIcon, prefix, suffix, supportingText), isError, nil, nil, visualTransformation, keyboardOptions, done.map { h in { _ in h() } },
                       singleLine ? .singleLine : .multiLine(minHeightInLines: minLines, maxHeightInLines: maxLines), nil, (visualTransformation as? PasswordVisualTransformation).map { (.hidden, $0.mask) }, { s in
            let v = s.value(after: last.value ?? value)
            if v != last.value { last.value = v; onValueChange(v) }
        },
                       outlined: false, shape ?? TextFieldDefaults.shape, colors ?? TextFieldDefaults.colors(), nil, interactionSource, file, line, column &+ 1, styled: value.annotatedString)
    }
}

/// The same with Compose's `onTextLayout`: it gets the density and reads the result when it wants it.
public func TextField(state: TextFieldState, modifier: Modifier = .empty, enabled: Bool = true, readOnly: Bool = false, textStyle: TextStyle? = nil, labelPosition: TextFieldLabelPosition = .inside(), label: (() -> Void)? = nil,
        placeholder: (() -> Void)? = nil, leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil,
        prefix: (() -> Void)? = nil, suffix: (() -> Void)? = nil, supportingText: (() -> Void)? = nil, isError: Bool = false, inputTransformation: InputTransformation? = nil, outputTransformation: OutputTransformation? = nil,
        keyboardOptions: KeyboardOptions = .Default, onKeyboardAction: KeyboardActionHandler? = nil, lineLimits: TextFieldLineLimits = .Default, onTextLayout: @escaping (Density, () -> TextLayoutResult?) -> Void, scrollState: ScrollState? = nil,
        shape: Shape? = nil, colors: TextFieldColors? = nil, contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let density = LocalDensity.current
    TextField(state: state, modifier: modifier, enabled: enabled, readOnly: readOnly, textStyle: textStyle, labelPosition: labelPosition, label: label, placeholder: placeholder, leadingIcon: leadingIcon, trailingIcon: trailingIcon, prefix: prefix, suffix: suffix, supportingText: supportingText, isError: isError, inputTransformation: inputTransformation, outputTransformation: outputTransformation, keyboardOptions: keyboardOptions, onKeyboardAction: onKeyboardAction, lineLimits: lineLimits, onTextLayout: { l in onTextLayout(density, { l }) }, scrollState: scrollState, shape: shape, colors: colors, contentPadding: contentPadding, interactionSource: interactionSource, file: file, line: line, column: column)
}
#endif
