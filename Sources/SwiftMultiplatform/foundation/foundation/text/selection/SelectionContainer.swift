/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit

// androidx.compose.foundation.text.selection: SelectionContainer / DisableSelection.
//
// Texts inside a SelectionContainer register with its SelectionManager (LocalSelectionRegistrar). A long
// press selects the word under the finger (dragging extends it, across texts), the iOS lollipop handles
// adjust either end, a tap clears, and the native edit menu (UIEditMenuInteraction) offers Copy / Select All.
// Texts are ordered by position (top-to-bottom, then leading edge), so a selection can span several texts.

/// How long a finger rests on text before it selects: a little sooner than the 500 ms other long presses take.
let TextLongPressMillis: Int64 = 400

/// One selectable text (a BasicText inside a SelectionContainer).
final class Selectable {
    /// Compose's selectable id: the same through a restore for a text that had a selection.
    let id: Int64
    init(_ id: Int64) { self.id = id }
    var text: AnnotatedString = AnnotatedString("")
    var layout: TextLayoutResult?
    /// Bounds in root coordinates (from the text's latest placement).
    var bounds: CGRect = .zero
}

/// A selection end: a text and a UTF-16 offset in it.
/// The selection drawn by iOS 26.5, measured from a UITextView at 3x: a 16.7 pt ball whose centre sits 5 pt
/// outside the highlight, a 2 pt bar, and a highlight 0.8 pt taller than the line on each side.
enum SelectionMetrics {
    static let knobRadius: CGFloat = 25 / 3
    static let knobOffset: CGFloat = 5
    static let highlightOutset: CGFloat = 5 / 6
    static let highlightAlpha: Float = 0.21
}

extension DrawScope {
    /// One selection handle on `caret` (this scope's coordinates).
    func drawSelectionHandle(_ color: Color, caret r: CGRect, isStart: Bool) {
        let top = r.minY - SelectionMetrics.highlightOutset, bottom = r.maxY + SelectionMetrics.highlightOutset
        drawRect(color, topLeft: CGPoint(x: r.minX - 1, y: top), size: CGSize(width: 2, height: bottom - top))
        drawCircle(color, radius: SelectionMetrics.knobRadius,
                   center: CGPoint(x: r.minX, y: isStart ? top - SelectionMetrics.knobOffset : bottom + SelectionMetrics.knobOffset))
    }

    /// The highlight for a selection's line rects. Only the first and last line are outset, so the bands of
    /// neighbouring lines never overlap (which would show as a darker stripe).
    /// `exact`: the color is drawn as it is (TextSelectionColors.backgroundColor), not thinned as the tint is.
    func drawSelectionHighlight(_ color: Color, _ rects: [CGRect], offset: CGPoint, exact: Bool = false) {
        guard let top = rects.map(\.minY).min(), let bottom = rects.map(\.maxY).max() else { return }
        for r in rects {
            let y0 = r.minY == top ? r.minY - SelectionMetrics.highlightOutset : r.minY
            let y1 = r.maxY == bottom ? r.maxY + SelectionMetrics.highlightOutset : r.maxY
            drawRect(exact ? color : color.copy(alpha: SelectionMetrics.highlightAlpha),
                     topLeft: CGPoint(x: r.minX + offset.x, y: y0 + offset.y), size: CGSize(width: r.width, height: y1 - y0))
        }
    }
}

/// How selected text looks and what a pointer does with it. A Mac has a flat band as tall as the line, no handles, and the mouse
/// selects as soon as it moves. Colors: NSColor.selectedTextBackgroundColor and its unemphasized version (macOS 26.5).
struct MacSelection {
    let color: Color
    /// nil where the platform is not a Mac.
    static var current: MacSelection? {
        guard Mac.isOn else { return nil }
        let dark = LocalColorScheme.current.isDark
        if !Mac.isActive { return MacSelection(color: dark ? Color(70 / 255, 70 / 255, 70 / 255) : Color(220 / 255, 220 / 255, 220 / 255)) }
        return MacSelection(color: dark ? Color(63 / 255, 99 / 255, 139 / 255) : Color(179 / 255, 215 / 255, 1))
    }
    func draw(_ s: DrawScope, _ rects: [CGRect], offset: CGPoint) {
        for r in rects { s.drawRect(color, topLeft: CGPoint(x: r.minX + offset.x, y: r.minY + offset.y), size: r.size) }
    }
}

/// Counts clicks that follow each other in one place: 1, 2 (word), 3 (paragraph).
struct ClickCounter {
    private var last: Int64 = -10_000, at = CGPoint.zero, count = 0
    mutating func click(_ c: PointerInputChange, within: Int64) -> Int {
        let dt = c.uptimeMillis - last
        count = dt >= 0 && dt <= within && hypot(c.position.x - at.x, c.position.y - at.y) <= 4 ? count % 3 + 1 : 1
        last = c.uptimeMillis; at = c.position
        return count
    }
}

