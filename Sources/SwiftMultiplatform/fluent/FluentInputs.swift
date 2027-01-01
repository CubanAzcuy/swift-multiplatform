/*
 * Sizes, states and motion ported from microsoft-ui-xaml (https://github.com/microsoft/microsoft-ui-xaml),
 * the Slider, TextBox, ProgressBar and ProgressRing styles.
 *
 * Copyright (c) Microsoft Corporation. All rights reserved.
 * Licensed under the MIT License. See LICENSES/MIT-microsoft-ui-xaml.txt.
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime

/// A slider. `step` 0 takes any value.
@Composable
public func FluentSlider(_ value: Double, in range: ClosedRange<Double> = 0...1, step: Double = 0, label: String, enabled: Bool = true,
                         modifier: Modifier = .empty, onChange: @escaping (Double) -> Void) {
    let look = LocalFluentTheme.current, i = rememberFluentInteraction(enabled: enabled)
    let width = remember { mutableStateOf(CGFloat(0)) }, dragging = remember { mutableStateOf(false) }
    let state: FluentControlState = enabled && dragging.value ? .pressed : i.state
    let c = look.slider(state)
    let rtl = LocalLayoutDirection.current == .rtl
    let scale = animateFloatAsState(Float(c.innerScale), animationSpec: .tween(durationMillis: FluentMetrics.fastMillis, easing: CubicBezierEasing(0, 0, 0, 1)))
    // The gesture blocks live on from one composition to the next: they read the newest values.
    let latest = rememberUpdatedState({ (x: CGFloat) in onChange(fluentSliderValue(atX: x, width: width.value, in: range, step: step, rightToLeft: rtl)) })
    let track = Shape.rounded(FluentMetrics.sliderTrack / 2)
    // The thumb's offset counts from the start, so right to left it is mirrored by the layout.
    let x = max(0, width.value - FluentMetrics.sliderThumb) * CGFloat(fluentFraction(value, in: range))
    var m = modifier.fillMaxWidth().height(FluentMetrics.controlHeight).onSizeChanged { width.value = CGFloat($0.width) }
        .fluentFocus(i.focused, look.colors, x: 7, y: 0)
        .onKeyEvent { e in
            guard enabled, e.type == .keyDown, let key = fluentSliderKey(e.key, rightToLeft: rtl) else { return false }
            onChange(fluentSliderValue(value, after: key, in: range, step: step))
            return true
        }
        .hoverable(i.source, enabled: enabled).focusable(enabled, interactionSource: i.source)
        .semantics {
            $0.contentDescription = label
            $0.progressBarRangeInfo = ProgressBarRangeInfo(Float(value), Float(range.lowerBound)...Float(range.upperBound))
            if enabled { $0.setProgress { onChange(fluentSnapped(Double($0), in: range, step: step)); return true } } else { $0.disabled() }
        }
    if enabled {
        m = m.pointerInput(range.lowerBound, range.upperBound) { scope in try await scope.detectTapGestures(onTap: { latest.value($0.x) }) }
            .pointerInput(range.lowerBound, range.upperBound, 1) { scope in
                try await scope.detectHorizontalDragGestures(onDragStart: { dragging.value = true; latest.value($0.x) }, onDragEnd: { dragging.value = false },
                                                             onDragCancel: { dragging.value = false }) { change, _ in latest.value(change.position.x) }
            }
    }
    Box(m, contentAlignment: .centerStart) {
        Box(Modifier.empty.fillMaxWidth().height(FluentMetrics.sliderTrack).clip(track).background(c.track))
        Box(Modifier.empty.size(x + FluentMetrics.sliderThumb / 2, FluentMetrics.sliderTrack).clip(track).background(c.value))
        // The outer circle is wider than the thumb's place on the track, as WinUI's is.
        Box(Modifier.empty.offset(x: x - (FluentMetrics.sliderOuterThumb - FluentMetrics.sliderThumb) / 2)) {
            Canvas(Modifier.empty.size(FluentMetrics.sliderOuterThumb, FluentMetrics.sliderOuterThumb)) { d in
                d.drawCircle(c.outer)
                d.drawCircle(look.colors.controlStrokeSecondary, style: .stroke(width: 1))
                d.drawCircle(c.thumb, radius: FluentMetrics.sliderInnerThumb / 2 * CGFloat(scale.value))
            }
        }
    }
}

/// The slider's meaning of a key, or nil for one it leaves alone. Right to left, Left and Right change places.
func fluentSliderKey(_ key: Key, rightToLeft: Bool) -> FluentSliderKey? {
    if key == .DirectionUp { return .increase }
    if key == .DirectionDown { return .decrease }
    if key == .DirectionRight { return rightToLeft ? .decrease : .increase }
    if key == .DirectionLeft { return rightToLeft ? .increase : .decrease }
    if key == .PageUp { return .pageUp }
    if key == .PageDown { return .pageDown }
    if key == .MoveHome { return .home }
    if key == .MoveEnd { return .end }
    return nil
}

/// A one line text box, with its `header` above it.
@Composable
public func FluentTextBox(_ state: TextFieldState, header: String? = nil, placeholder: String = "", enabled: Bool = true,
                          modifier: Modifier = .empty, keyboardType: KeyboardType = .text, onSubmit: (() -> Void)? = nil) {
    let look = LocalFluentTheme.current, i = rememberFluentInteraction(enabled: enabled)
    let focused = remember { mutableStateOf(false) }
    let c = look.textBox(i.state, focused: focused.value), shape = Shape.rounded(FluentMetrics.controlCornerRadius)
    Column(modifier, spacing: 8) {
        if let header { BasicText(header, style: FluentTextStyle.body.textStyle(enabled ? look.colors.textPrimary : look.colors.textDisabled)) }
        Box(Modifier.empty.fillMaxWidth().widthIn(min: FluentMetrics.textBoxMinWidth).heightIn(min: FluentMetrics.controlHeight)
            .clip(shape).background(c.fill)
            .drawWithContent { d in
                d.drawContent()
                d.drawRect(c.bottom, topLeft: CGPoint(x: 0, y: d.size.height - c.bottomWidth), size: CGSize(width: d.size.width, height: c.bottomWidth))
            }
            .border(FluentMetrics.borderWidth, c.border, shape: shape)
            .hoverable(i.source, enabled: enabled)
            .padding(start: 10, top: 5, end: 6, bottom: 6), contentAlignment: .centerStart) {
            if state.text.isEmpty { BasicText(placeholder, style: FluentTextStyle.body.textStyle(c.placeholder), maxLines: 1) }
            BasicTextField(state: state, modifier: Modifier.empty.fillMaxWidth().onFocusChanged { focused.value = $0.isFocused }
                               .onKeyEvent { e in
                                   guard e.key == .Enter, let onSubmit else { return false }
                                   if e.type == .keyDown { onSubmit() }
                                   return true
                               },
                           enabled: enabled, textStyle: FluentTextStyle.body.textStyle(c.ink), keyboardOptions: KeyboardOptions(keyboardType: keyboardType),
                           lineLimits: .singleLine, cursorBrush: SolidColor(look.colors.textPrimary))
        }
    }
}

/// How far something is, from 0 to 1; nil while that is not known.
@Composable
public func FluentProgressBar(_ progress: Double? = nil, modifier: Modifier = .empty) {
    let look = LocalFluentTheme.current
    let rtl = LocalLayoutDirection.current == .rtl
    let bar = look.contrast?.highlight ?? look.colors.accentDefault
    let trackColor = look.contrast?.windowText ?? look.colors.controlStrongStrokeDefault
    if let progress {
        let done = fluentFraction(progress, in: 0...1)
        Canvas(modifier.fillMaxWidth().height(FluentMetrics.progressBarHeight).semantics { $0.progressBarRangeInfo = ProgressBarRangeInfo(Float(done)) }) { d in
            let w = d.size.width * CGFloat(done), thin = FluentMetrics.progressBarTrackHeight
            d.drawRoundRect(trackColor, topLeft: CGPoint(x: 0, y: (d.size.height - thin) / 2), size: CGSize(width: d.size.width, height: thin), cornerRadius: thin / 2)
            d.drawRoundRect(bar, topLeft: CGPoint(x: rtl ? d.size.width - w : 0, y: 0), size: CGSize(width: w, height: d.size.height), cornerRadius: d.size.height / 2)
        }
    } else {
        FluentBusyProgressBar(color: bar, rightToLeft: rtl, modifier: modifier)
    }
}

@Composable
func FluentBusyProgressBar(color: Color, rightToLeft: Bool, modifier: Modifier) {
    let loop = rememberInfiniteTransition().animateFloat(initialValue: 0, targetValue: 1,
                                                         animationSpec: infiniteRepeatable(.tween(durationMillis: FluentMetrics.progressLoopMillis, easing: .linear)))
    Canvas(modifier.fillMaxWidth().height(FluentMetrics.progressBarHeight).clip(.rounded(FluentMetrics.progressBarHeight / 2))
        .semantics { $0.progressBarRangeInfo = .Indeterminate }) { d in
        let seconds = Double(loop.value) * Double(FluentMetrics.progressLoopMillis) / 1000
        for part in fluentProgressBars(at: seconds, width: d.size.width) {
            let x = rightToLeft ? d.size.width - part.x - part.width : part.x
            d.drawRoundRect(color, topLeft: CGPoint(x: x, y: 0), size: CGSize(width: part.width, height: d.size.height), cornerRadius: d.size.height / 2)
        }
    }
}

/// How far something is, from 0 to 1, or a turning arc while that is not known.
@Composable
public func FluentProgressRing(_ progress: Double? = nil, size: CGFloat = FluentMetrics.progressRingSize, modifier: Modifier = .empty) {
    let look = LocalFluentTheme.current
    let color = look.contrast?.highlight ?? look.colors.accentDefault
    let side = max(size, FluentMetrics.progressRingMinSize)
    if let progress {
        let done = fluentFraction(progress, in: 0...1)
        Canvas(modifier.size(side, side).semantics { $0.progressBarRangeInfo = ProgressBarRangeInfo(Float(done)) }) { d in
            d.drawFluentArc(color, start: -90, sweep: 360 * done)
        }
    } else {
        FluentBusyProgressRing(color: color, side: side, modifier: modifier)
    }
}

@Composable
func FluentBusyProgressRing(color: Color, side: CGFloat, modifier: Modifier) {
    let loop = rememberInfiniteTransition().animateFloat(initialValue: 0, targetValue: 1,
                                                         animationSpec: infiniteRepeatable(.tween(durationMillis: FluentMetrics.progressLoopMillis, easing: .linear)))
    Canvas(modifier.size(side, side).semantics { $0.progressBarRangeInfo = .Indeterminate }) { d in
        let arc = fluentRingArc(at: Double(loop.value))
        d.drawFluentArc(color, start: arc.start, sweep: arc.sweep)
    }
}

extension DrawScope {
    /// The ring's arc: radius 7 and stroke 1.5 on a square of 16.
    func drawFluentArc(_ color: Color, start: Double, sweep: Double) {
        if sweep <= 0 { return }
        let k = size.width / 16
        drawArc(color, startAngle: CGFloat(start), sweepAngle: CGFloat(sweep), useCenter: false, topLeft: CGPoint(x: k, y: k), size: CGSize(width: 14 * k, height: 14 * k),
                style: Stroke(width: 1.5 * k, cap: .round))
    }
}
#endif
