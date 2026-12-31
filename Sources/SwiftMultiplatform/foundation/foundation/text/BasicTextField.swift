/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// androidx.compose.foundation.text: BasicTextField / BasicSecureTextField (state-based) and the legacy value-based overloads.
// The same calls on every platform. Each has its own `CoreTextField`, with that system's keyboard, handles and menus:
// BasicTextField.apple.swift (UITextInput), and Android's (InputConnection).

/// Compose's LocalCursorBlinkEnabled: false shows a steady cursor (Android and Linux fields; Apple's caret is its own).
public let LocalCursorBlinkEnabled = staticCompositionLocalOf { true }

/// Compose's `computeHeightFromThreeLines` (HeightInLinesModifier.kt): `count` lines of the field's own style.
func heightFromThreeLines(_ top: CGFloat, _ middle: CGFloat, _ bottom: CGFloat, _ count: Int) -> CGFloat {
    (top + middle * CGFloat(max(count - 2, 0)) + bottom * CGFloat(min(count - 1, 1))).rounded()
}

/// Compose's TextFieldDecorator: wraps the inner text field (labels, placeholders, borders).
#if os(Android) || os(Linux)
public typealias TextFieldDecorator = (_ innerTextField: @escaping () -> Void) -> Void      // a decoration may keep it, as Material's do
#else
public typealias TextFieldDecorator = (_ innerTextField: () -> Void) -> Void
#endif

/// Compose's state-based BasicTextField.
public func BasicTextField(state: TextFieldState, modifier: Modifier = .empty, enabled: Bool = true, readOnly: Bool = false,
                           inputTransformation: InputTransformation? = nil, textStyle: TextStyle = .Default,
                           keyboardOptions: KeyboardOptions = .Default, onKeyboardAction: KeyboardActionHandler? = nil,
                           lineLimits: TextFieldLineLimits = .Default, onTextLayout: ((TextLayoutResult) -> Void)? = nil,
                           cursorBrush: Brush? = nil, outputTransformation: OutputTransformation? = nil,
                           decorator: TextFieldDecorator? = nil,
                           interactionSource: MutableInteractionSource? = nil,
                           scrollState: ScrollState? = nil,
                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    CoreTextField(state: state, modifier: modifier, enabled: enabled, readOnly: readOnly, inputTransformation: inputTransformation,
                  textStyle: textStyle, keyboardOptions: keyboardOptions, onKeyboardAction: onKeyboardAction,
                  lineLimits: lineLimits, onTextLayout: onTextLayout, cursorBrush: cursorBrush,
                  outputTransformation: outputTransformation, decorator: decorator, secure: nil, onValueChange: nil,
                  interactionSource: interactionSource, scrollState: scrollState, file: file, line: line, column: column)
}

/// Compose's BasicSecureTextField: masked, no copy/cut, password autofill (isSecureTextEntry + .password).
public func BasicSecureTextField(state: TextFieldState, modifier: Modifier = .empty, enabled: Bool = true, readOnly: Bool = false,
                                 inputTransformation: InputTransformation? = nil, textStyle: TextStyle = .Default,
                                 keyboardOptions: KeyboardOptions = .Default, onKeyboardAction: KeyboardActionHandler? = nil,
                                 onTextLayout: ((TextLayoutResult) -> Void)? = nil, cursorBrush: Brush? = nil,
                                 decorator: TextFieldDecorator? = nil, textObfuscationMode: TextObfuscationMode = .Default,
                                 textObfuscationCharacter: Character = "\u{2022}",
                                 interactionSource: MutableInteractionSource? = nil,
                           scrollState: ScrollState? = nil,
                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    CoreTextField(state: state, modifier: modifier, enabled: enabled, readOnly: readOnly, inputTransformation: inputTransformation,
                  textStyle: textStyle, keyboardOptions: keyboardOptions, onKeyboardAction: onKeyboardAction,
                  lineLimits: .singleLine, onTextLayout: onTextLayout, cursorBrush: cursorBrush, outputTransformation: nil,
                  decorator: decorator, secure: (textObfuscationMode, textObfuscationCharacter), onValueChange: nil,
                  interactionSource: interactionSource, scrollState: scrollState, file: file, line: line, column: column)
}

