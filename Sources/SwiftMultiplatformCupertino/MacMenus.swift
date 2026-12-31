#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

// Menus on the Mac: 24 pt items as wide as the widest, the item under the pointer filled with the accent. Measured on screen with
// Tools/MacNative/LiveMenu.swift (macOS 26.5). `Menu`, `Picker`, `ContextMenu` and `MenuPopup` use this where `LocalControlLook` is `.mac`.

/// Where a Mac menu opens, in root points.
enum MacMenuPlace {
    /// Under a pull-down button.
    case below(CGRect)
    /// Over a pop-up button, the chosen item's text on the button's.
    case over(CGRect, textInset: CGFloat)
    /// At the pointer.
    case point(CGPoint)
}

/// The columns of a Mac menu.
struct MacMenuLayout {
    static let row: CGFloat = 24, gap: CGFloat = 11, padding: CGFloat = 5, trailing: CGFloat = 16, radius: CGFloat = 13
    let checks: Bool, icons: Bool
    init(_ items: [MenuItem]) { checks = items.contains { $0.isChecked }; icons = items.contains { $0.systemImage != nil } }
    var text: CGFloat { (checks ? 24 : 16) + (icons ? 21 : 0) }
    var icon: CGFloat { checks ? 31.5 : 23.5 }
    /// The top of item `i`.
    static func top(_ i: Int, in items: [MenuItem]) -> CGFloat { items.prefix(i).reduce(padding) { $0 + ($1.isDivider ? gap : row) } }
    /// The item at `y` that can be chosen.
    static func item(at y: CGFloat, in items: [MenuItem]) -> Int {
        var end = padding
        guard y >= end else { return -1 }
        for (i, item) in items.enumerated() {
            end += item.isDivider ? gap : row
            if y < end { return item.isDivider || item.isDisabled ? -1 : i }
        }
        return -1
    }
    /// The top left corner of a menu of `size`, kept 5 pt inside the window. In right-to-left it hangs from the other side.
    func origin(_ place: MacMenuPlace, size: CGSize, items: [MenuItem], window: CGSize, rtl: Bool = false) -> CGPoint {
        var p: CGPoint
        switch place {
        case .below(let r):
            p = CGPoint(x: rtl ? r.maxX - size.width : r.minX, y: r.maxY + 5)
            if p.y + size.height > window.height - 5, r.minY - 5 - size.height >= 5 { p.y = r.minY - 5 - size.height }
        case .over(let r, let inset):
            let on = items.firstIndex { $0.isChecked } ?? 0
            p = CGPoint(x: rtl ? r.maxX - inset + text - size.width : r.minX + inset - text, y: r.midY - Self.top(on, in: items) - Self.row / 2)
        case .point(let at):
            p = at
            if rtl { p.x -= size.width; if p.x < 5 { p.x += size.width } } else if p.x + size.width > window.width - 5 { p.x -= size.width }
        }
        p.x = max(5, min(p.x, window.width - 5 - size.width)); p.y = max(5, min(p.y, window.height - 5 - size.height))
        return p
    }
}

/// The press that opened a menu goes on in it: drag to an item and let go.
final class MacMenuTrack {
    /// The item at a point of the root, which it lights up.
    fileprivate var hover: ((CGPoint) -> Int)?
    fileprivate var choose: ((Int) -> Void)?
    fileprivate var close: (() -> Void)?
}

