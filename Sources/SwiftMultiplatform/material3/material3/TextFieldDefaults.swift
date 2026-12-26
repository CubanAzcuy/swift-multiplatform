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
// Modified for SwiftMultiplatform: translated to Swift. Labels are plain content: there is no TextFieldLabelScope.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

public enum TextFieldDefaults {
    public static let MinHeight: CGFloat = 56, MinWidth: CGFloat = 280
    /// Material's decoration around a `BasicTextField` of your own: `value` is its text, `innerTextField` what its decoration box gives.
    public static func DecorationBox(value: String, innerTextField: @escaping () -> Void, enabled: Bool, singleLine: Bool, visualTransformation: VisualTransformation?,
                                     interactionSource: InteractionSource, isError: Bool = false, label: (() -> Void)? = nil, placeholder: (() -> Void)? = nil,
                                     leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil, prefix: (() -> Void)? = nil, suffix: (() -> Void)? = nil,
                                     supportingText: (() -> Void)? = nil, shape: Shape? = nil, colors: TextFieldColors? = nil, contentPadding: EdgeInsets? = nil,
                                     container: (() -> Void)? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [value, SameClosure(f: innerTextField), enabled, singleLine, SameValue(visualTransformation), interactionSource, isError, SameClosure(f: label), SameClosure(f: placeholder), SameClosure(f: leadingIcon), SameClosure(f: trailingIcon), SameClosure(f: prefix), SameClosure(f: suffix), SameClosure(f: supportingText), shape as Any, colors as Any, contentPadding as Any, SameClosure(f: container)]) {
            let colors = colors ?? TextFieldDefaults.colors()
            let text = visualTransformation.map { $0.filter(AnnotatedString(value)).text.text } ?? value
            commonDecorationBox(text.isEmpty, innerTextField, .inside(), TextFieldSlots(label, placeholder, leadingIcon, trailingIcon, prefix, suffix, supportingText), singleLine, enabled, isError, interactionSource,
                                contentPadding ?? (label == nil ? TextFieldDefaults.contentPaddingWithoutLabel() : TextFieldDefaults.contentPaddingWithLabel()), colors, visualText: { text }, container ?? { TextFieldDefaults.Container(enabled: enabled, isError: isError, interactionSource: interactionSource, colors: colors, shape: shape) })
        }
    }
    /// The same as a decorator for a `BasicTextField` over a `TextFieldState`.
    public static func decorator(state: TextFieldState, enabled: Bool, lineLimits: TextFieldLineLimits, outputTransformation: OutputTransformation?, interactionSource: InteractionSource,
                                 labelPosition: TextFieldLabelPosition = .inside(), label: (() -> Void)? = nil, placeholder: (() -> Void)? = nil,
                                 leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil, prefix: (() -> Void)? = nil, suffix: (() -> Void)? = nil,
                                 supportingText: (() -> Void)? = nil, isError: Bool = false, colors: TextFieldColors? = nil, contentPadding: EdgeInsets? = nil,
                                 container: (() -> Void)? = nil) -> TextFieldDecorator {
        { inner in
            let colors = colors ?? TextFieldDefaults.colors()
            var text = state.text
            if let outputTransformation { let b = TextFieldBuffer(text: state.text, selection: state.selection); outputTransformation.transformOutput(b); text = b.text }
            var inside = false
            if case .inside = labelPosition { inside = true }
            commonDecorationBox(text.isEmpty, inner, labelPosition, TextFieldSlots(label, placeholder, leadingIcon, trailingIcon, prefix, suffix, supportingText), lineLimits == .singleLine, enabled, isError, interactionSource,
                                contentPadding ?? (label != nil && inside ? TextFieldDefaults.contentPaddingWithLabel() : TextFieldDefaults.contentPaddingWithoutLabel()), colors, visualText: { text },
                                container ?? { TextFieldDefaults.Container(enabled: enabled, isError: isError, interactionSource: interactionSource, colors: colors) })
        }
    }
    public static func contentPaddingWithLabel(start: CGFloat = 16, end: CGFloat = 16, top: CGFloat = 8, bottom: CGFloat = 8) -> EdgeInsets { EdgeInsets(left: start, top: top, right: end, bottom: bottom) }
    public static func contentPaddingWithoutLabel(start: CGFloat = 16, top: CGFloat = 16, end: CGFloat = 16, bottom: CGFloat = 16) -> EdgeInsets { EdgeInsets(left: start, top: top, right: end, bottom: bottom) }
    public static let UnfocusedIndicatorThickness: CGFloat = 1, FocusedIndicatorThickness: CGFloat = 2
    public static var shape: Shape { FilledTextFieldTokens.containerShape(LocalMaterialShapes.current) }
    public static var roundedShape: Shape { LocalMaterialShapes.current.fromToken(.cornerMedium) }
    public static func colors(focusedTextColor: Color? = nil, unfocusedTextColor: Color? = nil, disabledTextColor: Color? = nil, errorTextColor: Color? = nil,
        focusedContainerColor: Color? = nil, unfocusedContainerColor: Color? = nil, disabledContainerColor: Color? = nil, errorContainerColor: Color? = nil,
        cursorColor: Color? = nil, errorCursorColor: Color? = nil, focusedIndicatorColor: Color? = nil, unfocusedIndicatorColor: Color? = nil,
        disabledIndicatorColor: Color? = nil, errorIndicatorColor: Color? = nil, focusedLeadingIconColor: Color? = nil, unfocusedLeadingIconColor: Color? = nil,
        disabledLeadingIconColor: Color? = nil, errorLeadingIconColor: Color? = nil, focusedTrailingIconColor: Color? = nil, unfocusedTrailingIconColor: Color? = nil,
        disabledTrailingIconColor: Color? = nil, errorTrailingIconColor: Color? = nil, focusedLabelColor: Color? = nil, unfocusedLabelColor: Color? = nil,
        disabledLabelColor: Color? = nil, errorLabelColor: Color? = nil, focusedPlaceholderColor: Color? = nil, unfocusedPlaceholderColor: Color? = nil,
        disabledPlaceholderColor: Color? = nil, errorPlaceholderColor: Color? = nil, focusedSupportingTextColor: Color? = nil, unfocusedSupportingTextColor: Color? = nil,
        disabledSupportingTextColor: Color? = nil, errorSupportingTextColor: Color? = nil, focusedPrefixColor: Color? = nil, unfocusedPrefixColor: Color? = nil,
        disabledPrefixColor: Color? = nil, errorPrefixColor: Color? = nil, focusedSuffixColor: Color? = nil, unfocusedSuffixColor: Color? = nil,
        disabledSuffixColor: Color? = nil, errorSuffixColor: Color? = nil, textSelectionColors: TextSelectionColors? = nil) -> TextFieldColors {
        let c = LocalMaterialColorScheme.current; var r = TextFieldColors(textSelectionColors ?? LocalTextSelectionColors.current)
        r.focusedTextColor = focusedTextColor ?? FilledTextFieldTokens.focusInputColor(c)
        r.unfocusedTextColor = unfocusedTextColor ?? FilledTextFieldTokens.inputColor(c)
        r.disabledTextColor = disabledTextColor ?? FilledTextFieldTokens.disabledInputColor(c).copy(alpha: FilledTextFieldTokens.disabledInputOpacity)
        r.errorTextColor = errorTextColor ?? FilledTextFieldTokens.errorInputColor(c)
        r.focusedContainerColor = focusedContainerColor ?? FilledTextFieldTokens.containerColor(c)
        r.unfocusedContainerColor = unfocusedContainerColor ?? FilledTextFieldTokens.containerColor(c)
        r.disabledContainerColor = disabledContainerColor ?? FilledTextFieldTokens.containerColor(c)
        r.errorContainerColor = errorContainerColor ?? FilledTextFieldTokens.containerColor(c)
        r.cursorColor = cursorColor ?? FilledTextFieldTokens.caretColor(c)
        r.errorCursorColor = errorCursorColor ?? FilledTextFieldTokens.errorFocusCaretColor(c)
        r.focusedIndicatorColor = focusedIndicatorColor ?? FilledTextFieldTokens.focusActiveIndicatorColor(c)
        r.unfocusedIndicatorColor = unfocusedIndicatorColor ?? FilledTextFieldTokens.activeIndicatorColor(c)
        r.disabledIndicatorColor = disabledIndicatorColor ?? FilledTextFieldTokens.disabledActiveIndicatorColor(c).copy(alpha: FilledTextFieldTokens.disabledActiveIndicatorOpacity)
        r.errorIndicatorColor = errorIndicatorColor ?? FilledTextFieldTokens.errorActiveIndicatorColor(c)
        r.focusedLeadingIconColor = focusedLeadingIconColor ?? FilledTextFieldTokens.focusLeadingIconColor(c)
        r.unfocusedLeadingIconColor = unfocusedLeadingIconColor ?? FilledTextFieldTokens.leadingIconColor(c)
        r.disabledLeadingIconColor = disabledLeadingIconColor ?? FilledTextFieldTokens.disabledLeadingIconColor(c).copy(alpha: FilledTextFieldTokens.disabledLeadingIconOpacity)
        r.errorLeadingIconColor = errorLeadingIconColor ?? FilledTextFieldTokens.errorLeadingIconColor(c)
        r.focusedTrailingIconColor = focusedTrailingIconColor ?? FilledTextFieldTokens.focusTrailingIconColor(c)
        r.unfocusedTrailingIconColor = unfocusedTrailingIconColor ?? FilledTextFieldTokens.trailingIconColor(c)
        r.disabledTrailingIconColor = disabledTrailingIconColor ?? FilledTextFieldTokens.disabledTrailingIconColor(c).copy(alpha: FilledTextFieldTokens.disabledTrailingIconOpacity)
        r.errorTrailingIconColor = errorTrailingIconColor ?? FilledTextFieldTokens.errorTrailingIconColor(c)
        r.focusedLabelColor = focusedLabelColor ?? FilledTextFieldTokens.focusLabelColor(c)
        r.unfocusedLabelColor = unfocusedLabelColor ?? FilledTextFieldTokens.labelColor(c)
        r.disabledLabelColor = disabledLabelColor ?? FilledTextFieldTokens.disabledLabelColor(c).copy(alpha: FilledTextFieldTokens.disabledLabelOpacity)
        r.errorLabelColor = errorLabelColor ?? FilledTextFieldTokens.errorLabelColor(c)
        r.focusedPlaceholderColor = focusedPlaceholderColor ?? FilledTextFieldTokens.inputPlaceholderColor(c)
        r.unfocusedPlaceholderColor = unfocusedPlaceholderColor ?? FilledTextFieldTokens.inputPlaceholderColor(c)
        r.disabledPlaceholderColor = disabledPlaceholderColor ?? FilledTextFieldTokens.disabledInputColor(c).copy(alpha: FilledTextFieldTokens.disabledInputOpacity)
        r.errorPlaceholderColor = errorPlaceholderColor ?? FilledTextFieldTokens.inputPlaceholderColor(c)
        r.focusedSupportingTextColor = focusedSupportingTextColor ?? FilledTextFieldTokens.focusSupportingColor(c)
        r.unfocusedSupportingTextColor = unfocusedSupportingTextColor ?? FilledTextFieldTokens.supportingColor(c)
        r.disabledSupportingTextColor = disabledSupportingTextColor ?? FilledTextFieldTokens.disabledSupportingColor(c).copy(alpha: FilledTextFieldTokens.disabledSupportingOpacity)
        r.errorSupportingTextColor = errorSupportingTextColor ?? FilledTextFieldTokens.errorSupportingColor(c)
        r.focusedPrefixColor = focusedPrefixColor ?? FilledTextFieldTokens.inputPrefixColor(c)
        r.unfocusedPrefixColor = unfocusedPrefixColor ?? FilledTextFieldTokens.inputPrefixColor(c)
        r.disabledPrefixColor = disabledPrefixColor ?? FilledTextFieldTokens.inputPrefixColor(c).copy(alpha: FilledTextFieldTokens.disabledInputOpacity)
        r.errorPrefixColor = errorPrefixColor ?? FilledTextFieldTokens.inputPrefixColor(c)
        r.focusedSuffixColor = focusedSuffixColor ?? FilledTextFieldTokens.inputSuffixColor(c)
        r.unfocusedSuffixColor = unfocusedSuffixColor ?? FilledTextFieldTokens.inputSuffixColor(c)
        r.disabledSuffixColor = disabledSuffixColor ?? FilledTextFieldTokens.inputSuffixColor(c).copy(alpha: FilledTextFieldTokens.disabledInputOpacity)
        r.errorSuffixColor = errorSuffixColor ?? FilledTextFieldTokens.inputSuffixColor(c)
        return r
    }
    /// Without a line, on a background that stands out less.
    public static func tonalColors() -> TextFieldColors {
        let c = LocalMaterialColorScheme.current; var r = TextFieldColors(LocalTextSelectionColors.current)
        r.focusedTextColor = c.onBackground
        r.unfocusedTextColor = c.onSurface
        r.disabledTextColor = c.onSurface.copy(alpha: FilledTextFieldTokens.disabledInputOpacity)
        r.errorTextColor = c.onBackground
        r.focusedContainerColor = c.surfaceContainer
        r.unfocusedContainerColor = c.surfaceContainer
        r.disabledContainerColor = c.surfaceContainer.copy(alpha: FilledTextFieldTokens.disabledInputOpacity)
        r.errorContainerColor = c.errorContainer
        r.cursorColor = c.primary
        r.errorCursorColor = c.error
        r.focusedIndicatorColor = .clear
        r.unfocusedIndicatorColor = .clear
        r.disabledIndicatorColor = .clear
        r.errorIndicatorColor = .clear
        r.focusedLeadingIconColor = c.onSurfaceVariant
        r.unfocusedLeadingIconColor = c.onSurfaceVariant
        r.disabledLeadingIconColor = c.onSurfaceVariant.copy(alpha: FilledTextFieldTokens.disabledLeadingIconOpacity)
        r.errorLeadingIconColor = c.onSurfaceVariant
        r.focusedTrailingIconColor = c.onSurfaceVariant
        r.unfocusedTrailingIconColor = c.onSurfaceVariant
        r.disabledTrailingIconColor = c.onSurfaceVariant.copy(alpha: FilledTextFieldTokens.disabledTrailingIconOpacity)
        r.errorTrailingIconColor = c.error
        r.focusedLabelColor = c.onSurfaceVariant
        r.unfocusedLabelColor = c.onSurfaceVariant
        r.disabledLabelColor = c.onSurfaceVariant.copy(alpha: FilledTextFieldTokens.disabledLabelOpacity)
        r.errorLabelColor = c.error
        r.focusedPlaceholderColor = c.onSurfaceVariant
        r.unfocusedPlaceholderColor = c.onSurfaceVariant
        r.disabledPlaceholderColor = c.onSurfaceVariant.copy(alpha: FilledTextFieldTokens.disabledInputOpacity)
        r.errorPlaceholderColor = c.onSurfaceVariant
        r.focusedSupportingTextColor = c.onBackground
        r.unfocusedSupportingTextColor = c.onBackground
        r.disabledSupportingTextColor = c.onBackground.copy(alpha: FilledTextFieldTokens.disabledSupportingOpacity)
        r.errorSupportingTextColor = c.error
        r.focusedPrefixColor = c.onBackground
        r.unfocusedPrefixColor = c.onSurfaceVariant
        r.disabledPrefixColor = c.onSurfaceVariant.copy(alpha: FilledTextFieldTokens.disabledInputOpacity)
        r.errorPrefixColor = c.onSurfaceVariant
        r.focusedSuffixColor = c.onBackground
        r.unfocusedSuffixColor = c.onSurfaceVariant
        r.disabledSuffixColor = c.onSurfaceVariant.copy(alpha: FilledTextFieldTokens.disabledInputOpacity)
        r.errorSuffixColor = c.onSurfaceVariant
        return r
    }
    /// The background and the line below, which is thicker and coloured while typing.
    public static func Container(enabled: Bool, isError: Bool, interactionSource: InteractionSource, modifier: Modifier = .empty, colors: TextFieldColors? = nil, shape: Shape? = nil,
                                 focusedIndicatorLineThickness: CGFloat = 2, unfocusedIndicatorLineThickness: CGFloat = 1, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [enabled, isError, interactionSource, modifier, colors as Any, shape as Any, focusedIndicatorLineThickness, unfocusedIndicatorLineThickness]) {
            let c = colors ?? TextFieldDefaults.colors(), focused = interactionSource.collectIsFocusedAsState().value, shape = shape ?? TextFieldDefaults.shape, effects = MotionSchemeKeyTokens.fastEffects
            let back = animateColorAsState(c.container(enabled, isError, focused), animationSpec: effects, file: file, line: line, column: column)
            Box(modifier.background(back, shape: shape).indicatorLine(enabled: enabled, isError: isError, interactionSource: interactionSource, colors: c, textFieldShape: shape,
                focusedIndicatorLineThickness: focusedIndicatorLineThickness, unfocusedIndicatorLineThickness: unfocusedIndicatorLineThickness, file: file, line: line, column: column), file: file, line: line, column: column) {}
        }
    }
}

