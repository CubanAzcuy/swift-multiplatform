#if canImport(UIKit)
import UIKit

// The Mac look of the controls. The public functions (Button, Toggle, Slider, …) are the same on every platform and
// draw this where `LocalControlLook` is `.mac`. Sizes and tones: docs/MAC_NATIVE_MEASUREMENTS.md (macOS 26.5).

/// Which platform's controls are drawn. The build decides: a Mac build gets `.mac`, an iPhone and iPad build `.iOS`.
/// `LocalControlLook` can say otherwise for a subtree (previews, tests, a Mac app that wants to look like its iPad version).
public enum ControlLook: Equatable {
    case iOS, mac
    #if targetEnvironment(macCatalyst) || os(macOS)
    static let platform = ControlLook.mac
    #else
    static let platform = ControlLook.iOS
    #endif
}
public let LocalControlLook = staticCompositionLocalOf { ControlLook.platform }
/// SwiftUI's `.controlSize` for a subtree. Only the Mac look reads it.
public let LocalControlSize = compositionLocalOf { ControlSize.regular }
/// SwiftUI's `controlActiveState`: false in an inactive Mac window, where accent fills turn gray. nil follows the window.
public let LocalControlActive = compositionLocalOf { Optional<Bool>.none }

enum Mac {
    static var isOn: Bool { LocalControlLook.current == .mac }
    static var isActive: Bool { LocalControlActive.current ?? LocalWindowInfo.current.isWindowFocused }

    static func height(_ s: ControlSize) -> CGFloat {
        switch s { case .mini: return 13; case .small: return 20; case .regular: return 24; case .large: return 28; case .extraLarge: return 36 }
    }
    static func sidePadding(_ s: ControlSize) -> CGFloat {
        switch s { case .mini: return 8; case .small: return 10; case .regular: return 12; case .large: return 14; case .extraLarge: return 18 }
    }
    static func fontSize(_ s: ControlSize) -> CGFloat { switch s { case .mini: return 9; case .small: return 11; default: return 13 } }
    static func text(_ s: ControlSize = LocalControlSize.current) -> TextStyle { TextStyle(size: fontSize(s)) }
    /// Rounded up to regular, a capsule from large on.
    static func shape(_ s: ControlSize) -> Shape {
        switch s { case .mini: return .continuous(4); case .small: return .continuous(5); case .regular: return .continuous(6); default: return .capsule }
    }
    static func switchTrack(_ s: ControlSize) -> CGSize {
        switch s {
        case .mini: return CGSize(width: 36, height: 16); case .small: return CGSize(width: 44, height: 20)
        case .regular: return CGSize(width: 54, height: 24); case .large: return CGSize(width: 64, height: 28)
        case .extraLarge: return CGSize(width: 80, height: 36)
        }
    }
    static func switchKnob(_ s: ControlSize) -> CGSize {
        switch s {
        case .mini: return CGSize(width: 21, height: 13); case .small: return CGSize(width: 26, height: 16)
        case .regular: return CGSize(width: 32, height: 20); case .large: return CGSize(width: 38, height: 24)
        case .extraLarge: return CGSize(width: 47, height: 30)
        }
    }
    static func sliderHeight(_ s: ControlSize) -> CGFloat {
        switch s { case .mini: return 12; case .small: return 14; case .regular: return 16; default: return 20 }
    }
    /// The window's background.
    static func ground(_ dark: Bool) -> Color { dark ? Color(30 / 255, 30 / 255, 30 / 255) : Color(1, 1, 1) }
    static let sliderKnob = CGSize(width: 20, height: 16)

    /// The label color at a strength: how the gray fills are made, so they work on any background.
    static func ink(_ dark: Bool, _ alpha: Float) -> Color { dark ? Color(1, 1, 1, alpha) : Color(0, 0, 0, alpha) }
    static func label(_ dark: Bool, enabled: Bool = true) -> Color { ink(dark, enabled ? 0.847 : 0.25) }
    /// Bordered buttons, pop-ups, steppers, segments.
    static func fill(_ dark: Bool, enabled: Bool = true) -> Color { ink(dark, enabled ? 0.08 : 0.038) }
    static func pressed(_ dark: Bool) -> Color { dark ? Color(1, 1, 1, 0.1) : Color(0, 0, 0, 0.1) }
    /// What an accent fill becomes in an inactive window.
    static func accent(_ tint: Color, dark: Bool, enabled: Bool, active: Bool) -> Color {
        guard active else { return ink(dark, enabled ? (dark ? 0.133 : 0.137) : 0.073) }
        return enabled ? tint : tint.copy(alpha: tint.alpha * 0.43)
    }
}

