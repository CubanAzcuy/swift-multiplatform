/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for MetalCompose: the controls. What they do (click, toggle, choose, focus, keys, what a screen reader hears) is
// foundation's and the same for every desktop; only shapes, colours and sizes follow the look.
#if os(Linux)
import ComposeFoundation
import MetalCompose
import MetalComposeRuntime

public enum LinuxButtonKind { case normal, suggested, destructive, flat }

/// Text in the look's colour and size.
@Composable
public func LinuxLabel(_ text: String, modifier: Modifier = .empty, dim: Bool = false, heading: Bool = false, color: Color? = nil) {
    let l = LocalLinuxLook.current
    Text(text, modifier: heading ? modifier.semantics { $0.heading() } : modifier, size: l.font, fontWeight: heading ? .bold : .regular,
         color: color ?? (dim ? l.dimText : l.text))
}

/// What every control that can be pressed shares: hover and press darken it, the keyboard's focus rings it.
struct LinuxInteraction {
    let source: MutableInteractionSource, hovered: Bool, pressed: Bool, focused: Bool
}
@Composable
func rememberLinuxInteraction() -> LinuxInteraction {
    let source = remember { MutableInteractionSource() }
    return LinuxInteraction(source: source, hovered: source.collectIsHoveredAsState().value, pressed: source.collectIsPressedAsState().value,
                            focused: source.collectIsFocusedAsState().value)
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
extension Modifier {
    func ring(_ l: LinuxLook, _ on: Bool, _ shape: Shape) -> Modifier { on ? border(2, l.focusColor, shape: shape) : self }
}

@Composable
public func LinuxButton(_ text: String, kind: LinuxButtonKind = .normal, enabled: Bool = true, modifier: Modifier = .empty, onClick: @escaping () -> Void) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction()
    let fill: Color = kind == .suggested ? l.accent : kind == .destructive ? l.destructive : kind == .flat ? Color.transparent : l.button
    let ink: Color = kind == .suggested ? l.onAccent : kind == .destructive ? l.onDestructive : l.text
    var m = modifier.alpha(enabled ? 1 : 0.5).heightIn(min: l.controlHeight).widthIn(min: l.style == .breeze ? 80 : 64).clip(l.pill).background(fill).background(l.state(i))
    // Breeze outlines its buttons and takes the accent for the outline under the pointer.
    if l.border > 0 && kind != .flat { m = m.border(l.border, i.hovered || i.pressed ? l.accent : l.buttonBorder, shape: l.pill) }
    Box(m.ring(l, i.focused, l.pill).hoverable(i.source).clickable(interactionSource: i.source, indication: nil, enabled: enabled, role: .button, onClick: onClick)
        .padding(horizontal: l.controlPadding, vertical: 4), contentAlignment: .center) {
        LinuxLabel(text, heading: l.style == .adwaita, color: ink)
    }
}