public extension Modifier {
    /// The line below a filled text field, cut to its shape. `TextFieldDefaults.Container` has it already.
    __consuming func indicatorLine(enabled: Bool, isError: Bool, interactionSource: InteractionSource, colors: TextFieldColors? = nil, textFieldShape: Shape? = nil,
                       focusedIndicatorLineThickness: CGFloat = TextFieldDefaults.FocusedIndicatorThickness, unfocusedIndicatorLineThickness: CGFloat = TextFieldDefaults.UnfocusedIndicatorThickness,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        composed { _ in
            let c = colors ?? TextFieldDefaults.colors(), focused = interactionSource.collectIsFocusedAsState().value, shape = textFieldShape ?? TextFieldDefaults.shape
            let ink = animateColorAsState(c.indicator(enabled, isError, focused), animationSpec: enabled ? MotionSchemeKeyTokens.fastEffects : .snap(), file: file, line: line, column: column &+ 1)
            let wide = animateDpAsState(focused && enabled ? focusedIndicatorLineThickness : unfocusedIndicatorLineThickness, animationSpec: enabled ? MotionSchemeKeyTokens.fastSpatial : .snap(), file: file, line: line, column: column)
            let direction = LocalLayoutDirection.current
            return Modifier.empty.drawWithContent { s in
                s.drawContent()
                guard wide > 0 else { return }
                var square = shape == .rectangle
                if case let .rounded(_, _, be, bs, _, _) = shape.kind { square = be == 0 && bs == 0 }
                let line = { s.drawRect(ink, topLeft: CGPoint(x: 0, y: s.size.height - wide), size: CGSize(width: s.size.width, height: wide)) }
                if square { line() } else { s.clipPath(shape.createOutline(size: s.size, layoutDirection: direction).path, line) }
            }
        }
    }
}

