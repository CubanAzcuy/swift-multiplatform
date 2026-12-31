#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

// SwiftUI-style iOS controls drawn by Compose: Toggle, Slider, Stepper, ProgressView, Divider, Label,
// LabeledContent, PageControl. Geometry and springs are measured from UIKit (CupertinoMetrics /
// CupertinoMotion). Animated values are read in draw lambdas, so motion redraws without recomposing.

/// Lerps two colors.
func mix(_ a: Color, _ b: Color, _ t: CGFloat) -> Color {
    let t = Float(max(0, min(1, t)))
    return Color(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t,
                 a.alpha + (b.alpha - a.alpha) * t)
}

/// SwiftUI's `.tint`: the accent for controls in a subtree. Defaults to the theme tint.
public let LocalTint = compositionLocalOf { Optional<Color>.none }
/// `Tint(.pink) { … }`: SwiftUI's `.tint(_:)` for a subtree.
public func Tint(_ color: Color, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: () -> Void) {
    CompositionLocalProvider(LocalTint.provides(color), file: file, line: line, column: column, content: content)
}
var currentTint: Color { LocalTint.current ?? LocalColorScheme.current.tint }

/// Draws a soft drop shadow under a capsule/round rect (two translucent passes, as UIKit's thumb shadow).
func drawSoftShadow(_ s: DrawScope, _ origin: CGPoint, _ size: CGSize, radius: CGFloat, strength: CGFloat = 1) {
    for (spread, alpha, dy) in [(CGFloat(2), 0.06, CGFloat(2)), (1, 0.08, 1), (0.5, 0.06, 0.5)] as [(CGFloat, Double, CGFloat)] {
        s.drawRoundRect(Color(0, 0, 0, Float(alpha * strength)),
                        topLeft: CGPoint(x: origin.x - spread, y: origin.y - spread + dy),
                        size: CGSize(width: size.width + 2 * spread, height: size.height + 2 * spread),
                        cornerRadius: radius + spread)
    }
}

// MARK: - Toggle

public enum ToggleStyle: Equatable {
    /// `.switch` on iOS (SwiftUI's automatic).
    case automatic, `switch`
    /// A button that shows its state with a tinted background.
    case button
    /// A checkbox (macOS style).
    case checkbox
}

/// SwiftUI's `Toggle(_:isOn:)`: the label leads, the switch trails (as in a List row).
public func Toggle(_ title: String, isOn: some BindingConvertible<Bool>, modifier: Modifier = .empty,
                   style: ToggleStyle = .automatic, tint: Color? = nil, enabled: Bool = true,
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    Toggle(isOn: isOn, modifier: modifier, style: style, tint: tint, enabled: enabled, accessibilityLabel: title,
           file: file, line: line, column: column) {
        Text(title)   // stays as it is when disabled, as in SwiftUI
    }
}

/// SwiftUI's `Toggle(isOn:) { label }`.
public func Toggle(isOn: some BindingConvertible<Bool>, modifier: Modifier = .empty, style: ToggleStyle = .automatic,
                   tint: Color? = nil, enabled: Bool = true, accessibilityLabel: String? = nil,
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, label: @escaping () -> Void) {
    let binding = isOn.binding
    let on = binding.wrappedValue
    let toggle = { binding.wrappedValue = !binding.value }
    let mac = Mac.isOn, form = LocalListContext.current?.inSection == true
    if TV.isOn {
        return TVToggle(on: on, modifier: modifier, enabled: enabled, accessibilityLabel: accessibilityLabel, file: file, line: line, column: column, toggle: toggle, label: label)
    }
    switch style {
    case .checkbox where mac, .automatic where mac && !form:
        MacCheckRow(on: on, modifier: modifier, enabled: enabled, tint: tint ?? currentTint, accessibilityLabel: accessibilityLabel,
                    file: file, line: line, column: column, toggle: toggle, label: label)
    case .button where mac:
        let accent = tint ?? currentTint, active = Mac.isActive
        let press = rememberCallback(file: file, line: line, column: column, toggle)
        MacButton(modifier: modifier.semantics(mergeDescendants: true) { $0.toggleableState = on ? .on : .off }, style: on && active ? .filled : .gray,
                  controlSize: LocalControlSize.current, enabled: enabled, isLoading: false, callback: press, tint: accent) { ink, _ in
            CompositionLocalProvider(LocalContentColor.provides(ink), LocalTextStyle.provides(Mac.text()), content: label)
        }
    case .button:
        let colors = LocalColorScheme.current
        let accent = tint ?? currentTint
        Box(modifier.background(on ? accent.copy(alpha: 0.2) : colors.tertiaryFill, shape: .continuous(10))
                .clickable(interactionSource: nil, indication: nil, enabled: enabled, role: .switch) { toggle() }
                .semantics { $0.toggleableState = on ? .on : .off }
                .padding(horizontal: 14, vertical: 7)) {
            CompositionLocalProvider(LocalContentColor.provides(on ? accent : colors.label), content: label)
        }
    default:
        Row((mac && !form ? modifier : mac || !CupertinoMetrics.isGlass ? modifier.fillMaxWidth() : modifier.listRowControl(28).fillMaxWidth()).heightIn(min: mac ? 16 : CupertinoMetrics.isGlass ? 28 : 31)
                .semantics(mergeDescendants: true) {
                    $0.role = style == .checkbox ? .checkbox : .switch
                    $0.toggleableState = on ? .on : .off
                    $0.stateDescription = on ? "1" : "0"
                    if let accessibilityLabel { $0.contentDescription = accessibilityLabel }
                    if !enabled { $0.disabled() }
                    $0.onClick { toggle(); return true }
                },
            spacing: 8, verticalAlignment: .center) {
            Box(mac && !form ? .empty : Modifier.weight(1)) { if mac { MacLabel(content: label) } else { label() } }
            if style == .checkbox {
                Checkbox(checked: on, onCheckedChange: enabled ? { binding.wrappedValue = $0 } : nil, tint: tint,
                         file: file, line: line, column: column)
            } else {
                // SwiftUI lays the 63 pt switch out as 61 pt from its left edge, so it reaches 2 pt past the row's right edge.
                Layout(file: file, line: line, column: column, content: {
                    Switch(checked: on, onCheckedChange: enabled ? { binding.wrappedValue = $0 } : nil, tint: tint,
                           file: file, line: line, column: column)
                }) { measurables, _ in
                    let p = measurables[0].measure(Constraints())
                    return layout(CupertinoMetrics.isGlass && !mac ? p.width - 2 : p.width, p.height) { _ in p.place(x: 0, y: 0) }
                }
            }
        }
    }
}

