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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

struct TextFieldSlots {
    var label, placeholder, leading, trailing, prefix, suffix, supporting: (() -> Void)?
    init(_ label: (() -> Void)?, _ placeholder: (() -> Void)?, _ leading: (() -> Void)?, _ trailing: (() -> Void)?, _ prefix: (() -> Void)?, _ suffix: (() -> Void)?, _ supporting: (() -> Void)?) {
        self.label = label; self.placeholder = placeholder; self.leading = leading; self.trailing = trailing; self.prefix = prefix; self.suffix = suffix; self.supporting = supporting
    }
}

/// What a text field was called with. The field is skipped while it stays the same, as Compose does: a page that keeps the text of
/// several fields runs again with every key, and only the field with the key has anything new.
struct TextFieldInputs: Equatable {
    struct Calls { var text: ((String) -> Void)?, value: ((TextFieldValue) -> Void)?, state: ((TextFieldState) -> Void)?, action: KeyboardActionHandler?, onTextLayout: ((TextLayoutResult) -> Void)? }
    var text: String?, value: TextFieldValue?, state: ObjectIdentifier?
    var calls: SameClosures<Calls>, slots: SameClosures<TextFieldSlots>, actions: SameClosures<KeyboardActions>? = nil
    var modifier: Modifier, enabled, readOnly, isError: Bool, style: TextStyle?, keyboard: KeyboardOptions
    var numbers: [Int] = [], shape: SameValue, colors: TextFieldColors?, source: ObjectIdentifier?, rest: [SameValue] = []
}

/// What all of Material's text fields are made of.
func decoratedField(_ state: TextFieldState, _ modifier: Modifier, _ enabled: Bool, _ readOnly: Bool, _ style: TextStyle?, _ position: TextFieldLabelPosition, _ slots: TextFieldSlots, _ isError: Bool,
                    _ input: InputTransformation?, _ output: OutputTransformation?, _ visual: VisualTransformation?, _ keyboard: KeyboardOptions, _ action: KeyboardActionHandler?, _ lines: TextFieldLineLimits,
                    _ onTextLayout: ((TextLayoutResult) -> Void)?, _ secure: (TextObfuscationMode, Character)?, _ onValueChange: ((TextFieldState) -> Void)?, outlined: Bool, _ shape: Shape, _ colors: TextFieldColors,
                    _ given: EdgeInsets?, _ source: MutableInteractionSource?, _ file: StaticString, _ line: UInt, _ column: UInt, scrollState: ScrollState? = nil, styled: AnnotatedString? = nil) {
    // Restarts alone, as every composable does in Compose.
    let given = given, isSource = source, given0 = style
    let inputs = TextFieldInputs(state: ObjectIdentifier(state), calls: SameClosures(.init(state: onValueChange, action: action, onTextLayout: onTextLayout)), slots: SameClosures(slots),
        modifier: modifier, enabled: enabled, readOnly: readOnly, isError: isError, style: style, keyboard: keyboard, shape: SameValue(shape), colors: colors, source: source.map { ObjectIdentifier($0) },
        rest: [SameValue(position), SameValue(input), SameValue(output), SameValue(visual), SameValue(lines), SameValue(secure?.0), SameValue(secure?.1), SameValue(given), SameValue(scrollState.map { ObjectIdentifier($0) }), SameValue(styled)])
    restartable(siteKey(file, line, column &+ 19), [inputs]) {
        let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = isSource ?? own, focused = source.collectIsFocusedAsState().value
        var style = given0 ?? LocalTextStyle.current
        if style.color == nil { style.color = colors.text(enabled, isError, focused) }
        let withLabel = slots.label != nil && { if case .inside = position { return true }; return false }()
        let padding = given ?? (withLabel ? TextFieldDefaults.contentPaddingWithLabel() : TextFieldDefaults.contentPaddingWithoutLabel())
        var m = modifier
        if slots.label != nil, position.isCutout { m = m.semantics(mergeDescendants: true, file: file, line: line, column: column) { _ in }.padding(top: minimizedLabelHalfHeight()) }
        if isError { m = m.semantics(file: file, line: line, column: column &+ 1) { $0.error = composeString("default_error_message", "Invalid input") } }
        m = m.defaultMinSize(minWidth: TextFieldDefaults.MinWidth, minHeight: TextFieldDefaults.MinHeight)
        CompositionLocalProvider(LocalTextSelectionColors.provides(colors.textSelectionColors)) {
            CoreTextField(state: state, modifier: m, enabled: enabled, readOnly: readOnly, inputTransformation: input, textStyle: style, keyboardOptions: keyboard, onKeyboardAction: action, lineLimits: lines,
                          onTextLayout: onTextLayout, cursorBrush: .solid(colors.cursor(isError)), outputTransformation: output ?? VisualOutput(visual, styled: styled), decorator: { inner in
                // Only whether there is any text matters here, so that typing doesn't restart the decoration.
                let empty = remember(ObjectIdentifier(state)) { derivedStateOf { state.text.isEmpty } }.value
                var isEmpty = empty
                if let output { let b = TextFieldBuffer(text: state.text, selection: state.selection); output.transformOutput(b); isEmpty = b.text.isEmpty } else if let visual { isEmpty = visual.filter(AnnotatedString(state.text)).text.text.isEmpty }
                commonDecorationBox(isEmpty, inner, position, slots, lines == .singleLine, enabled, isError, source, padding, colors, outlined: outlined, visualText: {
                    if let output { let b = TextFieldBuffer(text: state.text, selection: state.selection); output.transformOutput(b); return b.text }
                    return visual?.filter(AnnotatedString(state.text)).text.text ?? state.text
                }) {
                    if outlined { OutlinedTextFieldDefaults.Container(enabled: enabled, isError: isError, interactionSource: source, colors: colors, shape: shape) }
                    else { TextFieldDefaults.Container(enabled: enabled, isError: isError, interactionSource: source, colors: colors, shape: shape) }
                }
            }, secure: secure, onValueChange: onValueChange, interactionSource: source, scrollState: scrollState, file: file, line: line, column: column)
        }
    }
}

