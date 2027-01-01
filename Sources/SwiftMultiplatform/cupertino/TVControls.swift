#if canImport(UIKit)
import UIKit

// The Apple TV look, chosen by the build (`ControlLook.platform`). Measured with SwiftUI on tvOS 26 at 1920 x 1080 (docs/TV_NATIVE_MEASUREMENTS.md):
// what has the remote's focus grows by 4 pt on every side and turns white with black text; select presses it in.

enum TV {
    static var isOn: Bool { LocalControlLook.current == .tv }
    /// Buttons, toggles and list rows.
    static let height: CGFloat = 66, sidePadding: CGFloat = 30, rowPadding: CGFloat = 20, rowGap: CGFloat = 14
    /// Below the top safe area: the title's middle is 32 pt down, the content starts at 85.
    static let titleBar: CGFloat = 85
    static let selectorHeight: CGFloat = 83, fieldHeight: CGFloat = 72

    static func ink(_ dark: Bool, _ alpha: Float = 1) -> Color { dark ? Color(1, 1, 1, alpha) : Color(0, 0, 0, alpha) }
    /// A resting control: 24 of 255 on black, 234 on white.
    static func fill(_ dark: Bool) -> Color { ink(dark, dark ? 0.095 : 0.082) }
    static func label(_ dark: Bool, enabled: Bool) -> Color { ink(dark, enabled ? 1 : 0.4) }
    static let rowPlatter = Color(1, 1, 1, 0.99)
    static let grown: CGFloat = 4, pressedIn: CGFloat = 3

    static let gain = AnimationSpec.tween(durationMillis: 125, easing: CubicBezierEasing(0.25, 0.1, 0.25, 1))
    static let lose = AnimationSpec.tween(durationMillis: 330, easing: EaseInOut)
    static let press = AnimationSpec.tween(durationMillis: 90, easing: CubicBezierEasing(0.25, 0.1, 0.25, 1))
    static let release = AnimationSpec.tween(durationMillis: 140, easing: CubicBezierEasing(0.25, 0.1, 0.25, 1))
}

/// The focus and press of one control, animated; read while drawing.
struct TVFocus {
    let callback: Callback
    let grow: AnimatedState, press: AnimatedState
    typealias AnimatedState = any ComposeState<Float>
    /// How far the platter reaches past the control's bounds.
    var outset: CGFloat { TV.grown * CGFloat(grow.value) - TV.pressedIn * CGFloat(press.value) }
}

func rememberTVFocus(_ callback: Callback, file: StaticString, line: UInt, column: UInt) -> TVFocus {
    let on = callback.isFocused, down = callback.isPressed
    return TVFocus(callback: callback,
                   grow: animateValueAsState(Float(on ? 1 : 0), converter: .float, animationSpec: on ? TV.gain : TV.lose, file: file, line: line, column: column &+ 31),
                   press: animateValueAsState(Float(down ? 1 : 0), converter: .float, animationSpec: down ? TV.press : TV.release, file: file, line: line, column: column &+ 32))
}

extension DrawScope {
    /// The platter of a focused control and its shadow. `shown` fades it in; leaving, it goes at once. In dark mode 0.78 white, in a list 0.99.
    func drawTVPlatter(_ rect: CGRect, radius: CGFloat? = nil, shown: Float, dark: Bool, color: Color? = nil) {
        guard shown > 0 else { return }
        let r = radius ?? rect.height / 2
        // 0.57 black, 12 pt down, a Gaussian of 16.
        drawRoundShadow(Color(0, 0, 0, 0.57 * shown), rect: rect.offsetBy(dx: 0, dy: 12).insetBy(dx: 8, dy: 8), radius: max(0, r - 8), soft: 36)
        let fill = color ?? Color(1, 1, 1, dark ? 0.78 : 1)
        drawContinuousRect(fill.copy(alpha: fill.alpha * shown), topLeft: rect.origin, size: rect.size, cornerRadius: r)
    }
}

extension Modifier {
    /// The body of a control the remote can focus: `rest` while it isn't, the platter while it is.
    /// `reach`: how much wider than the control the platter is on both sides.
    __consuming func tvPlatter(_ f: TVFocus, dark: Bool, rest: Color?, focused: Color? = nil, radius: CGFloat? = nil, reach: CGFloat = 0) -> Modifier {
        drawBehind { s in
            let o = f.outset, rect = CGRect(origin: .zero, size: s.size).insetBy(dx: -o - reach, dy: -o)
            if f.callback.isFocused { s.drawTVPlatter(rect, radius: radius, shown: f.grow.value, dark: dark, color: focused) }
            else if let rest { s.drawContinuousRect(rest, topLeft: rect.origin, size: rect.size, cornerRadius: radius ?? rect.height / 2) }
        }
    }
    /// The glass of a card that opens over the page, darker than that of the controls.
    __consuming func tvCard(_ radius: CGFloat, dark: Bool) -> Modifier {
        drawBehind { s in
            var g = Glass.regular.spec(rect: CGRect(origin: .zero, size: s.size), shape: .continuous(radius), dark: dark, contrast: UIAccessibility.isDarkerSystemColorsEnabled ? 1 : 0)
            if dark { g.tint = Color(0.075, 0.075, 0.075, 0.62) }
            g.blur = 12
            s.drawGlass(g)
        }
    }
    /// The content grows with the platter's width.
    __consuming func tvContent(_ f: TVFocus, width: Ref<CGFloat>) -> Modifier {
        graphicsLayer { let k = 1 + 2 * f.outset / max(1, width.value); $0.scaleX = k; $0.scaleY = k }
    }
}