/// The bare switch (UISwitch), Compose-style: `Switch(checked:onCheckedChange:)`. Tap toggles; dragging the
/// thumb follows the finger and settles on the nearer side. 63×28 with a 37×24 thumb on iOS 26.
public func Switch(checked: Bool, onCheckedChange: ((Bool) -> Void)?, modifier: Modifier = .empty, tint: Color? = nil,
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    guard let c = Composer.current else { return }
    let key = siteKey(file, line, column)
    let colors = LocalColorScheme.current
    let mac = Mac.isOn, active = !mac || Mac.isActive
    // Switches in a Mac form are mini.
    let macSize: ControlSize = LocalListContext.current?.inSection == true ? .mini : LocalControlSize.current
    let onColor = tint ?? LocalTint.current ?? (mac ? colors.tint : colors.green)
    // iOS's On/Off Labels: a line and a ring in the track, under where the knob stands.
    let labels = LocalAccessibilityManager.current.isOnOffSwitchLabelsEnabled && !mac && !TV.isOn
    // Outside of what may be skipped: a new callback with nothing else new must still be the one that is called.
    let latest = rememberUpdatedState(onCheckedChange, file: file, line: line, column: column)
    restartable(key, [checked, modifier, onColor, colors, onCheckedChange != nil, mac, active, macSize, labels]) {
        let enabled = onCheckedChange != nil
        let latestChecked = rememberUpdatedState(checked)
        let progress = remember { Animatable(Float(checked ? 1 : 0), converter: .float) }
        // Track color runs on its own short ease (UISwitch: it fades when the state commits, not with the thumb).
        let trackOn = remember { Animatable(Float(checked ? 1 : 0), converter: .float) }
        let pressed = remember { mutableStateOf(Float(0)) }
        let dragging = remember { mutableStateOf(false) }
        let scope = rememberCoroutineScope()
        let pressAnim = animateValueAsState(pressed.value, converter: .float, animationSpec: CupertinoMotion.press)
        let lens = rememberLiquidLens(mac ? .macKnob(Mac.switchKnob(macSize), slider: false) : .switchThumb)
        let highContrast = colors.isHighContrast
        _ = c
        let size = mac ? Mac.switchTrack(macSize) : CupertinoMetrics.switchSize, thumb = mac ? Mac.switchKnob(macSize) : CupertinoMetrics.switchThumb
        let inset = mac ? (size.height - thumb.height) / 2 : 2
        let travel = size.width - thumb.width - 2 * inset
        // Right to left, the switch is mirrored: on is at the left.
        let rtl = LocalLayoutDirection.current == .rtl, toOn: CGFloat = rtl ? -1 : 1
        // iOS 26: `progress` is where the knob belongs, at once; the lens follows on its own spring.
        @MainActor func moveKnob(to p: Float, pastEnd: CGFloat = 0, flight: Bool = false) {
            guard CupertinoMetrics.isGlass else {
                if flight { _ = scope.launch { await progress.animateTo(p, animationSpec: CupertinoMotion.toggle) } } else { progress.snapTo(p) }
                return
            }
            lens.moveTarget(by: CGFloat(p - progress.value) * travel * toOn, pastEnd: pastEnd * toOn, flight: flight)
            progress.snapTo(p)
        }
        LaunchedEffect(checked) { _ in
            if !dragging.value {
                _ = scope.launch { await trackOn.animateTo(checked ? 1 : 0, animationSpec: CupertinoMotion.switchTrack) }
                if progress.value != (checked ? 1 : 0) { moveKnob(to: checked ? 1 : 0, flight: true) }
            }
        }
        let offTrack = mac ? Mac.ink(colors.isDark, enabled ? (colors.isDark ? 0.084 : 0.106) : (colors.isDark ? 0.044 : 0.059)) : enabled
            ? (CupertinoMetrics.isGlass ? colors.tertiaryLabel : colors.fill)
            : colors.disabledSwitchTrackOff
        let activeOnColor = mac ? Mac.accent(onColor, dark: colors.isDark, enabled: enabled, active: active) : enabled ? onColor : colors.disabledSwitchTrackOn
        let thumbSolid = mac && colors.isDark ? (!enabled && checked ? Color(0.871, 0.894, 0.929) : checked && active ? Color(0.847, 0.922, 1) : Color(0.875, 0.875, 0.875)) : enabled || !colors.isDark ? Color(1, 1, 1) : Color(0.502, 0.502, 0.502)
        var m = modifier.size(size.width, size.height)
            .keyControl(.rounded(percent: 50), enabled: enabled && !TV.isOn, press: { latest.value?(!latestChecked.value) })
            .drawBehind { s in
                let on = CGFloat(progress.asState.value), p = rtl ? 1 - on : on
                let press = CGFloat(pressAnim.value)
                s.drawCapsule(mix(offTrack, activeOnColor, CGFloat(trackOn.asState.value)), size: size)
                if labels {
                    // Right to left mirrors them with the switch.
                    let one: CGFloat = rtl ? size.width - 14.5 : 14.5, ring: CGFloat = rtl ? 15 : size.width - 15
                    s.drawRect(Color(1, 1, 1), topLeft: CGPoint(x: one - 0.5, y: size.height / 2 - 5), size: CGSize(width: 1, height: 10))
                    s.drawCircle(Color(0.702, 0.702, 0.702), radius: 4, center: CGPoint(x: ring, y: size.height / 2), style: .stroke(width: 1))
                }
                if CupertinoMetrics.isGlass {
                    // iOS 26: under the finger the knob becomes a clear lens that shows the track smaller inside.
                    let first = inset + thumb.width / 2
                    s.drawLiquidLens(state: lens, center: CGPoint(x: first + p * travel, y: size.height / 2), restSize: thumb,
                                     solidColor: thumbSolid, dark: colors.isDark, highContrast: highContrast)
                } else {
                    // The thumb widens while pressed (UISwitch) toward the side it will travel.
                    let grow = press * 7
                    let w = thumb.width + grow
                    let x = inset + p * (travel - grow)
                    let y = (size.height - thumb.height) / 2
                    drawSoftShadow(s, CGPoint(x: x, y: y), CGSize(width: w, height: thumb.height), radius: thumb.height / 2, strength: enabled ? 1 : 0.4)
                    s.drawRoundRect(thumbSolid, topLeft: CGPoint(x: x, y: y), size: CGSize(width: w, height: thumb.height),
                                    cornerRadius: thumb.height / 2)
                }
            }
        if enabled {
            // One gesture (UISwitch): touch-down lifts the glass lens; a horizontal drag moves the thumb with the
            // finger (from where it touched, slop included); nothing commits until the finger lifts — then the
            // state follows the thumb's side (or toggles, for a tap), with the haptic and the track fade.
            // A quick vertical move hands the touch to the scroller; once held, it stays here (`ControlHold`).
            m = m.pointerInput("switch", travel, toOn) { s in
                s.claimGestures(.horizontal)
                let slop = s.viewConfiguration.touchSlop
                try await s.awaitEachGesture { g in
                    let down = try await g.awaitFirstDown(requireUnconsumed: false)
                    let hold = ControlHold(s, claims: .horizontal, down: down)
                    defer { hold.end() }
                    let start = assumeMainActor { () -> Float in
                        pressed.value = 1
                        lens.press()
                        return progress.value
                    }
                    var moved = false, cancelled = false, released = false, ended = false
                    // A gesture that is cancelled leaves by throwing: the control must not stay pressed.
                    defer { if !ended { assumeMainActor { lens.release(); pressed.value = 0; dragging.value = false } } }
                    var side = start > 0.5                              // the side the track color shows
                    func follow(_ ch: PointerInputChange) {
                        let raw = start + Float((ch.position.x - down.position.x) / travel * toOn)
                        let v = max(0, min(1, raw))
                        MainActor.assumeIsolated {
                            moveKnob(to: v, pastEnd: CGFloat(raw - v) * travel)
                            // Schmitt trigger (on past 58% of the travel, off below 42%): hovering at the
                            // middle never rapid-fires the track color/haptic. The value still waits for the
                            // finger to lift, and the lens stays glass throughout.
                            if side ? v < 0.42 : v > 0.58 {
                                side.toggle()
                                CupertinoHaptics.impact(.light)
                                let on = side
                                _ = scope.launch { await trackOn.animateTo(on ? 1 : 0, animationSpec: CupertinoMotion.switchTrack) }
                            }
                        }
                    }
                    while true {
                        let e = try await hold.next(g, dragging: moved)
                        guard let ch = e.changes.first(where: { $0.id == down.id }) else { cancelled = true; break }
                        if !ch.pressed {
                            released = !ch.isConsumed                               // consumed: a scroller took it
                            if moved, released { follow(ch) }
                            break
                        }
                        if !moved {
                            if ch.isConsumed { cancelled = true; break }            // a scroller took it
                            let d = CGPoint(x: ch.position.x - down.position.x, y: ch.position.y - down.position.y)
                            let move = hold.decide(d, touchSlop: slop)
                            if move == .scroll { cancelled = true; break }
                            if move == .drag {
                                moved = true
                                assumeMainActor { dragging.value = true }
                            }
                        }
                        if moved { ch.consume(); follow(ch) }
                    }
                    ended = true
                    assumeMainActor {
                        lens.release()
                        pressed.value = 0
                        dragging.value = false
                        let was = latestChecked.value
                        let target: Bool
                        if cancelled || !released { target = was }
                        else if moved { target = progress.value > 0.5 }
                        else { target = !was }
                        _ = scope.launch { await trackOn.animateTo(target ? 1 : 0, animationSpec: CupertinoMotion.switchTrack) }
                        moveKnob(to: target ? 1 : 0, flight: true)
                        // A drag already ticked when it crossed; a tap ticks now.
                        if target != was {
                            if !moved { CupertinoHaptics.impact(.light) }
                            latest.value?(target)
                            // An owner that keeps the old value: back to what `checked` says, two frames on.
                            _ = scope.launch {
                                _ = await withFrameNanos(); _ = await withFrameNanos()
                                let now = latestChecked.value
                                if now != target, !dragging.value {
                                    moveKnob(to: now ? 1 : 0, flight: true)
                                    await trackOn.animateTo(now ? 1 : 0, animationSpec: CupertinoMotion.switchTrack)
                                }
                            }
                        }
                    }
                }
            }
        }
        Box(m.semantics {
            $0.role = .switch
            $0.toggleableState = checked ? .on : .off
        }) {}
    }
}

