#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

// The edit mode of `.sidebarAdaptable` tabs with a `TabViewCustomization` (measured on SwiftUI's, iPadOS 26.5): the bar comes back
// over the sidebar with its tabs shaking, the sidebar's rows get a circle to hide them, and nothing counts before the check mark.

enum PadTabEditLook {
    /// The sidebar makes room for the bar above it; the bar is lifted a little.
    static let down: CGFloat = 56, lift: CGFloat = 1.05
    static let shake: CGFloat = 1.2
    /// A tab let go this far from the bar isn't in it.
    static let reach: CGFloat = 24
}

/// What the user is changing. `draft` is given back by `done`.
final class TabEditor {
    enum Place: Equatable { case bar, sidebar, section(String) }
    struct Item: Equatable { var id: String, title: String, place: Place, canHide: Bool }
    struct Drag: Equatable { var item: Item, at: CGPoint }

    let isOn = mutableStateOf(false)
    let draft = mutableStateOf(TabViewCustomization())
    let drag = mutableStateOf(Optional<Drag>.none)
    /// The bar runs from the right: its order is read from there, and a row's grip is at its left.
    var rtl = false
    let amount = Animatable(Float(0), converter: .float)
    /// Where things stand, in root points: the bar and its tabs, rows, grips.
    var bar = CGRect.zero, tabs: [String: CGRect] = [:], rows: [String: CGRect] = [:], origin = CGPoint.zero
    var rowItems: [String: Item] = [:], tabItems: [String: Item] = [:], sections: [String: String] = [:]
    private var before = TabViewCustomization()

    func start(_ c: TabViewCustomization) { draft.value = c; tabs = [:]; rows = [:]; isOn.value = true }

    /// What a finger at `p` takes: a tab of the bar at once, a row after a long press.
    func item(at p: CGPoint) -> (item: Item, atOnce: Bool)? {
        if let (id, _) = tabs.first(where: { $0.value.contains(p) }), let t = tabItems[id] { return (t, true) }
        if let (id, _) = rows.first(where: { $0.value.contains(p) }), let t = rowItems[id] { return (t, false) }
        return nil
    }

    func begin(_ item: Item, at p: CGPoint) { before = draft.value; drag.value = Drag(item: item, at: p) }

    func move(to p: CGPoint) {
        guard var d = drag.value else { return }
        d.at = p; drag.value = d
        var c = draft.value
        if case .section(let section) = d.item.place {
            let mates = sections.filter { $0.value == section && $0.key != d.item.id }.compactMap { id, _ in rows[id].map { (id, $0.midY) } }.sorted { $0.1 < $1.1 }
            var order = mates.map(\.0)
            order.insert(d.item.id, at: mates.filter { $0.1 < p.y }.count)
            c.tabOrder[section] = order
        } else if bar.insetBy(dx: -PadTabEditLook.reach, dy: -PadTabEditLook.reach).contains(p) {
            let others = tabItems.keys.filter { $0 != d.item.id }.compactMap { id in tabs[id].map { (id, $0.midX) } }.sorted { rtl ? $0.1 > $1.1 : $0.1 < $1.1 }
            var order = others.map(\.0)
            order.insert(d.item.id, at: others.filter { rtl ? $0.1 > p.x : $0.1 < p.x }.count)
            c.barOrder = order; c.bar[d.item.id] = true
        } else if d.item.canHide {
            c.bar[d.item.id] = false
        }
        if c != draft.value { draft.value = c }
    }

    func end(dropped: Bool) {
        if !dropped { draft.value = before }
        drag.value = nil
    }

    /// Hides a tab in the sidebar and in the bar, or shows it again.
    func toggle(_ id: String, isVisible: Bool) {
        var c = draft.value
        // Shown again, the bar goes back to what the tab says of itself: `true` would pull a section's tab into it.
        c.sidebar[id] = !isVisible; c.bar[id] = isVisible ? false : nil
        draft.value = c
    }
}