/// A button that shows only what is drawn in it, with a name for screen readers.
@Composable
public func LinuxIconButton(_ label: String, size: CGFloat? = nil, modifier: Modifier = .empty, enabled: Bool = true, draw: @escaping (DrawScope) -> Void, onClick: @escaping () -> Void) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction(), side = size ?? l.controlHeight
    Box(modifier.size(side, side).alpha(enabled ? 1 : 0.4).clip(l.pill).background(l.state(i)).ring(l, i.focused, l.pill).hoverable(i.source)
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
    Box(m.ring(l, i.focused, shape).hoverable(i.source)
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
    Row(modifier.alpha(enabled ? 1 : 0.5).heightIn(min: l.controlHeight).hoverable(i.source)
        .toggleable(value: checked, interactionSource: i.source, indication: nil, enabled: enabled, role: .checkbox) { onChange($0) },
        spacing: 8, verticalAlignment: .center) {
        Box(Modifier.empty.size(l.checkSize, l.checkSize).clip(shape).background(checked ? l.accent : l.field).background(l.state(i))
            .border(checked ? 0 : 1, l.style == .adwaita ? l.dimText : l.fieldBorder, shape: shape).ring(l, i.focused, shape), contentAlignment: .center) {
            if checked { Canvas(Modifier.empty.size(12, 12)) { $0.drawCheck(l.onAccent) } }
        }
        LinuxLabel(text)
    }
}

/// One of several; put them in a column with Modifier.selectableGroup().
@Composable
public func LinuxRadio(_ selected: Bool, _ text: String, enabled: Bool = true, modifier: Modifier = .empty, onClick: @escaping () -> Void) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction()
    Row(modifier.alpha(enabled ? 1 : 0.5).heightIn(min: l.controlHeight).hoverable(i.source)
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
public func LinuxSlider(_ value: Double, in range: ClosedRange<Double> = 0...1, label: String, modifier: Modifier = .empty, onChange: @escaping (Double) -> Void) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction()
    let width = remember { mutableStateOf(Float(0)) }
    let track: CGFloat = l.style == .cosmic ? 4 : l.style == .mintY ? 5 : 6
    let thumb = l.style == .adwaita ? CGSize(width: 24, height: 18) : l.style == .breeze ? CGSize(width: 18, height: 18) : l.style == .cosmic ? CGSize(width: 26, height: 26) : CGSize(width: 15, height: 15)
    let span = range.upperBound - range.lowerBound, at = span > 0 ? min(max((value - range.lowerBound) / span, 0), 1) : 0
    let set: (CGFloat) -> Void = { x in
        let w = CGFloat(width.value) - thumb.width
        if w > 0 { onChange(range.lowerBound + span * Double(min(max((x - thumb.width / 2) / w, 0), 1))) }
    }
    Box(modifier.fillMaxWidth().height(max(thumb.height, l.controlHeight)).onSizeChanged { width.value = Float($0.width) }
        .onKeyEvent { e in
            guard e.type == .keyDown, let next = stepped(value, e.key, range, step: span / 100, page: span / 10) else { return false }
            onChange(next)
            return true
        }
        .hoverable(i.source).focusable(true, interactionSource: i.source)
        .pointerInput(range.lowerBound, range.upperBound) { scope in try await scope.detectTapGestures(onTap: { set($0.x) }) }
        .pointerInput(range.lowerBound, range.upperBound, 1) { scope in
            try await scope.detectHorizontalDragGestures(onDragStart: { set($0.x) }, onHorizontalDrag: { change, _ in set(change.position.x) })
        }
        .semantics {
            $0.contentDescription = label
            $0.progressBarRangeInfo = ProgressBarRangeInfo(Float(value), Float(range.lowerBound)...Float(range.upperBound))
            $0.setProgress { onChange(Double($0)); return true }
        }, contentAlignment: .centerStart) {
        let x = max(0, CGFloat(width.value) - thumb.width) * CGFloat(at)
        Box(Modifier.empty.fillMaxWidth().height(track).clip(.rounded(track / 2)).background(l.trough))
        Box(Modifier.empty.size(x + thumb.width / 2, track).clip(.rounded(track / 2)).background(l.accent))
        Box(Modifier.empty.offset(x: x).size(thumb.width, thumb.height).clip(.rounded(thumb.height / 2))
            .background(l.style == .cosmic ? l.accent : l.style == .breeze ? l.button : Color(0xffffffff))
            .border(l.style == .breeze || l.style == .mintY ? 1 : l.dark ? 0 : 1, i.focused || i.pressed ? l.accent : l.fieldBorder, shape: .rounded(thumb.height / 2))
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
                           textStyle: TextStyle(color: l.text, fontSize: Double(l.font).sp), keyboardOptions: KeyboardOptions(keyboardType: keyboardType),
                           lineLimits: .singleLine, cursorBrush: SolidColor(l.text))
        }
        trailing?()
    }
}

@Composable
public func LinuxSearchField(_ state: TextFieldState, placeholder: String = "Search", modifier: Modifier = .empty) {
    let l = LocalLinuxLook.current
    LinuxTextField(state, placeholder: placeholder, modifier: modifier, leading: { $0.drawSearch(l.dimText) }, trailing: {
        if !state.text.isEmpty { LinuxIconButton("Clear", size: l.controlHeight - 4, draw: { $0.drawCross(l.dimText) }) { state.setTextAndPlaceCursorAtEnd("") } }
    })
}

