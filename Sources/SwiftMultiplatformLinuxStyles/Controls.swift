/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: the controls. What they do (click, toggle, choose, focus, keys, what a screen reader hears) is
// foundation's and the same for every desktop; only shapes, colours and sizes follow the look.
#if os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

public enum LinuxButtonKind { case normal, suggested, destructive, flat }

/// Text in the look's colour and size.
@Composable
public func LinuxLabel(_ text: String, modifier: Modifier = .empty, dim: Bool = false, heading: Bool = false, color: Color? = nil) {
    let l = LocalLinuxLook.current
    Text(text, modifier: heading ? modifier.semantics { $0.heading() } : modifier, size: l.font, fontWeight: heading ? .bold : .regular,
         color: color ?? (dim ? l.dimText : l.text), fontFamily: l.family)
}

/// What every control that can be pressed shares: hover and press darken it, the keyboard's focus rings it.
struct LinuxInteraction {
    let source: MutableInteractionSource, hovered: Bool, pressed: Bool, focused: Bool, click: ClickFocus
}
/// The focus a click gives, as on every Linux desktop: the keys go on from what was clicked. The ring waits for the first key.
final class ClickFocus {
    let requester = FocusRequester()
    let byMouse = mutableStateOf(false)
}
@Composable
func rememberLinuxInteraction() -> LinuxInteraction {
    let source = remember { MutableInteractionSource() }, click = remember { ClickFocus() }
    return LinuxInteraction(source: source, hovered: source.collectIsHoveredAsState().value, pressed: source.collectIsPressedAsState().value,
                            focused: source.collectIsFocusedAsState().value && !click.byMouse.value, click: click)
}
extension LinuxLook {
    func state(_ i: LinuxInteraction) -> Color {
        let ink = dark ? Color(0xffffffff) : Color(0xff000000)
        return ink.copy(alpha: Float(i.pressed ? 0.14 : i.hovered ? 0.06 : 0))
    }
    var focusColor: Color { accent.copy(alpha: style == .adwaita ? 0.5 : 1) }
    /// A button's corner is never more than half its height.
    var pill: Shape { .rounded(min(buttonRadius, controlHeight / 2)) }
}
extension LinuxLook {
    var family: FontFamily? { fontFamily.map { FontFamily(Font($0)) } }
    var fieldStyle: TextStyle { TextStyle(color: text, fontSize: Double(font).sp, fontFamily: family) }
}
extension Modifier {
    /// Goes before what makes the control clickable or focusable.
    __consuming func focusOnClick(_ i: LinuxInteraction) -> Modifier { focusRequester(i.click.requester).noticeMouse(i.click, focus: true) }
    /// Tells the mouse's focus from the keyboard's; with `focus` a press of the mouse gives it.
    __consuming func noticeMouse(_ c: ClickFocus, focus: Bool) -> Modifier {
        onFocusChanged { if !$0.hasFocus { c.byMouse.value = false } }
            .onPreviewKeyEvent { e in
                if e.type == .keyDown { c.byMouse.value = false }
                return false
            }
            .pointerInput(ObjectIdentifier(c)) { scope in
                try await scope.awaitPointerEventScope { events in
                    while true {
                        // On the way down: a control inside this one has the last word.
                        let e = try await events.awaitPointerEvent(.initial)
                        if e.type == .press, e.changes.first?.type == .mouse, !focus || c.requester.requestFocus() { c.byMouse.value = true }
                    }
                }
            }
    }
    /// Each notch of the wheel over this element is one step: 1 for a notch away from the user, -1 toward.
    __consuming func wheelSteps(_ key: AnyHashable, _ step: @escaping (Int) -> Void) -> Modifier {
        pointerInput(key) { scope in
            var sum: CGFloat = 0
            try await scope.awaitPointerEventScope { events in
                while true {
                    let e = try await events.awaitPointerEvent()
                    guard e.type == .scroll, let change = e.changes.first, change.scrollDelta.y != 0 else { continue }
                    sum += change.scrollDelta.y
                    change.consume()
                    while abs(sum) >= 1 { step(sum < 0 ? 1 : -1); sum -= sum < 0 ? -1 : 1 }
                }
            }
        }
    }
    __consuming func ring(_ l: LinuxLook, _ on: Bool, _ shape: Shape) -> Modifier { on ? border(2, l.focusColor, shape: shape) : self }
}

@Composable
public func LinuxButton(_ text: String, kind: LinuxButtonKind = .normal, enabled: Bool = true, modifier: Modifier = .empty, onClick: @escaping () -> Void) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction()
    // Breeze's default button is a button with a fifth of the accent in it and more of it in the outline (breezehelper.cpp, renderButtonFrame).
    let tinted = kind == .suggested && l.style == .breeze
    let fill: Color = tinted ? lerp(l.button, l.accent, 0.2) : kind == .suggested ? l.accent : kind == .destructive ? l.destructive : kind == .flat ? Color.transparent : l.button
    let ink: Color = kind == .suggested && !tinted ? l.onAccent : kind == .destructive ? l.onDestructive : l.text
    var m = modifier.alpha(enabled ? 1 : 0.5).heightIn(min: l.controlHeight).widthIn(min: l.style == .breeze ? 80 : 64).clip(l.pill).background(fill).background(l.state(i))
    // Breeze outlines its buttons and takes the accent for the outline under the pointer.
    if l.border > 0 && kind != .flat { m = m.border(l.border, i.hovered || i.pressed ? l.accent : tinted ? lerp(l.accent, lerp(l.button, l.text, 0.25), 0.5) : l.buttonBorder, shape: l.pill) }
    Box(m.ring(l, i.focused, l.pill).focusOnClick(i).hoverable(i.source).clickable(interactionSource: i.source, indication: nil, enabled: enabled, role: .button, onClick: onClick)
        .padding(horizontal: l.controlPadding, vertical: 4), contentAlignment: .center) {
        LinuxLabel(text, heading: l.style == .adwaita, color: ink)
    }
}