/// A rounded checkbox (macOS / SwiftUI `.toggleStyle(.checkbox)`).
public func Checkbox(checked: Bool, onCheckedChange: ((Bool) -> Void)?, modifier: Modifier = .empty, tint: Color? = nil,
                     file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let colors = LocalColorScheme.current
    let accent = tint ?? currentTint
    if Mac.isOn {
        let press = rememberCallback(file: file, line: line, column: column) { onCheckedChange?(!checked) }
        return Box(modifier.clickable(press, enabled: onCheckedChange != nil, role: .checkbox).semantics { $0.toggleableState = checked ? .on : .off }) {
            MacCheckbox(checked: checked, enabled: onCheckedChange != nil, tint: accent, isPressed: { press.isPressed })
        }
    }
    let p = animateValueAsState(Float(checked ? 1 : 0), converter: .float, animationSpec: CupertinoMotion.toggle,
                                file: file, line: line, column: column)
    var m = modifier.size(22, 22).drawBehind { s in
        let t = CGFloat(p.value)
        s.drawRoundRect(mix(colors.tertiaryFill, accent, t), size: s.size, cornerRadius: 6)
        if t < 1 { s.drawInnerStroke(colors.separator.copy(alpha: Float(1 - t)), size: s.size, cornerRadius: 6, width: 1) }
        if t > 0 {
            let path = Path()
            path.moveTo(6, 11.5); path.lineTo(9.5, 15); path.lineTo(16, 7.5)
            s.drawPath(path, color: Color(1, 1, 1), alpha: t, style: .stroke(width: 2.2))
        }
    }
    if let onCheckedChange { m = m.clickable(interactionSource: nil, indication: nil, role: .checkbox) { onCheckedChange(!checked) } } else { m = m.alpha(0.5) }
    Box(m.semantics { $0.toggleableState = checked ? .on : .off; if onCheckedChange == nil { $0.role = .checkbox; $0.disabled() } }) {}
}

// MARK: - Slider

/// How UISlider turns a finger into a value (measured on iOS 26.5): the first 9.5 pt don't count, then the whole track is
/// the range although the thumb can't reach its ends, so the thumb falls behind the finger; a flick carries on.
enum SliderDrag {
    static let slop: CGFloat = 9.5
    /// Seconds of the release velocity the value still travels.
    static let carry: CGFloat = 0.0177
    /// Share of the range for a finger `dx` points from where it went down, once it set off in `direction`.
    static func fraction(_ dx: CGFloat, direction: CGFloat, width: CGFloat) -> Double { Double((dx - direction * slop) / max(1, width)) }
}