// MARK: Button

func MacButton(modifier: Modifier, style: ButtonStyle, controlSize: ControlSize, enabled: Bool, isLoading: Bool,
               callback: Callback, tint: Color, content: @escaping (Color, FontWeight?) -> Void) {
    let dark = LocalColorScheme.current.isDark, active = Mac.isActive, shape = Mac.shape(controlSize)
    var fill: Color?, ink = Mac.label(dark, enabled: enabled), pressedInk: Float?
    var glass: Glass?
    switch style {
    case .automatic, .gray: fill = Mac.fill(dark, enabled: enabled)
    case .filled:
        // Looks like a bordered button in an inactive window.
        fill = active ? Mac.accent(tint, dark: dark, enabled: enabled, active: true) : Mac.fill(dark, enabled: enabled)
        if active { ink = Color(1, 1, 1, enabled ? 1 : 0.5) }
    case .tinted: fill = tint.copy(alpha: enabled ? 0.18 : 0.08); ink = enabled ? tint : ink      // UIKit's; no Mac counterpart
    case .borderless: ink = Mac.ink(dark, enabled ? (dark ? 0.549 : 0.498) : 0.25); pressedInk = 0.85
    case .plain: ink = Mac.ink(dark, enabled ? 0.847 : 0.42); pressedInk = 0.635
    case .glass: glass = .regular
    case .glassProminent: glass = active && enabled ? .regular.tint(tint) : .regular; if active && enabled { ink = Color(1, 1, 1) }
    case .glassMaterial(let g): glass = g
    }
    // In an inactive window glass buttons lose their glass: a pale fill and a faded label.
    if glass != nil, !active { glass = nil; fill = Mac.ink(dark, 0.024); ink = Mac.ink(dark, 0.32) }
    var m = modifier
    if let glass { m = m.glassEffect(glass.interactive(enabled && !isLoading), in: shape) }
    if let fill { m = m.background(fill, shape: shape) }
    if fill != nil || glass != nil { m = m.background(MacPressed(callback: callback, color: Mac.pressed(dark)), shape: shape) }
    if enabled && !isLoading { m = m.clickable(callback, role: .button) }
    if fill != nil || glass != nil { m = m.heightIn(min: Mac.height(controlSize)).padding(horizontal: Mac.sidePadding(controlSize)) }
    let rest = ink.alpha
    Box(m, contentAlignment: .center) {
        Box(Modifier.graphicsLayer { $0.alpha = isLoading ? 0 : callback.isPressed ? CGFloat(min(1, (pressedInk ?? rest) / max(0.01, rest))) : 1 }) { content(ink, nil) }
        if isLoading { ActivityIndicator(style: .medium, color: ink) }
    }
}

/// The darker (dark mode: lighter) veil of a pressed control; read while drawing, so a press never recomposes.
private struct MacPressed { let callback: Callback, color: Color }
private extension Modifier {
    func background(_ p: MacPressed, shape: Shape) -> Modifier {
        drawBehind { s in
            guard p.callback.isPressed else { return }
            let shape = s.resolved(shape)
            s.drawContinuousRect(p.color, topLeft: .zero, size: s.size, radii: shape.radii(for: s.size))
        }
    }
}

// MARK: Checkbox, radio button

func MacCheckbox(checked: Bool, enabled: Bool, radio: Bool = false, tint: Color, isPressed: @escaping () -> Bool = { false }) {
    let dark = LocalColorScheme.current.isDark, active = Mac.isActive
    let fill = checked ? Mac.accent(tint, dark: dark, enabled: enabled, active: active) : Mac.ink(dark, enabled ? 0.092 : 0.047)
    let mark = active ? Color(1, 1, 1, enabled ? 1 : 0.5) : Mac.label(dark, enabled: enabled)
    Box(.size(16).drawBehind { s in
        s.drawRoundRect(fill, size: s.size, cornerRadius: radio ? 8 : 5)
        if isPressed() { s.drawRoundRect(Mac.pressed(dark), size: s.size, cornerRadius: radio ? 8 : 5) }
        guard checked else { return }
        if radio { s.drawCircle(mark, radius: 3, center: CGPoint(x: 8, y: 8)); return }
        let path = Path()
        path.moveTo(3.9, 8.4); path.lineTo(6.6, 11.6); path.lineTo(12.1, 4.4)
        s.drawPath(path, color: mark, style: .stroke(width: 1.8))
    }) {}
}