private enum InputPhase { case focused, unfocusedEmpty, unfocusedNotEmpty }

func commonDecorationBox(_ isEmpty: Bool, _ inner: @escaping () -> Void, _ position: TextFieldLabelPosition, _ slots: TextFieldSlots, _ singleLine: Bool, _ enabled: Bool, _ isError: Bool, _ source: InteractionSource,
                                 _ padding: EdgeInsets, _ colors: TextFieldColors, outlined: Bool = false, visualText: (() -> String)? = nil, _ container: @escaping () -> Void) {
    let focused = source.collectIsFocusedAsState().value, type = LocalMaterialTypography.current, large = type.bodyLarge, small = type.bodySmall
    let change = updateTransition(focused ? InputPhase.focused : isEmpty ? .unfocusedEmpty : .unfocusedNotEmpty, label: "TextFieldInputState"), expands = slots.label != nil && position.showExpandedLabel
    let spatial = MotionSchemeKeyTokens.fastSpatial, fast = MotionSchemeKeyTokens.fastEffects, slow = MotionSchemeKeyTokens.slowEffects
    let progress = change.animateFloat(transitionSpec: { _ in spatial }, label: "LabelProgress") { $0 == .unfocusedEmpty && expands ? 0 : 1 }
    let hint = change.animateFloat(transitionSpec: { $0.isTransitioningTo(.unfocusedEmpty, .focused) || $0.isTransitioningTo(.unfocusedNotEmpty, .unfocusedEmpty) ? slow : fast }, label: "PlaceholderOpacity") {
        $0 == .focused ? 1 : $0 == .unfocusedEmpty && !expands ? 1 : 0
    }
    let affix = change.animateFloat(transitionSpec: { _ in fast }, label: "PrefixSuffixOpacity") { $0 == .unfocusedEmpty && expands ? 0 : 1 }
    let labelInk = change.animateColor(transitionSpec: { _ in fast }, label: "LabelContentColor") { _ in colors.label(enabled, isError, focused) }
    // With a colour in only one of the two label styles, the text style's colour moves between them.
    let styleInk = (large.color == nil) == (small.color == nil) ? nil : change.animateColor(transitionSpec: { _ in fast }, label: "LabelTextStyleColor") {
        ($0 == .focused ? small.color : large.color) ?? colors.label(enabled, isError, focused)
    }
    let showHint = remember { derivedStateOf { hint.value > 0 } }.value, showAffix = remember { derivedStateOf { affix.value > 0 } }.value
    let rtl = LocalLayoutDirection.current == .rtl, cutout = remember { mutableStateOf(CGSize.zero) }, cut = position.isCutout, above = position.isAbove, half = minimizedLabelHalfHeight()
    let iconPadding = max(0, (LocalMinimumInteractiveComponentSize.current - SmallIconButtonTokens.iconSize) / 2)
    let start = slots.leading == nil ? padding.left : max(0, padding.left - iconPadding), end = slots.trailing == nil ? padding.right : max(0, padding.right - iconPadding)
    let prefix = showAffix ? slots.prefix : nil, suffix = showAffix ? slots.suffix : nil, placeholder = isEmpty && showHint ? slots.placeholder : nil
    let line = Modifier.empty.heightIn(min: 24).wrapContentHeight(), room = line.padding(start: prefix == nil ? start : 0, end: suffix == nil ? end : 0)

    // With a prefix or a suffix a screen reader gets the shown text alone.
    let spoken = prefix != nil || suffix != nil ? visualText?() ?? "" : ""
    let field = spoken.isEmpty ? room : room.semantics { $0.text = [spoken] }
    let measure: (MeasureScope, [Measurable], Constraints) -> MeasureResult = { (scope: MeasureScope, parts: [Measurable], k: Constraints) -> MeasureResult in
        func part(_ p: Part) -> Measurable? { parts.first { $0.layoutId == AnyHashable(p) } }
        func mix(_ a: CGFloat, _ b: CGFloat, _ f: CGFloat) -> CGFloat { a + PixelGrid.round((b - a) * f) }
        let R = PixelGrid.round, p = CGFloat(progress.value), padTop = R(padding.top), bottom = R(padding.bottom), loose = Constraints(maxW: k.maxW, maxH: k.maxH)
        let leading = part(.leading)?.measure(loose); var x = leading?.width ?? 0
        let trailing = part(.trailing)?.measure(loose.offset(-x, 0)); x += trailing?.width ?? 0
        let prefix = part(.prefix)?.measure(loose.offset(-x, 0)); x += prefix?.width ?? 0
        let suffix = part(.suffix)?.measure(loose.offset(-x, 0)); x += suffix?.width ?? 0
        let before = leading?.width ?? 0, after = trailing?.width ?? 0
        var label: Placeable?, labelRoom: CGFloat = 0
        if cut {
            let sides = R(padding.left) + R(padding.right)
            label = part(.label)?.measure(loose.offset(-mix(x + sides, sides, p), -bottom))
            let size = CGSize(width: (label?.width ?? 0) * p, height: (label?.height ?? 0) * p)
            if cutout.untrackedValue != size { cutout.value = size }
        } else if above { labelRoom = part(.label)?.minIntrinsicHeight(k.minW) ?? 0 } else { label = part(.label)?.measure(loose.offset(-x, -bottom)) }
        let supportingRoom = part(.supporting)?.minIntrinsicHeight(k.minW) ?? 0
        let top = cut ? max(PixelGrid.halved(label?.height ?? 0), padTop) : padTop + (label?.height ?? 0)
        let least = k.offset(-x, -(top + bottom + labelRoom + supportingRoom))
        let field = part(.field)!.measure(Constraints(minW: least.minW, maxW: least.maxW, minH: 0, maxH: least.maxH)), hint_ = part(.placeholder)?.measure(Constraints(maxW: least.maxW, maxH: least.maxH))
        let affixes = (prefix?.width ?? 0) + (suffix?.width ?? 0), high = max(field.height, hint_?.height ?? 0), affixHigh = max(prefix?.height ?? 0, suffix?.height ?? 0), iconHigh = max(leading?.height ?? 0, trailing?.height ?? 0)
        let used = max(max(iconHigh, affixHigh), high + top + labelRoom + bottom)
        let middle = max(max(field.width, hint_?.width ?? 0) + affixes, cut ? mix(label?.width ?? 0, 0, p) : label?.width ?? 0)
        let width = k.constrainWidth(max(before + middle + after, cut ? R(((label?.width ?? 0) + padding.left + padding.right) * p) : 0))
        if above { label = part(.label)?.measure(Constraints(maxW: width, maxH: labelRoom)) }
        let supporting = part(.supporting)?.measure(Constraints(maxW: width, maxH: max(0, k.maxH - used)))
        let labelHigh = label?.height ?? 0, over = above ? labelHigh : 0, body = max(max(high, affixHigh), above ? 0 : mix(labelHigh, 0, p))
        let inside: CGFloat
        if cut { inside = R(padding.top + (max(padding.top, labelHigh / 2) - padding.top) * p + body + padding.bottom) } else {
            inside = R(padding.top + padding.bottom) + (labelHigh > 0 && !above ? max(R(half * 2), R(labelHigh * CGFloat(emphasizedAccelerate.transform(Float(p))))) : 0) + body
        }
        let total = k.constrainHeight(over + max(iconHigh, inside) + (supporting?.height ?? 0)), height = total - (supporting?.height ?? 0) - over
        let container = part(.container)!.measure(Constraints(minW: width, maxW: width, minH: height, maxH: height))
        return scope.layout(width, total) { _ in
            func middle(_ h: CGFloat) -> CGFloat { VAlign.center.offset(height - h) }
            container.place(x: 0, y: over)
            leading?.placeRelative(x: 0, y: over + middle(leading!.height))
            if let label {
                let from = above ? 0 : singleLine ? middle(labelHigh) : padTop + (cut ? 0 : R(half)), to = above ? 0 : cut ? -PixelGrid.halved(labelHigh) : padTop, y = mix(from, to, p)
                if above { label.placeRelative(x: position.minimized.offset(width - label.width), y: y) } else if cut {
                    let left = leading == nil ? padding.left : before + max(0, padding.left - iconPadding), right = trailing == nil ? padding.right : after + max(0, padding.right - iconPadding)
                    let a = position.expanded.offset(width - R(left + right) - label.width) + left, b = position.minimized.offset(width - R(padding.left + padding.right) - label.width) + padding.left
                    label.placeRelative(x: R(a + (b - a) * p), y: y)
                } else {
                    let free = width - before - after - label.width
                    label.placeRelative(x: before + mix(position.expanded.offset(free), position.minimized.offset(free), p), y: y)
                }
            }
            func row(_ h: CGFloat) -> CGFloat {
                if label != nil, !cut, !outlined { return over + padTop + (above ? 0 : labelHigh) }
                let y = singleLine ? middle(h) : padTop
                return cut ? max(y, PixelGrid.halved(labelHigh)) : y
            }
            prefix?.placeRelativeWithLayer(x: before, y: row(prefix!.height)) { $0.alpha = CGFloat(affix.value) }
            let at = before + (prefix?.width ?? 0)
            field.placeRelative(x: at, y: row(field.height))
            hint_?.placeRelativeWithLayer(x: at, y: row(hint_!.height)) { $0.alpha = CGFloat(hint.value) }
            suffix?.placeRelativeWithLayer(x: width - after - suffix!.width, y: row(suffix!.height)) { $0.alpha = CGFloat(affix.value) }
            trailing?.placeRelative(x: width - after, y: over + middle(trailing!.height))
            supporting?.placeRelative(x: 0, y: over + height)
        }
    }
    Layout(measurePolicy: TextFieldMeasurePolicy(block: measure, cutout: cut, above: above, padding: padding, halfLabel: half, progress: progress)) {
        Box(cut ? Modifier.empty.layoutId(Part.container).outlineCutout(cutout, position.minimized, padding, rtl: rtl) : Modifier.empty.layoutId(Part.container), propagateMinConstraints: true, content: container)
        if let icon = slots.leading { Box(Modifier.empty.layoutId(Part.leading).minimumInteractiveComponentSize(), contentAlignment: .center) { CompositionLocalProvider(LocalContentColor.provides(colors.leadingIcon(enabled, isError, focused)), content: icon) } }
        if let icon = slots.trailing { Box(Modifier.empty.layoutId(Part.trailing).minimumInteractiveComponentSize(), contentAlignment: .center) { CompositionLocalProvider(LocalContentColor.provides(colors.trailingIcon(enabled, isError, focused)), content: icon) } }
        if let prefix { Box(Modifier.empty.layoutId(Part.prefix).then(line).padding(start: start, end: 2)) { ProvideContentColorTextStyle(colors.prefix(enabled, isError, focused), large, content: prefix) } }
        if let suffix { Box(Modifier.empty.layoutId(Part.suffix).then(line).padding(start: 2, end: end)) { ProvideContentColorTextStyle(colors.suffix(enabled, isError, focused), large, content: suffix) } }
        if let label = slots.label {
            Box(Modifier.empty.layoutId(Part.label).layout { m, k in
                let p = m.measure(Constraints(minW: k.minW, maxW: k.maxW, minH: k.constrainHeight(PixelGrid.round(24 - 8 * CGFloat(progress.value))), maxH: k.maxH))
                return layout(p.width, p.height) { _ in p.place(x: 0, y: 0) }
            }.wrapContentHeight().then(above ? Modifier.empty.padding(start: 4, end: 4, bottom: 4) : cut ? .empty : Modifier.empty.padding(start: start, end: end))) {
                LabelStyle(progress, labelInk, styleInk, large, small, label)
            }
        }
        if let placeholder { Box(Modifier.empty.layoutId(Part.placeholder).then(room)) { ProvideContentColorTextStyle(colors.placeholder(enabled, isError, focused), large, content: placeholder) } }
        Box(Modifier.empty.layoutId(Part.field).then(field), propagateMinConstraints: true) { inner() }
        if let supporting = slots.supporting {
            Box(Modifier.empty.layoutId(Part.supporting).heightIn(min: 16).wrapContentHeight().padding(start: 16, top: 4, end: 16)) { ProvideContentColorTextStyle(colors.supportingText(enabled, isError, focused), small, content: supporting) }
        }
    }
}

