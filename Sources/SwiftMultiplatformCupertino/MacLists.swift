#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

// Rows and headers of lists on the Mac. `List`, `Form`, `Section` and `ListRow` draw these where `LocalControlLook` is `.mac`.

/// A list section's header: small gray text, or in a form the bold title above the box. In a sidebar it folds the section.
func MacSectionHeader(_ title: String, style: ListStyle, inset: CGFloat, expanded: Bool?, toggle: Callback?, modifier: Modifier) {
    let dark = LocalColorScheme.current.isDark
    var m = modifier.fillMaxWidth()
    if let toggle, let expanded {
        m = m.clickable(interactionSource: nil, indication: nil, role: .button) { toggle() }
            .semantics {
                $0.stateDescription = expanded ? "expanded" : "collapsed"
                if expanded { $0.collapse { toggle(); return true } } else { $0.expand { toggle(); return true } }
            }
    }
    let form = style.hasCard, side = style == .sidebar, ground = Mac.ground(dark), rule = ListMetrics.macRule(style, dark)
    if !form, !side {
        // Stays at the top while its rows scroll under it, with a line below.
        m = m.drawBehind { s in
            let x: CGFloat = style == .plain ? 0 : inset
            s.drawRect(ground, size: s.size)
            s.drawRect(rule, topLeft: CGPoint(x: x, y: s.size.height - 1), size: CGSize(width: s.size.width - 2 * x, height: 1))
        }
    }
    Box(m.semantics { $0.heading() }.heightIn(min: form ? 36 : side ? 32 : 28)
            .padding(start: side ? 14 : inset, top: side ? 13 : 0, end: inset), contentAlignment: .centerStart) {
        Text(title, style: Mac.text(form ? .regular : .small), fontWeight: .semibold,
             color: form ? Mac.label(dark) : Mac.ink(dark, style == .sidebar ? 0.36 : dark ? 0.549 : 0.498), maxLines: 1)
    }
}

func MacListRow(title: String?, subtitle: String?, systemImage: String?, iconColor: Color?, value: String?, showsChevron: Bool, titleColor: Color?,
                modifier: Modifier, enabled: Bool, role: Role?, selected: Bool, style: ListStyle,
                file: StaticString, line: UInt, column: UInt, onClick: (() -> Void)?, trailing: (() -> Void)?, content: (() -> Void)?) {
    let dark = LocalColorScheme.current.isDark, active = Mac.isActive, tint = currentTint, metrics = ListMetrics.of(style)
    let sheet = style == .sidebar && LocalMacSheet.current
    let keys = LocalMacListKeys.current, focused = !sheet && active && keys?.isHere != false
    let press = rememberCallback(file: file, line: line, column: column) { keys?.take(); onClick?() }
    // The selection is the accent, a little darker; gray in an inactive window, or while the keys go elsewhere. Rounded and in from the edges, but not in a plain list.
    // A sidebar's is the plain accent since macOS 27, with a bold title.
    let bold = style == .sidebar && Mac.is27, k: Float = bold ? 1 : dark ? 0.82 : 0.88, lit = selected && focused
    let fill = focused ? Color(tint.r * k, tint.g * k, tint.b * k, tint.alpha) : Mac.ink(dark, dark ? 0.178 : 0.137)
    let ink = lit ? Color(1, 1, 1) : !enabled ? Mac.label(dark, enabled: false) : style == .sidebar && !active ? Mac.ink(dark, dark ? 0.44 : 0.35) : titleColor ?? Mac.label(dark)
    let gray = lit ? Color(1, 1, 1, 0.8) : Mac.ink(dark, dark ? 0.549 : 0.498)
    let side: CGFloat = style == .inset || style == .sidebar ? 10 : 0, corner: CGFloat = side > 0 ? 8 : 0
    // A sidebar's icons have the text's color and stay dark in an inactive window; in other lists they are tinted, and the line starts at the text.
    let sidebar = style == .sidebar, iconInk = sidebar ? Mac.label(dark) : tint
    var m = modifier.layoutId(ListRowInfo(fullBleed: true, separatorInset: metrics.pad + (systemImage == nil ? 0 : 22), hidesSeparator: selected && side > 0))
        .fillMaxWidth().heightIn(min: metrics.rowMin)
        .drawBehind { s in
            let box = CGRect(x: side, y: 0, width: s.size.width - 2 * side, height: s.size.height)
            if selected, sheet { MacWindowSheet.selection(s, box, dark) }
            else if selected { s.drawContinuousRect(fill, topLeft: box.origin, size: box.size, cornerRadius: corner) }
            else if press.isPressed { s.drawContinuousRect(Mac.ink(dark, 0.05), topLeft: box.origin, size: box.size, cornerRadius: corner) }
        }
    if onClick != nil, enabled { m = m.clickable(press, role: role) }
    let isButton = onClick != nil, rtl = LocalLayoutDirection.current == .rtl
    Row(m.semantics(mergeDescendants: true) {
            if selected { $0.selected = true }
            if isButton, !enabled { $0.disabled(); if let role { $0.role = role } }
        }.padding(horizontal: metrics.pad, vertical: style.hasCard ? 10 : 4), spacing: sidebar ? 5 : 7, verticalAlignment: .center) {
        if let systemImage {
            Box(.width(sidebar ? 25 : 15), contentAlignment: .center) {
                Icon(systemName: systemImage, contentDescription: nil, pointSize: 13, tint: lit ? Color(1, 1, 1) : iconColor ?? iconInk)
            }
        }
        Column(Modifier.weight(1)) {
            CompositionLocalProvider(LocalContentColor.provides(ink)) {
                if let content { content() }
                if let title { Text(title, style: Mac.text(), fontWeight: bold && selected && !sheet ? .semiBold : nil, color: ink) }
                if let subtitle { Text(subtitle, style: Mac.text(.small), color: gray) }
            }
        }
        if let value { Text(value, style: Mac.text(), color: gray, maxLines: 1) }
        if let trailing { trailing() }
        if showsChevron, style.hasCard { Icon(systemName: rtl ? "chevron.left" : "chevron.right", contentDescription: nil, pointSize: 10, weight: .semibold, tint: gray) }
    }
}

/// The rows inside an open `DisclosureGroup` of a list: each as high as the list's own rows, a step further in.
func MacOutlineRows(_ style: ListStyle, content: @escaping () -> Void) {
    let metrics = ListMetrics.of(style), x = metrics.pad + 22
    MacLabel {
        Layout(Modifier.fillMaxWidth(), content: content) { measurables, constraints in
            let width = constraints.maxW.isFinite ? constraints.maxW : 320
            var placed: [(Placeable, CGFloat, CGFloat)] = [], y: CGFloat = 0
            for m in measurables {
                let full = ((m.parentData as? LayoutIdParentData)?.layoutId as? ListRowInfo)?.fullBleed == true
                let w = max(0, width - (full ? 13 : x + metrics.pad))
                let p = m.measure(Constraints(minW: full ? w : 0, maxW: w, minH: 0, maxH: .infinity))
                let h = full ? p.height : max(metrics.rowMin, p.height + metrics.rowExtra)
                placed.append((p, full ? 13 : x, y + (h - p.height) / 2)); y += h
            }
            return layout(width, y) { _ in for (p, x, py) in placed { p.placeRelative(x: x, y: py) } }
        }
    }
}
#endif
