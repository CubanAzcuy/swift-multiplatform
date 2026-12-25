/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime

// androidx.compose.foundation.text.selection: SelectionContainer / DisableSelection.
//
// What is selected is Compose's SelectionManager (SelectionManager.swift and the files around it, shared with Android). Here is what
// makes it feel as Apple's: a long press selects the word under the finger (dragging extends it, across texts), the iOS lollipop
// handles adjust either end, a tap clears, the loupe, the native edit menu (UIEditMenuInteraction) and a Mac's mouse.

/// How long a finger rests on text before it selects: a little sooner than the 500 ms other long presses take.
let TextLongPressMillis: Int64 = 400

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

extension SelectionManager {
    /// The container's origin in the root, as laid out. What meets the screen goes through the coordinates, which know the
    /// graphicsLayers around the container.
    var containerOrigin: CGPoint { containerLayoutCoordinates?.layoutRect.origin ?? .zero }
    private func shown(_ r: CGRect) -> CGRect { containerLayoutCoordinates?.shown(r) ?? r }
    /// A point of the screen's root, in the laid-out space.
    func unshown(_ p: CGPoint) -> CGPoint { containerLayoutCoordinates?.unshown(p) ?? p }
    /// A point of the laid-out root, in the container.
    private func local(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x - containerOrigin.x, y: p.y - containerOrigin.y) }

    /// Each selected text with its layout, the selected offsets and where the container has it.
    private func selectedParts() -> [(layout: TextLayoutResult, from: Int, to: Int, origin: CGPoint)] {
        guard let container = containerLayoutCoordinates else { return [] }
        return selectables().compactMap { s in
            guard let sub = selectionRegistrar.subselections[s.selectableId], sub.start.offset != sub.end.offset,
                  let l = s.textLayoutResult(), let c = s.getLayoutCoordinates() else { return nil }
            let length = l.layoutInput.text.length
            return (l, min(sub.start.offset, sub.end.offset, length), min(max(sub.start.offset, sub.end.offset), length),
                    container.localPositionOf(c, .zero))
        }
    }
    /// The highlight's line rects, in the container.
    func highlightRects() -> [CGRect] {
        selectedParts().flatMap { p in p.layout.getSelectionRects(p.from, p.to).map { $0.offsetBy(dx: p.origin.x, dy: p.origin.y) } }
    }
    /// Union of every selected line rect (root coordinates): the edit menu's targetRect.
    public func selectionBounds() -> CGRect? {
        let rects = highlightRects()
        guard let first = rects.first else { return nil }
        return rects.dropFirst().reduce(first) { $0.union($1) }.offsetBy(dx: containerOrigin.x, dy: containerOrigin.y)
    }
    /// Top-center of the selection: where the native edit menu is anchored (centered above the whole selection, not pinned to one caret).
    public func selectionMenuPoint() -> CGPoint? { selectionBounds().map { CGPoint(x: $0.midX, y: $0.minY) } }
    /// Whether a root point is on the highlight.
    func isSelected(at p: CGPoint) -> Bool { let q = local(p); return highlightRects().contains { $0.contains(q) } }

    /// The first (1) or the last (2) end of the selection in reading order.
    private func anchor(ofEnd end: Int) -> Selection.AnchorInfo? {
        selection.map { (end == 1) != $0.handlesCrossed ? $0.start : $0.end }
    }
    /// Caret rect (root coordinates) of an end.
    func caretRect(ofEnd end: Int) -> CGRect? {
        guard let a = anchor(ofEnd: end), let container = containerLayoutCoordinates, let s = getAnchorSelectable(a),
              let l = s.textLayoutResult(), let c = s.getLayoutCoordinates() else { return nil }
        let origin = container.localPositionOf(c, .zero)
        return l.getCursorRect(min(a.offset, l.layoutInput.text.length)).offsetBy(dx: origin.x + containerOrigin.x, dy: origin.y + containerOrigin.y)
    }
    /// Whether a root point grabs handle `end` (1: start, 2: end): within a fingertip of its ball, or right on its bar.
    func isOnHandle(_ p: CGPoint, _ end: Int) -> Bool {
        guard isNonEmptySelection(), let r = caretRect(ofEnd: end) else { return false }
        let ballY = end == 1 ? r.minY - SelectionMetrics.knobOffset : r.maxY + SelectionMetrics.knobOffset
        return hypot(p.x - r.minX, p.y - ballY) <= 20 || (abs(p.x - r.minX) <= 8 && p.y >= r.minY && p.y <= r.maxY)
    }

    /// Where a press at `p` (root) counts: in the text under it, else in the nearest one, one on the same line first. (Compose
    /// selects nothing by touch between the texts; UIKit's text views take the nearest.)
    private func onText(_ p: CGPoint) -> CGPoint? {
        guard let container = containerLayoutCoordinates else { return nil }
        let q = local(p)
        let boxes = selectables().compactMap { s -> CGRect? in
            guard s.textLayoutResult() != nil, let c = s.getLayoutCoordinates() else { return nil }
            return CGRect(origin: container.localPositionOf(c, .zero), size: c.size)
        }
        func distance(_ r: CGRect) -> CGFloat { max(r.minY - q.y, 0, q.y - r.maxY) * 10_000 + max(r.minX - q.x, 0, q.x - r.maxX) }
        guard let r = boxes.first(where: { $0.contains(q) }) ?? boxes.min(by: { distance($0) < distance($1) }) else { return nil }
        return CGPoint(x: min(max(q.x, r.minX), max(r.minX, r.maxX - 0.5)), y: min(max(q.y, r.minY + 0.5), max(r.minY + 0.5, r.maxY - 0.5)))
    }

    /// A new selection at a root point: by character, word or paragraph.
    func press(at p: CGPoint, _ adjustment: SelectionAdjustment, touch: Bool) {
        guard let q = onText(p) else { return }
        isInTouchMode = touch
        let haptics = hapticFeedBack
        hapticFeedBack = nil            // UIKit taps on the long press, not on the word it takes
        startSelection(q, isStartHandle: false, adjustment: adjustment)
        hapticFeedBack = haptics
        endUpdate()
        requestFocus()
    }
    /// Moves the end that follows the finger or mouse to root point `p`; `kept` (what was pressed first) stays selected, whichever
    /// way it goes. Returns the point to come from next time.
    func extend(to p: CGPoint, from previous: CGPoint, keeping kept: Selection) -> CGPoint {
        var order: [Int64: Int] = [:]
        for (i, s) in selectables().enumerated() { order[s.selectableId] = i }
        func place(_ a: Selection.AnchorInfo) -> (Int, Int) { (order[a.selectableId] ?? 0, a.offset) }
        let keptFirst = kept.handlesCrossed ? kept.end : kept.start, keptLast = kept.handlesCrossed ? kept.start : kept.end
        let adjustment = SelectionAdjustment { layout in
            let dragged = SelectionAdjustment.None.adjust(layout).end
            if place(dragged) < place(keptFirst) { return Selection(start: keptLast, end: dragged, handlesCrossed: keptFirst != keptLast || dragged != keptFirst) }
            return Selection(start: keptFirst, end: place(dragged) < place(keptLast) ? keptLast : dragged, handlesCrossed: false)
        }
        let to = local(p)
        return updateSelection(to, previousHandlePosition: previous, isStartHandle: false, adjustment: adjustment) ? to : previous
    }
    func localPoint(_ p: CGPoint) -> CGPoint { local(p) }
    /// The finger or mouse let go.
    func endUpdate() {
        draggingHandle = nil
        previousSelectionLayout = nil
    }

    /// Shows / moves the loupe over the end being dragged (root point).
    func trackLoupe(_ root: CGPoint) {
        guard let view, let selection, let r = caretRect(ofEnd: selection.handlesCrossed ? 1 : 2) else { return }
        let at = containerLayoutCoordinates?.shown(root) ?? root, caret = shown(r)
        if loupe.isActive { loupe.move(to: at, caret: caret) } else { loupe.begin(at: at, caret: caret, in: view) }
    }

    /// Makes the hardware keyboard's copy reach this selection, unless a text field is being typed in.
    func takeKeyboard() {
        guard let view = view as? ComposeView else { return }
        view.copySource = self
        if !view.isFirstResponder, !view.textInputService.isTyping { _ = view.becomeFirstResponder() }
    }
    /// Whether there is something to copy.
    var hasText: Bool { _ = selectionState.value; return isNonEmptySelection() }

    private func systemItems() -> [TextContextMenuItem] {
        [textContextMenuSystemItem(.copy) { [weak self] in self?.copy(); self?.clearSelection() },
         textContextMenuSystemItem(.selectAll) { [weak self] in self?.selectAll(); self?.showMenuForSelection() }]
    }
    /// A right click with the app's own dropdown menu; false without one.
    func showDropdownMenu(at rootPoint: CGPoint) -> Bool {
        containerLayoutCoordinates?.node?.showTextContextMenuOnSecondaryClick(containerLayoutCoordinates?.shown(rootPoint) ?? rootPoint) { [weak self] in self?.systemItems() ?? [] } ?? false
    }
    func showMenu(at rootPoint: CGPoint, targetRect: CGRect? = nil) {
        let r = targetRect.map(shown) ?? CGRect(origin: containerLayoutCoordinates?.shown(rootPoint) ?? rootPoint, size: .zero)
        appMenu.rootContentBounds = { r }
        appMenu.systemItems = { [weak self] in self?.systemItems() ?? [] }
        if appMenu.show(containerLayoutCoordinates?.node) { return }
        guard let view else { return }
        if menu == nil { menu = SelectionMenu(view: view, manager: self) }
        menu?.present(at: containerLayoutCoordinates?.shown(rootPoint) ?? rootPoint, targetRect: targetRect.map(shown))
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
        return UIMenu(children: m.containerLayoutCoordinates?.node?.editMenu(items) { [weak self] in self?.dismiss() } ?? items.map(\.item))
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
    // As Compose: the next selectable id is saved, so that ids stay the same through a restore.
    let registrar = rememberSaveable(saver: SelectionRegistrarImpl.Saver, file: file, line: line, column: column &+ 6) { SelectionRegistrarImpl() }
    let manager = remember(ObjectIdentifier(registrar), file: file, line: line, column: column) { SelectionManager(registrar) }
    let kept = rememberSelectionState(file: file, line: line, column: column &+ 7)
    let state = state ?? kept
    state.manager = manager
    manager.keep(in: state)
    manager.view = LocalView.current
    manager.hapticFeedBack = LocalHapticFeedback.current
    manager.clipboard = LocalClipboardManager.current
    DisposableEffect(ObjectIdentifier(manager), file: file, line: line, column: column &+ 9) {
        manager.containerRef.onMoved = { [weak manager] in manager?.restoreSelection() }
        return { manager.hideMenu(); manager.hasFocus = false }
    }
    let tint = LocalColorScheme.current.tint
    let selectionColors = LocalTextSelectionColors.current
    let handleColor = selectionColors.handleColor.takeOrElse { tint }, highlight = selectionColors.backgroundColor
    let mac = MacSelection.current, isMac = mac != nil
    let hasSelection = remember(ObjectIdentifier(manager), file: file, line: line, column: column) { derivedStateOf { manager.hasText } }

    let mod = modifier
        .then(SelectionNodeElement(ref: manager.containerRef))
        .focusRequester(manager.focusRequester)
        .onFocusChanged(file: file, line: line, column: column) { [weak manager] focus in
            guard let manager else { return }
            if !focus.hasFocus && manager.hasFocus { manager.onRelease() }
            manager.hasFocus = focus.hasFocus
        }
        .focusTarget()
        .onKeyEvent(file: file, line: line, column: column) { [weak manager] e in manager?.onKey(e) ?? false }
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
                func root(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + manager.containerOrigin.x, y: p.y + manager.containerOrigin.y) }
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
                    let p = root(up.position)
                    switch tapCount {
                    case 1:
                        guard manager.selection != nil else { break }
                        if manager.isSelected(at: p) { manager.showMenuForSelection() } else { manager.clearSelection() }
                    case 2:
                        manager.press(at: p, .Word, touch: true)
                        manager.hapticFeedBack?.performHapticFeedback(.longPress)
                        manager.showMenuForSelection()
                    default:
                        manager.press(at: p, .Paragraph, touch: true)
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
                    manager.hideMenu()
                    manager.press(at: root(down.position), .Word, touch: true)
                    guard let word = manager.selection else { return }
                    manager.hapticFeedBack?.performHapticFeedback(.longPress)
                    manager.trackLoupe(root(down.position))
                    var previous = manager.localPoint(root(down.position))
                    defer { manager.endUpdate(); manager.loupe.end() }      // also when the gesture is cancelled
                    let ended = try await s.drag(down.id) { change in
                        change.consume()
                        previous = manager.extend(to: root(change.position), from: previous, keeping: word)
                        manager.trackLoupe(root(change.position))
                    }
                    if ended, manager.selection != nil { manager.showMenuForSelection() }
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
            _ = manager.selectionState.value
            _ = manager.moved.value
            let rects = manager.highlightRects()
            if let mac, !highlight.isSpecified { mac.draw(s, rects, offset: .zero) }
            else { s.drawSelectionHighlight(highlight.takeOrElse { tint }, rects, offset: .zero, exact: highlight.isSpecified) }
        })
        CompositionLocalProvider(LocalSelectionRegistrar.provides(manager)) { content() }
        // Handles above the glyphs.
        Spacer(Modifier.matchParentSize().graphicsLayer { _ in }.drawBehind { s in
            _ = manager.selectionState.value
            _ = manager.moved.value
            guard !isMac, manager.isNonEmptySelection(), let a = manager.caretRect(ofEnd: 1), let b = manager.caretRect(ofEnd: 2) else { return }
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
                if !manager.isSelected(at: root(down.position)) { manager.press(at: root(down.position), .Word, touch: false) }
                if !manager.showDropdownMenu(at: root(down.position)) { manager.showMenuForSelection() }
                return
            }
            self.claimGestures(.drag)
            defer { self.node.clearClaims() }
            var previous = manager.localPoint(root(down.position))
            var from: Selection?
            if s.currentEvent.keyboardModifiers.isShiftPressed, let selection = manager.selection {
                // Compose's `onExtend`: a shift click moves the far end there.
                from = Selection(start: selection.start, end: selection.start)
                previous = manager.extend(to: root(down.position), from: previous, keeping: from!)
            } else {
                // A click leaves an empty selection where it was made, from which a drag or a shift click selects.
                switch clicks.click(down, within: s.viewConfiguration.doubleTapTimeoutMillis) {
                case 1: manager.press(at: root(down.position), .None, touch: false)
                case 2: manager.press(at: root(down.position), .Word, touch: false)
                default: manager.press(at: root(down.position), .Paragraph, touch: false)
                }
                from = manager.selection
            }
            guard let kept = from else { return }
            _ = try await s.drag(down.id) { change in
                change.consume()
                previous = manager.extend(to: root(change.position), from: previous, keeping: kept)
            }
            manager.endUpdate()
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
                var grab = CGPoint.zero, previous = CGPoint.zero
                var active = false, isStart = false
                defer { if active { manager.endUpdate(); manager.loupe.end() } }
                let ended = try await s.drag(down.id) { change in
                    change.consume()
                    let finger = manager.unshown(change.rootPosition)   // not this box's coordinates: the box moves with the handle
                    if !active {
                        guard let selection = manager.selection, let caret = manager.caretRect(ofEnd: end) else { return }
                        active = true
                        let pressed = manager.unshown(down.rootPosition)
                        grab = CGPoint(x: pressed.x - caret.minX, y: pressed.y - caret.midY)
                        isStart = (end == 1) != selection.handlesCrossed       // which of the selection's two this finger has
                        previous = manager.localPoint(CGPoint(x: caret.minX, y: caret.midY))
                        manager.isInTouchMode = true
                        manager.hideMenu()
                    }
                    let p = CGPoint(x: finger.x - grab.x, y: finger.y - grab.y), to = manager.localPoint(p)
                    if manager.updateSelection(to, previousHandlePosition: previous, isStartHandle: isStart, adjustment: .Character) { previous = to }
                    manager.trackLoupe(p)
                }
                if active {
                    if ended, manager.selection != nil { manager.showMenuForSelection() }
                }
            }
        }
    Box(hit)
}

/// Top-left of a handle's 44x44 hit target, in the container's coordinates.
private func handleHitOffset(_ manager: SelectionManager, _ end: Int) -> CGPoint {
    _ = manager.selectionState.value
    _ = manager.moved.value
    guard let r = manager.caretRect(ofEnd: end) else { return CGPoint(x: -1000, y: -1000) }
    let o = manager.containerOrigin
    let knobY = end == 1 ? (r.minY - SelectionMetrics.knobOffset) : (r.maxY + SelectionMetrics.knobOffset)
    return CGPoint(x: r.minX - o.x - 22, y: knobY - o.y - 22)
}

/// Compose's `DisableSelection { content }`: texts inside aren't selectable.
public func DisableSelection(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                             content: @escaping () -> Void) {
    CompositionLocalProvider(LocalSelectionRegistrar.provides(nil), file: file, line: line, column: column) { content() }
}

#endif