extension PointerInputScope {
    /// Opens a menu when the button goes down, as AppKit does. A click leaves it open; a press that is held or dragged ends with the item it is let go on.
    func openMacMenu(_ track: MacMenuTrack, secondary: Bool, origin: @escaping () -> CGPoint?, open: @escaping (CGPoint) -> Void) async throws {
        while true {
            try await awaitPointerEventScope { g in
                let e = try await g.awaitPointerEvent()
                guard e.type == .press, e.buttons.isSecondaryPressed == secondary, let down = e.changes.first, !down.isConsumed else { return }
                down.consume()
                assumeMainActor { open(down.position) }
                var moved = false
                while true {
                    let e = try await g.awaitPointerEvent()
                    guard let c = e.changes.first(where: { $0.id == down.id }) else { if e.changes.contains(where: { $0.pressed }) { continue } else { return } }
                    moved = moved || hypot(c.position.x - down.position.x, c.position.y - down.position.y) > 4
                    let held = c.uptimeMillis - down.uptimeMillis > 300, inside = CGRect(origin: .zero, size: g.size).contains(c.position)
                    c.consume()
                    assumeMainActor {
                        guard let o = origin(), let i = track.hover?(CGPoint(x: o.x + c.position.x, y: o.y + c.position.y)), !c.pressed, moved || held else { return }
                        if i >= 0 { track.choose?(i) } else if moved, secondary || !inside { track.close?() }
                    }
                    if !c.pressed { return }
                }
            }
        }
    }
}