/// A whole number typed, or stepped with minus and plus, Up and Down, Page Up and Page Down.
@Composable
public func LinuxNumberField(_ value: Int, in range: ClosedRange<Int>, label: String, digits: Int = 1, page: Int = 10, modifier: Modifier = .empty, onChange: @escaping (Int) -> Void) {
    let l = LocalLinuxLook.current
    func shown(_ v: Int) -> String { let s = String(v); return String(repeating: "0", count: max(0, digits - s.count)) + s }
    let text = remember { TextFieldState(initialText: shown(value)) }, focused = remember { mutableStateOf(false) }
    LaunchedEffect(value, focused.value) { _ in if Int(text.text) != value || !focused.value { text.setTextAndPlaceCursorAtEnd(shown(value)) } }
    LaunchedEffect(text.text) { _ in if focused.value, let v = Int(text.text), range.contains(v), v != value { onChange(v) } }
    let shape = Shape.rounded(min(l.fieldRadius, l.controlHeight / 2))
    var m = modifier.height(l.controlHeight).clip(shape).background(l.field)
    m = focused.value ? m.border(2, l.focusColor, shape: shape) : m.border(l.border, l.fieldBorder, shape: shape)
    Row(m.onKeyEvent { e in
        guard e.type == .keyDown, e.key == .DirectionUp || e.key == .DirectionDown || e.key == .PageUp || e.key == .PageDown,
              let next = stepped(Double(value), e.key, Double(range.lowerBound)...Double(range.upperBound), step: 1, page: Double(page)) else { return false }
        onChange(Int(next))
        return true
    }.semantics { $0.contentDescription = label }, verticalAlignment: .center) {
        BasicTextField(state: text, modifier: Modifier.empty.width(44).padding(start: 9).onFocusChanged { focused.value = $0.isFocused },
                       textStyle: TextStyle(color: l.text, fontSize: Double(l.font).sp), keyboardOptions: KeyboardOptions(keyboardType: .number),
                       lineLimits: .singleLine, cursorBrush: SolidColor(l.text))
        if l.style == .mintY { Box(Modifier.empty.size(1, l.controlHeight).background(l.fieldBorder)) }
        LinuxIconButton("Less " + label, size: l.controlHeight - 2, enabled: value > range.lowerBound, draw: { $0.drawMinus(l.text) }) { onChange(max(range.lowerBound, value - 1)) }
        if l.style == .mintY { Box(Modifier.empty.size(1, l.controlHeight).background(l.fieldBorder)) }
        LinuxIconButton("More " + label, size: l.controlHeight - 2, enabled: value < range.upperBound, draw: { $0.drawPlus(l.text) }) { onChange(min(range.upperBound, value + 1)) }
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
        .background(lit ? l.accent : l.state(i)).ring(l, i.focused && l.style != .mintY, shape).hoverable(i.source)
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
                Column(Modifier.empty.width(width).padding(6)) { for n in items.indices { key(n) { LinuxMenuItem(items[n]) { shown.value = false; onPick(n) } } } }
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
        Row(m.ring(l, i.focused, l.pill).hoverable(i.source)
            .clickable(interactionSource: i.source, indication: nil, role: .dropdownList, onClick: { shown.value.toggle() })
            .semantics { $0.contentDescription = label }.padding(horizontal: l.controlPadding), spacing: 6, verticalAlignment: .center) {
            LinuxLabel(items.indices.contains(selected) ? items[selected] : "", modifier: Modifier.empty.weight(1))
            // Cinnamon's arrow is a filled triangle, the others a chevron.
            Canvas(Modifier.empty.size(10, 10)) { d in if l.style == .mintY { d.drawTriangle(l.text) } else { d.drawChevron(l.text, .down) } }
        }
        if shown.value {
            LinuxPopover(onDismiss: { shown.value = false }) {
                Column(Modifier.empty.width(width).padding(6).selectableGroup()) {
                    for n in items.indices { key(n) { LinuxMenuItem(items[n], checked: n == selected) { shown.value = false; onSelect(n) } } }
                }
            }
        }
    }
}