/// A button that shows only what is drawn in it, with a name for screen readers.
@Composable
public func LinuxIconButton(_ label: String, size: CGFloat? = nil, modifier: Modifier = .empty, enabled: Bool = true, draw: @escaping (DrawScope) -> Void, onClick: @escaping () -> Void) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction(), side = size ?? l.controlHeight
    Box(modifier.size(side, side).alpha(enabled ? 1 : 0.4).clip(l.pill).background(l.state(i)).ring(l, i.focused, l.pill).focusOnClick(i).hoverable(i.source)
        .clickable(interactionSource: i.source, indication: nil, enabled: enabled, role: .button, onClick: onClick).semantics { $0.contentDescription = label }, contentAlignment: .center) {
        Canvas(Modifier.empty.size(16, 16), onDraw: draw)
    }
}

@Composable
public func LinuxSwitch(_ checked: Bool, enabled: Bool = true, modifier: Modifier = .empty, onChange: @escaping (Bool) -> Void) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction()
    let (width, height, inset): (CGFloat, CGFloat, CGFloat) = l.style == .adwaita ? (46, 26, 3) : l.style == .breeze ? (36, 18, 0) : l.style == .cosmic ? (48, 24, 2) : (46, 22, 2)
    let knob = height - 2 * inset, x = animateFloatAsState(checked ? Float(width - knob - inset) : Float(inset), animationSpec: .tween(durationMillis: l.animationMillis))
    let shape = Shape.rounded(height / 2)
    var m = modifier.size(width, height).alpha(enabled ? 1 : 0.5).clip(shape).background(checked ? l.accent : l.trough).background(l.state(i))
    if l.style == .breeze { m = m.border(1, checked ? l.accent : l.fieldBorder, shape: shape) }
    Box(m.ring(l, i.focused, shape).focusOnClick(i).hoverable(i.source)
        .toggleable(value: checked, interactionSource: i.source, indication: nil, enabled: enabled, role: .switch) { onChange($0) }) {
        if l.style == .mintY {
            // A check mark when on and a cross when off, on the side the knob has left.
            Canvas(Modifier.empty.offset(x: checked ? 6 : width - 15, y: 6).size(10, 10)) { d in
                if checked { d.drawCheck(l.onAccent) } else { d.drawCross(l.dimText) }
            }
        }
        Box(Modifier.empty.offset(x: CGFloat(x), y: inset).size(knob, knob).clip(.circle).background(l.style == .breeze ? l.button : Color(0xffffffff))
            .border(l.style == .breeze ? 1 : 0, checked ? l.accent : l.fieldBorder, shape: .circle))
    }
}

@Composable
public func LinuxCheckbox(_ checked: Bool, _ text: String, enabled: Bool = true, modifier: Modifier = .empty, onChange: @escaping (Bool) -> Void) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction(), shape = Shape.rounded(l.checkRadius)
    Row(modifier.alpha(enabled ? 1 : 0.5).heightIn(min: l.controlHeight).focusOnClick(i).hoverable(i.source)
        .toggleable(value: checked, interactionSource: i.source, indication: nil, enabled: enabled, role: .checkbox) { onChange($0) },
        spacing: 8, verticalAlignment: .center) {
        Box(Modifier.empty.size(l.checkSize, l.checkSize).clip(shape).background(checked ? l.accent : l.field).background(l.state(i))
            .border(checked ? 0 : 1, l.style == .adwaita ? l.dimText : l.fieldBorder, shape: shape).ring(l, i.focused, shape), contentAlignment: .center) {
            if checked { Canvas(Modifier.empty.size(12, 12)) { $0.drawCheck(l.onAccent) } }
        }
        if !text.isEmpty { LinuxLabel(text) }
    }
}

/// One of several; put them in a column with Modifier.selectableGroup().
@Composable
public func LinuxRadio(_ selected: Bool, _ text: String, enabled: Bool = true, modifier: Modifier = .empty, onClick: @escaping () -> Void) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction()
    Row(modifier.alpha(enabled ? 1 : 0.5).heightIn(min: l.controlHeight).focusOnClick(i).hoverable(i.source)
        .selectable(selected: selected, interactionSource: i.source, indication: nil, enabled: enabled, role: .radioButton, onClick: onClick),
        spacing: 8, verticalAlignment: .center) {
        Box(Modifier.empty.size(l.checkSize, l.checkSize).clip(.circle).background(selected ? l.accent : l.field).background(l.state(i))
            .border(selected ? 0 : 1, l.style == .adwaita ? l.dimText : l.fieldBorder, shape: .circle).ring(l, i.focused, .circle), contentAlignment: .center) {
            if selected { Box(Modifier.empty.size(l.checkSize * 0.4, l.checkSize * 0.4).clip(.circle).background(l.onAccent)) }
        }
        LinuxLabel(text)
    }
}

