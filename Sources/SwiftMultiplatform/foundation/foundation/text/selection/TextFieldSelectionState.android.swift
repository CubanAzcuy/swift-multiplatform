/*
 * Copyright 2023 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

// Handles, menu and magnifier of the focused field. Behaviour from androidx.compose.foundation 1.12.1: TextFieldSelectionState,
// SelectionAdjustment.CharacterWithWordAccelerate, TextFieldMagnifier. Kotlin shows what `overlays` says: each handle in a window of
// its own, the menu as Android's floating toolbar.

enum TextToolbarState { case none, cursor, selection }
/// The numbers are AndroidTextContextMenuToolbarProvider's.
public enum TextMenuItem: Int32 {
    case cut = 0, copy, paste, selectAll, autofill
    var key: TextContextMenuKeys {
        switch self {
        case .cut: return .cut
        case .copy: return .copy
        case .paste: return .paste
        case .selectAll: return .selectAll
        case .autofill: return .autofill
        }
    }
}

/// What Kotlin has to show, in pixels of the host view. `words` is the order AndroidTextFieldOverlays reads.
struct TextFieldOverlays: Equatable {
    struct Handle: Equatable { var x: Int32, y: Int32, left: Bool }
    var handles: [Handle?] = [nil, nil, nil], color: Int32 = 0
    /// Where the menu points, and which items it has (a bit for each TextMenuItem).
    var menu: CGRect?, items: Int32 = 0, selection = TextRange(0), text = ""
    /// The names of the app's own items.
    var extra: [String] = []
    var magnifier: CGPoint?
    static let hidden = TextFieldOverlays()
    var words: [Int32] {
        func f(_ v: CGFloat) -> Int32 { Int32(bitPattern: Float(v).bitPattern) }
        var o: [Int32] = [color]
        for h in handles { o += h.map { [1, $0.x, $0.y, $0.left ? 1 : 0] } ?? [0, 0, 0, 0] }
        o += menu.map { [1, f($0.minX), f($0.minY), f($0.maxX), f($0.maxY), items] } ?? [0, 0, 0, 0, 0, 0]
        return o + (magnifier.map { [1, f($0.x), f($0.y)] } ?? [0, 0, 0])
    }
}

final class AndroidTextFieldSelection {
    unowned let field: AndroidTextField
    init(_ f: AndroidTextField) { field = f }

    var showCursorHandle = false { didSet { changed() } }
    var toolbar = TextToolbarState.none { didSet { changed() } }
    /// A mouse selects: no handles.
    var mouse = false { didSet { changed() } }
    /// The handle in use, also while a long press selects; the finger in root coordinates.
    private(set) var dragging: TextHandleKind?
    private var dragPosition = CGPoint.zero
    /// A finger selects in the text itself: no handles until it is up.
    var direct = false { didSet { changed() } }
    /// A key of a hardware keyboard ends direct touch: the cursor's handle goes.
    func hardwareKey() { if showCursorHandle { showCursorHandle = false } }
    var handleColor: Int32 = 0
    /// The app's own menu, where it provides one.
    let appMenu = ToolbarRequester()
    private var lastText: String?
    private var previousRaw = -1, previousLayout: (start: Int, end: Int, isStart: Bool)?
    private func changed() { field.host?.requestFrame() }

    func setDragging(_ h: TextHandleKind, _ p: CGPoint) { dragging = h; dragPosition = p; changed() }
    func clearDragging() { dragging = nil; previousRaw = -1; changed() }
    func focusChanged(_ on: Bool) {
        lastText = field.state.text
        if !on { showCursorHandle = false; dragging = nil; direct = false }
        changed()
    }
    func deselect() {
        if !field.state.selection.collapsed { field.select(TextRange(field.state.selection.end)) }
        showCursorHandle = false; toolbar = .none
    }

    // MARK: What to show

    private var shownSelection: TextRange { TextRange(field.d(field.state.selection.start), field.d(field.state.selection.end)) }
    /// The bottom of the cursor or of an end of the selection, in text coordinates (getSelectionHandleCoordinates).
    private func position(_ k: TextHandleKind) -> CGPoint {
        guard let l = field.layout else { return .zero }
        if k == .cursor { let r = field.cursorRect(); return CGPoint(x: r.midX, y: r.maxY) }
        let s = shownSelection, o = k == .start ? s.start : s.end, line = l.getLineForOffset(o)
        let x = l.getHandleHorizontal(o, before: (k == .start) == s.reversed)
        return CGPoint(x: min(max(0, x), l.size.width), y: min(max(0, l.getLineBottom(line)), l.size.height))
    }
    private func root(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + field.textOrigin.x, y: p.y + field.textOrigin.y) }
    private func inside(_ p: CGPoint, _ r: CGRect) -> Bool { p.x >= r.minX && p.x <= r.maxX && p.y >= r.minY && p.y <= r.maxY }

    func overlays(nanos: Int64) -> TextFieldOverlays {
        let st = field.state, px = textScale
        if let t = lastText, !t.sameCharacters(st.text) { lastText = st.text; if showCursorHandle { showCursorHandle = false }; if toolbar != .none { toolbar = .none } }
        var appMenuShows = false
        defer { if !appMenuShows { appMenu.hide() } }
        guard field.enabled, field.focused || direct, let l = field.layout else { spring = nil; return .hidden }
        var out = TextFieldOverlays()
        out.color = handleColor
        let sel = shownSelection, visible = field.visibleText
        func handle(_ k: TextHandleKind, left: Bool) {
            var p = root(position(k))
            guard dragging == k || inside(p, visible) else { return }
            if k != .cursor { p.x = min(max(p.x, visible.minX), visible.maxX); p.y = min(max(p.y, visible.minY), visible.maxY) }
            let origin = field.shown(field.textOrigin), at = field.shown(p)
            let o = CGPoint(x: (origin.x * px).rounded(), y: (origin.y * px).rounded())
            // Kotlin's round: halves go up, also a half that lost a little on its way through points.
            out.handles[Int(k.rawValue)] = .init(x: Int32(o.x + ((at.x - origin.x) * px + 0.5 + 1.0 / 1024).rounded(.down)), y: Int32(o.y + ((at.y - origin.y) * px + 0.5 + 1.0 / 1024).rounded(.down)), left: left)
        }
        // The keyboard's composing text is not a selection, but as in Compose handles stay while it exists.
        if !direct && !mouse {
            if sel.collapsed { if showCursorHandle, !st.text.isEmpty { handle(.cursor, left: false) } }
            else {
                func ltr(_ o: Int) -> Bool { (l.getBidiRunDirection(o) == .ltr) != sel.reversed }
                handle(.start, left: ltr(sel.start)); handle(.end, left: !ltr(max(sel.end - 1, 0)))
            }
        }
        if field.focused, dragging == nil, toolbar == (sel.collapsed ? .cursor : .selection) {
            var r: CGRect
            if sel.collapsed { r = field.cursorRect().offsetBy(dx: field.textOrigin.x, dy: field.textOrigin.y) }
            else {
                let a = root(position(.start)), b = root(position(.end))
                let top = min(root(l.getCursorRect(sel.start).origin).y, root(l.getCursorRect(sel.end).origin).y), x = min(a.x, b.x)
                r = CGRect(x: x, y: top, width: a.x == b.x ? 1 / px : abs(a.x - b.x), height: max(a.y, b.y) - top)
            }
            if r.minX < visible.maxX, r.maxX > visible.minX, r.minY < visible.maxY, r.maxY > visible.minY {
                r = field.shown(r.intersection(visible))
                let items = cachedItems()
                appMenu.rootContentBounds = { r }
                appMenu.systemItems = { [weak self] in self?.systemItems(items) ?? [] }
                appMenu.onClose = { [weak self] in self?.toolbar = .none }
                if appMenu.show(field.textNode) { appMenuShows = true } else {
                    out.menu = CGRect(x: r.minX * px, y: r.minY * px, width: r.width * px, height: r.height * px)
                    out.items = items
                    out.selection = TextRange(sel.min, sel.max); out.text = field.secure ? "" : st.text
                    if let m = field.textNode?.textMenu(out.items) { out.items = m.items; extraItems = m.extra; out.extra = m.extra.map(\.label) }
                }
            }
        }
        out.magnifier = follow(magnifierCenter(l, sel, visible), nanos).map { let p = field.shown($0); return CGPoint(x: p.x * px, y: p.y * px) }
        return out
    }

    // MARK: Magnifier

    /// Kotlin tells how wide Android's magnifier is, in points.
    var magnifierWidth: CGFloat = 0
    private func magnifierCenter(_ l: TextLayoutResult, _ sel: TextRange, _ visible: CGRect) -> CGPoint? {
        guard let dragging, !field.state.text.isEmpty else { return nil }
        let line = l.getLineForOffset(dragging == .end ? sel.end : sel.start), x = dragPosition.x - field.textOrigin.x
        let c = min(max(x, l.getLineLeft(line)), l.getLineRight(line))
        if magnifierWidth > 0, abs(x - c) > magnifierWidth / 2 { return nil }
        let p = root(CGPoint(x: c, y: (l.getLineTop(line) + l.getLineBottom(line)) / 2))
        return CGPoint(x: min(max(p.x, visible.minX), visible.maxX), y: min(max(p.y, visible.minY), visible.maxY))
    }
    /// It follows the finger sideways at once, and springs from line to line (SpringSpec: critically damped, stiffness 1500).
    private var spring: (at: CGPoint, v: CGPoint, nanos: Int64)?
    private func follow(_ target: CGPoint?, _ nanos: Int64) -> CGPoint? {
        guard let target else { spring = nil; return nil }
        guard var s = spring, s.at.y != target.y else { spring = (target, .zero, nanos); return target }
        // At rest its time is old (frames come on demand): it starts with one frame's, as Compose's animation does.
        let w = CGFloat(1500).squareRoot(), t = s.v == .zero ? 1.0 / 60 : min(CGFloat(nanos - s.nanos) / 1e9, 0.1), e = exp(-w * t)
        func step(_ x: CGFloat, _ v: CGFloat, _ to: CGFloat) -> (CGFloat, CGFloat) {
            let d = x - to, b = v + w * d
            return (to + (d + b * t) * e, (b - w * (d + b * t)) * e)
        }
        let a = step(s.at.x, s.v.x, target.x), b = step(s.at.y, s.v.y, target.y)
        s = (CGPoint(x: a.0, y: b.0), CGPoint(x: a.1, y: b.1), nanos)
        if abs(s.at.x - target.x) < 0.01, abs(s.at.y - target.y) < 0.01 { s = (target, .zero, nanos) }
        spring = s
        field.host?.requestFrame()
        return s.at
    }

    // MARK: Dragging a handle

    private var down = CGPoint.zero, last = CGPoint.zero, moved = false, dragFrom = CGPoint.zero
    /// `p` is on the screen, so that it doesn't matter that the handle's window moves along. All in points.
    func touch(_ k: TextHandleKind, action: Int32, at p: CGPoint, slop: CGFloat) {
        switch action {
        case 0:
            down = p; last = p; moved = false
            if k != .cursor { setDragging(k, adjusted(k)) }
        case 2:
            var by = CGPoint(x: p.x - last.x, y: p.y - last.y)
            last = p
            if !moved {
                let d = CGPoint(x: p.x - down.x, y: p.y - down.y), n = hypot(d.x, d.y)
                guard n >= slop, n > 0 else { return }
                moved = true; dragFrom = adjusted(k); previousRaw = -1
                by = CGPoint(x: d.x - d.x / n * slop, y: d.y - d.y / n * slop)
            }
            dragFrom.x += by.x; dragFrom.y += by.y
            setDragging(k, dragFrom)
            drag(k)
        default:
            if action == 1, !moved, k == .cursor { toolbar = toolbar == .cursor ? .none : .cursor }
            clearDragging()
        }
    }
    /// A handle hangs from the bottom of its line; one pixel up is in the line.
    private func adjusted(_ k: TextHandleKind) -> CGPoint { var p = root(position(k)); p.y -= 1 / textScale; return p }

    private func drag(_ k: TextHandleKind) {
        guard let l = field.layout else { return }
        let o = l.getOffsetForPosition(CGPoint(x: dragPosition.x - field.textOrigin.x, y: dragPosition.y - field.textOrigin.y)), was = field.state.selection
        if k == .cursor {
            let r = TextRange(field.s(o))
            if r != was { field.select(r); field.host?.ime(.hapticTextHandleMove) }
            return
        }
        let sel = shownSelection, a = k == .start ? o : sel.start, b = k == .start ? sel.end : o
        let new = accelerated(l, a, b, isStart: k == .start, previous: sel.collapsed ? nil : sel)
        if new.min != sel.min || new.max != sel.max { field.host?.ime(.hapticTextHandleMove) }
        if sel.collapsed || !new.collapsed { field.select(TextRange(field.s(new.start), field.s(new.end))) }
    }
    func remember(raw a: Int, _ b: Int) { previousLayout = (a, b, false); previousRaw = b }

    /// SelectionAdjustment.CharacterWithWordAccelerate: whole words while the selection grows, characters while it shrinks.
    private func accelerated(_ l: TextLayoutResult, _ a: Int, _ b: Int, isStart: Bool, previous: TextRange?) -> TextRange {
        guard let previous else { previousLayout = (a, b, isStart); previousRaw = isStart ? a : b; return field.shownWords(a, b) }
        if let p = previousLayout, p == (a, b, isStart) { return previous }
        let raw = isStart ? a : b, other = isStart ? b : a, before = isStart ? previous.start : previous.end, old = previousRaw
        defer { previousLayout = (a, b, isStart); previousRaw = raw }
        let line = l.getLineForOffset(raw), crossed = a > b, n = field.shownText.utf16.count
        func snapped() -> Int {
            let w = l.getWordBoundary(raw)
            let s = l.getLineForOffset(w.start) == line ? w.start : l.getLineStart(line), e = l.getLineForOffset(w.end) == line ? w.end : l.getLineEnd(line)
            if s == other { return e }
            if e == other { return s }
            return isStart != crossed ? (raw <= e ? s : e) : (raw >= s ? e : s)
        }
        func boundary() -> Int {
            if raw == old { return before }
            if line != l.getLineForOffset(max(0, old)) { return snapped() }
            let growing = old == -1 || (isStart != crossed ? raw < old : raw > old)
            if !growing { return raw }
            let w = l.getWordBoundary(before)
            return before == w.start || before == w.end ? snapped() : raw
        }
        var end = boundary()
        if end == before { return previous }
        if end == other, n > 0 {        // never nothing: one character stays selected
            let t = field.shownText
            end = raw == 0 ? t.findFollowingBreak(0) : raw == n ? t.findPrecedingBreak(n) : isStart != previous.reversed ? t.findPrecedingBreak(raw) : t.findFollowingBreak(raw)
        }
        return isStart ? TextRange(end, previous.end) : TextRange(previous.start, end)
    }

    // MARK: Menu

    /// The system's items for the selection, a bit for each TextMenuItem.
    /// `availableItems` while nothing of the field changes: asked at every frame, it transforms the whole text.
    private var menuItems: (text: String, shown: TextRange, editable: Bool, secure: Bool, items: Int32)?
    private func cachedItems() -> Int32 {
        let text = field.state.text, shown = shownSelection
        if let c = menuItems, c.shown == shown, c.editable == field.editable, c.secure == field.secure, c.text.sameCharacters(text) { return c.items }
        let items = availableItems()
        menuItems = (text, shown, field.editable, field.secure, items)
        return items
    }
    private func availableItems() -> Int32 {
        let sel = shownSelection
        // All selected: of the value's own text in a value-based field, of the shown text otherwise.
        let full = field.valueBased ? field.state.selection.length == field.state.text.utf16.count : sel.length == field.shownText.utf16.count, copy = !sel.collapsed && !field.secure
        return (copy && field.editable ? 1 : 0) | (copy ? 2 : 0) | (field.editable ? 4 : 0) | (full ? 0 : 8) | (field.editable && sel.collapsed ? 16 : 0)
    }
    private func systemItems(_ items: Int32) -> [TextContextMenuItem] {
        [TextMenuItem.cut, .copy, .paste, .selectAll, .autofill].filter { items & 1 << $0.rawValue != 0 }
            .map { i in textContextMenuSystemItem(i.key) { [weak self] in self?.perform(i) } }
    }
    /// The system's items, with what Android recognises in the selection and other apps' items (never for a password).
    private func dropdownItems() -> [TextContextMenuComponent] {
        // No Paste with nothing to paste, as the floating toolbar has it (Compose's canShowPasteMenuItem).
        let paste = !(field.host?.clipboard(nil) ?? "").isEmpty || field.textNode?.receiveContentConfiguration() != nil
        let system = systemItems(paste ? availableItems() : availableItems() & ~4)
        if field.secure { return system }
        return platformTextContextMenuItems(system, text: field.shownText, selection: shownSelection, editable: field.editable)
    }
    /// What the floating toolbar gives other apps and the text classifier: the text as shown and the selection in it, as
    /// Compose's `getContextTextAndSelection`; nothing of a password. (The keyboard's text is the value's own in a value-based field.)
    var menuText: String {
        if field.secure { return "0 0\t" }
        let s = shownSelection
        return "\(s.min) \(s.max)\t\(field.shownText)"
    }
    func contextMenuData() -> TextContextMenuData {
        let system = dropdownItems()
        return field.textNode?.textContextMenuData(system) ?? TextContextMenuData(components: system)
    }
    /// A right click with the app's own dropdown menu; false without one.
    func showDropdownMenu(_ root: CGPoint) -> Bool {
        field.textNode?.showTextContextMenuOnSecondaryClick(root) { [weak self] in self?.dropdownItems() ?? [] } ?? false
    }

    /// What `appendTextContextMenuComponents` added to the menu that shows.
    private(set) var extraItems: [TextContextMenuItem] = []
    struct MenuSession: TextContextMenuSession { let end: () -> Void; func close() { end() } }
    func performExtra(_ i: Int) {
        guard extraItems.indices.contains(i) else { return }
        extraItems[i].onClick(MenuSession { [weak self] in self?.toolbar = .none })
    }

    func perform(_ item: TextMenuItem) {
        switch item {
        case .cut: field.cut(); toolbar = .none
        case .copy: field.copy(); field.select(TextRange(field.state.selection.max)); toolbar = .none
        case .paste: field.paste(); toolbar = .none
        case .selectAll: field.select(TextRange(0, field.state.text.utf16.count)); toolbar = .selection
        case .autofill: field.requestAutofill(); toolbar = .none
        }
    }
}
#endif
