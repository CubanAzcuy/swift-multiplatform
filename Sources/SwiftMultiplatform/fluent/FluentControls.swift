/*
 * Sizes, states and layout ported from microsoft-ui-xaml (https://github.com/microsoft/microsoft-ui-xaml),
 * the Button, ToggleSwitch, CheckBox and RadioButton styles.
 *
 * Copyright (c) Microsoft Corporation. All rights reserved.
 * Licensed under the MIT License. See LICENSES/MIT-microsoft-ui-xaml.txt.
 */
// The controls are our own, drawn from foundation's pieces: clicks, toggling, choosing, keys and what a screen reader hears are foundation's.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime

/// What every Fluent control that can be pressed watches.
struct FluentInteraction {
    let source: MutableInteractionSource, state: FluentControlState, focused: Bool
}

@Composable
func rememberFluentInteraction(enabled: Bool) -> FluentInteraction {
    let source = remember { MutableInteractionSource() }
    let hovered = source.collectIsHoveredAsState().value, pressed = source.collectIsPressedAsState().value
    let focused = source.collectIsFocusedAsState().value
    return FluentInteraction(source: source, state: FluentControlState(enabled: enabled, hovered: hovered, pressed: pressed), focused: enabled && focused)
}

extension Modifier {
    /// WinUI's focus rectangle: 2 outside and 1 inside it, around the control grown by `x` and `y`.
    __consuming func fluentFocus(_ on: Bool, _ colors: FluentColors, x: CGFloat = 3, y: CGFloat = 3, radius: CGFloat = FluentMetrics.controlCornerRadius) -> Modifier {
        drawWithContent { d in
            d.drawContent()
            guard on else { return }
            d.drawRoundRect(colors.focusOuter, topLeft: CGPoint(x: 1 - x, y: 1 - y), size: CGSize(width: d.size.width + 2 * x - 2, height: d.size.height + 2 * y - 2),
                            cornerRadius: radius + 2, style: .stroke(width: 2))
            d.drawRoundRect(colors.focusInner, topLeft: CGPoint(x: 2.5 - x, y: 2.5 - y), size: CGSize(width: d.size.width + 2 * x - 5, height: d.size.height + 2 * y - 5),
                            cornerRadius: radius + 1, style: .stroke(width: 1))
        }
    }
}

/// The outline of a control `height` tall, its two colours meeting near the edge that is lit.
func fluentElevation(_ top: Color, _ bottom: Color, dark: Bool, height: CGFloat = FluentMetrics.controlHeight) -> Brush {
    if top == bottom { return SolidColor(top) }
    // WinUI's gradient is 3 dp long, from the top in dark themes and from the bottom in light ones.
    let near = Float(1 / height), far = Float(3 / height)
    let stops = dark ? [ColorStop(near, top), ColorStop(far, bottom)] : [ColorStop(1 - far, top), ColorStop(1 - near, bottom)]
    return Brush.verticalGradient(colorStops: stops)
}

@Composable
public func FluentButton(_ text: String, kind: FluentButtonKind = .standard, enabled: Bool = true, modifier: Modifier = .empty, onClick: @escaping () -> Void) {
    let look = LocalFluentTheme.current, i = rememberFluentInteraction(enabled: enabled)
    let c = look.button(kind, i.state), shape = Shape.rounded(FluentMetrics.controlCornerRadius)
    Box(modifier.heightIn(min: FluentMetrics.controlHeight).fluentFocus(i.focused, look.colors)
        .clip(shape).background(c.fill)
        .border(FluentMetrics.borderWidth, fluentElevation(c.borderTop, c.borderBottom, dark: look.colors.isDark && kind != .accent), shape: shape)
        .hoverable(i.source, enabled: enabled)
        .clickable(interactionSource: i.source, indication: nil, enabled: enabled, role: .button, onClick: onClick)
        .padding(horizontal: FluentMetrics.buttonPadding, vertical: 5), contentAlignment: .center) {
        BasicText(text, style: FluentTextStyle.body.textStyle(c.ink), maxLines: 1)
    }
}