/// SwiftUI's `Slider(value:in:step:onEditingChanged:)`. Drag from anywhere: the thumb moves relative to the finger
/// (no jump on touch-down, as UISlider). 6 pt track and a 37×24 thumb on iOS 26.
/// `step` puts a dot under the track at each stop (iOS 26; `showsTicks: false` hides them, SwiftUI's older initializers
/// have none). `neutralValue`: the fill starts there instead of at the leading end.
public func Slider(value: some BindingConvertible<Double>, in range: ClosedRange<Double> = 0...1, step: Double? = nil,
                   neutralValue: Double? = nil, showsTicks: Bool = true, modifier: Modifier = .empty, tint: Color? = nil, enabled: Bool = true,
                   onEditingChanged: @escaping (Bool) -> Void = { _ in },
                   minimumValueLabel: (() -> Void)? = nil, maximumValueLabel: (() -> Void)? = nil,
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let binding = value.binding
    let colors = LocalColorScheme.current
    let mac = Mac.isOn, macSize = LocalControlSize.current
    let accent = mac ? (enabled ? Mac.accent(tint ?? currentTint, dark: colors.isDark, enabled: true, active: Mac.isActive) : !Mac.is27 ? .transparent : colors.isDark ? Color(1, 1, 1, 0.058) : Color(1, 1, 1, 0.42)) : colors.controlTint(tint ?? currentTint)
    let width = remember(file: file, line: line, column: column) { mutableStateOf(CGFloat(1)) }
    let latest = rememberUpdatedState(binding, file: file, line: line, column: column)
    let latestEditing = rememberUpdatedState(onEditingChanged, file: file, line: line, column: column)
    let pressed = remember(file: file, line: line, column: column) { mutableStateOf(Float(0)) }
    let pressAnim = animateValueAsState(pressed.value, converter: .float, animationSpec: CupertinoMotion.press,
                                        file: file, line: line, column: column)
    let lens = rememberLiquidLens(mac ? .macKnob(Mac.sliderKnob, slider: true) : .sliderThumb, file: file, line: line, column: column)
    let highContrast = colors.isHighContrast
    let span = max(range.upperBound - range.lowerBound, .ulpOfOne)
    // Right to left, the slider is mirrored: the least value is at the right.
    let rtl = LocalLayoutDirection.current == .rtl, toMore: CGFloat = rtl ? -1 : 1
    let glassTrack = mac ? Mac.ink(colors.isDark, colors.isDark ? 0.084 : 0.106) : colors.isDark ? Color(1, 1, 1, 0.1) : Color(0, 0, 0, 0.1)
    let thumb = mac ? Mac.sliderKnob : CupertinoMetrics.sliderThumb, track = CupertinoMetrics.sliderTrack
    let current = binding.wrappedValue
    func snap(_ v: Double) -> Double {
        var x = min(range.upperBound, max(range.lowerBound, v))
        if let step, step > 0 { x = range.lowerBound + ((x - range.lowerBound) / step).rounded() * step }
        return min(range.upperBound, x)
    }
    Row((mac || !CupertinoMetrics.isGlass ? modifier : modifier.listRowControl(34)).opacity(enabled || mac ? 1 : 0.5), spacing: 8, verticalAlignment: .center) {
        if let minimumValueLabel { minimumValueLabel() }
        var bar = Modifier.weight(1).height(mac ? Mac.sliderHeight(macSize) : 34)
            .keyControl(.rounded(percent: 50), enabled: enabled, adjust: { key in
                let from = latest.value.wrappedValue, to = snap(key.value(from: from, in: range, step: step))
                guard to != from else { return }
                latestEditing.value(true)
                latest.value.wrappedValue = to
                latestEditing.value(false)
            })
            .onSizeChanged { width.value = $0.width }
            .semantics {
                $0.progressBarRangeInfo = ProgressBarRangeInfo(Float(current),
                                                              Float(range.lowerBound)...Float(range.upperBound),
                                                              steps: step.map { $0 > 0 ? max(0, Int(span / $0) - 1) : 0 } ?? 0)
                if enabled { $0.setProgress { v in latest.value.wrappedValue = snap(Double(v)); return true } } else { $0.disabled() }
            }
            .drawBehind { s in
                let f = CGFloat((min(range.upperBound, max(range.lowerBound, current)) - range.lowerBound) / span)
                let usable = s.size.width - thumb.width
                let cx = max(thumb.width / 2, min(thumb.width / 2 + usable, thumb.width / 2 + usable * f + lens.offset * toMore))
                // Everything below is measured from the least value; `at` mirrors a stretch of the track.
                func at(_ x: CGFloat, _ w: CGFloat) -> CGFloat { rtl ? s.size.width - x - w : x }
                let y = (s.size.height - track) / 2
                s.drawRoundRect(CupertinoMetrics.isGlass ? glassTrack : colors.fill, topLeft: CGPoint(x: 0, y: y),
                                size: CGSize(width: s.size.width, height: track), cornerRadius: track / 2)
                // The fill ends under the thumb's centre; over the last tenth at either end it runs on to the
                // track's own end, so a full (or empty) track looks full (or empty) through the clear lens.
                let toEnd = max(0, (f - 0.9) * 10) - max(0, (0.1 - f) * 10)
                let filled = max(0, cx + thumb.width / 2 * toEnd)
                if showsTicks, let step, step > 0, CupertinoMetrics.isGlass {
                    // 3 pt dots where the thumb's centre stops; too many to tell apart are left out.
                    let count = Int((span / step + 1e-6).rounded(.down))
                    if count > 0, usable / CGFloat(count) >= 6 {
                        for i in 0...count {
                            let x = thumb.width / 2 + usable * CGFloat(Double(i) * step / span)
                            s.drawCircle(colors.opaqueSeparator, radius: 1.5, center: CGPoint(x: at(x, 0), y: s.size.height / 2 + (mac ? 6 : 8.3)))
                        }
                    }
                }
                if let neutralValue {
                    let n = thumb.width / 2 + usable * CGFloat((min(range.upperBound, max(range.lowerBound, neutralValue)) - range.lowerBound) / span)
                    s.drawRoundRect(accent, topLeft: CGPoint(x: at(min(n, cx), abs(cx - n)), y: y), size: CGSize(width: abs(cx - n), height: track),
                                    cornerRadius: track / 2)
                } else if filled > 0 {
                    s.drawRoundRect(accent, topLeft: CGPoint(x: at(0, filled), y: y), size: CGSize(width: filled, height: track),
                                    cornerRadius: track / 2)
                }
                if CupertinoMetrics.isGlass {
                    // iOS 26: on touch-down the thumb morphs into a clear Liquid Glass lens (the track and
                    // the accent fill refract underneath) that stretches with the drag velocity and
                    // condenses back to the solid white capsule on release.
                    s.drawLiquidLens(state: lens, center: CGPoint(x: at(thumb.width / 2 + usable * f, 0), y: s.size.height / 2), restSize: thumb,
                                     solidColor: mac && colors.isDark ? Color(0.875, 0.875, 0.875) : .white, restShadow: true, dark: colors.isDark, highContrast: highContrast)
                } else {
                    let grow = CGFloat(pressAnim.value) * 8
                    let tw = thumb.width + grow, th = thumb.height + grow * 0.4
                    let origin = CGPoint(x: at(cx, 0) - tw / 2, y: (s.size.height - th) / 2)
                    drawSoftShadow(s, origin, CGSize(width: tw, height: th), radius: th / 2, strength: 1.4)
                    s.drawRoundRect(Color(1, 1, 1), topLeft: origin, size: CGSize(width: tw, height: th), cornerRadius: th / 2)
                }
            }
        if enabled {
            // One gesture (UISlider / Compose Slider): touch-down lifts the glass lens and reports editing;
            // a horizontal move drags the value from where the finger touched (no jump); a quick vertical move
            // hands the touch to the scroller, but once held it stays here (`ControlHold`). The value followed the finger all along,
            // so on release only the lens condenses and editing ends.
            // As it is when the finger lands: a range that came later counts, and a gesture that runs isn't cut off.
            let look = rememberUpdatedState((range: range, snap: snap, span: span, rtl: rtl, toMore: toMore, mac: mac, thumb: thumb),
                                            file: file, line: line, column: column)
            bar = bar.pointerInput("slider") { s in
                s.claimGestures(.horizontal)
                let slop = s.viewConfiguration.touchSlop
                try await s.awaitEachGesture { g in
                    let down = try await g.awaitFirstDown(requireUnconsumed: false)
                    let hold = ControlHold(s, claims: .horizontal, down: down)
                    defer { hold.end() }
                    let (range, snap, span, rtl, toMore, mac, thumb) = look.value
                    var startValue = 0.0, usable: CGFloat = 1, steppedTo = 0.0
                    assumeMainActor {
                        lens.press()
                        pressed.value = 1
                        latestEditing.value(true)
                        startValue = latest.value.wrappedValue
                        steppedTo = snap(startValue)
                        usable = max(1, width.value - thumb.width)
                        guard mac else { return }
                        // NSSlider: a click beside the knob brings its middle there.
                        let x = rtl ? width.value - down.position.x : down.position.x
                        let knob = thumb.width / 2 + usable * CGFloat((startValue - range.lowerBound) / span)
                        guard abs(x - knob) > thumb.width / 2 else { return }
                        startValue = min(range.upperBound, max(range.lowerBound, range.lowerBound + Double((x - thumb.width / 2) / usable) * span))
                        steppedTo = snap(startValue)
                        latest.value.wrappedValue = steppedTo
                    }
                    var moved = mac, ended = false
                    defer { if !ended { assumeMainActor { lens.release(); pressed.value = 0; latestEditing.value(false) } } }    // cancelled
                    if mac { hold.claim(); down.consume() }
                    var direction: CGFloat = 0                  // which way the finger set off; 0 = not yet
                    let tracker = VelocityTracker()
                    var last = CGFloat(0)
                    // Boundary ticks fire once per hit, not on every pixel held at an end.
                    var atLower = steppedTo <= range.lowerBound, atUpper = steppedTo >= range.upperBound
                    while true {
                        let e = try await hold.next(g, dragging: moved)
                        guard let ch = e.changes.first(where: { $0.id == down.id }) else { break }
                        tracker.addPosition(timeMillis: Double(ch.uptimeMillis), position: ch.position)   // the lift too: a held finger is slow
                        if !ch.pressed { break }
                        if !moved {
                            if ch.isConsumed { break }                              // a scroller took it
                            let d = CGPoint(x: ch.position.x - down.position.x, y: ch.position.y - down.position.y)
                            let move = hold.decide(d, touchSlop: slop)
                            if move == .scroll { break }
                            if move == .drag { moved = true }
                        }
                        if moved { ch.consume() }
                        let dx = (ch.position.x - down.position.x) * toMore
                        if moved, direction == 0, abs(dx) >= (mac ? 0.5 : SliderDrag.slop) { direction = dx < 0 ? -1 : 1 }
                        if direction != 0 {
                            last = dx
                            let raw = startValue + (mac ? Double(dx / usable) : SliderDrag.fraction(dx, direction: direction, width: width.value)) * span
                            assumeMainActor {
                                // Past an end the lens gives a little.
                                let inside = max(range.lowerBound, min(range.upperBound, raw))
                                let v = snap(raw)
                                lens.moveTarget(by: CGFloat((v - steppedTo) / span) * usable * toMore,
                                                pastEnd: CGFloat((raw - inside) / span) * usable * toMore)
                                if v != steppedTo {
                                    steppedTo = v
                                    latest.value.wrappedValue = v
                                    if step != nil { CupertinoHaptics.selection() }
                                }
                                let lower = v <= range.lowerBound, upper = v >= range.upperBound
                                if (lower && !atLower) || (upper && !atUpper) { CupertinoHaptics.impact(.light) }
                                atLower = lower; atUpper = upper
                            }
                        }
                    }
                    let speed = direction == 0 ? 0 : tracker.calculateVelocity().x * toMore
                    ended = true
                    assumeMainActor {
                        lens.release()
                        if abs(speed) > 100, !mac {
                            let v = snap(startValue + SliderDrag.fraction(last + speed * SliderDrag.carry, direction: direction,
                                                                          width: width.value) * span)
                            if v != steppedTo {
                                lens.moveTarget(by: CGFloat((v - steppedTo) / span) * usable * toMore, flight: true)
                                latest.value.wrappedValue = v
                            }
                        }
                        pressed.value = 0
                        latestEditing.value(false)
                    }
                }
            }
        }
        Box(bar) {}
        if let maximumValueLabel { maximumValueLabel() }
    }
}