/// The fields' intrinsic sizes, as TextFieldMeasurePolicy and OutlinedTextFieldMeasurePolicy give them.
private struct TextFieldMeasurePolicy: MeasurePolicy {
    let block: (MeasureScope, [Measurable], Constraints) -> MeasureResult
    let cutout, above: Bool, padding: EdgeInsets, halfLabel: CGFloat, progress: TransitionAnimationState<Float>

    func measure(_ scope: MeasureScope, _ measurables: [Measurable], _ constraints: Constraints) -> MeasureResult { block(scope, measurables, constraints) }
    func minIntrinsicWidth(_ measurables: [Measurable], _ height: CGFloat) -> CGFloat? { width(measurables) { $0.minIntrinsicWidth(height) } }
    func maxIntrinsicWidth(_ measurables: [Measurable], _ height: CGFloat) -> CGFloat? { width(measurables) { $0.maxIntrinsicWidth(height) } }
    func minIntrinsicHeight(_ measurables: [Measurable], _ width: CGFloat) -> CGFloat? { height(measurables, width) { $0.minIntrinsicHeight($1) } }
    func maxIntrinsicHeight(_ measurables: [Measurable], _ width: CGFloat) -> CGFloat? { height(measurables, width) { $0.maxIntrinsicHeight($1) } }