struct SelectionAnchor: Equatable {
    let selectable: Int64
    let offset: Int
}

/// Compose's `Selection` (start/end anchors; `handlesCrossed` when end precedes start).
struct TextSelection: Equatable {
    var start: SelectionAnchor
    var end: SelectionAnchor
}

/// The registrar's next selectable id. It is saved, so that ids stay the same through a restore.
final class SelectionIds {
    private var increment: Int64 = 1
    func next() -> Int64 {
        defer { increment += 1 }
        return increment
    }
    static var saver: SwiftMultiplatformRuntime.Saver<SelectionIds, Any> {
        SwiftMultiplatformRuntime.Saver(save: { Int($0.increment) as Any? }, restore: { saved in
            let ids = SelectionIds()
            ids.increment = Int64(saved as? Int ?? 1)
            return ids
        })
    }
}

public final class SelectionManager: SelectionStateHost {
    var ids = SelectionIds()
    /// A restored selection, waiting for the texts at its two ends (SelectionState.Saver's list).
    var restoring: [Int]?
    var savedSelection: [Int]? {
        guard let s = selection.untrackedValue else { return restoring }
        return [s.start.offset, Int(s.start.selectable), 0, s.end.offset, Int(s.end.selectable), 0, 0]
    }
    /// Whether the text `id` has a part of the selection, or had one in what is being restored.
    func hasSelection(_ id: Int64) -> Bool {
        guard let s = selection.untrackedValue else { return restoring.map { Int64($0[1]) == id || Int64($0[4]) == id } ?? false }
        if s.start.selectable == id || s.end.selectable == id { return true }
        return selectables.first { $0.id == id }.map { range(for: $0) != nil } ?? false
    }
    func restoreSelection() {
        guard let w = restoring else { return }
        if selection.untrackedValue != nil { restoring = nil; return }
        let start = SelectionAnchor(selectable: Int64(w[1]), offset: w[0]), end = SelectionAnchor(selectable: Int64(w[4]), offset: w[3])
        guard [start, end].allSatisfy({ a in selectables.contains { $0.id == a.selectable && $0.layout != nil } }) else { return }
        restoring = nil
        selection.value = TextSelection(start: start, end: end)
    }

    private(set) var selectables: [Selectable] = []
    let selection = mutableStateOf(nil as TextSelection?)
    /// Container origin in root coordinates, as laid out. Everything here is in that space; what meets the screen goes
    /// through `containerCoordinates`, which knows the graphicsLayers around the container.
    var containerOrigin: CGPoint = .zero
    var containerCoordinates: LayoutCoordinates?
    private func shown(_ r: CGRect) -> CGRect { containerCoordinates?.shown(r) ?? r }
    /// A point of the screen's root, in the laid-out space.
    func unshown(_ p: CGPoint) -> CGPoint { containerCoordinates?.unshown(p) ?? p }
    weak var view: UIView?
    var haptics: HapticFeedback?
    var clipboard: ClipboardManager?
    private var menu: SelectionMenu?
    /// The app's own menu, where it provides one.
    private let appMenu = ToolbarRequester()
    let loupe = TextLoupe()
    /// A finger is down on a selection handle: it owns the touch, the container's long press stays out of it.
    var handleTouched = false

    /// Shows / moves the loupe over the end being dragged (root point).
    func trackLoupe(_ root: CGPoint) {
        guard let view, let sel = selection.value, let r = caretRect(sel.end) else { return }
        let at = containerCoordinates?.shown(root) ?? root, caret = shown(r)
        if loupe.isActive { loupe.move(to: at, caret: caret) } else { loupe.begin(at: at, caret: caret, in: view) }
    }

    func register(_ s: Selectable) {
        if !selectables.contains(where: { $0 === s }) { selectables.append(s) }
        orderedDirty = true
    }
    func unregister(_ s: Selectable) {
        selectables.removeAll { $0 === s }
        orderedDirty = true
        if let sel = selection.value, sel.start.selectable == s.id || sel.end.selectable == s.id {
            selection.value = nil
        }
    }
    /// Invalidates the cached reading order (called when a text's placement changes).
    func invalidateOrdered() { orderedDirty = true }
    private var orderedCache: [Selectable] = []
    private var orderedDirty = true

    /// Texts in reading order (cached: only re-sorted when the set or a text's bounds change).
    var ordered: [Selectable] {
        if orderedDirty {
            orderedCache = selectables.filter { $0.layout != nil }.sorted {
                abs($0.bounds.minY - $1.bounds.minY) > 0.5 ? $0.bounds.minY < $1.bounds.minY : $0.bounds.minX < $1.bounds.minX
            }
            orderedDirty = false
        }
        return orderedCache
    }