/// Box first, label 5 pt after it; the label belongs to the click target.
func MacCheckRow(on: Bool, modifier: Modifier, enabled: Bool, radio: Bool = false, tint: Color, accessibilityLabel: String?,
                 file: StaticString, line: UInt, column: UInt, toggle: @escaping () -> Void, label: @escaping () -> Void) {
    let press = rememberCallback(file: file, line: line, column: column, toggle)
    Row(modifier.clickable(press, enabled: enabled, role: radio ? .radioButton : .checkbox)
            .semantics(mergeDescendants: true) {
                $0.toggleableState = on ? .on : .off
                if let accessibilityLabel { $0.contentDescription = accessibilityLabel }
            }, spacing: 5, verticalAlignment: .center) {
        MacCheckbox(checked: on, enabled: enabled, radio: radio, tint: tint, isPressed: { press.isPressed })
        MacLabel(enabled: enabled, content: label)
    }
}

/// Text of a control: the control size's font, in the label color.
func MacLabel(enabled: Bool = true, content: @escaping () -> Void) {
    CompositionLocalProvider(LocalTextStyle.provides(Mac.text()), LocalContentColor.provides(Mac.label(LocalColorScheme.current.isDark, enabled: enabled)),
                             content: content)
}

// MARK: Stepper

/// Two halves on top of each other: up adds, down takes away. Held down, it repeats.
func MacStepper(modifier: Modifier, enabled: Bool, accessibilityLabel: String?, accessibilityValue: String?, canIncrement: Bool, canDecrement: Bool,
                onIncrement: @escaping () -> Void, onDecrement: @escaping () -> Void, file: StaticString, line: UInt, column: UInt) {
    let dark = LocalColorScheme.current.isDark, active = Mac.isActive
    let inc = rememberUpdatedState(onIncrement, file: file, line: line, column: column)
    let dec = rememberUpdatedState(onDecrement, file: file, line: line, column: column)
    let canInc = rememberUpdatedState(canIncrement && enabled, file: file, line: line, column: column)
    let canDec = rememberUpdatedState(canDecrement && enabled, file: file, line: line, column: column)
    let pressed = remember(file: file, line: line, column: column) { mutableStateOf(0) }
    Column(modifier.size(20, 26).semantics(mergeDescendants: true) {
            if let accessibilityLabel { $0.contentDescription = accessibilityLabel }
            if let accessibilityValue { $0.stateDescription = accessibilityValue }
            $0.customActions = [CustomAccessibilityAction(label: "Increment") { inc.value(); return true },
                                CustomAccessibilityAction(label: "Decrement") { dec.value(); return true }]
        }
        .clip(.continuous(6))
        .drawBehind { s in
            s.drawRect(Mac.fill(dark, enabled: enabled), topLeft: .zero, size: s.size)
            if pressed.value != 0 {
                s.drawRect(Mac.pressed(dark), topLeft: CGPoint(x: 0, y: pressed.value > 0 ? 0 : 13), size: CGSize(width: 20, height: 13))
            }
            s.drawRect(Mac.ink(dark, 0.077), topLeft: CGPoint(x: 0, y: 12.5), size: CGSize(width: 20, height: 1))
        }
        .pointerInput("macStepper") { s in
            try await s.detectTapGestures(onPress: { ps, p in
                let up = p.y < 13
                @MainActor func step() -> Bool {
                    guard up ? canInc.value : canDec.value else { return false }
                    if up { inc.value() } else { dec.value() }
                    return true
                }
                guard await MainActor.run(body: { let did = step(); if did { pressed.value = up ? 1 : -1 }; return did }) else { return }
                let repeater = Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    while !Task.isCancelled, step() { try? await Task.sleep(nanoseconds: 100_000_000) }
                }
                _ = await ps.tryAwaitRelease()
                repeater.cancel()
                await MainActor.run { pressed.value = 0 }
            })
        }, horizontalAlignment: .center) {
        for up in [true, false] {
            key(up) {
                Box(.fillMaxWidth().weight(1), contentAlignment: .center) {
                    Icon(systemName: up ? "chevron.up" : "chevron.down", contentDescription: up ? "Increment" : "Decrement", pointSize: 13, weight: .medium,
                         tint: Mac.ink(dark, enabled && (up ? canIncrement : canDecrement) ? (active ? 0.847 : 0.5) : 0.25))
                }
            }
        }
    }
}

// MARK: Segmented control