/// A Mac menu: there at once, gone in a short fade.
func MacMenu(items: [MenuItem], isPresented b: Binding<Bool>, at place: @escaping () -> MacMenuPlace?, track: MacMenuTrack? = nil, file: StaticString, line: UInt, column: UInt) {
    let visible = b.wrappedValue
    let presence = rememberPresence(visible, enter: tween(durationMillis: 1), exit: tween(durationMillis: 150, easing: EaseOut), file: file, line: line, column: column)
    let hovered = remember(file: file, line: line, column: column) { mutableStateOf(-1) }
    guard presence.isComposed else { return }
    let dark = LocalColorScheme.current.isDark, tint = currentTint, layout = MacMenuLayout(items), is27 = Mac.is27
    let spot = remember(file: file, line: line, column: column) { Ref(place()) }
    let contrast: Float = UIAccessibility.isDarkerSystemColorsEnabled ? 1 : 0
    let focus = remember(file: file, line: line, column: column) { FocusRequester() }
    let card = remember(file: file, line: line, column: column) { NodeAnchor() }
    let scroll = rememberScrollState(file: file, line: line, column: column), rtl = LocalLayoutDirection.current == .rtl
    func close() { hovered.value = -1; b.wrappedValue = false }
    func choose(_ i: Int) { guard items.indices.contains(i), !items[i].isDivider, !items[i].isDisabled else { return }; close(); items[i].action() }
    // For the gestures, which go on when the open menu gets other items.
    let latest = rememberUpdatedState((items: items, close: close), file: file, line: line, column: column)
    if let track {
        track.hover = { p in
            guard let r = card.frame else { return -1 }
            let i = r.contains(p) ? MacMenuLayout.item(at: p.y - r.minY + CGFloat(scroll.value), in: items) : -1
            if hovered.value != i { hovered.value = i }
            return i
        }
        track.choose = choose
        track.close = close
    }
    /// The arrows, Home and End, Return and the space bar, Escape, and the letters an item begins with.
    func key(_ e: KeyEvent) -> Bool {
        guard visible, !e.isMetaPressed, !e.isCtrlPressed else { return false }
        let can = items.indices.filter { !items[$0].isDivider && !items[$0].isDisabled }, down = e.type == .keyDown
        func go(_ i: Int?) -> Bool {
            guard down, let i else { return true }
            hovered.value = i
            // Into view, in a menu taller than the window.
            if let h = card.frame?.height {
                let top = MacMenuLayout.top(i, in: items)
                scroll.scrollTo(max(0, min(max(CGFloat(scroll.value), top + MacMenuLayout.row + MacMenuLayout.padding - h), top - MacMenuLayout.padding)))
            }
            return true
        }
        switch e.key {
        case .DirectionDown: return go(can.first { $0 > hovered.value })
        case .DirectionUp: return go(hovered.value < 0 ? can.last : can.last { $0 < hovered.value })
        case .MoveHome, .PageUp: return go(can.first)
        case .MoveEnd, .PageDown: return go(can.last)
        case .Enter, .Spacebar, .NumPadEnter: if down { hovered.value < 0 ? close() : choose(hovered.value) }; return true
        case .Escape: if down { close() }; return true
        case .Tab, .DirectionLeft, .DirectionRight: return true
        default:
            guard down, !e.characters.isEmpty else { return false }
            let fits = can.filter { items[$0].title.lowercased().hasPrefix(e.characters.lowercased()) }
            return go(fits.first { $0 > hovered.value } ?? fits.first)
        }
    }
    FullWindowOverlay(onDismissRequest: { close() }, file: file, line: line, column: column) {
        // Any button pressed outside closes it.
        Box(Modifier.fillMaxSize().pointerInput("mac-menu-outside") { s in
            try await s.awaitEachGesture { g in
                while true {
                    let e = try await g.awaitPointerEvent()
                    guard e.type == .press, let c = e.changes.first, !c.isConsumed else { continue }
                    c.consume(); assumeMainActor { latest.value.close() }
                }
            }
        }.layout { measurable, constraints in
            let p = measurable.measure(Constraints(minW: 0, maxW: constraints.maxW, minH: 0, maxH: max(0, constraints.maxH - 10)))
            let window = CGSize(width: constraints.maxW, height: constraints.maxH)
            // Open from the start: its button has no place yet when it is composed.
            if spot.value == nil { spot.value = place() }
            let at = spot.value.map { layout.origin($0, size: CGSize(width: p.width, height: p.height), items: items, window: window, rtl: rtl) } ?? .zero
            return SwiftMultiplatform.layout(constraints.maxW, constraints.maxH) { _ in p.place(x: at.x, y: at.y) }
        }) {
            LaunchedEffect(true, file: file, line: line, column: column) { _ in focus.requestFocus() }
            Column(Modifier.width(IntrinsicSize.Max).then(NodeAnchor.Element(anchor: card))
                    .onKeyEvent(file: file, line: line, column: column) { key($0) }.focusRequester(focus).focusTarget()
                    .graphicsLayer { $0.alpha = visible ? 1 : presence.value }
                    .drawBehind { s in
                        var g = GlassSpec(rect: .zero, radii: Shape.continuous(MacMenuLayout.radius).radii(for: s.size), blur: 15, refraction: 4, bezel: 8,
                                          tint: dark ? Color(0.133, 0.133, 0.125, 0.92) : Color(0.99, 0.99, 0.99, 0.92), saturation: 1.3, highlight: dark ? 0.3 : 0.1,
                                          dispersion: 0, dark: dark, highContrast: contrast, rimWidth: 1)
                        g.shadow = 0.2; g.shadowRadius = 11; g.shadowOffset = 5
                        g.adaptsToSetting = true
                        if is27 { g.asMacOS27(short: 40); g.shadow = 0.2; g.shadowRadius = 11 }
                        s.drawGlass(g, topLeft: .zero, size: s.size)
                    }
                    .border(is27 ? 0 : 0.5, is27 ? .transparent : dark ? Color(1, 1, 1, 0.3) : Color(0, 0, 0, 0.22), shape: .continuous(MacMenuLayout.radius))
                    .pointerInput("mac-menu") { s in
                        // The item under the pointer, pressed or not.
                        while true {
                            try await s.awaitPointerEventScope { g in
                                let e = try await g.awaitPointerEvent()
                                guard let c = e.changes.first else { return }
                                let inside = e.type != .exit && c.position.x >= 0 && c.position.x <= g.size.width
                                if e.type == .press { c.consume() }
                                assumeMainActor {
                                    let i = inside ? MacMenuLayout.item(at: c.position.y + CGFloat(scroll.value), in: latest.value.items) : -1
                                    if hovered.value != i { hovered.value = i }
                                }
                            }
                        }
                    }
                    .semantics { $0.paneTitle = "Menu" }
                    .verticalScroll(scroll)     // as AppKit's: more rows than the window has room for
                    .padding(vertical: MacMenuLayout.padding)) {
                for (i, item) in items.enumerated() {
                    SwiftMultiplatform.key(i) {
                        if item.isDivider {
                            Box(Modifier.fillMaxWidth().height(MacMenuLayout.gap).drawBehind { s in
                                s.drawRect(Mac.ink(dark, 0.1), topLeft: CGPoint(x: 16, y: 5), size: CGSize(width: s.size.width - 32, height: 1))
                            }) {}
                        } else {
                            MacMenuRow(item: item, layout: layout, lit: hovered.value == i, tint: tint, dark: dark, file: file, line: line, column: column) {
                                choose(i)
                            }
                        }
                    }
                }
            }
        }
    }
}