public enum OutlinedTextFieldDefaults {
    public static let MinHeight: CGFloat = 56, MinWidth: CGFloat = 280
    public static var roundedShape: Shape { LocalMaterialShapes.current.fromToken(.cornerMedium) }
    /// Material's decoration around a `BasicTextField` of your own: `value` is its text, `innerTextField` what its decoration box gives.
    public static func DecorationBox(value: String, innerTextField: @escaping () -> Void, enabled: Bool, singleLine: Bool, visualTransformation: VisualTransformation?,
                                     interactionSource: InteractionSource, isError: Bool = false, label: (() -> Void)? = nil, placeholder: (() -> Void)? = nil,
                                     leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil, prefix: (() -> Void)? = nil, suffix: (() -> Void)? = nil,
                                     supportingText: (() -> Void)? = nil, shape: Shape? = nil, colors: TextFieldColors? = nil, contentPadding: EdgeInsets? = nil,
                                     container: (() -> Void)? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [value, SameClosure(f: innerTextField), enabled, singleLine, SameValue(visualTransformation), interactionSource, isError, SameClosure(f: label), SameClosure(f: placeholder), SameClosure(f: leadingIcon), SameClosure(f: trailingIcon), SameClosure(f: prefix), SameClosure(f: suffix), SameClosure(f: supportingText), shape as Any, colors as Any, contentPadding as Any, SameClosure(f: container)]) {
            let colors = colors ?? OutlinedTextFieldDefaults.colors()
            let text = visualTransformation.map { $0.filter(AnnotatedString(value)).text.text } ?? value
            commonDecorationBox(text.isEmpty, innerTextField, .cutout(), TextFieldSlots(label, placeholder, leadingIcon, trailingIcon, prefix, suffix, supportingText), singleLine, enabled, isError, interactionSource,
                                contentPadding ?? OutlinedTextFieldDefaults.contentPaddingWithoutLabel(), colors, outlined: true, visualText: { text }, container ?? { OutlinedTextFieldDefaults.Container(enabled: enabled, isError: isError, interactionSource: interactionSource, colors: colors, shape: shape) })
        }
    }
    /// The same as a decorator for a `BasicTextField` over a `TextFieldState`.
    public static func decorator(state: TextFieldState, enabled: Bool, lineLimits: TextFieldLineLimits, outputTransformation: OutputTransformation?, interactionSource: InteractionSource,
                                 labelPosition: TextFieldLabelPosition = .cutout(), label: (() -> Void)? = nil, placeholder: (() -> Void)? = nil,
                                 leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil, prefix: (() -> Void)? = nil, suffix: (() -> Void)? = nil,
                                 supportingText: (() -> Void)? = nil, isError: Bool = false, colors: TextFieldColors? = nil, contentPadding: EdgeInsets? = nil,
                                 container: (() -> Void)? = nil) -> TextFieldDecorator {
        { inner in
            let colors = colors ?? OutlinedTextFieldDefaults.colors()
            var text = state.text
            if let outputTransformation { let b = TextFieldBuffer(text: state.text, selection: state.selection); outputTransformation.transformOutput(b); text = b.text }
            var inside = false
            if case .inside = labelPosition { inside = true }
            commonDecorationBox(text.isEmpty, inner, labelPosition, TextFieldSlots(label, placeholder, leadingIcon, trailingIcon, prefix, suffix, supportingText), lineLimits == .singleLine, enabled, isError, interactionSource,
                                contentPadding ?? (label != nil && inside ? OutlinedTextFieldDefaults.contentPaddingWithLabel() : OutlinedTextFieldDefaults.contentPaddingWithoutLabel()), colors, outlined: true, visualText: { text },
                                container ?? { OutlinedTextFieldDefaults.Container(enabled: enabled, isError: isError, interactionSource: interactionSource, colors: colors) })
        }
    }
    public static func contentPaddingWithLabel(start: CGFloat = 16, end: CGFloat = 16, top: CGFloat = 8, bottom: CGFloat = 8) -> EdgeInsets { EdgeInsets(left: start, top: top, right: end, bottom: bottom) }
    public static func contentPaddingWithoutLabel(start: CGFloat = 16, top: CGFloat = 16, end: CGFloat = 16, bottom: CGFloat = 16) -> EdgeInsets { EdgeInsets(left: start, top: top, right: end, bottom: bottom) }
    public static let UnfocusedBorderThickness: CGFloat = 1, FocusedBorderThickness: CGFloat = 2
    public static var shape: Shape { OutlinedTextFieldTokens.containerShape(LocalMaterialShapes.current) }
    public static func colors(focusedTextColor: Color? = nil, unfocusedTextColor: Color? = nil, disabledTextColor: Color? = nil, errorTextColor: Color? = nil,
        focusedContainerColor: Color? = nil, unfocusedContainerColor: Color? = nil, disabledContainerColor: Color? = nil, errorContainerColor: Color? = nil,
        cursorColor: Color? = nil, errorCursorColor: Color? = nil, focusedIndicatorColor: Color? = nil, unfocusedIndicatorColor: Color? = nil,
        disabledIndicatorColor: Color? = nil, errorIndicatorColor: Color? = nil, focusedLeadingIconColor: Color? = nil, unfocusedLeadingIconColor: Color? = nil,
        disabledLeadingIconColor: Color? = nil, errorLeadingIconColor: Color? = nil, focusedTrailingIconColor: Color? = nil, unfocusedTrailingIconColor: Color? = nil,
        disabledTrailingIconColor: Color? = nil, errorTrailingIconColor: Color? = nil, focusedLabelColor: Color? = nil, unfocusedLabelColor: Color? = nil,
        disabledLabelColor: Color? = nil, errorLabelColor: Color? = nil, focusedPlaceholderColor: Color? = nil, unfocusedPlaceholderColor: Color? = nil,
        disabledPlaceholderColor: Color? = nil, errorPlaceholderColor: Color? = nil, focusedSupportingTextColor: Color? = nil, unfocusedSupportingTextColor: Color? = nil,
        disabledSupportingTextColor: Color? = nil, errorSupportingTextColor: Color? = nil, focusedPrefixColor: Color? = nil, unfocusedPrefixColor: Color? = nil,
        disabledPrefixColor: Color? = nil, errorPrefixColor: Color? = nil, focusedSuffixColor: Color? = nil, unfocusedSuffixColor: Color? = nil,
        disabledSuffixColor: Color? = nil, errorSuffixColor: Color? = nil, textSelectionColors: TextSelectionColors? = nil) -> TextFieldColors {
        let c = LocalMaterialColorScheme.current; var r = TextFieldColors(textSelectionColors ?? LocalTextSelectionColors.current)
        r.focusedTextColor = focusedTextColor ?? OutlinedTextFieldTokens.focusInputColor(c)
        r.unfocusedTextColor = unfocusedTextColor ?? OutlinedTextFieldTokens.inputColor(c)
        r.disabledTextColor = disabledTextColor ?? OutlinedTextFieldTokens.disabledInputColor(c).copy(alpha: OutlinedTextFieldTokens.disabledInputOpacity)
        r.errorTextColor = errorTextColor ?? OutlinedTextFieldTokens.errorInputColor(c)
        r.focusedContainerColor = focusedContainerColor ?? .clear
        r.unfocusedContainerColor = unfocusedContainerColor ?? .clear
        r.disabledContainerColor = disabledContainerColor ?? .clear
        r.errorContainerColor = errorContainerColor ?? .clear
        r.cursorColor = cursorColor ?? OutlinedTextFieldTokens.caretColor(c)
        r.errorCursorColor = errorCursorColor ?? OutlinedTextFieldTokens.errorFocusCaretColor(c)
        r.focusedIndicatorColor = focusedIndicatorColor ?? OutlinedTextFieldTokens.focusOutlineColor(c)
        r.unfocusedIndicatorColor = unfocusedIndicatorColor ?? OutlinedTextFieldTokens.outlineColor(c)
        r.disabledIndicatorColor = disabledIndicatorColor ?? OutlinedTextFieldTokens.disabledOutlineColor(c).copy(alpha: OutlinedTextFieldTokens.disabledOutlineOpacity)
        r.errorIndicatorColor = errorIndicatorColor ?? OutlinedTextFieldTokens.errorOutlineColor(c)
        r.focusedLeadingIconColor = focusedLeadingIconColor ?? OutlinedTextFieldTokens.focusLeadingIconColor(c)
        r.unfocusedLeadingIconColor = unfocusedLeadingIconColor ?? OutlinedTextFieldTokens.leadingIconColor(c)
        r.disabledLeadingIconColor = disabledLeadingIconColor ?? OutlinedTextFieldTokens.disabledLeadingIconColor(c).copy(alpha: OutlinedTextFieldTokens.disabledLeadingIconOpacity)
        r.errorLeadingIconColor = errorLeadingIconColor ?? OutlinedTextFieldTokens.errorLeadingIconColor(c)
        r.focusedTrailingIconColor = focusedTrailingIconColor ?? OutlinedTextFieldTokens.focusTrailingIconColor(c)
        r.unfocusedTrailingIconColor = unfocusedTrailingIconColor ?? OutlinedTextFieldTokens.trailingIconColor(c)
        r.disabledTrailingIconColor = disabledTrailingIconColor ?? OutlinedTextFieldTokens.disabledTrailingIconColor(c).copy(alpha: OutlinedTextFieldTokens.disabledTrailingIconOpacity)
        r.errorTrailingIconColor = errorTrailingIconColor ?? OutlinedTextFieldTokens.errorTrailingIconColor(c)
        r.focusedLabelColor = focusedLabelColor ?? OutlinedTextFieldTokens.focusLabelColor(c)
        r.unfocusedLabelColor = unfocusedLabelColor ?? OutlinedTextFieldTokens.labelColor(c)
        r.disabledLabelColor = disabledLabelColor ?? OutlinedTextFieldTokens.disabledLabelColor(c).copy(alpha: OutlinedTextFieldTokens.disabledLabelOpacity)
        r.errorLabelColor = errorLabelColor ?? OutlinedTextFieldTokens.errorLabelColor(c)
        r.focusedPlaceholderColor = focusedPlaceholderColor ?? OutlinedTextFieldTokens.inputPlaceholderColor(c)
        r.unfocusedPlaceholderColor = unfocusedPlaceholderColor ?? OutlinedTextFieldTokens.inputPlaceholderColor(c)
        r.disabledPlaceholderColor = disabledPlaceholderColor ?? OutlinedTextFieldTokens.disabledInputColor(c).copy(alpha: OutlinedTextFieldTokens.disabledInputOpacity)
        r.errorPlaceholderColor = errorPlaceholderColor ?? OutlinedTextFieldTokens.inputPlaceholderColor(c)
        r.focusedSupportingTextColor = focusedSupportingTextColor ?? OutlinedTextFieldTokens.focusSupportingColor(c)
        r.unfocusedSupportingTextColor = unfocusedSupportingTextColor ?? OutlinedTextFieldTokens.supportingColor(c)
        r.disabledSupportingTextColor = disabledSupportingTextColor ?? OutlinedTextFieldTokens.disabledSupportingColor(c).copy(alpha: OutlinedTextFieldTokens.disabledSupportingOpacity)
        r.errorSupportingTextColor = errorSupportingTextColor ?? OutlinedTextFieldTokens.errorSupportingColor(c)
        r.focusedPrefixColor = focusedPrefixColor ?? OutlinedTextFieldTokens.inputPrefixColor(c)
        r.unfocusedPrefixColor = unfocusedPrefixColor ?? OutlinedTextFieldTokens.inputPrefixColor(c)
        r.disabledPrefixColor = disabledPrefixColor ?? OutlinedTextFieldTokens.inputPrefixColor(c).copy(alpha: OutlinedTextFieldTokens.disabledInputOpacity)
        r.errorPrefixColor = errorPrefixColor ?? OutlinedTextFieldTokens.inputPrefixColor(c)
        r.focusedSuffixColor = focusedSuffixColor ?? OutlinedTextFieldTokens.inputSuffixColor(c)
        r.unfocusedSuffixColor = unfocusedSuffixColor ?? OutlinedTextFieldTokens.inputSuffixColor(c)
        r.disabledSuffixColor = disabledSuffixColor ?? OutlinedTextFieldTokens.inputSuffixColor(c).copy(alpha: OutlinedTextFieldTokens.disabledInputOpacity)
        r.errorSuffixColor = errorSuffixColor ?? OutlinedTextFieldTokens.inputSuffixColor(c)
        return r
    }
    public static func tonalColors() -> TextFieldColors {
        let c = LocalMaterialColorScheme.current; var r = TextFieldColors(LocalTextSelectionColors.current)
        r.focusedTextColor = c.onBackground
        r.unfocusedTextColor = c.onSurface
        r.disabledTextColor = c.onSurface.copy(alpha: OutlinedTextFieldTokens.disabledInputOpacity)
        r.errorTextColor = c.onBackground
        r.focusedContainerColor = c.onPrimary
        r.unfocusedContainerColor = c.onPrimary
        r.disabledContainerColor = c.onPrimary.copy(alpha: OutlinedTextFieldTokens.disabledInputOpacity)
        r.errorContainerColor = c.errorContainer
        r.cursorColor = c.primary
        r.errorCursorColor = c.error
        r.focusedIndicatorColor = c.outlineVariant
        r.unfocusedIndicatorColor = c.outlineVariant
        r.disabledIndicatorColor = c.outlineVariant
        r.errorIndicatorColor = c.error
        r.focusedLeadingIconColor = c.onSurfaceVariant
        r.unfocusedLeadingIconColor = c.onSurfaceVariant
        r.disabledLeadingIconColor = c.onSurfaceVariant.copy(alpha: OutlinedTextFieldTokens.disabledLeadingIconOpacity)
        r.errorLeadingIconColor = c.onSurfaceVariant
        r.focusedTrailingIconColor = c.onSurfaceVariant
        r.unfocusedTrailingIconColor = c.onSurfaceVariant
        r.disabledTrailingIconColor = c.onSurfaceVariant.copy(alpha: OutlinedTextFieldTokens.disabledTrailingIconOpacity)
        r.errorTrailingIconColor = c.error
        r.focusedLabelColor = c.onSurfaceVariant
        r.unfocusedLabelColor = c.onSurfaceVariant
        r.disabledLabelColor = c.onSurfaceVariant.copy(alpha: OutlinedTextFieldTokens.disabledLabelOpacity)
        r.errorLabelColor = c.error
        r.focusedPlaceholderColor = c.onSurfaceVariant
        r.unfocusedPlaceholderColor = c.onSurfaceVariant
        r.disabledPlaceholderColor = c.onSurfaceVariant.copy(alpha: OutlinedTextFieldTokens.disabledInputOpacity)
        r.errorPlaceholderColor = c.onSurfaceVariant
        r.focusedSupportingTextColor = c.onBackground
        r.unfocusedSupportingTextColor = c.onBackground
        r.disabledSupportingTextColor = c.onBackground.copy(alpha: OutlinedTextFieldTokens.disabledSupportingOpacity)
        r.errorSupportingTextColor = c.error
        r.focusedPrefixColor = c.onBackground
        r.unfocusedPrefixColor = c.onSurfaceVariant
        r.disabledPrefixColor = c.onSurfaceVariant.copy(alpha: OutlinedTextFieldTokens.disabledInputOpacity)
        r.errorPrefixColor = c.onSurfaceVariant
        r.focusedSuffixColor = c.onBackground
        r.unfocusedSuffixColor = c.onSurfaceVariant
        r.disabledSuffixColor = c.onSurfaceVariant.copy(alpha: OutlinedTextFieldTokens.disabledInputOpacity)
        r.errorSuffixColor = c.onSurfaceVariant
        return r
    }
    /// The outline, which is thicker and coloured while typing.
    public static func Container(enabled: Bool, isError: Bool, interactionSource: InteractionSource, modifier: Modifier = .empty, colors: TextFieldColors? = nil, shape: Shape? = nil,
                                 focusedBorderThickness: CGFloat = 2, unfocusedBorderThickness: CGFloat = 1, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [enabled, isError, interactionSource, modifier, colors as Any, shape as Any, focusedBorderThickness, unfocusedBorderThickness]) {
            let c = colors ?? OutlinedTextFieldDefaults.colors(), focused = interactionSource.collectIsFocusedAsState().value, shape = shape ?? OutlinedTextFieldDefaults.shape, effects = MotionSchemeKeyTokens.fastEffects
            let ink = animateColorAsState(c.indicator(enabled, isError, focused), animationSpec: enabled ? effects : .snap(), file: file, line: line, column: column)
            let wide = animateDpAsState(focused && enabled ? focusedBorderThickness : unfocusedBorderThickness, animationSpec: enabled ? MotionSchemeKeyTokens.fastSpatial : .snap(), file: file, line: line, column: column)
            let back = animateColorAsState(c.container(enabled, isError, focused), animationSpec: effects, file: file, line: line, column: column &+ 1)
            Box(modifier.border(wide, ink, shape: shape).background(back, shape: shape), file: file, line: line, column: column) {}
        }
    }
}