/// Tabs as each desktop switches views: GNOME's view switcher, Breeze's underlined tabs, COSMIC's segments, Cinnamon's joined buttons.
@Composable
public func LinuxTabs(_ items: [String], selected: Int, modifier: Modifier = .empty, onSelect: @escaping (Int) -> Void) {
    let l = LocalLinuxLook.current
    let outer = Shape.rounded(l.style == .adwaita ? 12 : l.style == .cosmic ? min(l.buttonRadius, l.controlHeight / 2) : l.buttonRadius)
    var m = modifier.selectableGroup()
    if l.style == .cosmic { m = m.clip(outer).background(l.button) }
    if l.style == .mintY { m = m.clip(outer).background(l.button).border(1, l.buttonBorder, shape: outer) }
    Row(m, spacing: l.style == .adwaita ? 4 : 0) {
        for n in items.indices {
            key(n) {
                LinuxTab(items[n], selected: n == selected) { onSelect(n) }
                if l.style == .mintY && n < items.count - 1 { Box(Modifier.empty.size(1, l.controlHeight).background(l.buttonBorder)) }
            }
        }
    }
}
@Composable
func LinuxTab(_ text: String, selected: Bool, onClick: @escaping () -> Void) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction()
    let shape = Shape.rounded(l.style == .adwaita ? 9 : l.style == .cosmic ? min(l.buttonRadius, l.controlHeight / 2) : 0)
    let fill: Color = !selected ? .transparent : l.style == .adwaita ? l.button : l.style == .breeze ? l.view : l.accent
    let ink: Color = selected && (l.style == .cosmic || l.style == .mintY) ? l.onAccent : l.text
    Box(Modifier.empty.height(l.controlHeight).widthIn(min: 80).drawWithContent { d in
            d.drawContent()
            if l.style == .breeze && selected { d.drawRect(l.accent, topLeft: CGPoint(x: 0, y: d.size.height - 3), size: CGSize(width: d.size.width, height: 3)) }
        }.clip(shape).background(fill).background(l.state(i)).ring(l, i.focused, shape).hoverable(i.source)
        .selectable(selected: selected, interactionSource: i.source, indication: nil, role: .tab, onClick: onClick), contentAlignment: .center) {
        LinuxLabel(text, modifier: Modifier.empty.padding(horizontal: 14), heading: l.style == .adwaita && selected, color: ink)
    }
}

/// A group of settings: a heading over a box of rows.
@Composable
public func LinuxGroup(_ title: String? = nil, modifier: Modifier = .empty, content: @escaping () -> Void) {
    let l = LocalLinuxLook.current, shape = Shape.rounded(l.cardRadius)
    Column(modifier, spacing: 8) {
        if let title { LinuxLabel(title, heading: true) }
        Column(Modifier.empty.fillMaxWidth().shadow(l.style == .adwaita && !l.dark ? 1 : 0, shape: shape).clip(shape).background(l.card)
            .border(l.style == .adwaita || l.style == .cosmic ? 0 : 1, l.cardBorder, shape: shape)) { content() }
    }
}

/// A row of a group: a title, a line under it, and controls at the end. A row that can be clicked says so.
@Composable
public func LinuxRow(_ title: String, subtitle: String? = nil, first: Bool = false, onClick: (() -> Void)? = nil, trailing: @escaping () -> Void = {}) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction()
    if !first { Box(Modifier.empty.fillMaxWidth().height(1).background(l.separator)) }
    var m = Modifier.empty.fillMaxWidth().heightIn(min: l.rowHeight)
    if let onClick { m = m.background(l.state(i)).ring(l, i.focused, .rectangle).hoverable(i.source).clickable(interactionSource: i.source, indication: nil, onClick: onClick) }
    Row(m.padding(horizontal: 12, vertical: 6), spacing: 12, verticalAlignment: .center) {
        Column(Modifier.empty.weight(1), spacing: 2) {
            LinuxLabel(title)
            if let subtitle { LinuxLabel(subtitle, dim: true) }
        }
        trailing()
    }
}