    private func width(_ parts: [Measurable], _ of: (Measurable) -> CGFloat) -> CGFloat {
        func size(_ p: Part) -> CGFloat { parts.first { $0.layoutId == AnyHashable(p) }.map(of) ?? 0 }
        let p = CGFloat(progress.value), label = size(.label), affixes = size(.prefix) + size(.suffix)
        let middle = max(size(.field) + affixes, size(.placeholder) + affixes, cutout ? label + PixelGrid.round(-label * p) : label)
        let wrapped = size(.leading) + middle + size(.trailing)
        return cutout ? max(wrapped, PixelGrid.round((label + padding.left + padding.right) * p)) : wrapped
    }

    private func height(_ parts: [Measurable], _ width: CGFloat, _ of: (Measurable, CGFloat) -> CGFloat) -> CGFloat {
        func part(_ p: Part) -> Measurable? { parts.first { $0.layoutId == AnyHashable(p) } }
        var remaining = width
        func take(_ m: Measurable) { if remaining != .infinity { remaining = max(0, remaining - m.maxIntrinsicWidth(.infinity)) } }
        func icon(_ p: Part) -> CGFloat { guard let m = part(p) else { return 0 }; take(m); return of(m, width) }
        func affix(_ p: Part) -> CGFloat { guard let m = part(p) else { return 0 }; let h = of(m, remaining); take(m); return h }
        let p = CGFloat(progress.value), leading = icon(.leading), trailing = icon(.trailing)
        let labelWidth = cutout && width != .infinity ? remaining + PixelGrid.round((width - remaining) * p) : remaining
        let label = part(.label).map { of($0, labelWidth) } ?? 0, prefix = affix(.prefix), suffix = affix(.suffix)
        let field = part(.field).map { of($0, remaining) } ?? 0, hint = part(.placeholder).map { of($0, remaining) } ?? 0
        let supporting = part(.supporting).map { of($0, width) } ?? 0
        let input = max(field, hint, prefix, suffix, above ? 0 : label + PixelGrid.round(-label * p))
        let inside: CGFloat
        if cutout {
            inside = PixelGrid.round(padding.top + (max(padding.top, label / 2) - padding.top) * p + input + padding.bottom)
        } else {
            let floated = label > 0 && !above ? max(PixelGrid.round(halfLabel * 2), PixelGrid.round(label * CGFloat(emphasizedAccelerate.transform(Float(p))))) : 0
            inside = PixelGrid.round(padding.top + padding.bottom) + floated + input
        }
        return (above ? label : 0) + max(leading, trailing, inside) + supporting
    }
}