/// The value after a key, or nil for a key a slider or number field leaves alone.
func stepped(_ value: Double, _ key: Key, _ range: ClosedRange<Double>, step: Double, page: Double) -> Double? {
    let next: Double
    if key == .DirectionRight || key == .DirectionUp { next = value + step }
    else if key == .DirectionLeft || key == .DirectionDown { next = value - step }
    else if key == .PageUp { next = value + page }
    else if key == .PageDown { next = value - page }
    else if key == .MoveHome { next = range.lowerBound }
    else if key == .MoveEnd { next = range.upperBound }
    else { return nil }
    return min(max(next, range.lowerBound), range.upperBound)
}

@Composable
public func LinuxSlider(_ value: Double, in range: ClosedRange<Double> = 0...1, label: String, ticks: Int = 0, modifier: Modifier = .empty, onChange: @escaping (Double) -> Void) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction()
    let width = remember { mutableStateOf(Float(0)) }
    let track: CGFloat = l.style == .cosmic ? 4 : l.style == .mintY ? 5 : 6
    let thumb = l.style == .adwaita ? CGSize(width: 24, height: 18) : l.style == .breeze ? CGSize(width: 18, height: 18) : l.style == .cosmic ? CGSize(width: 26, height: 26) : CGSize(width: 15, height: 15)
    let span = range.upperBound - range.lowerBound, at = span > 0 ? min(max((value - range.lowerBound) / span, 0), 1) : 0
    // Right to left the track, the thumb and the Left and Right keys are mirrored.
    let rtl = LocalLayoutDirection.current == .rtl
    let set: (CGFloat) -> Void = { x in
        let w = CGFloat(width.value) - thumb.width
        if w > 0 { let f = Double(min(max((x - thumb.width / 2) / w, 0), 1)); onChange(range.lowerBound + span * (rtl ? 1 - f : f)) }
    }
    // The gesture blocks live on from one composition to the next: they call the newest callback.
    let latest = rememberUpdatedState(set)
    Box(modifier.fillMaxWidth().height(max(thumb.height, l.controlHeight)).onSizeChanged { width.value = Float($0.width) }
        .onKeyEvent { e in
            let key = !rtl ? e.key : e.key == .DirectionLeft ? Key.DirectionRight : e.key == .DirectionRight ? .DirectionLeft : e.key
            guard e.type == .keyDown, let next = stepped(value, key, range, step: span / 100, page: span / 10) else { return false }
            onChange(next)
            return true
        }
        .focusOnClick(i).hoverable(i.source).focusable(true, interactionSource: i.source)
        .pointerInput(range.lowerBound, range.upperBound) { scope in try await scope.detectTapGestures(onTap: { latest.value($0.x) }) }
        .pointerInput(range.lowerBound, range.upperBound, 1) { scope in
            try await scope.detectHorizontalDragGestures(onDragStart: { latest.value($0.x) }, onHorizontalDrag: { change, _ in latest.value(change.position.x) })
        }
        .semantics {
            $0.contentDescription = label
            $0.progressBarRangeInfo = ProgressBarRangeInfo(Float(value), Float(range.lowerBound)...Float(range.upperBound))
            $0.setProgress { onChange(Double($0)); return true }
        }, contentAlignment: .centerStart) {
        let x = max(0, CGFloat(width.value) - thumb.width) * CGFloat(at)
        // Tick marks under the track, `ticks` spaces between them.
        if ticks > 0 {
            Canvas(Modifier.empty.fillMaxWidth().height(max(thumb.height, l.controlHeight))) { d in
                for n in 0...ticks {
                    let along = thumb.width / 2 + (d.size.width - thumb.width) * CGFloat(n) / CGFloat(ticks), at = rtl ? d.size.width - along : along
                    d.drawLine(l.trough, start: CGPoint(x: at, y: d.size.height / 2 + thumb.height / 2), end: CGPoint(x: at, y: d.size.height / 2 + thumb.height / 2 + 5), strokeWidth: 1)
                }
            }
        }
        Box(Modifier.empty.fillMaxWidth().height(track).clip(.rounded(track / 2)).background(l.trough))
        Box(Modifier.empty.size(x + thumb.width / 2, track).clip(.rounded(track / 2)).background(l.accent))
        Box(Modifier.empty.offset(x: x).size(thumb.width, thumb.height).clip(.rounded(thumb.height / 2))
            .background(l.style == .cosmic ? l.accent : l.style == .breeze ? l.button : Color(0xffffffff))
            .border(1, i.focused || i.pressed ? l.accent : l.style == .adwaita ? l.text.copy(alpha: 0.25) : l.fieldBorder, shape: .rounded(thumb.height / 2))
            .ring(l, i.focused, .rounded(thumb.height / 2)))
    }
}