// MARK: Button

func TVButton(modifier: Modifier, style: ButtonStyle, role: ButtonRole?, controlSize: ControlSize, enabled: Bool, isLoading: Bool, callback: Callback,
              file: StaticString, line: UInt, column: UInt, content: @escaping (Color, FontWeight?) -> Void) {
    if style == .card { return TVCardButton(modifier: modifier, enabled: enabled && !isLoading, isLoading: isLoading, callback: callback, file: file, line: line, column: column, content: content) }
    let colors = LocalColorScheme.current, dark = colors.isDark, row = LocalListContext.current?.inSection == true
    let f = rememberTVFocus(callback, file: file, line: line, column: column), on = callback.isFocused
    let width = remember(file: file, line: line, column: column &+ 33) { Ref(CGFloat(1)) }
    let destructive = role == .destructive
    var ink = TV.label(dark, enabled: enabled)
    if destructive { ink = on && !row ? Color(1, 1, 1) : enabled ? colors.red : colors.red.copy(alpha: 0.4) } else if on { ink = Color(0, 0, 0) }
    // In a row of a list only the focused one has a body.
    let bare = row || style == .plain || style == .borderless
    let onCard = LocalTVCard.current
    let glass: Glass? = switch style { case .glass, .glassProminent: .regular; case .glassMaterial(let g): g; default: nil }
    let small = controlSize == .small || controlSize == .mini
    var m = row ? modifier.layoutId(ListRowInfo(fullBleed: true, hidesSeparator: true)).fillMaxWidth() : modifier
    if var glass, !on, !row { glass.isFlat = true; m = m.glassEffect(glass, in: .rounded(percent: 50)) }
    m = m.tvPlatter(f, dark: dark, rest: bare || glass != nil ? nil : destructive && onCard ? colors.red.copy(alpha: 0.24) : TV.fill(dark), focused: row ? TV.rowPlatter : destructive ? colors.red : nil, reach: bare && !row ? TV.sidePadding : 0)
    m = m.clickable(callback, enabled: enabled && !isLoading, role: .button)       // disabled is still announced as a button
    Box(m.onSizeChanged { width.value = $0.width }.heightIn(min: small ? 50 : TV.height).padding(horizontal: row ? TV.rowPadding : bare ? 0 : TV.sidePadding),
        contentAlignment: row ? .centerStart : .center) {
        Box(Modifier.empty.tvContent(f, width: width)) {
            Box(Modifier.graphicsLayer { $0.alpha = isLoading ? 0 : 1 }) { content(ink, .medium) }
        }
        if isLoading { ActivityIndicator(style: .medium, color: ink) }
    }
}

// MARK: Toggle

/// A TV has no switch: the control is a button that says On or Off.
func TVToggle(on: Bool, modifier: Modifier, enabled: Bool, accessibilityLabel: String?, file: StaticString, line: UInt, column: UInt,
              toggle: @escaping () -> Void, label: @escaping () -> Void) {
    let dark = LocalColorScheme.current.isDark, row = LocalListContext.current?.inSection == true
    let press = rememberCallback(file: file, line: line, column: column, toggle), f = rememberTVFocus(press, file: file, line: line, column: column)
    let width = remember(file: file, line: line, column: column &+ 33) { Ref(CGFloat(1)) }
    let ink = press.isFocused ? Color(0, 0, 0) : TV.label(dark, enabled: enabled)
    var m = (row ? modifier.layoutId(ListRowInfo(fullBleed: true, hidesSeparator: true)) : modifier).fillMaxWidth()
        .semantics(mergeDescendants: true) {
            $0.toggleableState = on ? .on : .off
            $0.stateDescription = on ? "1" : "0"
            if let accessibilityLabel { $0.contentDescription = accessibilityLabel }
            if !enabled { $0.disabled() }
        }
        .tvPlatter(f, dark: dark, rest: row ? nil : TV.fill(dark), focused: row ? TV.rowPlatter : nil)
    if enabled { m = m.clickable(press, role: .switch) }
    Box(m.onSizeChanged { width.value = $0.width }.heightIn(min: TV.height).padding(horizontal: row ? TV.rowPadding : TV.sidePadding), contentAlignment: .center) {
        Row(Modifier.fillMaxWidth().tvContent(f, width: width), spacing: 20, verticalAlignment: .center) {
            Box(.weight(1)) {
                CompositionLocalProvider(LocalContentColor.provides(ink), LocalTextStyle.provides(LocalTypography.current.body), content: label)
            }
            Text(on ? "On" : "Off", style: LocalTypography.current.body, color: ink.copy(alpha: ink.alpha * 0.6), maxLines: 1)
        }
    }
}

