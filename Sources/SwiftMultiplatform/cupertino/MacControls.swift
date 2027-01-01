#if canImport(UIKit)
import UIKit

// The Mac look of the controls. The public functions (Button, Toggle, Slider, …) are the same on every platform and
// draw this where `LocalControlLook` is `.mac`. Sizes and tones: docs/MAC_NATIVE_MEASUREMENTS.md (macOS 26.5).

/// Which platform's controls are drawn. The build decides: a Mac build gets `.mac`, an iPhone and iPad build `.iOS`.
/// `LocalControlLook` can say otherwise for a subtree (previews, tests, a Mac app that wants to look like its iPad version).
public enum ControlLook: Equatable {
    case iOS, mac, tv
    #if targetEnvironment(macCatalyst) || os(macOS)
    static let platform = ControlLook.mac
    #elseif os(tvOS)
    static let platform = ControlLook.tv
    #else
    static let platform = ControlLook.iOS
    #endif
}
public let LocalControlLook = staticCompositionLocalOf { ControlLook.platform }
/// SwiftUI's `.controlSize` for a subtree. Only the Mac look reads it.
public let LocalControlSize = compositionLocalOf { ControlSize.regular }
/// SwiftUI's `controlActiveState`: false in an inactive Mac window, where accent fills turn gray. nil follows the window.
public let LocalControlActive = compositionLocalOf { Optional<Bool>.none }

/// What the Mac look's buttons, selectors, pop-ups, steppers and fields are made of. AppKit's are flat grays (`automatic`); `.glass` makes them
/// Liquid Glass, in light and dark. iPhone and iPad have their glass already and ignore it.
public enum ControlMaterial: Equatable { case automatic, glass }
/// `.glass` for a whole app or a part of it: `CompositionLocalProvider(LocalControlMaterial.provides(.glass)) { … }`.
public let LocalControlMaterial = compositionLocalOf { ControlMaterial.automatic }