/// A one line field. `leading` draws a sign at its start.
@Composable
public func LinuxTextField(_ state: TextFieldState, placeholder: String = "", modifier: Modifier = .empty, leading: ((DrawScope) -> Void)? = nil,
                           trailing: (() -> Void)? = nil, keyboardType: KeyboardType = .text, onSubmit: (() -> Void)? = nil) {
    let l = LocalLinuxLook.current, focused = remember { mutableStateOf(false) }, shape = Shape.rounded(min(l.fieldRadius, l.controlHeight / 2))
    var m = modifier.heightIn(min: l.controlHeight).clip(shape).background(l.field)
    m = focused.value ? m.border(2, l.focusColor, shape: shape) : m.border(l.border, l.fieldBorder, shape: shape)
    Row(m.padding(start: 9, end: trailing == nil ? 9 : 2), spacing: 6, verticalAlignment: .center) {
        if let leading { Canvas(Modifier.empty.size(16, 16), onDraw: leading) }
        Box(Modifier.empty.weight(1), contentAlignment: .centerStart) {
            if state.text.isEmpty { LinuxLabel(placeholder, dim: true) }
            BasicTextField(state: state, modifier: Modifier.empty.fillMaxWidth().onFocusChanged { focused.value = $0.isFocused }
                               .onKeyEvent { e in
                                   guard e.key == .Enter, let onSubmit else { return false }
                                   if e.type == .keyDown { onSubmit() }
                                   return true
                               },
                           textStyle: l.fieldStyle, keyboardOptions: KeyboardOptions(keyboardType: keyboardType),
                           lineLimits: .singleLine, cursorBrush: SolidColor(l.text))
        }
        trailing?()
    }
}

@Composable
public func LinuxSearchField(_ state: TextFieldState, placeholder: String? = nil, modifier: Modifier = .empty) {
    let l = LocalLinuxLook.current
    LinuxTextField(state, placeholder: placeholder ?? linuxText("Search"), modifier: modifier, leading: { $0.drawSearch(l.dimText) }, trailing: {
        if !state.text.isEmpty { LinuxIconButton(linuxText("Clear"), size: l.controlHeight - 4, draw: { $0.drawCross(l.dimText) }) { state.setTextAndPlaceCursorAtEnd("") } }
    })
}

/// A whole number typed, or stepped with minus and plus, Up and Down, Page Up and Page Down.
@Composable
public func LinuxNumberField(_ value: Int, in range: ClosedRange<Int>, label: String, digits: Int = 1, page: Int = 10, modifier: Modifier = .empty, onChange: @escaping (Int) -> Void) {
    let l = LocalLinuxLook.current
    func shown(_ v: Int) -> String { let s = String(v.magnitude); return (v < 0 ? "-" : "") + String(repeating: "0", count: max(0, digits - s.count)) + s }
    let text = remember { TextFieldState(initialText: shown(value)) }, focused = remember { mutableStateOf(false) }
    LaunchedEffect(value, focused.value) { _ in if Int(text.text) != value || !focused.value { text.setTextAndPlaceCursorAtEnd(shown(value)) } }
    LaunchedEffect(text.text) { _ in if focused.value, let v = Int(text.text), range.contains(v), v != value { onChange(v) } }
    let shape = Shape.rounded(min(l.fieldRadius, l.controlHeight / 2))
    var m = modifier.height(l.controlHeight).clip(shape).background(l.field)
    m = focused.value ? m.border(2, l.focusColor, shape: shape) : m.border(l.border, l.fieldBorder, shape: shape)
    Row(m.wheelSteps(value) { n in onChange(min(max(value + n, range.lowerBound), range.upperBound)) }.onPreviewKeyEvent { e in      // before the field, which moves its caret with them
        guard e.type == .keyDown, e.key == .DirectionUp || e.key == .DirectionDown || e.key == .PageUp || e.key == .PageDown,
              let next = stepped(Double(value), e.key, Double(range.lowerBound)...Double(range.upperBound), step: 1, page: Double(page)) else { return false }
        onChange(Int(next))
        return true
    }.semantics { $0.contentDescription = label }, verticalAlignment: .center) {
        BasicTextField(state: text, modifier: Modifier.empty.width(44).padding(start: 9).onFocusChanged { focused.value = $0.isFocused },
                       textStyle: l.fieldStyle, keyboardOptions: KeyboardOptions(keyboardType: .number),
                       lineLimits: .singleLine, cursorBrush: SolidColor(l.text))
        if l.style == .mintY { Box(Modifier.empty.size(1, l.controlHeight).background(l.fieldBorder)) }
        LinuxIconButton(linuxText("Less %@", label), size: l.controlHeight - 2, enabled: value > range.lowerBound, draw: { $0.drawMinus(l.text) }) { onChange(max(range.lowerBound, value - 1)) }
        if l.style == .mintY { Box(Modifier.empty.size(1, l.controlHeight).background(l.fieldBorder)) }
        LinuxIconButton(linuxText("More %@", label), size: l.controlHeight - 2, enabled: value < range.upperBound, draw: { $0.drawPlus(l.text) }) { onChange(min(range.upperBound, value + 1)) }
    }
}

/// Puts a popup under what it hangs from, or above it when there is no room below.
final class BelowAnchor: PopupPositionProvider {
    let gap: CGFloat
    init(_ gap: CGFloat) { self.gap = gap }
    func calculatePosition(anchorBounds a: CGRect, windowSize w: CGSize, layoutDirection: LayoutDirection, popupContentSize s: CGSize) -> CGPoint {
        let x = max(0, min(layoutDirection == .rtl ? a.maxX - s.width : a.minX, w.width - s.width))
        let below = a.maxY + gap, above = a.minY - gap - s.height
        return CGPoint(x: x, y: below + s.height <= w.height || above < 0 ? min(below, max(0, w.height - s.height)) : above)
    }
}