/// The same with Compose's `onTextLayout`: it gets the density and reads the result when it wants it.
public func BasicTextField(state: TextFieldState, modifier: Modifier = .empty, enabled: Bool = true, readOnly: Bool = false,
                           inputTransformation: InputTransformation? = nil, textStyle: TextStyle = .Default,
                           keyboardOptions: KeyboardOptions = .Default, onKeyboardAction: KeyboardActionHandler? = nil,
                           lineLimits: TextFieldLineLimits = .Default,
                           onTextLayout: @escaping (Density, () -> TextLayoutResult?) -> Void,
                           cursorBrush: Brush? = nil, outputTransformation: OutputTransformation? = nil,
                           decorator: TextFieldDecorator? = nil, interactionSource: MutableInteractionSource? = nil,
                           scrollState: ScrollState? = nil,
                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let density = LocalDensity.current
    BasicTextField(state: state, modifier: modifier, enabled: enabled, readOnly: readOnly, inputTransformation: inputTransformation,
                   textStyle: textStyle, keyboardOptions: keyboardOptions, onKeyboardAction: onKeyboardAction, lineLimits: lineLimits,
                   onTextLayout: { l in onTextLayout(density, { l }) }, cursorBrush: cursorBrush, outputTransformation: outputTransformation,
                   decorator: decorator, interactionSource: interactionSource, scrollState: scrollState, file: file, line: line, column: column)
}

/// The same with Compose's `onTextLayout`.
public func BasicSecureTextField(state: TextFieldState, modifier: Modifier = .empty, enabled: Bool = true, readOnly: Bool = false,
                                 inputTransformation: InputTransformation? = nil, textStyle: TextStyle = .Default,
                                 keyboardOptions: KeyboardOptions = .Default, onKeyboardAction: KeyboardActionHandler? = nil,
                                 onTextLayout: @escaping (Density, () -> TextLayoutResult?) -> Void, cursorBrush: Brush? = nil,
                                 decorator: TextFieldDecorator? = nil, textObfuscationMode: TextObfuscationMode = .Default,
                                 textObfuscationCharacter: Character = "\u{2022}",
                                 interactionSource: MutableInteractionSource? = nil, scrollState: ScrollState? = nil,
                                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let density = LocalDensity.current
    BasicSecureTextField(state: state, modifier: modifier, enabled: enabled, readOnly: readOnly, inputTransformation: inputTransformation,
                         textStyle: textStyle, keyboardOptions: keyboardOptions, onKeyboardAction: onKeyboardAction,
                         onTextLayout: { l in onTextLayout(density, { l }) }, cursorBrush: cursorBrush, decorator: decorator,
                         textObfuscationMode: textObfuscationMode, textObfuscationCharacter: textObfuscationCharacter,
                         interactionSource: interactionSource, scrollState: scrollState, file: file, line: line, column: column)
}

/// Legacy `BasicTextField(value: String, onValueChange:)`.
public func BasicTextField(value: String, onValueChange: @escaping (String) -> Void, modifier: Modifier = .empty,
                           enabled: Bool = true, readOnly: Bool = false, textStyle: TextStyle = .Default,
                           keyboardOptions: KeyboardOptions = .Default, keyboardActions: KeyboardActions = .Default,
                           singleLine: Bool = false, maxLines: Int = .max, minLines: Int = 1,
                           visualTransformation: VisualTransformation? = nil,
                           onTextLayout: ((TextLayoutResult) -> Void)? = nil, cursorBrush: Brush? = nil,
                           decorationBox: TextFieldDecorator? = nil,
                           interactionSource: MutableInteractionSource? = nil,
                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let state = remember(file: file, line: line, column: column) { TextFieldState(initialText: value) }
    state.take(value)
    // What was last reported: two edits without a frame between are both told.
    let last = remember(file: file, line: line, column: column &+ 40) { Ref<String?>(nil) }
    last.value = value
    let secure: (TextObfuscationMode, Character)? = (visualTransformation as? PasswordVisualTransformation).map { (.hidden, $0.mask) }
    CoreTextField(state: state, modifier: modifier, enabled: enabled, readOnly: readOnly, inputTransformation: nil,
                  textStyle: textStyle, keyboardOptions: keyboardOptions,
                  onKeyboardAction: legacyActions(keyboardActions, singleLine && keyboardOptions.imeAction == .unspecified ? .done : keyboardOptions.imeAction),
                  lineLimits: singleLine ? .singleLine : .multiLine(minHeightInLines: minLines, maxHeightInLines: maxLines),
                  onTextLayout: onTextLayout, cursorBrush: cursorBrush, outputTransformation: VisualOutput(visualTransformation), decorator: decorationBox,
                  secure: secure, onValueChange: { s in if !s.text.sameCharacters(last.value ?? value) { last.value = s.text; onValueChange(s.text) } },
                  interactionSource: interactionSource, file: file, line: line, column: column)
}