// MARK: - Stepper

/// SwiftUI's `Stepper(_:value:in:step:)`: label leading, a 94×32 −/+ control trailing. Changes on touch-down
/// and auto-repeats while held (0.5 s delay, then faster), as UIStepper.
public func Stepper(_ title: String, value: some BindingConvertible<Int>, in range: ClosedRange<Int>? = nil, step: Int = 1,
                    modifier: Modifier = .empty, enabled: Bool = true,
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let b = value.binding
    let v = b.wrappedValue
    // UIStepper with an empty title has no label row: the 94×32 control hugs its intrinsic size.
    if title.isEmpty {
        StepperControl(modifier: modifier, enabled: enabled, accessibilityValue: "\(v)",
                       canIncrement: range.map { v + step <= $0.upperBound } ?? true,
                       canDecrement: range.map { v - step >= $0.lowerBound } ?? true,
                       onIncrement: { let x = b.value + step; if range.map({ x <= $0.upperBound }) ?? true { b.wrappedValue = x } },
                       onDecrement: { let x = b.value - step; if range.map({ x >= $0.lowerBound }) ?? true { b.wrappedValue = x } },
                       file: file, line: line, column: column)
    } else {
        Stepper(modifier: modifier, enabled: enabled, accessibilityLabel: title, accessibilityValue: "\(v)",
                canIncrement: range.map { v + step <= $0.upperBound } ?? true,
                canDecrement: range.map { v - step >= $0.lowerBound } ?? true,
                onIncrement: { let x = b.value + step; if range.map({ x <= $0.upperBound }) ?? true { b.wrappedValue = x } },
                onDecrement: { let x = b.value - step; if range.map({ x >= $0.lowerBound }) ?? true { b.wrappedValue = x } },
                file: file, line: line, column: column) {
            Text(title)
        }
    }
}