extension Modifier {
    /// The finger may take a tab from the bar or a row from the sidebar. On the view that holds both, which stands still.
    __consuming func editTabs(_ editor: TabEditor) -> Modifier {
        pointerInput("edit-tabs", ObjectIdentifier(editor)) { s in
            try await s.awaitEachGesture { g in
                let down = try await g.awaitFirstDown(requireUnconsumed: false)
                func root(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + editor.origin.x, y: p.y + editor.origin.y) }
                guard let hit = editor.item(at: root(down.position)) else { return }
                let start = hit.atOnce ? try await g.awaitTouchSlopOrCancellation(down.id) { c, _ in c.consume() } : try await g.awaitLongPressOrCancellation(down.id)
                guard let start else { return }
                editor.begin(hit.item, at: root(start.position))
                let ended = try await g.drag(start.id) { c in editor.move(to: root(c.position)); c.consume() }
                editor.end(dropped: ended)
            }
        }
    }
}

/// The bar while it is edited, and what the finger carries.
func PadTabEditBar(_ editor: TabEditor, entries: [TabRegistry.Entry], top: CGFloat, file: StaticString, line: UInt, column: UInt) {
    let colors = LocalColorScheme.current, dark = colors.isDark, ink = GlassInk.label(dark, symbol: true)
    let tabs = PadTab.bar(entries, editor.draft.value), carried = editor.drag.value?.item.id
    editor.tabItems = Dictionary(tabs.compactMap { t in t.movableID.map { ($0, TabEditor.Item(id: $0, title: t.title, place: .bar, canHide: t.behavior == .automatic)) } }, uniquingKeysWith: { a, _ in a })
    editor.tabs = editor.tabs.filter { editor.tabItems[$0.key] != nil }
    editor.rtl = LocalLayoutDirection.current == .rtl
    let still = CupertinoMotion.reduceMotion
    let shake = rememberInfiniteTransition(file: file, line: line, column: column)
        .animateFloat(initialValue: -1, targetValue: 1, animationSpec: .infiniteRepeatable(tween(durationMillis: 125, easing: EaseInOut), repeatMode: .reverse), file: file, line: line, column: column)
    let fill = dark ? Color(1, 1, 1, 0.14) : Color(0, 0, 0, 0.08)
    Box(Modifier.fillMaxWidth().padding(top: top).graphicsLayer {
            let a = max(0, CGFloat(editor.amount.asState.value))
            $0.alpha = min(1, a); $0.scaleX = 1 + (PadTabEditLook.lift - 1) * a; $0.scaleY = $0.scaleX
        }, contentAlignment: .topCenter) {
        Row(Modifier.empty.height(PadTabLook.height)
                .onGloballyPositioned(file: file, line: line, column: column) { editor.bar = $0.layoutRect }
                .drawBehind { s in
                    var g = Pad.panel(s.size, radius: s.size.height / 2, dark: dark, amount: 1)
                    if !dark { g.barShadow(3.5) }
                    s.drawGlass(g)
                }
                .padding(PadTabLook.edge).semantics { $0.collectionInfo = CollectionInfo(rowCount: 1, columnCount: tabs.count); $0.paneTitle = "Edit Tab Bar" }) {
            for (i, tab) in tabs.enumerated() {
                key(tab.key) {
                    let id = tab.movableID
                    Box(Modifier.empty.height(PadTabLook.item).padding(horizontal: id == nil ? 0 : 3)
                            .onGloballyPositioned { if let id { editor.tabs[id] = $0.layoutRect } }
                            .graphicsLayer {
                                $0.alpha = id != nil && id == carried ? 0 : 1
                                if id != nil, !still { $0.rotationZ = CGFloat(shake.value) * (i % 2 == 0 ? 1 : -1) * PadTabEditLook.shake }
                            }
                            .then(id == nil ? .empty : Modifier.empty.background(fill, shape: .rounded(percent: 50)))
                            .semantics(mergeDescendants: true) {
                                $0.contentDescription = tab.title
                                guard let id else { return $0.disabled() }
                                // Without dragging, for VoiceOver.
                                var actions = [CustomAccessibilityAction(label: "Move Left") { editor.step(id, by: -1) }, CustomAccessibilityAction(label: "Move Right") { editor.step(id, by: 1) }]
                                if tab.behavior == .automatic { actions.append(CustomAccessibilityAction(label: "Remove from Tab Bar") { editor.draft.value.bar[id] = false; return true }) }
                                $0.customActions = actions
                            }, contentAlignment: .center) {
                        let side: CGFloat = id == nil ? 16 : 15.4
                        if tab.isSearch { Icon(systemName: tab.systemImage, contentDescription: nil, modifier: .padding(horizontal: side - 2), pointSize: 17, weight: .medium, tint: id == nil ? ink.copy(alpha: 0.3) : ink) }
                        else { Text(tab.title, modifier: .padding(horizontal: side), size: 17, fontWeight: .medium, color: id == nil ? ink.copy(alpha: 0.3) : ink, maxLines: 1) }
                    }
                }
            }
        }
    }
    if let d = editor.drag.value {
        Box(Modifier.empty.layout { m, c in
                let p = m.measure(Constraints(minW: 0, maxW: c.maxW, minH: 0, maxH: c.maxH))
                return SwiftMultiplatform.layout(c.maxW, c.maxH) { _ in
                    let at = editor.drag.value?.at ?? d.at
                    p.place(x: at.x - editor.origin.x - p.width / 2, y: at.y - editor.origin.y - p.height / 2)
                }
            }.semantics { $0.hideFromAccessibility() }) {
            Box(Modifier.shadow(12, shape: .rounded(percent: 50)).background(dark ? Color(0.23, 0.23, 0.24) : Color(0.98, 0.98, 0.98), shape: .rounded(percent: 50)).height(40), contentAlignment: .center) {
                Text(d.item.title, modifier: .padding(horizontal: 18), size: 17, fontWeight: .medium, color: ink, maxLines: 1)
            }
        }
    }
}