// MARK: Segmented control

/// Moving the focus chooses; the focus comes in at the chosen segment and leaves from anywhere.
func TVSegments(selection: Binding<Int>, segments: [String], modifier: Modifier, enabled: Bool, focusRequester: FocusRequester? = nil, file: StaticString, line: UInt, column: UInt) {
    let dark = LocalColorScheme.current.isDark, selected = selection.wrappedValue, n = max(1, segments.count)
    var calls: [Callback] = []
    for i in segments.indices { key(i) { calls.append(rememberCallback(file: file, line: line, column: column) { selection.wrappedValue = i }) } }
    let focusedPart = calls.firstIndex { $0.isFocused }
    LaunchedEffect(focusedPart, file: file, line: line, column: column) { _ in
        if let focusedPart, focusedPart != selection.wrappedValue { selection.wrappedValue = focusedPart }
    }
    let place = animateValueAsState(Float(selected), converter: .float, animationSpec: TV.gain, file: file, line: line, column: column)
    let whole = remember(file: file, line: line, column: column) { NodeAnchor() }
    SideEffect { for c in calls { c.remoteArea = focusedPart == nil ? whole : nil } }
    let current = calls.indices.contains(selected) ? calls[selected] : calls.first ?? Callback {}
    let f = rememberTVFocus(current, file: file, line: line, column: column)
    let rtl = LocalLayoutDirection.current == .rtl      // the row then starts at the right
    let glass: Modifier = (enabled ? modifier : modifier.opacity(0.4)).fillMaxWidth().height(TV.selectorHeight).then(NodeAnchor.Element(anchor: whole)).glassEffect(.regular, in: .rounded(percent: 50))
    Row(glass.drawBehind { s in
            let w = s.size.width / CGFloat(n), inset = (TV.selectorHeight - TV.height) / 2, o = f.outset
            let at = rtl ? CGFloat(n - 1) - CGFloat(place.value) : CGFloat(place.value)
            let rect = CGRect(x: w * at + inset, y: inset, width: w - 2 * inset, height: TV.height).insetBy(dx: -o, dy: -o)
            if focusedPart != nil { s.drawTVPlatter(rect, shown: max(0.01, f.grow.value), dark: dark) }
            else { s.drawCapsule(TV.ink(dark, 0.2), topLeft: rect.origin, size: rect.size) }
        }.semantics { $0.collectionInfo = CollectionInfo(rowCount: 1, columnCount: n) }, verticalAlignment: .center) {
        for (i, title) in segments.enumerated() {
            key(i) {
                let reachable = enabled && (focusedPart != nil || i == selected)
                var part = Modifier.weight(1)
                if i == selected, let focusRequester { part = part.focusRequester(focusRequester) }
                Box((reachable ? part.clickable(calls[i], role: .tab) : part).fillMaxHeight()
                        .semantics { $0.role = .tab; $0.selected = i == selected; $0.contentDescription = title; if !enabled { $0.disabled() } },
                    contentAlignment: .center) {
                    Text(title, style: LocalTypography.current.body, color: focusedPart != nil && i == selected ? Color(0, 0, 0) : TV.label(dark, enabled: true), maxLines: 1)
                }
            }
        }
    }
}

// MARK: List row