/// The panel of a popover or menu. Escape and a click outside close it.
@Composable
public func LinuxPopover(onDismiss: @escaping () -> Void, modifier: Modifier = .empty, content: @escaping () -> Void) {
    let l = LocalLinuxLook.current, under = remember { BelowAnchor(4) }, shape = Shape.rounded(l.menuRadius)
    Popup(popupPositionProvider: under, onDismissRequest: onDismiss, properties: PopupProperties(focusable: true)) {
        CompositionLocalProvider(LocalLinuxLook.provides(l)) {
            Box(Modifier.empty.padding(6).shadow(8, shape: shape).clip(shape).background(l.popover).border(1, l.separator, shape: shape).then(modifier)) { content() }
        }
    }
}

@Composable
public func LinuxMenuItem(_ text: String, checked: Bool? = nil, enabled: Bool = true, onClick: @escaping () -> Void) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction()
    let lit = l.style == .mintY && (i.hovered || i.focused), shape = Shape.rounded(l.style == .adwaita ? 9 : min(l.cardRadius, 8))
    Row(Modifier.empty.fillMaxWidth().alpha(enabled ? 1 : 0.5).heightIn(min: l.style == .adwaita ? 32 : l.controlHeight).clip(shape)
        .background(lit ? l.accent : l.state(i)).ring(l, i.focused && l.style != .mintY, shape).focusOnClick(i).hoverable(i.source)
        .clickable(interactionSource: i.source, indication: nil, enabled: enabled, role: .dropdownList, onClick: onClick)
        .semantics { if let checked { $0.selected = checked } }.padding(horizontal: 12), spacing: 8, verticalAlignment: .center) {
        LinuxLabel(text, modifier: Modifier.empty.weight(1), color: lit ? l.onAccent : nil)
        if checked == true { Canvas(Modifier.empty.size(12, 12)) { $0.drawCheck(lit ? l.onAccent : l.text) } }
    }
}

/// A button that opens a menu of its own items.
@Composable
public func LinuxMenu(_ title: String, width: CGFloat = 180, items: [String], open: Bool = false, onPick: @escaping (Int) -> Void) {
    let shown = remember { mutableStateOf(open) }
    Box {
        LinuxButton(title, kind: .flat) { shown.value.toggle() }
        if shown.value {
            LinuxPopover(onDismiss: { shown.value = false }) {
                Column(Modifier.empty.width(width).padding(6).verticalScroll(rememberScrollState())) { for n in items.indices { key(n) { LinuxMenuItem(items[n]) { shown.value = false; onPick(n) } } } }
            }
        }
    }
}

@Composable
public func LinuxDropDown(_ items: [String], selected: Int, label: String, width: CGFloat = 160, open: Bool = false, onSelect: @escaping (Int) -> Void) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction(), shown = remember { mutableStateOf(open) }
    var m = Modifier.empty.width(width).height(l.controlHeight).clip(l.pill).background(l.button).background(l.state(i))
    if l.border > 0 { m = m.border(l.border, i.hovered ? l.accent : l.buttonBorder, shape: l.pill) }
    Box {
        Row(m.ring(l, i.focused, l.pill).focusOnClick(i).hoverable(i.source)
            .clickable(interactionSource: i.source, indication: nil, role: .dropdownList, onClick: { shown.value.toggle() })
            .semantics { $0.contentDescription = label }.padding(horizontal: l.controlPadding), spacing: 6, verticalAlignment: .center) {
            LinuxLabel(items.indices.contains(selected) ? items[selected] : "", modifier: Modifier.empty.weight(1))
            // Cinnamon's arrow is a filled triangle, the others a chevron.
            Canvas(Modifier.empty.size(10, 10)) { d in if l.style == .mintY { d.drawTriangle(l.text) } else { d.drawChevron(l.text, .down) } }
        }
        if shown.value {
            LinuxPopover(onDismiss: { shown.value = false }) {
                Column(Modifier.empty.width(width).padding(6).selectableGroup().verticalScroll(rememberScrollState())) {
                    for n in items.indices { key(n) { LinuxMenuItem(items[n], checked: n == selected) { shown.value = false; onSelect(n) } } }
                }
            }
        }
    }
}

/// Tabs as each desktop switches views: GNOME's view switcher, Breeze's underlined tabs, COSMIC's segments, Cinnamon's joined buttons.
@Composable
public func LinuxTabs(_ items: [String], selected: Int, icons: [LinuxSign] = [], minWidth: CGFloat = 80, modifier: Modifier = .empty, onSelect: @escaping (Int) -> Void) {
    let l = LocalLinuxLook.current
    let outer = Shape.rounded(l.style == .adwaita ? 12 : l.style == .cosmic ? min(l.buttonRadius, l.controlHeight / 2) : l.buttonRadius)
    var m = modifier.selectableGroup()
    if l.style == .cosmic { m = m.clip(outer).background(l.button) }
    if l.style == .mintY { m = m.clip(outer).background(l.button).border(1, l.buttonBorder, shape: outer) }
    Row(m, spacing: l.style == .adwaita ? 4 : 0) {
        for n in items.indices {
            key(n) {
                LinuxTab(items[n], selected: n == selected, icon: icons.indices.contains(n) ? icons[n] : nil, minWidth: minWidth) { onSelect(n) }
                if l.style == .mintY && n < items.count - 1 { Box(Modifier.empty.size(1, l.controlHeight).background(l.buttonBorder)) }
            }
        }
    }
}
@Composable
func LinuxTab(_ text: String, selected: Bool, icon: LinuxSign?, minWidth: CGFloat, onClick: @escaping () -> Void) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction()
    let shape = Shape.rounded(l.style == .adwaita ? 9 : l.style == .cosmic ? min(l.buttonRadius, l.controlHeight / 2) : 0)
    let fill: Color = !selected ? .transparent : l.style == .adwaita ? l.button : l.style == .breeze ? l.view : l.accent
    let ink: Color = selected && (l.style == .cosmic || l.style == .mintY) ? l.onAccent : l.text
    Box(Modifier.empty.height(l.controlHeight).widthIn(min: minWidth).drawWithContent { d in
            d.drawContent()
            if l.style == .breeze && selected { d.drawRect(l.accent, topLeft: CGPoint(x: 0, y: d.size.height - 3), size: CGSize(width: d.size.width, height: 3)) }
        }.clip(shape).background(fill).background(l.state(i)).ring(l, i.focused, shape).focusOnClick(i).hoverable(i.source)
        .selectable(selected: selected, interactionSource: i.source, indication: nil, role: .tab, onClick: onClick), contentAlignment: .center) {
        Row(Modifier.empty.padding(horizontal: minWidth < 80 ? 6 : 14), spacing: 6, verticalAlignment: .center) {
            if let icon { Canvas(Modifier.empty.size(14, 14)) { icon.draw($0, ink) } }
            LinuxLabel(text, heading: l.style == .adwaita && selected, color: ink)
        }
    }
}