    /// The text under (or nearest to) a root point and the offset there.
    func anchor(at p: CGPoint) -> SelectionAnchor? {
        let list = ordered
        guard !list.isEmpty else { return nil }
        let hit = list.first { $0.bounds.contains(p) }
            ?? list.min { dist($0.bounds, p) < dist($1.bounds, p) }
        guard let s = hit, let l = s.layout else { return nil }
        let local = CGPoint(x: p.x - s.bounds.minX, y: p.y - s.bounds.minY)
        return SelectionAnchor(selectable: s.id, offset: l.getOffsetForPosition(local))
    }
    private func dist(_ r: CGRect, _ p: CGPoint) -> CGFloat {
        let dx = max(r.minX - p.x, 0, p.x - r.maxX), dy = max(r.minY - p.y, 0, p.y - r.maxY)
        return dy * 10_000 + dx   // prefer the same line
    }

    private func index(_ id: Int64, in list: [Selectable]) -> Int? { list.firstIndex { $0.id == id } }

    /// Normalized (first, last) anchors in reading order.
    func normalized(_ sel: TextSelection, _ list: [Selectable]) -> (SelectionAnchor, SelectionAnchor)? {
        guard let a = index(sel.start.selectable, in: list), let b = index(sel.end.selectable, in: list) else { return nil }
        if a < b || (a == b && sel.start.offset <= sel.end.offset) { return (sel.start, sel.end) }
        return (sel.end, sel.start)
    }

    /// Selected range inside `s`, if any (draw phase reads the selection state).
    func range(for s: Selectable) -> Range<Int>? {
        guard let sel = selection.value else { return nil }
        let list = ordered
        guard let (first, last) = normalized(sel, list), let i = index(s.id, in: list),
              let fi = index(first.selectable, in: list), let li = index(last.selectable, in: list),
              i >= fi, i <= li else { return nil }
        let len = s.text.length
        // The text may have become shorter since.
        let a = i == fi ? min(first.offset, len) : 0
        let b = i == li ? min(last.offset, len) : len
        return a < b ? a..<b : nil
    }

    /// Compose's `getSelectedText()`: selected text of every text in range, joined by newlines.
    public func selectedText() -> String {
        ordered.compactMap { s -> String? in
            guard let r = range(for: s) else { return nil }
            return (s.text.text as NSString).substring(with: NSRange(location: r.lowerBound, length: r.count))
        }.joined(separator: "\n")
    }

    func selectWord(at p: CGPoint) {
        guard let a = anchor(at: p), let s = selectables.first(where: { $0.id == a.selectable }),
              let l = s.layout else { return }
        let w = l.getWordBoundary(a.offset)
        let end = w.length > 0 ? w.max : min(s.text.length, w.min + 1)
        selection.value = TextSelection(start: SelectionAnchor(selectable: a.selectable, offset: w.min),
                                        end: SelectionAnchor(selectable: a.selectable, offset: end))
        haptics?.performHapticFeedback(.longPress)
    }

    /// Triple tap: the paragraph (up to the line breaks) under the finger.
    func selectParagraph(at p: CGPoint) {
        guard let a = anchor(at: p), let s = selectables.first(where: { $0.id == a.selectable }) else { return }
        let text = s.text.text as NSString
        guard text.length > 0 else { return }
        var start = 0, end = 0
        text.getParagraphStart(&start, end: nil, contentsEnd: &end, for: NSRange(location: min(a.offset, text.length - 1), length: 0))
        guard end > start else { return }
        selection.value = TextSelection(start: SelectionAnchor(selectable: a.selectable, offset: start),
                                        end: SelectionAnchor(selectable: a.selectable, offset: end))
    }

    /// Whether a root point grabs handle `end` (1: start, 2: end): within a fingertip of its ball, or right on its bar.
    func isOnHandle(_ p: CGPoint, _ end: Int) -> Bool {
        guard let sel = selection.value, let (first, last) = normalized(sel, ordered),
              let r = caretRect(end == 1 ? first : last) else { return false }
        let ballY = end == 1 ? r.minY - SelectionMetrics.knobOffset : r.maxY + SelectionMetrics.knobOffset
        return hypot(p.x - r.minX, p.y - ballY) <= 20 || (abs(p.x - r.minX) <= 8 && p.y >= r.minY && p.y <= r.maxY)
    }

    /// Whether a root point is on the highlight.
    func isSelected(at p: CGPoint) -> Bool {
        ordered.contains { s in
            guard let r = range(for: s), let l = s.layout else { return false }
            return l.getSelectionRects(r.lowerBound, r.upperBound)
                .contains { $0.offsetBy(dx: s.bounds.minX, dy: s.bounds.minY).contains(p) }
        }
    }

    public func selectAll() {
        let list = ordered
        guard let f = list.first, let l = list.last else { return }
        selection.value = TextSelection(start: SelectionAnchor(selectable: f.id, offset: 0),
                                        end: SelectionAnchor(selectable: l.id, offset: l.text.length))
    }

    public func clearSelection() { restoring = nil; selection.value = nil; hideMenu() }