/// Double-valued stepper.
public func Stepper(_ title: String, value: some BindingConvertible<Double>, in range: ClosedRange<Double>? = nil,
                    step: Double = 1, modifier: Modifier = .empty, enabled: Bool = true,
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let b = value.binding
    let v = b.wrappedValue
    if title.isEmpty {
        StepperControl(modifier: modifier, enabled: enabled, accessibilityValue: String(format: "%g", v),
                       canIncrement: range.map { v + step <= $0.upperBound + 1e-9 } ?? true,
                       canDecrement: range.map { v - step >= $0.lowerBound - 1e-9 } ?? true,
                       onIncrement: { b.wrappedValue = min(range?.upperBound ?? .infinity, b.value + step) },
                       onDecrement: { b.wrappedValue = max(range?.lowerBound ?? -.infinity, b.value - step) },
                       file: file, line: line, column: column)
    } else {
        Stepper(modifier: modifier, enabled: enabled, accessibilityLabel: title, accessibilityValue: String(format: "%g", v),
                canIncrement: range.map { v + step <= $0.upperBound + 1e-9 } ?? true,
                canDecrement: range.map { v - step >= $0.lowerBound - 1e-9 } ?? true,
                onIncrement: { b.wrappedValue = min(range?.upperBound ?? .infinity, b.value + step) },
                onDecrement: { b.wrappedValue = max(range?.lowerBound ?? -.infinity, b.value - step) },
                file: file, line: line, column: column) {
            Text(title)
        }
    }
}

/// SwiftUI's `Stepper(label:onIncrement:onDecrement:)`.
public func Stepper(modifier: Modifier = .empty, enabled: Bool = true, accessibilityLabel: String? = nil,
                    accessibilityValue: String? = nil, canIncrement: Bool = true, canDecrement: Bool = true,
                    onIncrement: @escaping () -> Void, onDecrement: @escaping () -> Void,
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                    label: @escaping () -> Void) {
    let mac = Mac.isOn, hugs = mac && LocalListContext.current?.inSection != true
    Row(hugs ? modifier : (mac || !CupertinoMetrics.isGlass ? modifier : modifier.listRowControl(32)).fillMaxWidth().heightIn(min: mac ? 26 : 32), spacing: 8, verticalAlignment: .center) {
        Box(hugs ? .empty : Modifier.weight(1)) { if mac { MacLabel(content: label) } else { label() } }
        StepperControl(enabled: enabled, accessibilityLabel: accessibilityLabel, accessibilityValue: accessibilityValue,
                       canIncrement: canIncrement, canDecrement: canDecrement,
                       onIncrement: onIncrement, onDecrement: onDecrement, file: file, line: line, column: column)
    }
}

/// The UIStepper control itself: a 94×32 −/+ capsule (its intrinsic size), hugging unless `modifier` sizes it.
func StepperControl(modifier: Modifier = .empty, enabled: Bool, accessibilityLabel: String? = nil,
                    accessibilityValue: String? = nil, canIncrement: Bool, canDecrement: Bool,
                    onIncrement: @escaping () -> Void, onDecrement: @escaping () -> Void,
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    if Mac.isOn {
        return MacStepper(modifier: modifier, enabled: enabled, accessibilityLabel: accessibilityLabel, accessibilityValue: accessibilityValue,
                          canIncrement: canIncrement, canDecrement: canDecrement, onIncrement: onIncrement, onDecrement: onDecrement,
                          file: file, line: line, column: column)
    }
    let colors = LocalColorScheme.current
    let hairline = 1 / LocalDensity.current.density
    let inc = rememberUpdatedState(onIncrement, file: file, line: line, column: column)
    let dec = rememberUpdatedState(onDecrement, file: file, line: line, column: column)
    let canInc = rememberUpdatedState(canIncrement && enabled, file: file, line: line, column: column)
    let canDec = rememberUpdatedState(canDecrement && enabled, file: file, line: line, column: column)
    let pressedSide = remember(file: file, line: line, column: column) { mutableStateOf(0) }   // -1, 0, 1
    let size = CupertinoMetrics.stepperSize, rtl = LocalLayoutDirection.current == .rtl
    // Button Shapes outlines each half; SwiftUI's shows nothing of it in the dark.
    let outlined = LocalAccessibilityManager.current.isButtonShapesEnabled && !colors.isDark && !TV.isOn
    Row(modifier.size(size.width, size.height)
        .keyControl(.rounded(percent: 50), enabled: enabled, adjust: { key in
            guard case .by(let n) = key, (n > 0 ? canInc : canDec).value else { return }
            if n > 0 { inc.value() } else { dec.value() }
        })
        .semantics(mergeDescendants: true) {
            if let accessibilityLabel { $0.contentDescription = accessibilityLabel }
            if let accessibilityValue { $0.stateDescription = accessibilityValue }
            $0.customActions = [CustomAccessibilityAction(label: "Increment") { inc.value(); return true },
                                CustomAccessibilityAction(label: "Decrement") { dec.value(); return true }]
        }
        // The press highlight is clipped to the capsule so the pressed half keeps a crisp vertical
        // inner edge at the divider instead of rounding the inner corners too.
        .clip(.continuous(percent: 50))
        .drawBehind { s in
            if CupertinoMetrics.isGlass {
                // UIStepper (iOS 26.5): the label color, thin; its capsule is a point narrower than its bounds.
                let alpha: Float = colors.isHighContrast ? (colors.isDark ? 0.2 : 0.4) : (colors.isDark ? 0.077 : 0.087)
                s.drawCapsule(colors.tertiaryLabel.copy(alpha: alpha), topLeft: CGPoint(x: 2.0 / 3, y: 0), size: CGSize(width: s.size.width - 1, height: s.size.height))
            } else {
                s.drawCapsule(colors.tertiaryFill, size: s.size)
            }
            if pressedSide.value != 0 {
                let half = s.size.width / 2
                s.drawRect(colors.fill, topLeft: CGPoint(x: (pressedSide.value < 0) != rtl ? 0 : half, y: 0),
                           size: CGSize(width: half, height: s.size.height))
            }
            let mid = CupertinoMetrics.isGlass ? PixelGrid.round(s.size.width / 2 + 1.0 / 6 - 0.5) + 0.5 : s.size.width / 2
            if outlined {
                // Two boxed halves, cut to the capsule.
                let ink = Color(0.282, 0.282, 0.286), left = 2.0 / 3, w = s.size.width - 1
                for y in [0, s.size.height - 1] { s.drawRect(ink, topLeft: CGPoint(x: left, y: y), size: CGSize(width: w, height: 1)) }
                for x in [left, left + w - 1] { s.drawRect(ink, topLeft: CGPoint(x: x, y: 0), size: CGSize(width: 1, height: s.size.height)) }
                s.drawRect(ink, topLeft: CGPoint(x: mid - 1, y: 0), size: CGSize(width: 2, height: s.size.height))
                return
            }
            s.drawLine(colors.tertiaryLabel, start: CGPoint(x: mid, y: 4.33),
                       end: CGPoint(x: mid, y: s.size.height - 4.33), strokeWidth: max(hairline, 1))
        }
        .pointerInput("stepper", rtl) { s in
                    try await s.detectTapGestures(onPress: { ps, p in
                        let side = (p.x < size.width / 2) != rtl ? -1 : 1   // the row puts minus at the right
                        let allowed = await MainActor.run { side < 0 ? canDec.value : canInc.value }
                        guard allowed else { return }
                        await MainActor.run {
                            pressedSide.value = side
                            if side < 0 { dec.value() } else { inc.value() }
                        }
                        let repeater = Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 500_000_000)
                            var interval: UInt64 = 150_000_000, n = 0
                            while !Task.isCancelled {
                                guard side < 0 ? canDec.value : canInc.value else { break }
                                if side < 0 { dec.value() } else { inc.value() }
                                n += 1
                                if n % 5 == 0 { interval = max(40_000_000, interval * 2 / 3) }
                                try? await Task.sleep(nanoseconds: interval)
                            }
                        }
                        _ = await ps.tryAwaitRelease()
                        repeater.cancel()
                        await MainActor.run { pressedSide.value = 0 }
                    })
                }, verticalAlignment: .center) {
            Box(Modifier.weight(1).fillMaxHeight(), contentAlignment: .center) {
                Icon(systemName: "minus", contentDescription: "Decrement", pointSize: 17, weight: .medium,
                     tint: canDecrement && enabled ? colors.label : colors.tertiaryLabel)
            }
            Box(Modifier.weight(1).fillMaxHeight(), contentAlignment: .center) {
                Icon(systemName: "plus", contentDescription: "Increment", pointSize: 17, weight: .medium,
                     tint: canIncrement && enabled ? colors.label : colors.tertiaryLabel)
            }
        }
}