/// Whether the rows around are in a box, and so have lines between them.
let LocalLinuxBoxed = compositionLocalOf { true }

/// A group of settings under a heading: a box of rows. Plasma's settings pages have no box, so there `boxed` is off unless asked.
@Composable
public func LinuxGroup(_ title: String? = nil, boxed: Bool? = nil, modifier: Modifier = .empty, content: @escaping () -> Void) {
    let l = LocalLinuxLook.current, shape = Shape.rounded(l.cardRadius), box = boxed ?? (l.style != .breeze)
    var m = Modifier.empty.fillMaxWidth()
    if box {
        m = m.shadow(l.style == .adwaita && !l.dark ? 1 : 0, shape: shape).clip(shape).background(l.card)
            .border(l.style == .adwaita || l.style == .cosmic ? 0 : 1, l.cardBorder, shape: shape)
    }
    Column(modifier, spacing: 8) {
        if let title {
            if box { LinuxLabel(title, heading: true) } else { LinuxSideHeading(title) }
        }
        CompositionLocalProvider(LocalLinuxBoxed.provides(box)) { Column(m) { content() } }
    }
}

/// A row of a group: a title, a line under it, and controls at the end. A row that can be clicked says so.
@Composable
public func LinuxRow(_ title: String, subtitle: String? = nil, first: Bool = false, modifier: Modifier = .empty, onClick: (() -> Void)? = nil, trailing: @escaping () -> Void = {}) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction()
    if !first && LocalLinuxBoxed.current { Box(Modifier.empty.fillMaxWidth().height(1).background(l.separator)) }
    var m = modifier.fillMaxWidth().heightIn(min: l.rowHeight)
    if let onClick {
        let shape = Shape.rounded(l.style == .adwaita ? l.cardRadius : 0)
        m = m.background(l.state(i)).ring(l, i.focused, shape).focusOnClick(i).hoverable(i.source).clickable(interactionSource: i.source, indication: nil, onClick: onClick)
    }
    Row(m.padding(horizontal: 12, vertical: 6), spacing: 12, verticalAlignment: .center) {
        Column(Modifier.empty.weight(1), spacing: 2) {
            LinuxLabel(title)
            if let subtitle { LinuxLabel(subtitle, dim: true) }
        }
        trailing()
    }
}

/// A row with an arrow that shows more rows under it.
@Composable
public func LinuxExpanderRow(_ title: String, subtitle: String? = nil, first: Bool = false, expanded: Bool, onToggle: @escaping (Bool) -> Void, content: @escaping () -> Void) {
    let l = LocalLinuxLook.current
    LinuxRow(title, subtitle: subtitle, first: first, modifier: Modifier.empty.semantics { $0.stateDescription = linuxText(expanded ? "Expanded" : "Collapsed") }, onClick: { onToggle(!expanded) }) {
        Canvas(Modifier.empty.size(12, 12)) { d in d.drawChevron(l.text, expanded ? .up : .down) }
    }
    if expanded { content() }
}

/// The name of a group of rows in the side pane; Plasma draws a line after it.
@Composable
public func LinuxSideHeading(_ title: String) {
    let l = LocalLinuxLook.current
    Row(Modifier.empty.fillMaxWidth().padding(horizontal: 8, vertical: 4).semantics { $0.heading() }, spacing: 8, verticalAlignment: .center) {
        Text(title, size: l.font - 1, fontWeight: .bold, color: l.dimText, fontFamily: l.family)
        if l.style == .breeze { Box(Modifier.empty.weight(1).height(1).background(l.separator)) }
    }
}