public struct TextFieldColors: Equatable {
    public var textSelectionColors: TextSelectionColors
    public var focusedTextColor, unfocusedTextColor, disabledTextColor, errorTextColor, focusedContainerColor, unfocusedContainerColor,
        disabledContainerColor, errorContainerColor, cursorColor, errorCursorColor, focusedIndicatorColor, unfocusedIndicatorColor,
        disabledIndicatorColor, errorIndicatorColor, focusedLeadingIconColor, unfocusedLeadingIconColor, disabledLeadingIconColor, errorLeadingIconColor,
        focusedTrailingIconColor, unfocusedTrailingIconColor, disabledTrailingIconColor, errorTrailingIconColor, focusedLabelColor, unfocusedLabelColor,
        disabledLabelColor, errorLabelColor, focusedPlaceholderColor, unfocusedPlaceholderColor, disabledPlaceholderColor, errorPlaceholderColor,
        focusedSupportingTextColor, unfocusedSupportingTextColor, disabledSupportingTextColor, errorSupportingTextColor, focusedPrefixColor, unfocusedPrefixColor,
        disabledPrefixColor, errorPrefixColor, focusedSuffixColor, unfocusedSuffixColor, disabledSuffixColor, errorSuffixColor: Color
    init(_ selection: TextSelectionColors) {
        textSelectionColors = selection
        focusedTextColor = .clear; unfocusedTextColor = .clear; disabledTextColor = .clear; errorTextColor = .clear
        focusedContainerColor = .clear; unfocusedContainerColor = .clear; disabledContainerColor = .clear; errorContainerColor = .clear
        cursorColor = .clear; errorCursorColor = .clear; focusedIndicatorColor = .clear; unfocusedIndicatorColor = .clear
        disabledIndicatorColor = .clear; errorIndicatorColor = .clear; focusedLeadingIconColor = .clear; unfocusedLeadingIconColor = .clear
        disabledLeadingIconColor = .clear; errorLeadingIconColor = .clear; focusedTrailingIconColor = .clear; unfocusedTrailingIconColor = .clear
        disabledTrailingIconColor = .clear; errorTrailingIconColor = .clear; focusedLabelColor = .clear; unfocusedLabelColor = .clear
        disabledLabelColor = .clear; errorLabelColor = .clear; focusedPlaceholderColor = .clear; unfocusedPlaceholderColor = .clear
        disabledPlaceholderColor = .clear; errorPlaceholderColor = .clear; focusedSupportingTextColor = .clear; unfocusedSupportingTextColor = .clear
        disabledSupportingTextColor = .clear; errorSupportingTextColor = .clear; focusedPrefixColor = .clear; unfocusedPrefixColor = .clear
        disabledPrefixColor = .clear; errorPrefixColor = .clear; focusedSuffixColor = .clear; unfocusedSuffixColor = .clear
        disabledSuffixColor = .clear; errorSuffixColor = .clear
    }
    func cursor(_ isError: Bool) -> Color { isError ? errorCursorColor : cursorColor }
    func text(_ enabled: Bool, _ isError: Bool, _ focused: Bool) -> Color { !enabled ? disabledTextColor : isError ? errorTextColor : focused ? focusedTextColor : unfocusedTextColor }
    func container(_ enabled: Bool, _ isError: Bool, _ focused: Bool) -> Color { !enabled ? disabledContainerColor : isError ? errorContainerColor : focused ? focusedContainerColor : unfocusedContainerColor }
    func indicator(_ enabled: Bool, _ isError: Bool, _ focused: Bool) -> Color { !enabled ? disabledIndicatorColor : isError ? errorIndicatorColor : focused ? focusedIndicatorColor : unfocusedIndicatorColor }
    func leadingIcon(_ enabled: Bool, _ isError: Bool, _ focused: Bool) -> Color { !enabled ? disabledLeadingIconColor : isError ? errorLeadingIconColor : focused ? focusedLeadingIconColor : unfocusedLeadingIconColor }
    func trailingIcon(_ enabled: Bool, _ isError: Bool, _ focused: Bool) -> Color { !enabled ? disabledTrailingIconColor : isError ? errorTrailingIconColor : focused ? focusedTrailingIconColor : unfocusedTrailingIconColor }
    func label(_ enabled: Bool, _ isError: Bool, _ focused: Bool) -> Color { !enabled ? disabledLabelColor : isError ? errorLabelColor : focused ? focusedLabelColor : unfocusedLabelColor }
    func placeholder(_ enabled: Bool, _ isError: Bool, _ focused: Bool) -> Color { !enabled ? disabledPlaceholderColor : isError ? errorPlaceholderColor : focused ? focusedPlaceholderColor : unfocusedPlaceholderColor }
    func supportingText(_ enabled: Bool, _ isError: Bool, _ focused: Bool) -> Color { !enabled ? disabledSupportingTextColor : isError ? errorSupportingTextColor : focused ? focusedSupportingTextColor : unfocusedSupportingTextColor }
    func prefix(_ enabled: Bool, _ isError: Bool, _ focused: Bool) -> Color { !enabled ? disabledPrefixColor : isError ? errorPrefixColor : focused ? focusedPrefixColor : unfocusedPrefixColor }
    func suffix(_ enabled: Bool, _ isError: Bool, _ focused: Bool) -> Color { !enabled ? disabledSuffixColor : isError ? errorSuffixColor : focused ? focusedSuffixColor : unfocusedSuffixColor }
}