func TVListRow(title: String?, subtitle: String?, systemImage: String?, iconColor: Color?, value: String?, showsChevron: Bool, titleColor: Color?, modifier: Modifier,
               enabled: Bool, role: Role?, selected: Bool, file: StaticString, line: UInt, column: UInt,
               onClick: (() -> Void)?, trailing: (() -> Void)?, content: (() -> Void)?) {
    let colors = LocalColorScheme.current, dark = colors.isDark, typography = LocalTypography.current
    let cb = rememberCallback(file: file, line: line, column: column) { onClick?() }, f = rememberTVFocus(cb, file: file, line: line, column: column)
    let width = remember(file: file, line: line, column: column &+ 33) { Ref(CGFloat(1)) }
    let on = cb.isFocused, base = on ? Color(0, 0, 0) : TV.label(dark, enabled: enabled), second = base.copy(alpha: base.alpha * 0.6)
    // The tint of an iPhone's row action is the text color here; red stays.
    let ink = titleColor == nil || titleColor == currentTint ? base : titleColor!
    var m = modifier.layoutId(ListRowInfo(fullBleed: true, hidesSeparator: true)).fillMaxWidth()
        .tvPlatter(f, dark: dark, rest: nil, focused: TV.rowPlatter)
    if onClick != nil, enabled { m = m.clickable(cb, role: role) }
    let isButton = onClick != nil
    Box(m.semantics(mergeDescendants: true) {
            if selected { $0.selected = true }
            if isButton, !enabled { $0.disabled(); if let role { $0.role = role } }
        }.onSizeChanged { width.value = $0.width }.heightIn(min: TV.height)
            .padding(horizontal: TV.rowPadding, vertical: 10), contentAlignment: .center) {
        Row(Modifier.fillMaxWidth().tvContent(f, width: width), spacing: 20, verticalAlignment: .center) {
            if let systemImage { Icon(systemName: systemImage, contentDescription: nil, pointSize: typography.body.size, tint: on ? ink : iconColor ?? ink) }
            Column(Modifier.weight(1), spacing: 2) {
                CompositionLocalProvider(LocalContentColor.provides(ink)) {
                    if let content { content() }
                    if let title { Text(title, style: typography.body, color: ink) }
                    if let subtitle { Text(subtitle, style: typography.caption1, color: second) }
                }
            }
            if let value { Text(value, style: typography.body, color: second, maxLines: 1) }
            if let trailing { CompositionLocalProvider(LocalContentColor.provides(second), content: trailing) }
            if showsChevron { Icon(systemName: "chevron.forward", contentDescription: nil, pointSize: 21, weight: .semibold, tint: second) }
        }
    }
}

// MARK: Text field

/// Shows the text; select opens the TV's keyboard, which takes the whole screen.
func TVField(_ placeholder: String, text: Binding<String>, secure: Bool, systemImage: String?, modifier: Modifier, enabled: Bool,
             keyboardOptions: KeyboardOptions, keyboardActions: KeyboardActions, file: StaticString, line: UInt, column: UInt) {
    let dark = LocalColorScheme.current.isDark, typography = LocalTypography.current, value = text.wrappedValue, host = LocalView.current
    let press = rememberCallback(file: file, line: line, column: column) { [weak host] in
        guard let host else { return }
        TVKeyboard.open(in: host, text: text.wrappedValue, placeholder: placeholder, secure: secure, options: keyboardOptions) { typed, returned in
            if typed != text.wrappedValue { text.wrappedValue = typed }
            if returned { keyboardActions.handler(for: keyboardOptions.imeAction == .unspecified || keyboardOptions.imeAction == .default ? .done : keyboardOptions.imeAction)?() }
        }
    }
    let f = rememberTVFocus(press, file: file, line: line, column: column), on = press.isFocused
    let width = remember(file: file, line: line, column: column &+ 33) { Ref(CGFloat(1)) }
    let ink = on ? Color(0, 0, 0) : TV.label(dark, enabled: enabled), prompt = ink.copy(alpha: on ? 0.5 : dark ? 0.3 : 0.4)
    var m = modifier.fillMaxWidth().semantics(mergeDescendants: true) {
            $0.editableText = secure ? String(repeating: "\u{2022}", count: value.count) : value
            $0.contentDescription = placeholder
            if secure { $0.password() }
            if !enabled { $0.disabled() }
        }
        .tvPlatter(f, dark: dark, rest: dark ? Color(0, 0, 0, 0.5) : Color(1, 1, 1, 0.5), focused: Color(1, 1, 1, dark ? 0.9 : 1))
    if enabled { m = m.clickable(press) }
    Box(m.onSizeChanged { width.value = $0.width }.height(TV.fieldHeight).padding(horizontal: TV.sidePadding), contentAlignment: .center) {
        Row(Modifier.fillMaxWidth().tvContent(f, width: width), spacing: 16, verticalAlignment: .center) {
            if let systemImage { Icon(systemName: systemImage, contentDescription: nil, pointSize: typography.body.size, tint: prompt) }
            if value.isEmpty { Text(placeholder, style: typography.body, color: prompt, maxLines: 1) }
            else { Text(secure ? String(repeating: "\u{2022}", count: value.count) : value, style: typography.headline, color: ink, overflow: .ellipsis, maxLines: 1) }
        }
    }
}

/// UIKit's hidden text field behind the TV's full-screen keyboard.
final class TVKeyboard: NSObject, UITextFieldDelegate {
    private final class Field: UITextField { override var canBecomeFocused: Bool { false } }
    private static var current: TVKeyboard?
    private let field = Field(), done: (String, Bool) -> Void
    private var returned = false
    private weak var view: ComposeView?
    private weak var target: FocusTargetNode?