// MARK: - ProgressView

/// SwiftUI's `ProgressView(value:total:)` (a 4 pt bar, animated with UIView's ease-in-out) or, with no
/// value, the activity indicator. An optional label sits above the bar / below the spinner.
/// SwiftUI's `ProgressViewStyle`s. The round one turns whatever the value is, as SwiftUI's on iOS.
public enum ProgressViewStyle: Hashable { case automatic, linear, circular }

public func ProgressView(_ title: String? = nil, value: Double? = nil, total: Double = 1, currentValueLabel: String? = nil, style: ProgressViewStyle = .automatic,
                         modifier: Modifier = .empty, tint: Color? = nil,
                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let colors = LocalColorScheme.current
    let accent = colors.controlTint(tint ?? currentTint)
    guard let value, style != .circular else {
        Column(modifier, spacing: 8, horizontalAlignment: .center) {
            ActivityIndicator(style: .medium, color: tint ?? LocalTint.current)
            if let title { Text(title, color: colors.secondaryLabel) }
        }
        return
    }
    let fraction = Float(max(0, min(1, value / max(total, .ulpOfOne))))
    // UIProgressView's track: a 4 pt capsule (cornerRadius 2); value changes ease in/out over ~0.2 s.
    let p = animateValueAsState(fraction, converter: .float, animationSpec: CupertinoMotion.easeInOut(0.2),
                                file: file, line: line, column: column)
    let rtl = LocalLayoutDirection.current == .rtl
    let mac = Mac.isOn, tv = TV.isOn, h: CGFloat = tv ? 10 : mac ? 8 : 4
    let rest = tv ? TV.ink(colors.isDark, colors.isDark ? 0 : 0.086) : mac ? Mac.ink(colors.isDark, colors.isDark ? 0.08 : 0.059) : colors.fill, fill = tv && tint == nil ? Color(1, 1, 1, colors.isDark ? 0.79 : 0.98) : mac && !Mac.isActive ? Mac.ink(colors.isDark, 0.29) : accent
    Column(modifier.fillMaxWidth(), spacing: mac ? 0 : 4) {
        if let title { Text(title) }
        Box(Modifier.fillMaxWidth().padding(vertical: mac ? 6 : 0).height(h)
                .semantics { $0.progressBarRangeInfo = ProgressBarRangeInfo(fraction, 0...1, steps: 0) }
                .drawBehind { s in
                    s.drawRoundRect(rest, size: s.size, cornerRadius: h / 2)
                    let w = s.size.width * CGFloat(p.value)
                    s.drawRoundRect(fill, topLeft: CGPoint(x: rtl ? s.size.width - w : 0, y: 0), size: CGSize(width: w, height: h), cornerRadius: h / 2)
                }) {}
        if let currentValueLabel { Text(currentValueLabel, style: LocalTypography.current.caption1, color: colors.secondaryLabel) }
    }
}

// MARK: - Divider, Label, LabeledContent

/// SwiftUI's `Divider()`: a hairline in the separator color.
public func Divider(_ modifier: Modifier = .empty, vertical: Bool = false) {
    // Stronger than `UIColor.separator` of iOS 26, which lists use (measured).
    let mac = Mac.isOn
    let color = mac ? Mac.rule(LocalColorScheme.current.isDark) : LocalColorScheme.current.isDark ? Color(84 / 255, 84 / 255, 88 / 255, 0.6) : Color(60 / 255, 60 / 255, 67 / 255, 0.29)
    // One point with the accessibility text sizes.
    let hairline = mac || LocalConfiguration.current.contentSizeCategory.isAccessibilityCategory ? 1 : 1 / LocalDensity.current.density
    Box((vertical ? modifier.fillMaxHeight().width(hairline) : modifier.fillMaxWidth().height(hairline))
            .background(color)) {}
}

/// SwiftUI's `Label(_:systemImage:)`: icon + title, both in the content color and as large as the text. Rows tint the icon.
/// SwiftUI's `LabelStyle`s.
public enum LabelStyle: Hashable { case automatic, titleAndIcon, titleOnly, iconOnly }