/// Which macOS the Mac look is drawn like. Apps get the one they run on; both stay available, for a whole app or a part of it:
/// `CompositionLocalProvider(LocalMacDesign.provides(.macOS26)) { … }`. iPhone and iPad ignore it.
public enum MacDesign: Equatable {
    /// Disabled accents fade to 43 %, a disabled checkbox keeps its colour, alerts are left aligned.
    case macOS26
    /// Disabled accents fade to 70 %, a disabled checkbox or radio button is gray, alerts are centred.
    case macOS27
    public static let system: MacDesign = { if #available(iOS 27, *) { return .macOS27 }; return .macOS26 }()
}
public let LocalMacDesign = compositionLocalOf { MacDesign.system }

enum Mac {
    static var is27: Bool { LocalMacDesign.current == .macOS27 }
    static var isGlass: Bool { isOn && LocalControlMaterial.current == .glass }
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
    /// Lines in lists and between things.
    static func rule(_ dark: Bool) -> Color { ink(dark, is27 ? (dark ? 0.12 : 0.1) : 0.098) }
    /// What an accent fill becomes in an inactive window. Reads the design: call it while composing, not while drawing.
    static func accent(_ tint: Color, dark: Bool, enabled: Bool, active: Bool) -> Color {
        guard active else { return ink(dark, enabled ? (dark ? 0.133 : 0.137) : 0.073) }
        return enabled ? tint : tint.copy(alpha: tint.alpha * (is27 ? 0.7 : 0.43))
    }
}

// MARK: Button

func MacButton(modifier: Modifier, style: ButtonStyle, controlSize: ControlSize, enabled: Bool, isLoading: Bool,
               callback: Callback, tint: Color, circle: Bool = false, content: @escaping (Color, FontWeight?) -> Void) {
    let dark = LocalColorScheme.current.isDark, active = Mac.isActive, shape: Shape = circle ? .circle : Mac.shape(controlSize)
    var fill: Color?, ink = Mac.label(dark, enabled: enabled), pressedInk: Float?
    var glass: Glass?
    var style = style
    if Mac.isGlass { if style == .automatic || style == .gray { style = .glass } else if style == .filled { style = .glassProminent } }
    switch style {
    case .automatic, .gray: fill = Mac.fill(dark, enabled: enabled)
    case .filled:
        // Looks like a bordered button in an inactive window.
        fill = active ? Mac.accent(tint, dark: dark, enabled: enabled, active: true) : Mac.fill(dark, enabled: enabled)
        if active { ink = Color(1, 1, 1, enabled ? 1 : 0.5) }
    case .tinted: fill = tint.copy(alpha: enabled ? 0.18 : 0.08); ink = enabled ? tint : ink      // UIKit's; no Mac counterpart
    case .borderless: ink = Mac.ink(dark, enabled ? (dark ? 0.549 : 0.498) : 0.25); pressedInk = 0.85
    case .plain, .card: ink = Mac.ink(dark, enabled ? 0.847 : 0.42); pressedInk = 0.635
    case .glass: glass = .regular
    case .glassProminent: glass = active && enabled ? .regular.tint(tint) : .regular; if active && enabled { ink = Color(1, 1, 1) }
    case .glassMaterial(let g): glass = g
    }
    // Since macOS 27 the label on glass is plain white or black.
    if glass != nil, active, enabled, Mac.is27 { ink = style == .glassProminent ? ink : Mac.ink(dark, 1) }
    // In an inactive window glass buttons lose their glass: a pale fill and a faded label.
    if glass != nil, !active { glass = nil; fill = Mac.ink(dark, 0.024); ink = Mac.ink(dark, 0.32) }
    var m = modifier
    if let glass {
        if LocalGlassContainer.current != nil { m = m.glassEffect(glass, in: shape) }
        else if Mac.is27, enabled, !isLoading { m = m.macPressable(shape, spot: true) { $0.macGlass(glass, in: shape, dark: dark) } }
        else { m = m.macGlass(glass, in: shape, dark: dark) }
    }
    if let fill { m = m.background(fill, shape: shape) }
    if fill != nil || glass != nil {
        var held = MacPressed(callback: callback, color: Mac.pressed(dark))
        // macOS 27, dark: a held accent gets 14 % white; on glass it glows in its own colour instead (0,113,252 becomes 0,133,252).
        if Mac.is27, dark, active, enabled {
            if style == .filled { held.color = Color(1, 1, 1, 0.14) }
            else if glass?.tintColor != nil { held.color = Color(tint.r * 0.18, tint.g * 0.18, tint.b * 0.18, 1); held.adds = true }
        }
        m = m.background(held, shape: shape)
    }
    m = m.clickable(callback, enabled: enabled && !isLoading, role: .button)       // disabled is still a button for accessibility
    // AppKit's round bezel is as wide as the control is high.
    if fill != nil || glass != nil {
        let h = Mac.height(controlSize)
        m = circle ? m.size(h, h) : m.heightIn(min: h).padding(horizontal: Mac.sidePadding(controlSize))
    }
    let rest = ink.alpha
    Box(m, contentAlignment: .center) {
        Box(Modifier.graphicsLayer { $0.alpha = isLoading ? 0 : callback.isPressed ? CGFloat(min(1, (pressedInk ?? rest) / max(0.01, rest))) : 1 }) { content(ink, nil) }
        if isLoading { ActivityIndicator(style: .medium, color: ink) }
    }
}

/// The darker (dark mode: lighter) veil of a pressed control; read while drawing, so a press never recomposes.
private struct MacPressed { let callback: Callback; var color: Color, adds = false }
private extension Modifier {
    __consuming func background(_ p: MacPressed, shape: Shape) -> Modifier {
        drawBehind { s in
            guard p.callback.isPressed else { return }
            let shape = s.resolved(shape)
            if p.adds { s.drawRoundRect(p.color, topLeft: .zero, size: s.size, cornerRadius: CGFloat(shape.radii(for: s.size).x), blendMode: .plus) }
            else { s.drawContinuousRect(p.color, topLeft: .zero, size: s.size, radii: shape.radii(for: s.size)) }
        }
    }
}

// MARK: Checkbox, radio button

func MacCheckbox(checked: Bool, enabled: Bool, radio: Bool = false, tint: Color, isPressed: @escaping () -> Bool = { false }) {
    // Since macOS 27 a disabled one has no accent left, as in an inactive window.
    let dark = LocalColorScheme.current.isDark, active = Mac.isActive && (enabled || !Mac.is27)
    let fill = checked ? Mac.accent(tint, dark: dark, enabled: enabled, active: active) : Mac.ink(dark, enabled ? 0.092 : 0.047)
    let mark = active ? Color(1, 1, 1, enabled ? 1 : 0.5) : Mac.label(dark, enabled: enabled)
    Box(.size(16).drawBehind { s in
        s.drawRoundRect(fill, size: s.size, cornerRadius: radio ? 8 : 5)
        if isPressed() { s.drawRoundRect(Mac.pressed(dark), size: s.size, cornerRadius: radio ? 8 : 5) }
        guard checked else { return }
        if radio { s.drawCircle(mark, radius: 2.5, center: CGPoint(x: 8, y: 8)); return }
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
                onIncrement: @escaping () -> Void, onDecrement: @escaping () -> Void, small: Bool = false, file: StaticString, line: UInt, column: UInt) {
    let dark = LocalColorScheme.current.isDark, active = Mac.isActive
    // The one beside a date field is smaller.
    let w: CGFloat = small ? 13 : 20, h: CGFloat = small ? 20 : 26, corner: CGFloat = small ? 4 : 6
    let inc = rememberUpdatedState(onIncrement, file: file, line: line, column: column)
    let dec = rememberUpdatedState(onDecrement, file: file, line: line, column: column)
    let canInc = rememberUpdatedState(canIncrement && enabled, file: file, line: line, column: column)
    let canDec = rememberUpdatedState(canDecrement && enabled, file: file, line: line, column: column)
    let pressed = remember(file: file, line: line, column: column) { mutableStateOf(0) }
    Column(modifier.size(w, h)
        .keyControl(.rounded(corner), enabled: enabled, adjust: { key in
            guard case .by(let n) = key, (n > 0 ? canInc : canDec).value else { return }
            if n > 0 { inc.value() } else { dec.value() }
        })
        .semantics(mergeDescendants: true) {
            if let accessibilityLabel { $0.contentDescription = accessibilityLabel }
            if let accessibilityValue { $0.stateDescription = accessibilityValue }
            if !enabled { $0.disabled() }
            $0.customActions = [CustomAccessibilityAction(label: "Increment") { guard canInc.value else { return false }; inc.value(); return true },
                                CustomAccessibilityAction(label: "Decrement") { guard canDec.value else { return false }; dec.value(); return true }]
        }
        .macFace(.continuous(corner), dark: dark, enabled: enabled).clip(.continuous(corner))
        .drawBehind { s in
            if pressed.value != 0 {
                s.drawRect(Mac.pressed(dark), topLeft: CGPoint(x: 0, y: pressed.value > 0 ? 0 : h / 2), size: CGSize(width: w, height: h / 2))
            }
            s.drawRect(Mac.ink(dark, 0.077), topLeft: CGPoint(x: 0, y: h / 2 - 0.5), size: CGSize(width: w, height: 1))
        }
        .pointerInput("macStepper", h) { s in
            try await s.detectTapGestures(onPress: { ps, p in
                let up = p.y < h / 2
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
                    Icon(systemName: up ? "chevron.up" : "chevron.down", contentDescription: up ? "Increment" : "Decrement", pointSize: small ? 9 : 13, weight: .semibold,
                         tint: Mac.ink(dark, enabled && (up ? canIncrement : canDecrement) ? (active ? 0.847 : 0.5) : 0.25))
                }
            }
        }
    }
}

// MARK: Segmented control

/// NSSegmentedControl: no glass and nothing slides. The segment under the pressed pointer turns lighter, the pointer may move on to another,
/// and the one it is over when the button is let go gets the selection. With a keyboard the control is one Tab stop, entered at the
/// selected segment; Left and Right move the focus to the next one, Space and Return select it.
func MacSegments(selection: Binding<Int>, segments: [String], modifier: Modifier, enabled: Bool, focusRequester: FocusRequester? = nil, file: StaticString, line: UInt, column: UInt) {
    let selected = selection.wrappedValue, size = LocalControlSize.current
    let dark = LocalColorScheme.current.isDark, active = Mac.isActive, tint = currentTint
    let shape = Mac.shape(size), h = Mac.height(size)
    let latest = rememberUpdatedState(selection, file: file, line: line, column: column)
    let over = remember(file: file, line: line, column: column) { mutableStateOf(-1) }
    let widths = remember(file: file, line: line, column: column) { Ref([Int: CGFloat]()) }
    let count = segments.count, rtl = LocalLayoutDirection.current == .rtl
    // The segment with the focus, -1 while the control has none. Only that one, or else the selected one, can be focused.
    let focused = remember(file: file, line: line, column: column) { mutableStateOf(-1) }
    let home = max(0, min(count - 1, selected))
    let focusManager = LocalFocusManager.current
    let lit = active ? Mac.accent(tint, dark: dark, enabled: enabled, active: true) : Mac.ink(dark, dark ? 0.12 : 0.196)
    // Not clipped: the focus ring reaches past the control. Each segment draws its own rounded fills.
    var m = modifier.height(h).background(Mac.fill(dark, enabled: enabled), shape: shape)
        .semantics { $0.collectionInfo = CollectionInfo(rowCount: 1, columnCount: count) }
    if enabled {
        // Before the segments themselves: they are clickable for the keyboard and VoiceOver.
        m = m.pointerInput("macSegments", count, rtl, h) { s in
            try await s.awaitEachGesture { g in
                let down = try await g.awaitFirstDown(requireUnconsumed: false, pass: .initial)
                let width = CGFloat(g.size.width)       // right to left, the segments start at the control's right end
                @MainActor func segment(at p: CGPoint) -> Int {
                    let all = (0..<count).map { widths.value[$0] ?? 0 }, x = rtl ? width - p.x : p.x
                    guard p.y >= -4, p.y <= h + 4, x >= 0 else { return -1 }
                    var end: CGFloat = 0
                    for (i, w) in all.enumerated() { end += w; if x < end { return i } }
                    return -1
                }
                down.consume()
                assumeMainActor { over.value = segment(at: down.position) }
                var lifted = false
                while !lifted {
                    let e = try await g.awaitPointerEvent(.initial)
                    guard let ch = e.changes.first(where: { $0.id == down.id }) else { break }
                    lifted = !ch.pressed
                    if !lifted, ch.isConsumed { break }
                    ch.consume()
                    assumeMainActor { over.value = segment(at: ch.position) }
                }
                assumeMainActor {
                    let i = over.value
                    over.value = -1
                    if lifted, i >= 0, i != latest.value.value { latest.value.wrappedValue = i }
                }
            }
        }
    }
    Row(m, verticalAlignment: .center) {
        for (i, title) in segments.enumerated() {
            key(i) {
                let on = i == selected
                let press = rememberCallback(file: file, line: line, column: column) { selection.wrappedValue = i }
                // Lines only between two segments that are both not selected.
                let ruled = i > 0 && !on && i - 1 != selected
                var part = Modifier.fillMaxHeight()
                if i == home, let focusRequester { part = part.focusRequester(focusRequester) }
                part = part.focusProperties {
                        let now = focused.value
                        if i != (now >= 0 && now < count ? now : home) { $0.canFocus = false }
                    }
                    .onFocusChanged {
                        if $0.isFocused { focused.value = i } else if focused.value == i { focused.value = -1 }
                    }
                    .onKeyEvent { e in
                        guard e.key == .DirectionLeft || e.key == .DirectionRight, !e.isMetaPressed, !e.isCtrlPressed, !e.isAltPressed else { return false }
                        let to = (e.key == .DirectionRight) != rtl ? i + 1 : i - 1
                        if e.type == .keyDown, to >= 0, to < count {
                            focused.value = to      // it can be focused from here on
                            if !focusManager.moveFocus(e.key == .DirectionLeft ? .left : .right) { focused.value = i }
                        }
                        return true                 // at the ends the focus stays in the control
                    }
                Box(part.focusShape(shape).onSizeChanged { widths.value[i] = $0.width }.drawBehind { s in
                        let radii = s.resolved(shape).radii(for: s.size)
                        if on { s.drawContinuousRect(lit, topLeft: .zero, size: s.size, radii: radii) }
                        if over.value == i { s.drawContinuousRect(on ? Mac.pressed(dark) : Mac.ink(dark, dark ? 0.18 : 0.14), topLeft: .zero, size: s.size, radii: radii) }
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
    Row(Modifier.height(Mac.height(size)).macFace(Mac.shape(size), dark: dark, enabled: enabled)
            .padding(start: Mac.sidePadding(size), end: 9), verticalAlignment: .center) {
        if let systemImage { Icon(systemName: systemImage, contentDescription: nil, modifier: .padding(end: title.isEmpty ? 0 : 5), pointSize: Mac.fontSize(size), tint: ink) }
        Box(contentAlignment: .centerStart) {
            for (i, o) in (options ?? []).enumerated() where o != title {
                key(i) { Text(o, modifier: Modifier.graphicsLayer { $0.alpha = 0 }.clearAndSetSemantics { _ in }, style: Mac.text(size), maxLines: 1) }
            }
            if !title.isEmpty { Text(title, style: Mac.text(size), color: ink, maxLines: 1) }
        }
        Spacer(.width(title.isEmpty ? 5 : 18))
        Box(.width(10), contentAlignment: .center) {
            Icon(systemName: options == nil ? "chevron.down" : "chevron.up.chevron.down", contentDescription: nil,
                 pointSize: Mac.fontSize(size) * (options == nil ? 0.87 : 1.04), weight: .bold, tint: ink)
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

extension GlassSpec {
    /// The look of AppKit's glass since macOS 27, for a piece `short` high: buttons, toolbars and menus are all made of it.
    mutating func asMacOS27(short: CGFloat) {
        tone = Self.macOS27; refraction = max(0.5, min(4, short * 0.056)); bezel = min(12, short * 0.34)
        shadow = 0.025; shadowRadius = 5; shadowOffset = 5
    }
}

// MARK: Text field

extension Modifier {
    /// The body of a gray Mac control, or its glass (`LocalControlMaterial`). An inactive window has no glass, as AppKit's glass buttons.
    __consuming func macFace(_ shape: Shape, dark: Bool, enabled: Bool) -> Modifier {
        guard Mac.isGlass else { return background(Mac.fill(dark, enabled: enabled), shape: shape) }
        guard Mac.isActive else { return background(Mac.ink(dark, 0.024), shape: shape) }
        return LocalGlassContainer.current != nil ? glassEffect(.regular, in: shape) : macGlass(.regular, in: shape, dark: dark)
    }

    /// The frame of a Mac text field: in dark mode a pale fill (39 on a window of 30, as NSTextField on screen), in light mode the window's white with a line.
    __consuming func macField(_ shape: Shape, dark: Bool, minHeight: CGFloat) -> Modifier {
        if Mac.isGlass { return heightIn(min: minHeight).macFace(shape, dark: dark, enabled: true) }
        let is27 = Mac.is27
        // The frame reaches 1 pt past the field's 24 pt, as Apple's.
        return heightIn(min: minHeight).drawBehind { s in
            func fill(_ color: Color, outset: CGFloat) {
                let size = CGSize(width: s.size.width + 2 * outset, height: s.size.height + 2 * outset)
                s.drawContinuousRect(color, topLeft: CGPoint(x: -outset, y: -outset), size: size, radii: s.resolved(shape).radii(for: size))
            }
            // Since macOS 27 a dark field is darker than the window (23 of 255) and has a line, as the light one.
            if is27 {
                fill(Mac.ink(dark, dark ? 0.05 : 0.078), outset: 1)
                fill(dark ? Color(23 / 255, 23 / 255, 24 / 255) : Mac.ground(false), outset: 0)
            } else if dark { fill(Mac.ink(true, 0.04), outset: 1) } else { fill(Color(0.951, 0.951, 0.951), outset: 1); fill(Mac.ground(false), outset: 0) }
        }
    }

    /// AppKit's focus ring around the field that takes the keys: 3.5 pt, from 0.5 pt inside the field's bounds to 3 pt outside. It fades in
    /// over 0.25 s while it closes in from about 19 pt out, and leaves at once. Not in an inactive window.
    __consuming func macFocusRing(_ shape: Shape, focused: Bool, dark: Bool,
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        let shown = focused && Mac.isActive
        let p = remember(file: file, line: line, column: column) { Animatable(Float(0), converter: .float) }
        LaunchedEffect(shown, file: file, line: line, column: column) { _ in
            p.snapTo(0)
            if shown { await p.animateTo(1, animationSpec: .tween(durationMillis: 250, easing: CubicBezierEasing(0.25, 0.1, 0.25, 1))) }
        }
        let still = CupertinoMotion.reduceMotion
        return drawBehind { s in
            let a = CGFloat(p.value)
            guard shown, a > 0 else { return }
            let far = still ? 0 : 19 * (1 - a) * (1 - a) * (1 - a), width = 3.5 + far
            // `radii` are the outer edge's; the stroke lies inside it.
            let out = 3 + far, size = CGSize(width: s.size.width + 2 * out, height: s.size.height + 2 * out)
            let radii = s.resolved(shape).radii(for: s.size) + SIMD4(repeating: Float(out))
            let color = dark ? Color(44 / 255, 170 / 255, 1, Float(0.5 * a)) : Color(27 / 255, 105 / 255, 249 / 255, Float(0.5 * a))
            s.drawContinuousRing(color, topLeft: CGPoint(x: -out, y: -out), size: size, radii: radii, width: width)
        }
    }

    /// A Mac glass button: an accent at full strength or a body a little darker than a dark window, with half the iPhone's shadow. A press
    /// only darkens it; it doesn't stretch after the pointer. Since macOS 27 the body is lighter than a dark window and light falls on its upper and lower
    /// edge (`GlassSpec.macOS27`; Tools/MacNative/LivePress.swift).
    __consuming func macGlass(_ glass: Glass, in shape: Shape, dark: Bool) -> Modifier {
        let contrast: Float = UIAccessibility.isDarkerSystemColorsEnabled ? 1 : 0     // Increase Contrast, as `glassEffect`
        if Mac.is27, glass.variant == .regular {
            return focusShape(shape).drawBehind { s in
                var g = glass.spec(rect: CGRect(origin: .zero, size: s.size), shape: s.resolved(shape), dark: dark, contrast: contrast)
                g.asMacOS27(short: min(s.size.width, s.size.height))
                if let tint = glass.tintColor { g.tint = tint }
                s.drawGlass(g)
            }
        }
        return focusShape(shape).drawBehind { s in
            var g = glass.spec(rect: CGRect(origin: .zero, size: s.size), shape: s.resolved(shape), dark: dark, contrast: contrast)
            let short = min(s.size.width, s.size.height)
            g.blur = glass.customBlur ?? 1.2
            g.refraction = short * 0.056; g.bezel = short * 0.34
            if let tint = glass.tintColor { g.tint = tint } else if glass.variant == .regular { g.tint = dark ? Color(0.09, 0.09, 0.09, 0.386) : Color(1, 1, 1, 0.12) }
            g.shadow = dark ? 0.03 : 0.06; g.shadowRadius = 12; g.shadowOffset = 5
            s.drawGlass(g)
        }
    }
}
#endif