/// `label` stands after the switch, as WinUI's "On" and "Off" do.
@Composable
public func FluentToggleSwitch(_ isOn: Bool, label: String? = nil, enabled: Bool = true, modifier: Modifier = .empty, onChange: @escaping (Bool) -> Void) {
    let look = LocalFluentTheme.current, i = rememberFluentInteraction(enabled: enabled)
    let c = look.toggle(on: isOn, i.state), knob = fluentToggleKnob(on: isOn, i.state)
    let move = AnimationSpec.tween(durationMillis: FluentMetrics.fastMillis, easing: CubicBezierEasing(0, 0, 0, 1))
    let resize = AnimationSpec.tween(durationMillis: FluentMetrics.fasterMillis, easing: CubicBezierEasing(0, 0, 0, 1))
    let x = animateFloatAsState(Float(knob.minX), animationSpec: move)
    let width = animateFloatAsState(Float(knob.width), animationSpec: resize), height = animateFloatAsState(Float(knob.height), animationSpec: resize)
    let shape = Shape.rounded(FluentMetrics.toggleHeight / 2)
    let rtl = LocalLayoutDirection.current == .rtl
    Row(modifier.heightIn(min: FluentMetrics.controlHeight).fluentFocus(i.focused, look.colors, x: 7, y: 0)
        .hoverable(i.source, enabled: enabled)
        .toggleable(value: isOn, interactionSource: i.source, indication: nil, enabled: enabled, role: .switch) { onChange($0) },
        spacing: 12, verticalAlignment: .center) {
        Box(Modifier.empty.size(FluentMetrics.toggleWidth, FluentMetrics.toggleHeight).clip(shape).background(c.fill).border(c.strokeWidth, c.stroke, shape: shape)) {
            // The knob follows the animation without recomposing the row.
            Canvas(Modifier.empty.size(FluentMetrics.toggleWidth, FluentMetrics.toggleHeight)) { d in
                let w = CGFloat(width.value), h = CGFloat(height.value)
                // Right to left, on is at the left.
                let left = rtl ? FluentMetrics.toggleWidth - CGFloat(x.value) - w : CGFloat(x.value)
                d.drawRoundRect(c.knob, topLeft: CGPoint(x: left, y: (FluentMetrics.toggleHeight - h) / 2), size: CGSize(width: w, height: h), cornerRadius: h / 2)
            }
        }
        if let label { BasicText(label, style: FluentTextStyle.body.textStyle(enabled ? look.colors.textPrimary : look.colors.textDisabled)) }
    }
}

@Composable
public func FluentCheckBox(_ checked: Bool, _ text: String = "", enabled: Bool = true, modifier: Modifier = .empty, onChange: @escaping (Bool) -> Void) {
    let look = LocalFluentTheme.current, i = rememberFluentInteraction(enabled: enabled)
    let row = modifier.heightIn(min: FluentMetrics.controlHeight).widthIn(min: text.isEmpty ? 0 : FluentMetrics.checkMinWidth).fluentFocus(i.focused, look.colors, x: 7, y: 0)
        .hoverable(i.source, enabled: enabled)
        .toggleable(value: checked, interactionSource: i.source, indication: nil, enabled: enabled, role: .checkbox) { onChange($0) }
    FluentCheckRow(state: ToggleableState(checked), text: text, colors: look.checkBox(on: checked, i.state), modifier: row)
}