public func Label(_ title: String, systemImage: String, labelStyle: LabelStyle = .automatic, modifier: Modifier = .empty, iconTint: Color? = nil) {
    if labelStyle == .titleOnly { return Text(title, modifier: modifier) }
    if labelStyle == .iconOnly {
        return Icon(systemName: systemImage, contentDescription: title, modifier: modifier, pointSize: LocalTypography.current.body.size,
                    tint: iconTint ?? (LocalListContext.current?.inSection == true ? currentTint : LocalContentColor.current))
    }
    if CupertinoMetrics.isGlass, LocalListContext.current?.inSection == true {
        // A row's icon: the symbol's large scale, centered in 24 pt; text and separator start 16 pt after it.
        let category = LocalConfiguration.current.contentSizeCategory, slot = scaledFontSize(24, category: category)
        // At the accessibility sizes the symbol stops growing and the separator starts at the row's edge.
        let large = category.isAccessibilityCategory
        let row = modifier.layoutId(ListRowInfo(separatorInset: CupertinoMetrics.listPadding + (large ? 0 : slot + 16))).semantics(mergeDescendants: true) { _ in }
        // Wider symbols stick out on both sides of the slot.
        func symbol(_ pointSize: CGFloat, y: CGFloat) {
            Box(Modifier.layout { m, _ in
                let p = m.measure(Constraints(minW: 0, maxW: .infinity, minH: 0, maxH: .infinity))
                return layout(slot, 0) { _ in p.placeRelative(x: (slot - p.width) / 2, y: y - p.height / 2) }
            }) {
                Icon(systemName: systemImage, contentDescription: nil, pointSize: pointSize, scale: .large, tint: iconTint ?? currentTint)
            }
        }
        let body = LocalTypography.current.body
        guard large else {
            Row(row, spacing: 16, verticalAlignment: .center) {
                symbol(min(25, body.size), y: 0)
                Text(title)
            }
            return
        }
        // The symbol sits on the first line and the text wraps under it, hyphenating.
        let pointSize: CGFloat = switch category {
        case .accessibilityMedium: 22
        case .accessibilityLarge: 23.5
        case .accessibilityExtraLarge: 25
        case .accessibilityExtraExtraLarge: 29
        default: 33
        }
        var style = body
        style.paragraph.textIndent = TextIndent(firstLine: .sp(slot + 16))
        style.paragraph.hyphens = .auto
        Box(row) {
            Text(title, style: style)
            symbol(pointSize, y: UIFont.systemFont(ofSize: body.size).lineHeight / 2)
        }
        return
    }
    Row(modifier.semantics(mergeDescendants: true) { _ in }, spacing: 8, verticalAlignment: .center) {
        Icon(systemName: systemImage, contentDescription: nil, modifier: Modifier.offset(y: -1 / LocalDensity.current.density), pointSize: LocalTypography.current.body.size,
             tint: iconTint ?? (LocalListContext.current?.inSection == true ? currentTint : LocalContentColor.current))
        Text(title)
    }
}

/// SwiftUI's `LabeledContent(_:value:)`: title leading, secondary value trailing.
public func LabeledContent(_ title: String, value: String, modifier: Modifier = .empty) {
    let colors = LocalColorScheme.current
    if LocalConfiguration.current.contentSizeCategory.isAccessibilityCategory, LocalListContext.current?.inSection == true {
        Column(modifier.fillMaxWidth().semantics(mergeDescendants: true) { _ in }, spacing: 3) {
            Text(title)
            Text(value, color: colors.secondaryLabel)
        }
        return
    }
    Row(modifier.fillMaxWidth().semantics(mergeDescendants: true) { _ in }, spacing: 8, verticalAlignment: .center) {
        Text(title, modifier: Modifier.weight(1))
        Text(value, color: colors.secondaryLabel, textAlign: .end)
    }
}

/// `LabeledContent(_:) { content }`.
public func LabeledContent(_ title: String, modifier: Modifier = .empty, content: @escaping () -> Void) {
    Row(modifier.fillMaxWidth(), spacing: 8, verticalAlignment: .center) {
        Text(title, modifier: Modifier.weight(1))
        content()
    }
}

// MARK: - PageControl

/// UIPageControl: 9.67 pt dots, 17.67 pt apart. Tapping the leading/trailing half pages back/forward.
public func PageControl(numberOfPages: Int, currentPage: some BindingConvertible<Int>, modifier: Modifier = .empty,
                        currentPageIndicatorTint: Color? = nil, pageIndicatorTint: Color? = nil,
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let count = max(0, numberOfPages), last = max(0, count - 1)   // no pages, or fewer than none, trap nothing
    let b = currentPage.binding
    let page = b.wrappedValue
    let colors = LocalColorScheme.current
    let on = currentPageIndicatorTint ?? colors.label
    // UIKit vibrancy: the inactive dots are dimmer in light mode than dark mode.
    let off = pageIndicatorTint ?? colors.label.copy(alpha: colors.isDark ? 0.30 : 0.22)
    let pos = animateValueAsState(Float(page), converter: .float, animationSpec: CupertinoMotion.viewSpring,
                                  file: file, line: line, column: column)
    // The native _UIPageIndicatorImageView is a 9.67 pt slot holding an SF Symbol circle.fill whose
    // inner circle is only 7.5 pt across (the symbol's own padding fills the rest of the slot).
    // The symbol follows Dynamic Type, its place doesn't: measured at XS, L and XXXL (larger sizes stay there), in between
    // by the text size.
    let slot: CGFloat = 9.67, pitch: CGFloat = 17.67
    let text = LocalTypography.current.body.size
    func sized(_ xs: CGFloat, _ l: CGFloat, _ xxxl: CGFloat) -> CGFloat {
        text <= 17 ? xs + (l - xs) * max(0, (text - 14) / 3) : l + (xxxl - l) * min(1, (text - 17) / 6)
    }
    let dotDiameter = sized(7.03, 7.6, 9.95), firstDot = sized(18.67, 19.29, 20.46), drop = sized(0, 0.3, 1.33)
    let width = CGFloat(last) * pitch + slot + 28
    Box(modifier.size(width, 25.67)
            .semantics {
                $0.stateDescription = "page \(page + 1) of \(count)"
                $0.customActions = [CustomAccessibilityAction(label: "Next page") { b.wrappedValue = min(last, b.value + 1); return true },
                                    CustomAccessibilityAction(label: "Previous page") { b.wrappedValue = max(0, b.value - 1); return true }]
            }
            .onTap { p in
                if p.x < width / 2 { b.wrappedValue = max(0, b.value - 1) } else { b.wrappedValue = min(last, b.value + 1) }
            }
            .drawBehind { s in
                let p = CGFloat(pos.value)
                for i in 0..<count {
                    let t = max(0, 1 - abs(CGFloat(i) - p))
                    s.drawCircle(mix(off, on, t), radius: dotDiameter / 2,
                                 center: CGPoint(x: firstDot + CGFloat(i) * pitch, y: s.size.height / 2 + drop))
                }
            }) {}
}
#endif