private func MacMenuRow(item: MenuItem, layout: MacMenuLayout, lit: Bool, tint: Color, dark: Bool,
                        file: StaticString, line: UInt, column: UInt, onSelect: @escaping () -> Void) {
    let press = rememberCallback(file: file, line: line, column: column, onSelect)
    let ink = lit ? Color(1, 1, 1) : Mac.label(dark, enabled: !item.isDisabled), k: Float = 0.74
    // Since macOS 27 the plain accent, before a darker one.
    let fill = Mac.is27 ? tint : dark ? Color(tint.r * k, tint.g * k, tint.b * k, tint.alpha) : tint.copy(alpha: tint.alpha * 0.72)
    func icon(_ name: String, x: CGFloat, size: CGFloat, weight: UIImage.SymbolWeight) {
        Box(Modifier.offset(x: x - 10).width(20), contentAlignment: .center) { Icon(systemName: name, contentDescription: nil, pointSize: size, weight: weight, tint: ink) }
    }
    Box(Modifier.fillMaxWidth().height(MacMenuLayout.row)
            .drawBehind { s in
                if lit { s.drawContinuousRect(fill, topLeft: CGPoint(x: 5, y: 0), size: CGSize(width: s.size.width - 10, height: s.size.height), cornerRadius: 8) }
            }
            .clickable(press, enabled: !item.isDisabled, role: .button)
            .semantics { if item.isChecked { $0.selected = true }; if let subtitle = item.subtitle { $0.hint = subtitle } }, contentAlignment: .centerStart) {      // not drawn, but read
        if item.isChecked { icon("checkmark", x: 15, size: 12, weight: .semibold) }
        if let image = item.systemImage { icon(image, x: layout.icon, size: 11, weight: .medium) }
        Text(item.title, modifier: .padding(start: layout.text, end: MacMenuLayout.trailing), style: Mac.text(), color: ink, maxLines: 1)
    }
}

/// A right click (or a click with Control held) opens the menu at the pointer.
func MacContextMenu(items: [MenuItem], modifier: Modifier, file: StaticString, line: UInt, column: UInt, content: @escaping () -> Void) {
    let open = remember(file: file, line: line, column: column) { mutableStateOf(false) }
    let anchor = remember(file: file, line: line, column: column) { NodeAnchor() }
    let point = remember(file: file, line: line, column: column) { Ref(CGPoint.zero) }
    let track = remember(file: file, line: line, column: column) { MacMenuTrack() }
    Box(modifier.then(NodeAnchor.Element(anchor: anchor))
            .pointerInput("mac-context-menu") { s in
                try await s.openMacMenu(track, secondary: true, origin: { anchor.frame?.origin }) { point.value = $0; open.value = true }
            }
            .semantics { s in s.onLongClick(label: "Show menu") { open.value = true; return true } }) {
        content()
        MacMenu(items: items, isPresented: open.binding, at: { anchor.frame.map { .point(CGPoint(x: $0.minX + point.value.x, y: $0.minY + point.value.y)) } }, track: track,
                file: file, line: line, column: column)
    }
}
#endif