    /// Compose's `getSelectedTexts()`.
    public var selectedTexts: [AnnotatedString] {
        ordered.compactMap { s in range(for: s).map { s.text.subSequence($0.lowerBound, $0.upperBound) } }
    }
    public func getSelectableTexts() -> [AnnotatedString] { ordered.map(\.text) }

    public func setSelection(_ range: TextRange) {
        let list = ordered
        let lengths = list.map { $0.text.length }
        func anchor(_ offset: Int) -> SelectionAnchor? {
            SelectionState.anchor(forGlobalOffset: offset, lengths: lengths)
                .map { SelectionAnchor(selectable: list[$0.index].id, offset: $0.offset) }
        }
        guard let start = anchor(range.start), let end = anchor(range.end) else { return }
        selection.value = TextSelection(start: start, end: end)
    }

    public func extendSelectionByWord() {
        let list = ordered
        guard let current = selection.value else {
            guard let first = list.first(where: { $0.text.length > 0 }), let l = first.layout else { return }
            let id = first.id
            selection.value = TextSelection(start: SelectionAnchor(selectable: id, offset: 0),
                                            end: SelectionAnchor(selectable: id, offset: l.getWordBoundary(0).max))
            return
        }
        guard var i = index(current.end.selectable, in: list), let startIndex = index(current.start.selectable, in: list) else { return }
        let crossed = startIndex > i || (startIndex == i && current.start.offset > current.end.offset)
        var offset = current.end.offset
        if crossed {
            while offset <= 0 { if i <= 0 { return }; i -= 1; offset = list[i].text.length }
            guard let l = list[i].layout else { return }
            offset = min(l.getWordBoundary(offset - 1).min, offset - 1)
        } else {
            while offset >= list[i].text.length { if i >= list.count - 1 { return }; i += 1; offset = 0 }
            guard let l = list[i].layout else { return }
            offset = max(l.getWordBoundary(offset).max, offset + 1)
        }
        selection.value = TextSelection(start: current.start,
                                        end: SelectionAnchor(selectable: list[i].id, offset: offset))
    }

    /// Makes the hardware keyboard's copy reach this selection, unless a text field is being typed in.
    func takeKeyboard() {
        guard let view = view as? ComposeView else { return }
        view.copySource = self
        if !view.isFirstResponder, !view.textInputService.isTyping { _ = view.becomeFirstResponder() }
    }

    public func copy() {
        let t = selectedText()
        guard !t.isEmpty else { return }
        clipboard?.setText(t)
    }

    /// Caret rect (root coordinates) of an anchor.
    func caretRect(_ a: SelectionAnchor) -> CGRect? {
        guard let s = selectables.first(where: { $0.id == a.selectable }), let l = s.layout else { return nil }
        return l.getCursorRect(min(a.offset, s.text.length)).offsetBy(dx: s.bounds.minX, dy: s.bounds.minY)
    }

    private func systemItems() -> [TextContextMenuItem] {
        [textContextMenuSystemItem(.copy) { [weak self] in self?.copy(); self?.clearSelection() },
         textContextMenuSystemItem(.selectAll) { [weak self] in self?.selectAll(); self?.showMenuForSelection() }]
    }
    /// A right click with the app's own dropdown menu; false without one.
    func showDropdownMenu(at rootPoint: CGPoint) -> Bool {
        containerCoordinates?.node?.showTextContextMenuOnSecondaryClick(containerCoordinates?.shown(rootPoint) ?? rootPoint) { [weak self] in self?.systemItems() ?? [] } ?? false
    }

    func showMenu(at rootPoint: CGPoint, targetRect: CGRect? = nil) {
        let r = targetRect.map(shown) ?? CGRect(origin: containerCoordinates?.shown(rootPoint) ?? rootPoint, size: .zero)
        appMenu.rootContentBounds = { r }
        appMenu.systemItems = { [weak self] in self?.systemItems() ?? [] }
        if appMenu.show(containerCoordinates?.node) { return }
        guard let view else { return }
        if menu == nil { menu = SelectionMenu(view: view, manager: self) }
        menu?.present(at: containerCoordinates?.shown(rootPoint) ?? rootPoint, targetRect: targetRect.map(shown))
    }

    /// Union of every selected line rect (root coordinates) — the edit menu's targetRect.
    public func selectionBounds() -> CGRect? {
        var u: CGRect?
        for s in ordered {
            guard let r = range(for: s), let l = s.layout else { continue }
            for rect in l.getSelectionRects(r.lowerBound, r.upperBound) {
                let g = rect.offsetBy(dx: s.bounds.minX, dy: s.bounds.minY)
                u = u?.union(g) ?? g
            }
        }
        return u
    }

    /// Top-center of the selection: where the native edit menu is anchored (centered above the whole
    /// selection, not pinned to one caret).
    public func selectionMenuPoint() -> CGPoint? {
        guard let u = selectionBounds() else { return nil }
        return CGPoint(x: u.midX, y: u.minY)
    }