private enum Part: Hashable { case container, leading, trailing, prefix, suffix, label, placeholder, field, supporting }
private let emphasizedAccelerate = CubicBezierEasing(0.3, 0, 0.8, 0.15)

/// The label's own scope, so that only it is composed again while its size moves.
private func LabelStyle(_ progress: TransitionAnimationState<Float>, _ ink: TransitionAnimationState<Color>, _ styleInk: TransitionAnimationState<Color>?, _ large: TextStyle, _ small: TextStyle, _ content: @escaping () -> Void) {
    var style = lerp(large, small, progress.value)
    if let styleInk { style.color = styleInk.value }
    let scope = remember { AnimatedLabelScope(progress) }
    scope.progress = progress
    ProvideContentColorTextStyle(ink.value, style) { CompositionLocalProvider(LocalTextFieldLabelScope.provides(scope), content: content) }
}

private final class AnimatedLabelScope: TextFieldLabelScope {
    var progress: TransitionAnimationState<Float>
    init(_ p: TransitionAnimationState<Float>) { progress = p }
    var labelMinimizedProgress: Float { progress.value }
}

/// Half the height of the label's line when it is small.
func minimizedLabelHalfHeight() -> CGFloat {
    let h = LocalMaterialTypography.current.bodySmall.lineHeight
    // In dp at the user's text size, as `TextUnit.toDp()`.
    return LocalDensity.current.toDp(h.isSp ? h : 16.sp) / 2
}

extension Constraints {
    /// As the original's `Constraints.offset`.
    func offset(_ x: CGFloat, _ y: CGFloat) -> Constraints { Constraints(minW: max(0, minW + x), maxW: max(0, maxW + x), minH: max(0, minH + y), maxH: max(0, maxH + y)) }
}
#endif