    static func open(in host: UIView, text: String, placeholder: String, secure: Bool, options: KeyboardOptions, done: @escaping (String, Bool) -> Void) {
        current?.field.resignFirstResponder()
        let k = TVKeyboard(done: done), f = k.field
        k.view = host as? ComposeView
        k.target = k.view?.focusOwner.focused
        f.text = text; f.placeholder = placeholder; f.isSecureTextEntry = secure; f.delegate = k
        f.keyboardType = options.keyboardType.ui; f.returnKeyType = options.imeAction.returnKey; f.textContentType = options.textContentType
        f.autocapitalizationType = options.capitalization.ui
        f.autocorrectionType = options.autoCorrectEnabled.map { $0 ? .yes : .no } ?? .default
        f.alpha = 0; f.isAccessibilityElement = false
        host.addSubview(f)
        current = k
        f.becomeFirstResponder()
    }
    private init(done: @escaping (String, Bool) -> Void) { self.done = done }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool { returned = true; textField.resignFirstResponder(); return true }
    func textFieldDidEndEditing(_ textField: UITextField) {
        done(textField.text ?? "", returned)
        // The keyboard took the focus; it goes back to the field.
        DispatchQueue.main.async { [self] in
            field.removeFromSuperview()
            if Self.current === self { Self.current = nil }
            if let target, view?.focusOwner.focused == nil { target.requestFocus() }
            view?.setNeedsFocusUpdate(); view?.updateFocusIfNeeded()
        }
    }
}

// MARK: Alert

/// Inside a card a button that destroys is tinted red.
let LocalTVCard = staticCompositionLocalOf { false }

/// A glass card 500 wide, the buttons below each other, the one that cancels last.
func TVAlert(_ title: String, isPresented b: Binding<Bool>, message: String?, actions: [AlertAction], fields: [AlertTextField] = [], file: StaticString, line: UInt, column: UInt) {
    let presence = rememberPresence(b.wrappedValue, enter: .tween(durationMillis: 250, easing: EaseOut), exit: .tween(durationMillis: 200, easing: EaseInOut),
                                    file: file, line: line, column: column)
    guard presence.isComposed else { return }
    let dark = LocalColorScheme.current.isDark, typography = LocalTypography.current
    let ordered = actions.filter { $0.role != .cancel } + actions.filter { $0.role == .cancel }
    // Once: the buttons keep the focus while the card fades out.
    func choose(_ a: AlertAction) { guard b.wrappedValue else { return }; b.wrappedValue = false; a.action() }
    // Menu cancels, also where there is no button for it.
    FullWindowOverlay(onDismissRequest: { if let c = actions.first(where: { $0.role == .cancel }) { choose(c) } else { b.wrappedValue = false } },
                      file: file, line: line, column: column) {
        Box(Modifier.fillMaxSize().drawBehind { s in s.drawRect(Color(0, 0, 0, Float((dark ? 0.6 : 0.45) * presence.value))) }, contentAlignment: .center) {
            Column(Modifier.width(500).graphicsLayer {
                        $0.alpha = CGFloat(presence.value)
                        if !CupertinoMotion.reduceMotion { $0.scaleX = CGFloat(0.94 + 0.06 * presence.value); $0.scaleY = $0.scaleX }
                    }
                    .tvCard(64, dark: dark).semantics { $0.paneTitle = title }.padding(start: 30, top: 46, end: 30, bottom: 30),
                   horizontalAlignment: .center) {
                CompositionLocalProvider(LocalListContext.provides(nil), LocalTVCard.provides(true)) {
                    if !title.isEmpty { Text(title, modifier: Modifier.semantics { $0.heading() }, style: typography.callout, fontWeight: .bold, color: TV.ink(dark), textAlign: .center) }
                    if let message { Text(message, modifier: .padding(top: 15), style: typography.caption1, color: TV.ink(dark, dark ? 0.6 : 0.9), textAlign: .center) }
                    Column(Modifier.fillMaxWidth().padding(top: 36), spacing: 16) {
                        for (i, f) in fields.enumerated() {
                            key(1000 + i) {
                                TVField(f.placeholder, text: f.text, secure: f.isSecure, systemImage: nil, modifier: .empty, enabled: true, keyboardOptions: f.options(isLast: i == fields.count - 1),
                                        keyboardActions: .Default, file: file, line: line, column: column)
                            }
                        }
                        for (i, a) in ordered.enumerated() {
                            key(i) { Button(a.title, modifier: .fillMaxWidth(), role: a.role) { choose(a) } }
                        }
                    }
                }
            }
        }
    }
}

// MARK: Tabs