/// Legacy `BasicTextField(value: TextFieldValue, onValueChange:)` (selection-aware).
public func BasicTextField(value: TextFieldValue, onValueChange: @escaping (TextFieldValue) -> Void, modifier: Modifier = .empty,
                           enabled: Bool = true, readOnly: Bool = false, textStyle: TextStyle = .Default,
                           keyboardOptions: KeyboardOptions = .Default, keyboardActions: KeyboardActions = .Default,
                           singleLine: Bool = false, maxLines: Int = .max, minLines: Int = 1,
                           visualTransformation: VisualTransformation? = nil,
                           onTextLayout: ((TextLayoutResult) -> Void)? = nil, cursorBrush: Brush? = nil,
                           decorationBox: TextFieldDecorator? = nil,
                           interactionSource: MutableInteractionSource? = nil,
                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let state = remember(file: file, line: line, column: column) { TextFieldState(initialText: value.text, initialSelection: value.selection) }
    state.take(value)
    // What was last reported: two edits without a frame between are both told.
    let last = remember(file: file, line: line, column: column &+ 40) { Ref<TextFieldValue?>(nil) }
    last.value = value
    let secure: (TextObfuscationMode, Character)? = (visualTransformation as? PasswordVisualTransformation).map { (.hidden, $0.mask) }
    CoreTextField(state: state, modifier: modifier, enabled: enabled, readOnly: readOnly, inputTransformation: nil,
                  textStyle: textStyle, keyboardOptions: keyboardOptions,
                  onKeyboardAction: legacyActions(keyboardActions, singleLine && keyboardOptions.imeAction == .unspecified ? .done : keyboardOptions.imeAction),
                  lineLimits: singleLine ? .singleLine : .multiLine(minHeightInLines: minLines, maxHeightInLines: maxLines),
                  onTextLayout: onTextLayout, cursorBrush: cursorBrush,
                  outputTransformation: VisualOutput(visualTransformation, styled: value.annotatedString), decorator: decorationBox,
                  secure: secure, onValueChange: { s in
                      let v = s.value(after: last.value ?? value)
                      if v != last.value { last.value = v; onValueChange(v) }
                  }, interactionSource: interactionSource, file: file, line: line, column: column)
}

extension TextFieldState {
    /// The app's own text for a value-based field keeps the field's selection, pulled into it (`textFieldValueState.copy(text = value)`).
    /// Applied here and now, also while the keyboard is composing, as Compose's EditProcessor.reset.
    package func take(_ value: String) {
        if !text.sameCharacters(value) { replaceByApp(value, selection.coerceIn(0, value.utf16.count)) }
    }
    /// Compose's EditProcessor.reset: another text ends what is being composed, another selection does not, and a value without a
    /// composition commits it.
    package func take(_ value: TextFieldValue) {
        if !text.sameCharacters(value.text) {
            replaceByApp(value.text, value.selection)
        } else if selection != value.selection || value.composition == nil && composition != nil {
            restore(value.text, value.selection, composition: value.composition == nil ? nil : composition)
        }
    }
    /// What a value-based field tells the app, whose last value was `value`: an edit drops the styles, as Compose's EditProcessor does;
    /// a moved cursor keeps them.
    package func value(after value: TextFieldValue) -> TextFieldValue {
        var annotated = text.sameCharacters(value.text) ? value.annotatedString : AnnotatedString(text)
#if os(Android) || os(Linux)
        // Cut, paste and undo keep them, as TextFieldSelectionManager does.
        if let a = valueAnnotated, a.text.sameCharacters(text) { annotated = a }
#endif
        return TextFieldValue(annotatedString: annotated, selection: selection, composition: composition)
    }
}

private func legacyActions(_ a: KeyboardActions, _ ime: ImeAction) -> KeyboardActionHandler? {
    guard let h = a.handler(for: ime) else { return nil }
    return { _ in h() }
}
#endif