func MacSegments(selection: Binding<Int>, segments: [String], modifier: Modifier, enabled: Bool, file: StaticString, line: UInt, column: UInt) {
    let selected = selection.wrappedValue, size = LocalControlSize.current
    let dark = LocalColorScheme.current.isDark, active = Mac.isActive, tint = currentTint
    let shape = Mac.shape(size), h = Mac.height(size)
    Row(modifier.height(h).clip(shape).background(Mac.fill(dark, enabled: enabled))
            .semantics { $0.collectionInfo = CollectionInfo(rowCount: 1, columnCount: segments.count) }, verticalAlignment: .center) {
        for (i, title) in segments.enumerated() {
            key(i) {
                let on = i == selected
                let press = rememberCallback(file: file, line: line, column: column) { selection.wrappedValue = i }
                // Lines only between two segments that are both not selected.
                let ruled = i > 0 && !on && i - 1 != selected
                Box(Modifier.fillMaxHeight().drawBehind { s in
                        let radii = s.resolved(shape).radii(for: s.size)
                        if on { s.drawContinuousRect(active ? Mac.accent(tint, dark: dark, enabled: enabled, active: true) : Mac.ink(dark, dark ? 0.196 : 0.196),
                                                     topLeft: .zero, size: s.size, radii: radii) }
                        if press.isPressed { s.drawContinuousRect(Mac.pressed(dark), topLeft: .zero, size: s.size, radii: radii) }
                        if ruled { s.drawRect(Mac.ink(dark, 0.1), topLeft: CGPoint(x: 0, y: h * 0.25), size: CGSize(width: 1, height: h * 0.5)) }
                    }
                    .clickable(press, enabled: enabled, role: .tab)
                    .semantics { $0.selected = on; $0.contentDescription = title }
                    .padding(horizontal: Mac.sidePadding(size)), contentAlignment: .center) {
                    Text(title, style: Mac.text(size), color: on && active ? Color(1, 1, 1, enabled ? 1 : 0.5) : Mac.label(dark, enabled: enabled), maxLines: 1)
                }
            }
        }
    }
}

// MARK: Pop-up and menu buttons

/// The face of a pop-up button (arrows both ways, as wide as its widest option) or a menu button (`options` nil, an arrow down).
func MacPopUpFace(_ title: String, systemImage: String? = nil, options: [String]? = nil, enabled: Bool) {
    let dark = LocalColorScheme.current.isDark, size = LocalControlSize.current, ink = Mac.label(dark, enabled: enabled)
    Row(Modifier.height(Mac.height(size)).background(Mac.fill(dark, enabled: enabled), shape: Mac.shape(size))
            .padding(start: Mac.sidePadding(size), end: 10), verticalAlignment: .center) {
        if let systemImage { Icon(systemName: systemImage, contentDescription: nil, modifier: .padding(end: title.isEmpty ? 0 : 5), pointSize: Mac.fontSize(size), tint: ink) }
        Box(contentAlignment: .centerStart) {
            for (i, o) in (options ?? []).enumerated() where o != title {
                key(i) { Text(o, modifier: Modifier.graphicsLayer { $0.alpha = 0 }.clearAndSetSemantics { _ in }, style: Mac.text(size), maxLines: 1) }
            }
            if !title.isEmpty { Text(title, style: Mac.text(size), color: ink, maxLines: 1) }
        }
        Spacer(.width(title.isEmpty ? 6 : 19))
        Box(.width(8), contentAlignment: .center) {
            Icon(systemName: options == nil ? "chevron.down" : "chevron.up.chevron.down", contentDescription: nil,
                 pointSize: Mac.fontSize(size) - (options == nil ? 4 : 2), weight: .bold, tint: ink)
        }
    }
}

/// A label right before a control that hugs its content.
func MacLabeled(_ title: String, modifier: Modifier, enabled: Bool = true, control: @escaping () -> Void) {
    let form = LocalListContext.current?.inSection == true
    Row(form ? modifier.fillMaxWidth() : modifier, spacing: 8, verticalAlignment: .center) {
        if !title.isEmpty { Box(form ? .weight(1) : .empty) { MacLabel { Text(title) } } }
        control()
    }
}

// MARK: Text field

extension Modifier {
    /// The frame of a Mac text field: the window's background with a 1 pt line around it.
    func macField(_ shape: Shape, dark: Bool, minHeight: CGFloat) -> Modifier {
        heightIn(min: minHeight).background(Mac.ground(dark), shape: shape)
            .border(1, Mac.ink(dark, dark ? 0.04 : 0.09), shape: shape)
    }
}
#endif