/// The tabs are a glass capsule at the top. Moving the focus over them changes the page; Menu goes back up to them.
func TVTabFrame(entries: [TabRegistry.Entry], selection: Binding<Int>, ground: Color, modifier: Modifier, file: StaticString, line: UInt, column: UInt, content: @escaping () -> Void) {
    let dark = LocalColorScheme.current.isDark, selected = selection.wrappedValue, typography = LocalTypography.current
    var calls: [Callback] = []
    for i in entries.indices { key(i) { calls.append(rememberCallback(file: file, line: line, column: column) { selection.wrappedValue = i }) } }
    let focused = calls.firstIndex { $0.isFocused }
    let scroll = remember(file: file, line: line, column: column) { TVBarScroll(top: 155) }
    LaunchedEffect(focused, file: file, line: line, column: column) { _ in
        if focused != nil { scroll.reset() }
        if let focused, focused != selection.wrappedValue { selection.wrappedValue = focused }
    }
    // Also when code changes the tab, the bar comes back into view.
    LaunchedEffect(selected, file: file, line: line, column: column &+ 1) { _ in scroll.reset() }
    let row = remember(file: file, line: line, column: column) { NodeAnchor() }, bar = remember(file: file, line: line, column: column) { FocusRequester() }
    // Coming from the page, the whole width of the screen leads to the chosen tab.
    SideEffect { for c in calls { c.remoteArea = focused == nil ? row : nil } }
    BackHandler(enabled: focused == nil, file: file, line: line, column: column) { bar.requestFocus() }
    Box(modifier.fillMaxSize().background(ground)) {
        Box(Modifier.fillMaxSize().padding(top: 155).consumeWindowInsets(WindowInsets.systemBars.only(.top)).nestedScroll(scroll)) {
            CompositionLocalProvider(LocalStatusBarCleared.provides(true), LocalSheetBarInset.provides(0), content: content)
        }
        Box(Modifier.fillMaxWidth().zIndex(2).padding(top: 46).height(67).then(NodeAnchor.Element(anchor: row)).graphicsLayer { $0.translationY = scroll.y.value }, contentAlignment: .center) {
            Row(Modifier.empty.glassEffect(.regular, in: .rounded(percent: 50)).padding(4)
                    .semantics { $0.collectionInfo = CollectionInfo(rowCount: 1, columnCount: entries.count) }, verticalAlignment: .center) {
                for (i, e) in entries.enumerated() {
                    key(i) {
                        let on = i == selected, here = calls[i].isFocused, f = rememberTVFocus(calls[i], file: file, line: line, column: column)
                        let ink = here ? Color(0, 0, 0) : TV.ink(dark)
                        let m = Modifier.fillMaxHeight().then(on ? Modifier.focusRequester(bar) : .empty)
                            .drawBehind { s in
                                let r = CGRect(origin: .zero, size: s.size)
                                if here { s.drawTVPlatter(r, shown: f.grow.value, dark: false) } else if on { s.drawCapsule(TV.ink(dark, 0.2), topLeft: r.origin, size: r.size) }
                            }
                        Box((focused != nil || on ? m.clickable(calls[i], role: .tab) : m).semantics { $0.role = .tab; $0.selected = on }
                                .padding(horizontal: 34), contentAlignment: .center) {
                            Row(spacing: 10, verticalAlignment: .center) {
                                Icon(systemName: e.systemImage, contentDescription: nil, pointSize: typography.caption1.size, weight: .semibold, tint: ink)
                                Text(e.title, style: typography.caption1, fontWeight: .semiBold, color: ink, maxLines: 1)
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: Menu, picker, context menu

enum TVMenuLook {
    static let width: CGFloat = 450, inset: CGFloat = 22, radius: CGFloat = 55, gap: CGFloat = 12, divider: CGFloat = 30
    /// Where the glass opens: under its button, above it where there is no room, inside the screen's safe area.
    static func origin(_ button: CGRect, size: CGSize, window: CGSize, rtl: Bool = false) -> CGPoint {
        let below = button.maxY + gap, above = button.minY - gap - size.height
        let y = below + size.height <= window.height - 40 ? below : above >= 40 ? above : max(40, window.height - 40 - size.height)
        return CGPoint(x: max(40, min(rtl ? button.maxX - size.width : button.minX, window.width - 40 - size.width)), y: y)
    }
}

/// `button` gets what opens the menu.
func TVMenuButton(items: [MenuItem], file: StaticString, line: UInt, column: UInt, button: @escaping (@escaping () -> Void) -> Void) {
    let open = remember(file: file, line: line, column: column) { mutableStateOf(false) }, anchor = remember(file: file, line: line, column: column) { NodeAnchor() }
    Box(Modifier.empty.then(NodeAnchor.Element(anchor: anchor))) {
        button { open.value = true }
        TVMenu(items: items, isPresented: open.binding, anchor: anchor, file: file, line: line, column: column)
    }
}

/// Holding select opens the menu.
func TVContextMenu(items: [MenuItem], modifier: Modifier, file: StaticString, line: UInt, column: UInt, content: @escaping () -> Void) {
    let open = remember(file: file, line: line, column: column) { mutableStateOf(false) }, anchor = remember(file: file, line: line, column: column) { NodeAnchor() }
    Box(modifier.then(NodeAnchor.Element(anchor: anchor)).semantics { s in s.onLongClick(label: "Show menu") { open.value = true; return true } }) {
        content()
        TVMenu(items: items, isPresented: open.binding, anchor: anchor, file: file, line: line, column: column)
    }
}

/// A row with the value in a list, else a button with the value; `inline`: a row per option.
func TVPicker(_ title: String, options: [String], selected: Int?, inline: Bool, modifier: Modifier, enabled: Bool, file: StaticString, line: UInt, column: UInt,
              choose: @escaping (Int) -> Void) {
    if inline {
        let section = LocalListContext.current?.inSection == true
        let rows = {
            for (i, o) in options.enumerated() {
                key(i) {
                    ListRow(title: o, modifier: Modifier.semantics { $0.selected = i == selected }, enabled: enabled, file: file, line: line, column: column,
                            onClick: { choose(i) }, trailing: { if i == selected { Icon(systemName: "checkmark", contentDescription: nil, pointSize: 25, weight: .semibold, tint: LocalContentColor.current) } })
                }
            }
        }
        if section { rows() } else { Column(modifier.fillMaxWidth(), spacing: TV.rowGap, content: rows) }
        return
    }
    let items = options.enumerated().map { i, o in MenuItem(o, isChecked: i == selected) { choose(i) } }, value = selected.map { options[$0] } ?? ""
    TVMenuButton(items: items, file: file, line: line, column: column) { open in
        if LocalListContext.current?.inSection == true {
            ListRow(title: title, value: value, modifier: modifier, enabled: enabled, file: file, line: line, column: column, onClick: open)
        } else {
            Button(value, modifier: modifier.semantics { $0.contentDescription = title; $0.stateDescription = value }, enabled: enabled, file: file, line: line, column: column, onClick: open)
        }
    }
}

func TVMenu(items: [MenuItem], isPresented b: Binding<Bool>, anchor: NodeAnchor, file: StaticString, line: UInt, column: UInt) {
    let presence = rememberPresence(b.wrappedValue, enter: .tween(durationMillis: 200, easing: EaseOut), exit: .tween(durationMillis: 150, easing: EaseInOut),
                                    file: file, line: line, column: column)
    let spot = remember(file: file, line: line, column: column) { Ref(CGRect?.none) }
    guard presence.isComposed else { spot.value = nil; return }
    let dark = LocalColorScheme.current.isDark, scroll = rememberScrollState(file: file, line: line, column: column)
    let rtl = LocalLayoutDirection.current == .rtl
    // Only a menu taller than the screen scrolls: a scroll container cuts off the shadow of what has the focus.
    let rows = items.reduce(CGFloat(0)) { $0 + ($1.isDivider ? TVMenuLook.divider : TV.height) }, tall = rows + 2 * TVMenuLook.inset > LocalConfiguration.current.screenHeightDp - 80
    // Items between two dividers line up: with an icon or a check mark in one, all leave the room for it.
    var groups: [Bool] = [], from = 0
    for (i, item) in items.enumerated() where item.isDivider || i == items.count - 1 {
        let marked = items[from...i].contains { $0.isChecked || $0.systemImage != nil }
        groups += Array(repeating: marked, count: i - from + 1)
        from = i + 1
    }
    FullWindowOverlay(onDismissRequest: { b.wrappedValue = false }, file: file, line: line, column: column) {
        Box(Modifier.fillMaxSize().layout { m, c in
            let p = m.measure(Constraints(minW: 0, maxW: c.maxW, minH: 0, maxH: max(0, c.maxH - 80)))
            // It stays where it opened while the page behind it changes.
            if spot.value == nil { spot.value = anchor.frame }
            let at = TVMenuLook.origin(spot.value ?? .zero, size: CGSize(width: p.width, height: p.height), window: CGSize(width: c.maxW, height: c.maxH), rtl: rtl)
            return SwiftMultiplatform.layout(c.maxW, c.maxH) { _ in p.place(x: at.x, y: at.y) }
        }) {
            Column(Modifier.width(TVMenuLook.width).graphicsLayer {
                        $0.alpha = CGFloat(presence.value)
                        $0.transformOrigin = TransformOrigin(rtl ? 0.8 : 0.2, 0)
                        if !CupertinoMotion.reduceMotion { $0.scaleX = 0.9 + 0.1 * CGFloat(presence.value); $0.scaleY = $0.scaleX }
                    }
                    .tvCard(TVMenuLook.radius, dark: dark).semantics { $0.paneTitle = "Menu" }
                    .then(tall ? Modifier.verticalScroll(scroll) : .empty).padding(TVMenuLook.inset)) {
                CompositionLocalProvider(LocalListContext.provides(nil)) {
                    for (i, item) in items.enumerated() {
                        key(i) {
                            if item.isDivider {
                                Box(Modifier.fillMaxWidth().height(TVMenuLook.divider).padding(start: 14, end: 12), contentAlignment: .center) {
                                    Box(Modifier.fillMaxWidth().height(1).background(TV.ink(dark, 0.2))) {}
                                }
                            } else {
                                TVMenuRow(item, marked: groups[i], file: file, line: line, column: column) { guard b.wrappedValue else { return }; b.wrappedValue = false; item.action() }
                            }
                        }
                    }
                }
            }
        }
    }
}

private func TVMenuRow(_ item: MenuItem, marked: Bool, file: StaticString, line: UInt, column: UInt, choose: @escaping () -> Void) {
    let colors = LocalColorScheme.current, dark = colors.isDark, style = LocalTypography.current.caption1, destroys = item.role == .destructive
    let press = rememberCallback(file: file, line: line, column: column, choose), f = rememberTVFocus(press, file: file, line: line, column: column), on = press.isFocused
    let width = remember(file: file, line: line, column: column &+ 33) { Ref(CGFloat(1)) }
    let ink = on ? (destroys ? Color(1, 1, 1) : Color(0, 0, 0)) : destroys ? colors.red : TV.label(dark, enabled: !item.isDisabled)
    var m = Modifier.fillMaxWidth().semantics(mergeDescendants: true) { if item.isChecked { $0.selected = true }; if item.isDisabled { $0.disabled() } }
        .tvPlatter(f, dark: dark, rest: nil, focused: destroys ? colors.red : Color(1, 1, 1))
    if !item.isDisabled { m = m.clickable(press, role: .button) }
    Box(m.onSizeChanged { width.value = $0.width }.heightIn(min: TV.height).padding(horizontal: 14), contentAlignment: .center) {
        Row(Modifier.fillMaxWidth().tvContent(f, width: width), verticalAlignment: .center) {
            if marked {
                Box(Modifier.width(48), contentAlignment: .centerStart) {
                    if let symbol = item.isChecked ? "checkmark" : item.systemImage {
                        Icon(systemName: symbol, contentDescription: nil, modifier: .padding(start: 4), pointSize: style.size, weight: .medium, tint: ink)
                    }
                }
            }
            Text(item.title, style: style, color: ink, overflow: .ellipsis, maxLines: 1)
        }
    }
}

// MARK: Sheet

/// A glass card in the middle, as large as its content up to the screen's safe area. Menu closes it.
func TVSheet(isPresented b: Binding<Bool>, dismissDisabled: Bool, onDismiss: (() -> Void)?, file: StaticString, line: UInt, column: UInt, content: @escaping () -> Void) {
    let presence = rememberPresence(b.wrappedValue, enter: .tween(durationMillis: 250, easing: EaseOut), exit: .tween(durationMillis: 200, easing: EaseInOut),
                                    file: file, line: line, column: column)
    let latest = rememberUpdatedState(onDismiss, file: file, line: line, column: column), shown = remember(file: file, line: line, column: column) { Ref(false) }
    let isUp = presence.isComposed
    SideEffect {
        if shown.value, !isUp { latest.value?() }
        shown.value = isUp
    }
    guard isUp else { return }
    let dark = LocalColorScheme.current.isDark
    FullWindowOverlay(onDismissRequest: { if !dismissDisabled { b.wrappedValue = false } }, file: file, line: line, column: column) {
        Box(Modifier.fillMaxSize().drawBehind { s in s.drawRect(Color(0, 0, 0, Float((dark ? 0.6 : 0.45) * presence.value))) }.padding(horizontal: 80, vertical: 60), contentAlignment: .center) {
            Box(Modifier.graphicsLayer {
                        $0.alpha = CGFloat(presence.value)
                        if !CupertinoMotion.reduceMotion { $0.scaleX = 0.94 + 0.06 * CGFloat(presence.value); $0.scaleY = $0.scaleX }
                    }
                    .tvCard(64, dark: dark).semantics { $0.paneTitle = "Sheet" }.padding(40)) {
                CompositionLocalProvider(LocalListContext.provides(nil), LocalTVCard.provides(true), LocalStatusBarCleared.provides(true), LocalSheetBarInset.provides(0),
                                         LocalDismiss.provides(rememberDismissAction { b.wrappedValue = false }), content: content)
            }
        }
    }
}
#endif