    /// Shows the edit menu centered above the whole selection.
    func showMenuForSelection() {
        guard let u = selectionBounds() else { return }
        showMenu(at: CGPoint(x: u.midX, y: u.minY), targetRect: u)
    }
    func hideMenu() { menu?.dismiss(); appMenu.hide() }
}

#if !os(tvOS)
/// The native edit menu for a SelectionContainer.
final class SelectionMenu: NSObject, UIEditMenuInteractionDelegate {
    private weak var view: UIView?
    private weak var manager: SelectionManager?
    private var interaction: UIEditMenuInteraction?
    private var targetRect: CGRect?

    init(view: UIView, manager: SelectionManager) {
        self.view = view; self.manager = manager
        super.init()
        let i = UIEditMenuInteraction(delegate: self)
        view.addInteraction(i)
        interaction = i
    }
    deinit { if let interaction { view?.removeInteraction(interaction) } }

    func present(at p: CGPoint, targetRect: CGRect? = nil) {
        self.targetRect = targetRect
        interaction?.presentEditMenu(with: UIEditMenuConfiguration(identifier: "MCSelection", sourcePoint: p))
    }
    func dismiss() { interaction?.dismissMenu() }

    /// UIKit centers the menu above the whole selection (or flips below it near the top of the screen)
    /// instead of pinning its arrow to the source point.
    func editMenuInteraction(_ interaction: UIEditMenuInteraction, targetRectFor configuration: UIEditMenuConfiguration) -> CGRect {
        targetRect ?? CGRect(origin: configuration.sourcePoint, size: CGSize(width: 1, height: 1))
    }

    func editMenuInteraction(_ interaction: UIEditMenuInteraction, menuFor configuration: UIEditMenuConfiguration,
                             suggestedActions: [UIMenuElement]) -> UIMenu? {
        guard let m = manager else { return nil }
        let selected = m.selectedText()
        let copy = UIAction(title: NSLocalizedString("Copy", comment: "")) { [weak m] _ in m?.copy(); m?.clearSelection() }
        let selectAll = UIAction(title: NSLocalizedString("Select All", comment: "")) { [weak m] _ in
            m?.selectAll()
            if let m { m.showMenuForSelection() }
        }
        var items: [(key: TextContextMenuKeys?, item: UIMenuElement)] = [(.copy, copy), (.selectAll, selectAll)]
        let present: (UIViewController) -> Void = { [weak self] vc in
            var top = self?.view?.window?.rootViewController
            while let p = top?.presentedViewController { top = p }
            top?.present(vc, animated: true)
        }
        #if !targetEnvironment(macCatalyst)
        if selected.count < 40 {
            items.append((nil, UIAction(title: NSLocalizedString("Look Up", comment: "")) { _ in
                present(UIReferenceLibraryViewController(term: selected))
            }))
        }
        #endif
        if let t = TranslateAction.make(selected, present: present) { items.append((nil, t)) }
        items.append((nil, UIAction(title: NSLocalizedString("Share…", comment: "")) { [weak self] _ in
            let vc = UIActivityViewController(activityItems: [selected], applicationActivities: nil)
            vc.popoverPresentationController?.sourceView = self?.view
            vc.popoverPresentationController?.sourceRect = CGRect(origin: configuration.sourcePoint, size: CGSize(width: 1, height: 1))
            present(vc)
        }))
        return UIMenu(children: m.containerCoordinates?.node?.editMenu(items) { [weak self] in self?.dismiss() } ?? items.map(\.item))
    }
}
#else
/// A TV has no edit menu.
final class SelectionMenu: NSObject {
    init(view: UIView, manager: SelectionManager) {}
    func present(at p: CGPoint, targetRect: CGRect? = nil) {}
    func dismiss() {}
}
#endif

/// Registrar for texts inside a SelectionContainer; nil outside one or inside DisableSelection.
public let LocalSelectionRegistrar = compositionLocalOf { nil as SelectionManager? }

/// Compose's `SelectionContainer(modifier) { content }`.
public func SelectionContainer(_ modifier: Modifier = .empty, file: StaticString = #fileID, line: UInt = #line,
                               column: UInt = #column, content: @escaping () -> Void) {
    selectionContainer(modifier, nil, file: file, line: line, column: column, content: content)
}

/// Compose's `SelectionContainer(state, modifier) { content }`.
public func SelectionContainer(state: SelectionState, modifier: Modifier = .empty, file: StaticString = #fileID, line: UInt = #line,
                               column: UInt = #column, content: @escaping () -> Void) {
    selectionContainer(modifier, state, file: file, line: line, column: column, content: content)
}