/// A row of the pane at the side; put them in a column with Modifier.selectableGroup().
@Composable
public func LinuxSideRow(_ title: String, selected: Bool, onClick: @escaping () -> Void) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction()
    let shape = Shape.rounded(l.style == .adwaita ? 9 : l.style == .cosmic ? min(l.buttonRadius, 16) : l.cardRadius)
    let fill: Color = !selected ? .transparent : l.style == .breeze ? l.accent.copy(alpha: 0.3) : l.style == .mintY ? l.accent : l.button
    Box(Modifier.empty.fillMaxWidth().heightIn(min: l.style == .cosmic ? 32 : 36).clip(shape).background(fill).background(l.state(i)).ring(l, i.focused, shape)
        .hoverable(i.source).selectable(selected: selected, interactionSource: i.source, indication: nil, role: .tab, onClick: onClick)
        .padding(horizontal: 10), contentAlignment: .centerStart) {
        LinuxLabel(title, color: selected && l.style == .mintY ? l.onAccent : selected && l.style == .cosmic ? l.accent : nil)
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

/// The bar of a scrolling area; put it at the end of the box that holds the area.
@Composable
public func LinuxScrollbar(_ scroll: ScrollState, modifier: Modifier = .empty) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction()
    let height = remember { mutableStateOf(Float(0)) }
    let width: CGFloat = l.style == .adwaita ? (i.hovered ? 8 : 3) : l.style == .breeze ? 8 : 6
    Box(modifier.width(12).fillMaxHeight().onSizeChanged { height.value = Float($0.height) }.hoverable(i.source)
        .pointerInput(0) { scope in
            try await scope.detectVerticalDragGestures(onVerticalDrag: { _, dy in
                let h = CGFloat(height.value)
                if h > 0 { _ = scroll.dispatchRawDelta(dy * (h + scroll.maxValue) / h) }
            })
        }, contentAlignment: .topCenter) {
        let h = CGFloat(height.value), most = scroll.maxValue
        if most > 0 && h > 0 {
            let thumb = max(40, h * h / (h + most))
            Box(Modifier.empty.offset(y: (h - thumb) * scroll.value / most).size(width, thumb).clip(.rounded(width / 2)).background(l.text.copy(alpha: i.hovered ? 0.55 : 0.35)))
        }
    }
}

/// A dialog in the window, over the page dimmed. Escape and a click outside dismiss it.
@Composable
public func LinuxDialog(title: String, onDismiss: @escaping () -> Void, buttons: @escaping () -> Void, content: @escaping () -> Void) {
    let l = LocalLinuxLook.current, shape = Shape.rounded(l.dialogRadius)
    Dialog(onDismissRequest: onDismiss, properties: DialogProperties(usePlatformDefaultWidth: false)) {
        CompositionLocalProvider(LocalLinuxLook.provides(l)) {
            Column(Modifier.empty.padding(24).widthIn(min: 320, max: 420).shadow(12, shape: shape).clip(shape).background(l.popover)
                .border(1, l.separator, shape: shape).padding(16), spacing: 12) {
                LinuxLabel(title, heading: true)
                content()
                Row(Modifier.empty.fillMaxWidth(), spacing: 8, verticalAlignment: .center) { Spacer(Modifier.empty.weight(1)); buttons() }
            }
        }
    }
}

/// Words about a control, shown under it while the pointer rests on it or the keyboard is on it.
@Composable
public func LinuxTooltip(_ text: String, shown: Bool = false, content: @escaping () -> Void) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction(), after = remember { mutableStateOf(false) }, under = remember { BelowAnchor(6) }
    LaunchedEffect(i.hovered) { _ in
        if !i.hovered { after.value = false; return }
        try? await Task.sleep(nanoseconds: 500_000_000)
        if !Task.isCancelled { after.value = true }
    }
    Box(Modifier.empty.hoverable(i.source)) {
        content()
        if after.value || shown {
            Popup(popupPositionProvider: under) {
                Box(Modifier.empty.clip(.rounded(min(l.cardRadius, 8))).background(l.tooltip).border(1, l.separator, shape: .rounded(min(l.cardRadius, 8))).padding(horizontal: 10, vertical: 6)) {
                    Text(text, size: l.font - 1, color: l.onTooltip)
                }
            }
        }
    }
}

/// How far something is, from 0 to 1.
@Composable
public func LinuxProgressBar(_ progress: Double, modifier: Modifier = .empty) {
    let l = LocalLinuxLook.current, thick: CGFloat = l.style == .cosmic ? 4 : l.style == .adwaita ? 8 : 6, shape = Shape.rounded(thick / 2)
    Canvas(modifier.fillMaxWidth().height(thick).clip(shape).background(l.trough).semantics { $0.progressBarRangeInfo = ProgressBarRangeInfo(Float(progress)) }) { d in
        d.drawRoundRect(l.accent, size: CGSize(width: d.size.width * CGFloat(min(max(progress, 0), 1)), height: d.size.height),
                        cornerRadius: d.size.height / 2)
    }
}
#endif