/// What a text field's label can ask about itself. Kotlin hands it to the label as a receiver; here it is read inside the label,
/// `LocalTextFieldLabelScope.current`, so that a label stays a plain closure.
public protocol TextFieldLabelScope: AnyObject {
    /// 0 while the label stands in the field, 1 once it is small.
    var labelMinimizedProgress: Float { get }
}
/// nil outside a text field's label.
public let LocalTextFieldLabelScope: CompositionLocal<TextFieldLabelScope?> = compositionLocalOf { nil as TextFieldLabelScope? }

/// Where a text field's label stands: inside, on the outline, or above the field.
public enum TextFieldLabelPosition: Equatable {
    case inside(isAlwaysMinimized: Bool = false, minimizedAlignment: HAlign = .start, expandedAlignment: HAlign = .start)
    case cutout(isAlwaysMinimized: Bool = false, minimizedAlignment: HAlign = .start, expandedAlignment: HAlign = .start)
    case above(alignment: HAlign = .start)
    var isAbove: Bool { if case .above = self { return true }; return false }
    var isCutout: Bool { if case .cutout = self { return true }; return false }
    var showExpandedLabel: Bool { switch self { case .inside(let m, _, _), .cutout(let m, _, _): return !m; case .above: return false } }
    var minimized: HAlign { switch self { case .inside(_, let a, _), .cutout(_, let a, _): return a; case .above(let a): return a } }
    var expanded: HAlign { switch self { case .inside(_, _, let a), .cutout(_, _, let a): return a; case .above(let a): return a } }
}
#endif