private func selectionContainer(_ modifier: Modifier, _ state: SelectionState?, file: StaticString, line: UInt,
                                column: UInt, content: @escaping () -> Void) {
    let ids = rememberSaveable(saver: SelectionIds.saver, file: file, line: line, column: column &+ 6) { SelectionIds() }
    let manager = remember(ObjectIdentifier(ids), file: file, line: line, column: column) { SelectionManager() }
    manager.ids = ids
    let kept = rememberSelectionState(file: file, line: line, column: column &+ 7)
    let state = state ?? kept
    state.manager = manager
    if let restored = state.restored { manager.restoring = restored; state.restored = nil }
    manager.view = LocalView.current
    manager.haptics = LocalHapticFeedback.current
    manager.clipboard = LocalClipboardManager.current
    let tint = LocalColorScheme.current.tint
    let selectionColors = LocalTextSelectionColors.current
    let handleColor = selectionColors.handleColor.takeOrElse { tint }, highlight = selectionColors.backgroundColor
    let mac = MacSelection.current, isMac = mac != nil
    let hasSelection = remember(file: file, line: line, column: column) { derivedStateOf { manager.selection.value != nil } }

    let mod = modifier
        .onGloballyPositioned(file: file, line: line, column: column) { manager.containerCoordinates = $0; manager.containerOrigin = $0.layoutRect.origin }
        .pointerInput(ObjectIdentifier(manager)) { scope in
            if isMac { try await scope.selectWithMouse(manager); return }
            // One loop for taps and long presses. Nothing here claims gestures until a long press engages, so
            // swipes over selectable text scroll. As in UITextView: a tap clears the selection (or brings the
            // menu back when it lands on the highlight), a second tap selects the word, a third the paragraph,
            // and a held press selects the word and extends it with the drag.
            var tapCount = 0
            var lastTapUptime: Int64 = -10_000
            var lastTapPos = CGPoint.zero
            try await scope.awaitEachGesture { s in
                // Do NOT consume `down` up front: consuming `down` sets `isConsumed = true` in the
                // event's .final pass, which makes `awaitPressOutcome` think an outer scroller consumed it!
                let down = try await s.awaitFirstDown(requireUnconsumed: false)
                switch try await s.awaitPressOutcome(down.id, longPressTimeoutMillis: TextLongPressMillis) {
                case .moved:
                    tapCount = 0
                    return   // scrolling (or another gesture) took over
                case .up(let up):
                    up.consume()
                    let dt = down.uptimeMillis - lastTapUptime
                    let near = hypot(up.position.x - lastTapPos.x, up.position.y - lastTapPos.y) <= 24
                    let follows = near && dt >= 0   // no minimum gap, as in UIKit
                        && dt <= s.viewConfiguration.doubleTapTimeoutMillis
                    tapCount = follows ? tapCount + 1 : 1
                    lastTapUptime = up.uptimeMillis
                    lastTapPos = up.position
                    let p = CGPoint(x: up.position.x + manager.containerOrigin.x,
                                    y: up.position.y + manager.containerOrigin.y)
                    switch tapCount {
                    case 1:
                        guard manager.selection.value != nil else { break }
                        if manager.isSelected(at: p) { manager.showMenuForSelection() } else { manager.clearSelection() }
                    case 2:
                        manager.selectWord(at: p)
                        manager.showMenuForSelection()
                    default:
                        manager.selectParagraph(at: p)
                        manager.showMenuForSelection()
                        tapCount = 0
                    }
                case .held:
                    tapCount = 0
                    if manager.handleTouched { return }   // the finger rests on a handle: its drag loop owns it
                    // Claim .drag now so moving the finger after the long-press extends the selection
                    // instead of letting ComposeView's pan recognizer cancel it! Clear on gesture exit.
                    scope.claimGestures(.drag)
                    defer { scope.node.clearClaims() }
                    let root = CGPoint(x: down.position.x + manager.containerOrigin.x,
                                       y: down.position.y + manager.containerOrigin.y)
                    manager.hideMenu()
                    manager.selectWord(at: root)
                    guard let initial = manager.selection.value else { return }
                    let wordStart = initial.start, wordEnd = initial.end
                    manager.trackLoupe(root)
                    let ended = try await s.drag(down.id) { change in
                        change.consume()
                        let p = CGPoint(x: change.position.x + manager.containerOrigin.x,
                                        y: change.position.y + manager.containerOrigin.y)
                        guard let a = manager.anchor(at: p) else { return }
                        // Keep the initially long-pressed word anchored: extending backward anchors at wordEnd;
                        // extending forward anchors at wordStart!
                        let list = manager.ordered
                        let newSel: TextSelection
                        if let norm = manager.normalized(TextSelection(start: wordStart, end: a), list),
                           norm.0 == a && a != wordStart {
                            newSel = TextSelection(start: wordEnd, end: a)
                        } else {
                            newSel = TextSelection(start: wordStart, end: (a.selectable == wordStart.selectable && a.offset < wordEnd.offset) ? wordEnd : a)
                        }
                        if newSel != manager.selection.value {
                            manager.selection.value = newSel
                            manager.haptics?.performHapticFeedback(.textHandleMove)
                        }
                        manager.trackLoupe(p)
                    }
                    manager.loupe.end()
                    if ended, manager.selection.value != nil { manager.showMenuForSelection() }
                }
            }
        }
        .semantics { s in
            s.customActions = [
                CustomAccessibilityAction(label: "Select All") { manager.selectAll(); return true },
                CustomAccessibilityAction(label: "Copy") { manager.copy(); return true },
            ]
        }
    let selected = hasSelection.value
    DisposableEffect(selected, file: file, line: line, column: column &+ 8) {
        if selected { manager.takeKeyboard() }
        return {}
    }
    Box(mod) {
        // Selection highlight behind the glyphs: one rect-only RenderNode (isolated by graphicsLayer), so
        // selection changes and handle drags never re-record the text glyphs.
        Spacer(Modifier.matchParentSize().graphicsLayer { _ in }.drawBehind { s in
            let o = manager.containerOrigin
            var rects: [CGRect] = []
            for sel in manager.ordered {
                guard let r = manager.range(for: sel), let l = sel.layout else { continue }
                rects += l.getSelectionRects(r.lowerBound, r.upperBound)
                    .map { $0.offsetBy(dx: sel.bounds.minX, dy: sel.bounds.minY) }   // root coordinates
            }
            if let mac, !highlight.isSpecified { mac.draw(s, rects, offset: CGPoint(x: -o.x, y: -o.y)) }
            else { s.drawSelectionHighlight(highlight.takeOrElse { tint }, rects, offset: CGPoint(x: -o.x, y: -o.y), exact: highlight.isSpecified) }
        })
        CompositionLocalProvider(LocalSelectionRegistrar.provides(manager)) { content() }
        // Handles above the glyphs.
        Spacer(Modifier.matchParentSize().graphicsLayer { _ in }.drawBehind { s in
            guard !isMac, let sel = manager.selection.value, let (first, last) = manager.normalized(sel, manager.ordered),
                  let a = manager.caretRect(first), let b = manager.caretRect(last) else { return }
            let o = manager.containerOrigin
            s.drawSelectionHandle(handleColor, caret: a.offsetBy(dx: -o.x, dy: -o.y), isStart: true)
            s.drawSelectionHandle(handleColor, caret: b.offsetBy(dx: -o.x, dy: -o.y), isStart: false)
        })
        if selected, !isMac {
            // 44x44 hit targets on the two handles: their drag detectors claim .drag only while a touch
            // starts on a handle (never across the container), so scrolling elsewhere is untouched and
            // handle drags track the finger 1:1 with no touch-slop jump.
            // They must not change the container's size, so they sit in a layer that takes it.
            Box(Modifier.matchParentSize()) {
                handleHitTarget(manager, end: 1)
                handleHitTarget(manager, end: 2)
            }
        }
    }
}