/// A row of the pane at the side; put them in a column with Modifier.selectableGroup(). `compact` shows the icon alone.
@Composable
public func LinuxSideRow(_ title: String, selected: Bool, icon: LinuxSign? = nil, compact: Bool = false, onClick: @escaping () -> Void) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction()
    let shape = Shape.rounded(l.style == .adwaita ? 9 : l.style == .cosmic ? min(l.buttonRadius, 16) : l.cardRadius)
    let fill: Color = !selected ? .transparent : l.style == .breeze ? l.accent.copy(alpha: 0.3) : l.style == .mintY ? l.accent : l.button
    let ink: Color = selected && l.style == .mintY ? l.onAccent : selected && l.style == .cosmic ? l.accent : l.text
    Row(Modifier.empty.fillMaxWidth().heightIn(min: l.style == .cosmic ? l.controlHeight : l.controlHeight + 2).clip(shape).background(fill).background(l.state(i)).ring(l, i.focused, shape)
        .focusOnClick(i).hoverable(i.source).selectable(selected: selected, interactionSource: i.source, indication: nil, role: .tab, onClick: onClick)
        .semantics(mergeDescendants: true) { $0.contentDescription = title }.padding(horizontal: compact ? 9 : 10), spacing: 10, verticalAlignment: .center) {
        if let icon { Canvas(Modifier.empty.size(16, 16)) { icon.draw($0, ink) } }
        if !compact { LinuxLabel(title, color: ink) }
    }
}

/// What an app puts in its header bar or toolbar: something at the start, the title or a view switcher in the middle, buttons at the end.
@Composable
public func LinuxHeaderBar(title: String = "", middle: (() -> Void)? = nil, start: @escaping () -> Void = {}, end: @escaping () -> Void = {}) {
    let l = LocalLinuxLook.current
    Column(Modifier.empty.fillMaxWidth()) {
        Box(Modifier.empty.fillMaxWidth().height(l.style == .adwaita ? 47 : 46).background(l.header), contentAlignment: .center) {
            Row(Modifier.empty.fillMaxWidth().padding(horizontal: 7), spacing: 6, verticalAlignment: .center) {
                start()
                Spacer(Modifier.empty.weight(1))
                end()
            }
            if let middle { middle() } else { LinuxLabel(title, heading: true) }
        }
        if l.style != .cosmic { Box(Modifier.empty.fillMaxWidth().height(1).background(l.separator)) }
    }
}

/// The bar of a scrolling area; put it at the end of the box that holds the area. For a list, `reverseLayout` as the list's.
@Composable
public func LinuxScrollbar(_ adapter: any ScrollbarAdapter, modifier: Modifier = .empty, reverseLayout: Bool = false) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction()
    let width: CGFloat = l.style == .adwaita ? (i.hovered ? 8 : 3) : l.style == .breeze ? 8 : 6
    // Plasma keeps its scroll bar in a strip of its own, set off by a line, and always there.
    let strip = l.style == .breeze
    VerticalScrollbar(adapter, modifier.fillMaxHeight().drawWithContent { d in
        if strip { d.drawRect(l.separator, size: CGSize(width: 1, height: d.size.height)) }
        d.drawContent()
    }, reverseLayout: reverseLayout,
        style: ScrollbarStyle(minimalHeight: 40, thickness: width, shape: .rounded(width / 2), hoverDurationMillis: 150, unhoverColor: l.text.copy(alpha: 0.35),
                              hoverColor: l.text.copy(alpha: 0.55), trackThickness: strip ? 16 : 12), interactionSource: i.source)
}

@Composable
public func LinuxScrollbar(_ scroll: ScrollState, modifier: Modifier = .empty) { LinuxScrollbar(rememberScrollbarAdapter(scroll), modifier: modifier) }

/// For lists and grids.
@Composable
public func LinuxScrollbar(_ list: LazyListState, modifier: Modifier = .empty, reverseLayout: Bool = false) {
    LinuxScrollbar(rememberScrollbarAdapter(list), modifier: modifier, reverseLayout: reverseLayout)
}

/// A dialog in the window, over the page dimmed. Escape and a click outside dismiss it. GNOME's has a header bar of its own
/// with a round close button.
@Composable
public func LinuxDialog(title: String, onDismiss: @escaping () -> Void, buttons: @escaping () -> Void, content: @escaping () -> Void) {
    let l = LocalLinuxLook.current, shape = Shape.rounded(l.dialogRadius)
    Dialog(onDismissRequest: onDismiss, properties: DialogProperties(usePlatformDefaultWidth: false)) {
        CompositionLocalProvider(LocalLinuxLook.provides(l)) {
            Column(Modifier.empty.padding(24).widthIn(min: 280, max: 420).shadow(12, shape: shape).clip(shape).background(l.popover)
                .border(1, l.separator, shape: shape).semantics { $0.paneTitle = title }) {
                if l.style == .adwaita {
                    Box(Modifier.empty.fillMaxWidth().height(47).padding(horizontal: 7), contentAlignment: .center) {
                        LinuxLabel(title, heading: true)
                        Box(Modifier.empty.fillMaxWidth(), contentAlignment: .centerEnd) {
                            LinuxIconButton(linuxText("Close"), size: 28, modifier: Modifier.empty.clip(.circle).background(l.button), draw: { $0.drawCross(l.text) }, onClick: onDismiss)
                        }
                    }
                }
                Column(Modifier.empty.padding(16), spacing: 12) {
                    if l.style != .adwaita { LinuxLabel(title, heading: true) }
                    content()
                    Row(Modifier.empty.fillMaxWidth(), spacing: 8, verticalAlignment: .center) { Spacer(Modifier.empty.weight(1)); buttons() }
                }
            }
        }
    }
}

/// The bar at the bottom of a settings page, such as Plasma's with Reset and Apply.
@Composable
public func LinuxFooter(start: @escaping () -> Void = {}, end: @escaping () -> Void) {
    let l = LocalLinuxLook.current
    Column(Modifier.empty.fillMaxWidth().background(l.window)) {
        Box(Modifier.empty.fillMaxWidth().height(1).background(l.separator))
        Row(Modifier.empty.fillMaxWidth().padding(8), spacing: 8, verticalAlignment: .center) { start(); Spacer(Modifier.empty.weight(1)); end() }
    }
}