extension TabEditor {
    /// One place along in the bar.
    func step(_ id: String, by n: Int) -> Bool {
        var order = tabItems.keys.compactMap { id in tabs[id].map { (id, $0.midX) } }.sorted { rtl ? $0.1 > $1.1 : $0.1 < $1.1 }.map(\.0)
        // `n` is in places on the screen: -1 is to the left.
        let n = rtl ? -n : n
        guard let i = order.firstIndex(of: id), order.indices.contains(i + n) else { return false }
        order.swapAt(i, i + n); draft.value.barOrder = order
        return true
    }
    /// One row up or down in its section, as its grip drags it.
    func step(_ id: String, in section: String, by n: Int) -> Bool {
        var order = sections.filter { $0.value == section }.compactMap { id, _ in rows[id].map { (id, $0.midY) } }.sorted { $0.1 < $1.1 }.map(\.0)
        guard let i = order.firstIndex(of: id), order.indices.contains(i + n) else { return false }
        order.swapAt(i, i + n); draft.value.tabOrder[section] = order
        return true
    }
}

/// A row of the sidebar while it is edited.
func PadSidebarEditRow(_ editor: TabEditor, entry: TabRegistry.Entry, section: String?) {
    let colors = LocalColorScheme.current, dark = colors.isDark, tint = currentTint, ink = GlassInk.label(dark, symbol: false)
    guard let id = entry.customizationID, entry.customizationBehavior != .disabled else {
        return Row(Modifier.fillMaxWidth().height(44).semantics(mergeDescendants: true) { $0.disabled() }, verticalAlignment: .center) {
            Box(Modifier.width(54.5).padding(start: 5.5), contentAlignment: .center) { Icon(systemName: entry.systemImage, contentDescription: nil, pointSize: 17, scale: .large, tint: ink) }
            Text(entry.title, size: 17, color: ink, maxLines: 1)
        }
    }
    let shown = editor.draft.value.sidebar[id] ?? (entry.defaultSidebarVisibility != .hidden), canHide = entry.customizationBehavior == .automatic
    // The row goes to the bar, its grip along the section.
    editor.rowItems[id] = TabEditor.Item(id: id, title: entry.title, place: .sidebar, canHide: canHide)
    let grip = section.map { TabEditor.Item(id: id, title: entry.title, place: .section($0), canHide: canHide) }
    editor.sections[id] = section
    editor.rtl = LocalLayoutDirection.current == .rtl
    DisposableEffect(id) { { editor.rowItems[id] = nil; editor.rows[id] = nil; editor.sections[id] = nil } }
    let isCarried = grip != nil && editor.drag.value?.item == grip
    Row(Modifier.fillMaxWidth().height(44).onGloballyPositioned { editor.rows[id] = $0.layoutRect }
            .graphicsLayer { $0.alpha = isCarried ? 0.35 : 1 }
            .drawBehind { s in
                if shown { s.drawRoundRect(dark ? Color(1, 1, 1, 0.11) : Color(0, 0, 0, 0.12), topLeft: .zero, size: s.size, cornerRadius: 22) }
            }
            .then(canHide ? .clickable(interactionSource: nil, indication: nil, role: .checkbox) { editor.toggle(id, isVisible: shown) } : .empty)
            .semantics(mergeDescendants: true) { $0.selected = shown }, verticalAlignment: .center) {
        Box(Modifier.width(48).padding(start: 12), contentAlignment: .center) {
            if canHide {
                Box(Modifier.empty.size(21.5).drawBehind { s in
                    if shown { s.drawCircle(tint, radius: s.size.width / 2, center: CGPoint(x: s.size.width / 2, y: s.size.height / 2)) }
                    else { s.drawCircle(colors.tertiaryLabel, radius: s.size.width / 2 - 1.5, center: CGPoint(x: s.size.width / 2, y: s.size.height / 2), style: .stroke(width: 1.5)) }
                }, contentAlignment: .center) {
                    if shown { Icon(systemName: "checkmark", contentDescription: nil, pointSize: 10.5, weight: .semibold, tint: Color(1, 1, 1)) }
                }
            }
        }
        Box(Modifier.width(42.5).padding(end: 7), contentAlignment: .center) { Icon(systemName: entry.systemImage, contentDescription: nil, pointSize: 17, scale: .large, tint: shown ? tint : ink) }
        Text(entry.title, modifier: Modifier.empty.weight(1), size: 17, color: ink.copy(alpha: shown ? 0.85 : nil), maxLines: 1)
        if let grip, let section {
            // It belongs to the row that moves: its place on screen is asked for at every step.
            func root(_ p: CGPoint) -> CGPoint { let r = editor.rows[id] ?? .zero; return CGPoint(x: (editor.rtl ? r.minX : r.maxX - 60) + p.x, y: r.minY + p.y) }
            Box(Modifier.empty.size(60, 44).pointerInput("grip", id) { s in
                try await s.detectDragGestures(onDragStart: { editor.begin(grip, at: root($0)) }, onDragEnd: { editor.end(dropped: true) }, onDragCancel: { editor.end(dropped: false) },
                                               onDrag: { c, _ in editor.move(to: root(c.position)); c.consume() })
            }.semantics {
                $0.contentDescription = "Reorder \(entry.title)"
                $0.customActions = [CustomAccessibilityAction(label: "Move Up") { editor.step(id, in: section, by: -1) },
                                    CustomAccessibilityAction(label: "Move Down") { editor.step(id, in: section, by: 1) }]
            }.drawBehind { s in
                for y in [-5.0, 0, 5] { s.drawRect(dark ? colors.tertiaryLabel : Color(0, 0, 0, 0.21), topLeft: CGPoint(x: 19.5, y: s.size.height / 2 + y - 0.5), size: CGSize(width: 21.5, height: 1)) }
            }) {}
        }
    }
}
#endif