private extension PointerInputScope {
    /// A Mac's mouse on selectable text: dragging selects from where the button went down, a double click takes words, a triple
    /// click paragraphs, a click clears, a right click opens the menu.
    func selectWithMouse(_ manager: SelectionManager) async throws {
        var clicks = ClickCounter()
        try await awaitEachGesture { s in
            let down = try await s.awaitFirstDown(requireUnconsumed: false)
            func root(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + manager.containerOrigin.x, y: p.y + manager.containerOrigin.y) }
            if s.currentEvent.buttons.isSecondaryPressed {
                if !manager.isSelected(at: root(down.position)) { manager.selectWord(at: root(down.position)) }
                if !manager.showDropdownMenu(at: root(down.position)) { manager.showMenuForSelection() }
                return
            }
            self.claimGestures(.drag)
            defer { self.node.clearClaims() }
            switch clicks.click(down, within: s.viewConfiguration.doubleTapTimeoutMillis) {
            case 1: manager.clearSelection()
            case 2: manager.selectWord(at: root(down.position))
            default: manager.selectParagraph(at: root(down.position))
            }
            guard let from = manager.selection.value.map({ ($0.start, $0.end) }) ?? manager.anchor(at: root(down.position)).map({ ($0, $0) }) else { return }
            _ = try await s.drag(down.id) { change in
                change.consume()
                guard let a = manager.anchor(at: root(change.position)) else { return }
                // What was clicked first stays selected, whichever way the mouse goes.
                let back = manager.normalized(TextSelection(start: from.0, end: a), manager.ordered).map { $0.0 == a && a != from.0 } ?? false
                let inside = a.selectable == from.0.selectable && a.offset >= from.0.offset && a.offset <= from.1.offset
                let new = TextSelection(start: back ? from.1 : from.0, end: inside ? from.1 : a)
                let empty = new.start == new.end
                if manager.selection.value != (empty ? nil : new) { manager.selection.value = empty ? nil : new }
            }
        }
    }
}