/// A check box that can also be neither: it shows a dash, and a click asks the app for the next state.
@Composable
public func FluentTriStateCheckBox(_ state: ToggleableState, _ text: String = "", enabled: Bool = true, modifier: Modifier = .empty, onClick: @escaping () -> Void) {
    let look = LocalFluentTheme.current, i = rememberFluentInteraction(enabled: enabled)
    let row = modifier.heightIn(min: FluentMetrics.controlHeight).widthIn(min: text.isEmpty ? 0 : FluentMetrics.checkMinWidth).fluentFocus(i.focused, look.colors, x: 7, y: 0)
        .hoverable(i.source, enabled: enabled)
        .triStateToggleable(state: state, interactionSource: i.source, indication: nil, enabled: enabled, role: .checkbox, onClick: onClick)
    FluentCheckRow(state: state, text: text, colors: look.checkBox(on: state != .off, i.state), modifier: row)
}

@Composable
func FluentCheckRow(state: ToggleableState, text: String, colors: FluentCheckColors, modifier: Modifier) {
    let shape = Shape.rounded(FluentMetrics.controlCornerRadius)
    Row(modifier, spacing: FluentMetrics.checkSpacing, verticalAlignment: .center) {
        Box(Modifier.empty.size(FluentMetrics.checkSize, FluentMetrics.checkSize).clip(shape).background(colors.fill).border(FluentMetrics.borderWidth, colors.stroke, shape: shape),
            contentAlignment: .center) {
            if state != .off {
                Canvas(Modifier.empty.size(FluentMetrics.checkGlyphSize, FluentMetrics.checkGlyphSize)) { d in
                    let k = d.size.width / 12
                    if state == .indeterminate {
                        d.drawLine(colors.glyph, start: CGPoint(x: 2 * k, y: 6 * k), end: CGPoint(x: 10 * k, y: 6 * k), strokeWidth: 1.5, cap: .round)
                    } else {
                        d.drawLine(colors.glyph, start: CGPoint(x: 1.5 * k, y: 6.5 * k), end: CGPoint(x: 4.5 * k, y: 9.5 * k), strokeWidth: 1.5, cap: .round)
                        d.drawLine(colors.glyph, start: CGPoint(x: 4.5 * k, y: 9.5 * k), end: CGPoint(x: 10.5 * k, y: 3 * k), strokeWidth: 1.5, cap: .round)
                    }
                }
            }
        }
        if !text.isEmpty { BasicText(text, style: FluentTextStyle.body.textStyle(colors.ink)) }
    }
}

/// One of several; put them in a column with Modifier.selectableGroup().
@Composable
public func FluentRadioButton(_ selected: Bool, _ text: String = "", enabled: Bool = true, modifier: Modifier = .empty, onClick: @escaping () -> Void) {
    let look = LocalFluentTheme.current, i = rememberFluentInteraction(enabled: enabled)
    let c = look.radio(selected: selected, i.state)
    let dot = animateFloatAsState(Float(fluentRadioDot(selected: selected, i.state)),
                                  animationSpec: .tween(durationMillis: FluentMetrics.fastMillis, easing: CubicBezierEasing(0, 0, 0, 1)))
    Row(modifier.heightIn(min: FluentMetrics.controlHeight).widthIn(min: text.isEmpty ? 0 : FluentMetrics.checkMinWidth).fluentFocus(i.focused, look.colors, x: 7, y: 0)
        .hoverable(i.source, enabled: enabled)
        .selectable(selected: selected, interactionSource: i.source, indication: nil, enabled: enabled, role: .radioButton, onClick: onClick),
        spacing: FluentMetrics.checkSpacing, verticalAlignment: .center) {
        Box(Modifier.empty.size(FluentMetrics.checkSize, FluentMetrics.checkSize).clip(.circle).background(c.fill).border(FluentMetrics.borderWidth, c.stroke, shape: .circle)) {
            Canvas(Modifier.empty.size(FluentMetrics.checkSize, FluentMetrics.checkSize)) { d in
                if dot.value > 0 { d.drawCircle(c.glyph, radius: CGFloat(dot.value) / 2) }
            }
        }
        if !text.isEmpty { BasicText(text, style: FluentTextStyle.body.textStyle(c.ink)) }
    }
}
#endif