public struct LinuxToolbarItem {
    public let title: String, icon: LinuxSign, action: () -> Void
    public init(_ title: String, icon: LinuxSign, action: @escaping () -> Void) { self.title = title; self.icon = icon; self.action = action }
}

/// Buttons with the icon over the words, as Cinnamon's Update Manager has them.
@Composable
public func LinuxToolbar(_ items: [LinuxToolbarItem]) {
    let l = LocalLinuxLook.current
    Row(Modifier.empty.fillMaxWidth().background(l.header).padding(4), spacing: 4) {
        for n in items.indices { key(n) { LinuxToolbarButton(items[n]) } }
    }
}
@Composable
func LinuxToolbarButton(_ item: LinuxToolbarItem) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction()
    Column(Modifier.empty.clip(.rounded(min(l.buttonRadius, 9))).background(l.state(i)).ring(l, i.focused, .rounded(min(l.buttonRadius, 9))).focusOnClick(i).hoverable(i.source)
        .clickable(interactionSource: i.source, indication: nil, role: .button, onClick: item.action).padding(horizontal: 8, vertical: 4), spacing: 4, horizontalAlignment: .center) {
        Canvas(Modifier.empty.size(16, 16)) { item.icon.draw($0, l.text) }
        LinuxLabel(item.title)
    }
}

/// A table with column headings; the first column is a check box. `text` gives a cell's line and, for a taller one, a second.
@Composable
public func LinuxTable(_ columns: [String], count: Int, checked: @escaping (Int) -> Bool, onCheck: @escaping (Int, Bool) -> Void, text: @escaping (Int, Int) -> (String, String?)) {
    let l = LocalLinuxLook.current, shape = Shape.rounded(min(l.cardRadius, 8))
    Column(Modifier.empty.fillMaxWidth().clip(shape).background(l.view).border(1, l.separator, shape: shape)) {
        Row(Modifier.empty.fillMaxWidth().heightIn(min: 28).background(l.header), verticalAlignment: .center) {
            Box(Modifier.empty.width(44))
            for n in columns.indices {
                key(n) {
                    Box(Modifier.empty.size(1, 28).background(l.separator))
                    Box(Modifier.empty.weight(n == 0 ? 2 : 1).padding(horizontal: 8)) { LinuxLabel(columns[n], heading: true) }
                }
            }
        }
        for row in 0..<count {
            key(row) {
                Box(Modifier.empty.fillMaxWidth().height(1).background(l.separator))
                Row(Modifier.empty.fillMaxWidth().heightIn(min: 36), verticalAlignment: .center) {
                    Box(Modifier.empty.width(44), contentAlignment: .center) { LinuxCheckbox(checked(row), "") { onCheck(row, $0) } }
                    for n in columns.indices {
                        key(n) {
                            let cell = text(row, n)
                            Column(Modifier.empty.weight(n == 0 ? 2 : 1).padding(horizontal: 9, vertical: 2)) {
                                LinuxLabel(cell.0, heading: cell.1 != nil)
                                if let second = cell.1 { LinuxLabel(second, dim: true) }
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Words about a control, shown under it while the pointer rests on it or the keyboard is on it.
@Composable
public func LinuxTooltip(_ text: String, shown: Bool = false, content: @escaping () -> Void) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction(), after = remember { mutableStateOf(false) }, under = remember { BelowAnchor(6) }
    let hasFocus = remember { mutableStateOf(false) }, on = i.hovered || hasFocus.value && !i.click.byMouse.value
    LaunchedEffect(on) { _ in
        if !on { after.value = false; return }
        try? await Task.sleep(nanoseconds: 500_000_000)
        if !Task.isCancelled { after.value = true }
    }
    Box(Modifier.empty.hoverable(i.source).onFocusChanged { hasFocus.value = $0.hasFocus }.noticeMouse(i.click, focus: false)) {
        content()
        if after.value || shown {
            Popup(popupPositionProvider: under) {
                Box(Modifier.empty.clip(.rounded(min(l.cardRadius, 8))).background(l.tooltip).border(1, l.separator, shape: .rounded(min(l.cardRadius, 8))).padding(horizontal: 10, vertical: 6)) {
                    Text(text, size: l.font - 1, color: l.onTooltip, fontFamily: l.family)
                }
            }
        }
    }
}

/// How far something is, from 0 to 1.
@Composable
public func LinuxProgressBar(_ progress: Double, modifier: Modifier = .empty) {
    let l = LocalLinuxLook.current, thick: CGFloat = l.style == .cosmic ? 4 : l.style == .adwaita ? 8 : 6, shape = Shape.rounded(thick / 2)
    let rtl = LocalLayoutDirection.current == .rtl
    Canvas(modifier.fillMaxWidth().height(thick).clip(shape).background(l.trough).semantics { $0.progressBarRangeInfo = ProgressBarRangeInfo(Float(progress)) }) { d in
        let w = d.size.width * CGFloat(min(max(progress, 0), 1))
        d.drawRoundRect(l.accent, topLeft: CGPoint(x: rtl ? d.size.width - w : 0, y: 0), size: CGSize(width: w, height: d.size.height), cornerRadius: d.size.height / 2)
    }
}
#endif