/// One 44x44 drag hit target at a selection handle (`end` 1: the start caret, 2: the end caret).
private func handleHitTarget(_ manager: SelectionManager, end: Int) {
    let hit = Modifier
        .empty.absoluteOffset { handleHitOffset(manager, end) }
        .wrapContentSize(.topStart, unbounded: true)
        .requiredSize(44)
        .graphicsLayer { _ in }   // moving the handle changes this layer's matrix only: no re-records
        .pointerInputSharingWithSiblings(ObjectIdentifier(manager), end) { scope in
            // `down` isn't consumed: a tap here still reaches the container (double / triple taps on a short
            // word land on its handles). Any movement drags the handle, however long the finger rested first.
            try await scope.awaitEachGesture { s in
                let down = try await s.awaitFirstDown(requireUnconsumed: false)
                // On the ball or the bar, not merely in the 44 pt box: a press inside a short selected word is the
                // container's (it selects again and drags from there).
                guard manager.isOnHandle(manager.unshown(down.rootPosition), end) else { return }
                scope.claimGestures(.drag)   // this touch is on the handle: the scroll pan gives way
                manager.handleTouched = true
                defer { scope.node.clearClaims(); manager.handleTouched = false }
                // The finger holds the ball, above or below the text. The selection follows the caret, so the
                // distance between the two is kept for the whole drag, as UIKit does; without it the end jumps a
                // line as soon as the finger moves.
                var grab = CGPoint.zero
                var active = false
                let ended = try await s.drag(down.id) { change in
                    change.consume()
                    let finger = manager.unshown(change.rootPosition)   // not this box's coordinates: the box moves with the handle
                    if !active {
                        guard let sel = manager.selection.value, let (first, last) = manager.normalized(sel, manager.ordered),
                              let caret = manager.caretRect(end == 1 ? first : last) else { return }
                        active = true
                        let pressed = manager.unshown(down.rootPosition)
                        grab = CGPoint(x: pressed.x - caret.minX, y: pressed.y - caret.midY)
                        // The moving end is always `end` of the stored selection.
                        manager.selection.value = end == 1 ? TextSelection(start: last, end: first) : TextSelection(start: first, end: last)
                        manager.hideMenu()
                    }
                    let p = CGPoint(x: finger.x - grab.x, y: finger.y - grab.y)
                    guard var sel = manager.selection.value, let a = manager.anchor(at: p) else { return }
                    if a != sel.end && a != sel.start {
                        sel.end = a
                        manager.selection.value = sel
                        manager.haptics?.performHapticFeedback(.textHandleMove)
                    }
                    manager.trackLoupe(p)
                }
                if active {
                    manager.loupe.end()
                    if ended, manager.selection.value != nil { manager.showMenuForSelection() }
                }
            }
        }
    Box(hit)
}

/// Top-left of a handle's 44x44 hit target, in the container's coordinates.
private func handleHitOffset(_ manager: SelectionManager, _ end: Int) -> CGPoint {
    guard let sel = manager.selection.value, let (first, last) = manager.normalized(sel, manager.ordered),
          let r = manager.caretRect(end == 1 ? first : last) else { return CGPoint(x: -1000, y: -1000) }
    let o = manager.containerOrigin
    let knobY = end == 1 ? (r.minY - SelectionMetrics.knobOffset) : (r.maxY + SelectionMetrics.knobOffset)
    return CGPoint(x: r.minX - o.x - 22, y: knobY - o.y - 22)
}

/// Compose's `DisableSelection { content }`: texts inside aren't selectable.
public func DisableSelection(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                             content: @escaping () -> Void) {
    CompositionLocalProvider(LocalSelectionRegistrar.provides(nil), file: file, line: line, column: column) { content() }
}

/// BasicText's part: registers the text, records its layout and position, draws its highlight.
func selectableTextModifier(_ manager: SelectionManager, _ text: AnnotatedString, _ modifier: Modifier,
                            file: StaticString, line: UInt, column: UInt) -> (Modifier, (TextLayoutResult) -> Void) {
    let ids = manager.ids
    // Compose's selectionIdSaver: the id is kept only for a text that has a selection.
    let saver = SwiftMultiplatformRuntime.Saver<Int64, Any>(save: { [weak manager] id in manager?.hasSelection(id) == true ? Int(id) as Any : nil },
                                                            restore: { ($0 as? Int).map { Int64($0) } })
    let id = rememberSaveable(ObjectIdentifier(ids), saver: saver, file: file, line: line, column: column &+ 5) { ids.next() }
    let selectable = remember(ObjectIdentifier(ids), id, file: file, line: line, column: column &+ 2) { Selectable(id) }
    selectable.text = text
    DisposableEffect(ObjectIdentifier(selectable), file: file, line: line, column: column &+ 3) {
        manager.register(selectable)
        return { manager.unregister(selectable) }
    }
    // The selection highlight is drawn by the SelectionContainer's own overlay layer, not here: a text
    // node that never redraws for selection changes never re-records its glyphs.
    let mod = modifier
        .onGloballyPositioned(file: file, line: line, column: column &+ 4) {
            if selectable.bounds != $0.layoutRect { manager.invalidateOrdered() }
            selectable.bounds = $0.layoutRect
            manager.restoreSelection()
        }
    return (mod, { selectable.layout = $0 })
}
#endif
