/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

// Android's BasicTextField. Behaviour from androidx.compose.foundation 1.12.1: TextFieldCoreModifier (cursor, scrolling),
// TextFieldSelectionState (taps, long press), TextFieldKeyEventHandler. The keyboard's commands are in ImeEditCommand.swift.

/// Compose's TextSelectionColors.
public struct TextSelectionColors: Equatable {
    public var handleColor: Color, backgroundColor: Color
    public init(handleColor: Color, backgroundColor: Color) { self.handleColor = handleColor; self.backgroundColor = backgroundColor }
}
public let LocalTextSelectionColors = compositionLocalOf { TextSelectionColors(handleColor: Color(0xFF4286F4), backgroundColor: Color(0xFF4286F4).copy(alpha: 0.4)) }

/// What Swift asks of Android's input method (and Kotlin does in `Bridge.ime`).
public enum ImeCall: Int32 { case start = 0, stop, updateSelection, restart, showKeyboard, hapticTextHandleMove, hapticLongPress, haptic, hideKeyboard, systemBarIcons,
    autofillEntered, autofillExited, autofillChanged, autofillRequest, autofillCommit, autofillCancel, autofillGone, startStylusHandwriting, keepScreenOn, contentSensitive, clickSound }

/// One text field: what the keyboard, keys, touches and accessibility services act on.
public final class AndroidTextField {
    nonisolated(unsafe) private static var count: Int32 = 0
    public let id: Int32 = { count += 1; return count }()
    var state: TextFieldState
    var options = KeyboardOptions.Default
    var singleLine = false, secure = false, enabled = true, readOnly = false
    var editable: Bool { enabled && !readOnly }
    var transformation: InputTransformation?
    var onImeAction: KeyboardActionHandler?
    var onValueChange: ((TextFieldState) -> Void)?
    weak var focusManager: FocusManager?
    var layout: TextLayoutResult?
    var offsetMap: OffsetMap?
    /// The text's origin, scrolling included, and the inner field's box, in root coordinates.
    /// In the root, as laid out; what goes to Android goes through `shown` (graphicsLayers around the field).
    var textOrigin = CGPoint.zero, innerBounds = CGRect.zero, outerOrigin = CGPoint.zero
    var textCoordinates: LayoutCoordinates?
    func shown(_ p: CGPoint) -> CGPoint { textCoordinates?.shown(p) ?? p }
    func shown(_ r: CGRect) -> CGRect { textCoordinates?.shown(r) ?? r }
    var focused = false
    lazy var commands = ImeEditCommandScope(self)
    lazy var ui = AndroidTextFieldSelection(self)
    weak var textNode: LayoutNode?
    var textSize = CGSize.zero
    /// The part of the text that shows, in root coordinates.
    var visibleText: CGRect {
        var r = innerBounds.intersection(CGRect(origin: textOrigin, size: textSize)), n = textNode?.parent
        while let p = n, !r.isNull { for c in SemanticsSnapshot.clips(p) { r = r.intersection(c) }; n = p.parent }
        return r
    }
    private var sent: (TextRange, TextRange?)?

    // Autofill (AndroidAutofillManager.android.kt is the other half).
    let autofilled = mutableStateOf(false)
    private var filledText = "", autofillSent = ""
    /// The semantics id the services know this field by; 0 until it has had the focus.
    private var autofillId: Int32 = 0
    /// Fields with a content type that are on screen: when the last one leaves, what was typed is committed.
    nonisolated(unsafe) private static var committable = Set<Int32>()
    private var autofillNode: LayoutNode? {
        var n = textNode
        while let x = n { if x.androidSemantics()?.config.editableText != nil { return x }; n = x.parent }
        return nil
    }
    private func autofillBounds() -> (Int, Int, Int) {
        let px = textScale, r = shown(innerBounds)
        return (Int(r.minX * px), Int(r.minY * px), Int(min(r.width * px, 32767)) << 16 | Int(min(r.height * px, 65535)))
    }
    private func autofillEntered() {
        guard let node = autofillNode, let c = node.androidSemantics()?.config else { return }
        autofillId = node.semanticsId; autofillSent = state.text
        if c.contentType != nil { Self.committable.insert(autofillId) }
        let b = autofillBounds()
        host?.ime(.autofillEntered, Int(autofillId), b.0, b.1, b.2)
    }
    func autofillTextChanged() {
        if autofilled.untrackedValue && !state.text.sameCharacters(filledText) { autofilled.value = false }
        guard autofillId != 0, focused, !state.text.sameCharacters(autofillSent) else { return }
        autofillSent = state.text
        host?.ime(.autofillChanged, Int(autofillId))
    }
    func requestAutofill() {
        if autofillId == 0 { return }
        let b = autofillBounds()
        host?.ime(.autofillRequest, Int(autofillId), b.0, b.1, b.2)
    }
    func fill(_ d: FillableData) -> Bool {
        guard editable, let t = d.textValue else { return false }
        editAsUser(restartIfChanged: true) { b in b.replace(0, b.length, t); b.placeCursorAtEnd() }
        filledText = state.text; autofilled.value = true
        return true
    }
    func autofillDisposed() {
        guard autofillId != 0 else { return }
        host?.ime(.autofillGone, Int(autofillId))
        if Self.committable.remove(autofillId) != nil {
            // After this round of composition, in case another field takes its place.
            DispatchQueue.main.async { [weak host] in if Self.committable.isEmpty { host?.ime(.autofillCommit) } }
        }
    }

    // Scrolling that follows the cursor.
    private(set) var scroll: CGFloat = 0
    private var limit: CGFloat = 0
    var canScroll: Bool { limit > 0 }
    /// Changes when a finger scrolls the text; the layout reads it. `overflows`: there is something to scroll.
    let scrolled = mutableStateOf(0), overflows = mutableStateOf(false)
    /// Scrolls the text by `delta` (forward is positive) as far as it goes; returns how far that was.
    func scrollBy(_ delta: CGFloat) -> CGFloat {
        let old = scroll
        scroll = Swift.min(Swift.max(0, scroll + delta), limit)
        if scroll != old { scrolled.value &+= 1 }
        return scroll - old
    }
    private var followed: (sel: TextRange, container: CGFloat, text: CGFloat, start: CGFloat)?
    /// The column that up and down keep to.
    private var cachedX: CGFloat?

    init(_ s: TextFieldState) { state = s }
    var host: ComposeView? { ComposeView.owning(focusManager) }
    func d(_ o: Int) -> Int { offsetMap?.toDisplay(o) ?? o }
    func s(_ o: Int) -> Int { offsetMap?.toSource(o) ?? o }

    /// An edit by the user: the input transformation sees it, undo remembers it and the keyboard hears what it doesn't know.
    func editAsUser(restartIfChanged: Bool, _ block: (TextFieldBuffer) -> Void) {
        let units = secure ? Array(state.text.utf16) : []
        defer { if secure { revealTyped(units) } }
        let b = TextFieldBuffer(text: state.text, selection: state.selection, composition: state.composition)
        block(b)
        let wanted = b.text, before = state.text
        if !state.commit(b, undoable: true, transformation: transformation, merge: true) {
            state.commit(TextFieldBuffer(text: state.text, selection: state.selection), undoable: false, transformation: nil)
        }
        let filtered = !state.text.sameCharacters(wanted)
        notifyKeyboard(restart: filtered || restartIfChanged && !state.text.sameCharacters(before))
        onValueChange?(state)
    }

    /// Which character of a password is shown; -1 for none.
    let reveal = mutableStateOf(-1)
    var obfuscation = TextObfuscationMode.hidden
    private var hiding: Task<Void, Never>?
    /// PasswordInputTransformation: a single typed character shows for a moment.
    private func revealTyped(_ old: [UInt16]) {
        let new = Array(state.text.utf16)
        guard new != old else { return }
        var a = 0, b = 0
        while a < min(old.count, new.count), old[a] == new[a] { a += 1 }
        while b < min(old.count, new.count) - a, old[old.count - 1 - b] == new[new.count - 1 - b] { b += 1 }
        let shows = obfuscation == .revealLastTyped || obfuscation == .system && androidShowsPasswords
        guard new.count - a - b == 1, state.selection.collapsed, shows else { hideTyped(); return }
        guard reveal.value != a else { return }
        reveal.value = a; hiding?.cancel()
        hiding = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            if !Task.isCancelled { self?.hideTyped() }
        }
    }
    func hideTyped() { hiding?.cancel(); hiding = nil; if reveal.value != -1 { reveal.value = -1 } }
    func select(_ r: TextRange) {
        guard r != state.selection else { return }
        state.commit(TextFieldBuffer(text: state.text, selection: r, composition: state.composition), undoable: false, transformation: nil)
        notifyKeyboard(restart: false)
        onValueChange?(state)
    }
    func notifyKeyboard(restart: Bool) {
        guard focused, host?.textField === self else { return }
        let sel = TextRange(d(state.selection.min), d(state.selection.max)), comp = state.composition.map { TextRange(d($0.min), d($0.max)) }
        if restart { host?.ime(.restart) }
        else if sent == nil || sent!.0 != sel || sent!.1 != comp { host?.ime(.updateSelection, sel.min, sel.max, comp?.min ?? -1, comp?.max ?? -1) }
        sent = (sel, comp)
    }
    func focusChanged(_ on: Bool, showKeyboard: Bool) {
        focused = on
        if on { host?.selectionField = self } else if host?.selectionField === self { host?.selectionField = nil }
        ui.focusChanged(on)
        if on {
            guard editable else { return }
            sent = nil; host?.textField = self; host?.ime(.start); autofillEntered()
            if showKeyboard { host?.ime(.showKeyboard) }
        } else {
            if autofillId != 0 { host?.ime(.autofillExited, Int(autofillId)) }
            if host?.textField === self { host?.textField = nil; host?.ime(.stop) }
            commands.closeConnection()
            select(TextRange(state.selection.max))
        }
    }
    /// What the field shows is all the keyboard gets: dots for a password, a space for a newline on a single line.
    var shownText: String { shown(state.text) }
    var shown: (String) -> String = { $0 }
    /// Selection and options, in the order of Kotlin's ImeState.
    func describe() -> [Int32] {
        let s = state.selection, o = options
        // 1...8 are what Kotlin's Keyboard reads; the others have Compose's own numbers.
        let numbers: [KeyboardType: Int32] = [
            .ascii: 1, .number: 2, .phone: 3, .uri: 4, .email: 5, .password: 6, .numberPassword: 7, .decimal: 8,
            .passwordVisible: 10, .postalAddress: 11, .personName: 12, .emailSubject: 13, .shortMessage: 14, .longMessage: 15,
            .filter: 16, .phonetic: 17, .dateTime: 18, .date: 19, .time: 20, .numberSigned: 21, .decimalSigned: 22,
            .decimalPassword: 23, .numberPasswordSigned: 24, .decimalPasswordSigned: 25]
        let type = numbers[o.keyboardType] ?? 0
        let action: Int32 = [.none: 1, .go: 2, .search: 3, .send: 4, .previous: 5, .next: 6, .done: 7][o.imeAction] ?? 0
        let caps: Int32 = [.characters: 1, .words: 2, .sentences: 3][o.capitalization] ?? 0
        return [Int32(d(s.min)), Int32(d(s.max)), Int32(d(s.start)), Int32(d(s.end)), type, action, caps, o.autoCorrectEnabled != false ? 1 : 0, singleLine ? 1 : 0]
    }
    func imeAction(_ a: ImeAction) {
        let fm = focusManager, action = a == .default || a == .unspecified ? effectiveAction : a
        let def: () -> Void = {
            switch action {
            case .next: fm?.moveFocus(.next)
            case .previous: fm?.moveFocus(.previous)
            case .done: ComposeView.current?.ime(.stop)
            default: break
            }
        }
        if let h = onImeAction { h(def) } else { def() }
    }
    var effectiveAction: ImeAction { options.imeAction == .unspecified ? .default : options.imeAction }

    // MARK: Cursor

    /// In text coordinates, whole pixels (`calculateCursorRect`).
    func cursorRect() -> CGRect {
        guard let l = layout, state.selection.collapsed else { return .zero }
        let r = l.getCursorRect(d(state.selection.start)), px = textScale
        let w = Swift.max(1, (2 * px).rounded(.down))
        var c = Swift.max(Swift.min(r.minX * px + w / 2, (l.size.width * px).rounded() - w / 2), w / 2)
        c = Int(w) % 2 == 1 ? c.rounded(.down) + 0.5 : c.rounded()
        return CGRect(x: (c - w / 2) / px, y: r.minY, width: w / px, height: r.height)
    }
    /// How far the text is scrolled so that the end of the selection that moved is visible.
    func follow(container: CGFloat, text: CGFloat, vertical: Bool) -> CGFloat {
        let sel = TextRange(d(state.selection.start), d(state.selection.end)), limit = Swift.max(0, text - container)
        self.limit = limit
        defer { scroll = Swift.min(Swift.max(0, scroll), limit) }
        let f = followed
        let offset = sel.end != f?.sel.end ? sel.end : sel.start != f?.sel.start || f?.text != text || f?.container != container ? sel.start : -1
        guard offset >= 0, focused, editable, let l = layout else { return Swift.min(Swift.max(0, scroll), limit) }
        let r = l.getCursorRect(offset), thick = (2 * textScale).rounded() / textScale
        let a = vertical ? r.minY : r.minX, b = vertical ? r.maxY : Swift.min(r.minX + thick, text)
        if f == nil || f!.start != a || f!.text != text || f!.container != container {
            var by: CGFloat = 0
            if b > scroll + container || a < scroll && b - a > container { by = b - scroll - container } else if a < scroll { by = a - scroll }
            scroll += by > 0 ? PixelGrid.ceil(by) : PixelGrid.floor(by)
            followed = (sel, container, text, a)
        }
        return Swift.min(Swift.max(0, scroll), limit)
    }

    // MARK: Touch

    /// Root coordinates → text coordinates inside the visible part.
    func toText(_ p: CGPoint) -> CGPoint {
        CGPoint(x: Swift.min(Swift.max(p.x, innerBounds.minX), innerBounds.maxX) - textOrigin.x, y: Swift.min(Swift.max(p.y, innerBounds.minY), innerBounds.maxY) - textOrigin.y)
    }
    func tap(_ root: CGPoint) {
        guard enabled, focused, let l = layout else { return }
        ui.mouse = false
        if !readOnly { host?.ime(.showKeyboard); if !state.text.isEmpty { ui.showCursorHandle = true } }
        ui.toolbar = .none
        select(TextRange(s(l.getOffsetForPosition(toText(root)))))
    }
    /// First and last offset of the words the finger touched so far; Compose's SelectionAdjustment.Word.
    func words(_ from: Int, _ to: Int) -> TextRange { let r = shownWords(from, to); return TextRange(s(r.min), s(r.max)) }
    func shownWords(_ from: Int, _ to: Int) -> TextRange {
        guard let l = layout else { return TextRange(0) }
        let a = l.getWordBoundary(Swift.min(from, to)), b = l.getWordBoundary(Swift.max(from, to))
        return from > to ? TextRange(b.max, a.min) : TextRange(a.min, b.max)
    }
    func paragraph(_ o: Int) -> TextRange {
        let u = Array(state.text.utf16); var a = Swift.min(o, u.count), b = a
        while a > 0, u[a - 1] != 10 { a -= 1 }
        while b < u.count, u[b] != 10 { b += 1 }
        return TextRange(a, b)
    }
    /// A finger that selects in the text, from a long press or a second quick tap until it is up (TextFieldTextDragObserver).
    /// `from` is -1 while it only moved past the end of a line.
    private var touchDrag: (at: CGPoint, from: Int, whole: Bool, only: Bool, acting: TextHandleKind)?
    func startSelection(_ root: CGPoint, paragraph whole: Bool = false) {
        guard enabled, let l = layout else { return }
        ui.mouse = false
        touchDrag = (root, -1, whole, true, .end); host?.selecting = self
        ui.setDragging(.end, root); ui.showCursorHandle = false; ui.direct = true
        let p = toText(root), line = l.getLineForVerticalPosition(p.y), o = l.getOffsetForPosition(p)
        host?.ime(.hapticLongPress)
        guard p.x >= l.getLineLeft(line), p.x <= l.getLineRight(line) else {
            select(TextRange(s(o))); ui.showCursorHandle = true; ui.toolbar = .cursor; touchDrag?.only = false
            return
        }
        guard !state.text.isEmpty else { return }
        let r = whole ? paragraph(s(o)) : words(o, o)
        ui.remember(raw: o, o); select(r); ui.toolbar = .selection
        touchDrag?.from = r.start
    }
    func dragSelection(to root: CGPoint) {
        guard var t = touchDrag, let l = layout, !state.text.isEmpty else { return }
        let was = state.selection, p = toText(root), line = l.getLineForVerticalPosition(p.y)
        var a = t.from, b: Int, r: TextRange
        if a < 0, p.x < l.getLineLeft(line) || p.x > l.getLineRight(line) {
            a = l.getOffsetForPosition(toText(t.at)); b = l.getOffsetForPosition(p)
            r = a == b ? TextRange(s(a)) : words(a, b)
        } else {
            b = l.getOffsetForPosition(CGPoint(x: root.x - textOrigin.x, y: root.y - textOrigin.y))
            if a < 0 { a = l.getOffsetForPosition(CGPoint(x: t.at.x - textOrigin.x, y: t.at.y - textOrigin.y)); if a == b { return } }
            r = t.whole ? TextRange(paragraph(s(Swift.min(a, b))).min, paragraph(s(Swift.max(a, b))).max) : words(a, b)
            ui.toolbar = .selection
        }
        ui.remember(raw: a, b)
        if t.from < 0, !r.collapsed { t.from = r.start }
        if r != was {
            host?.ime(.hapticTextHandleMove); t.only = false
            t.acting = r.start != was.start && r.end == was.end ? .start : r.start == was.start && r.end != was.end ? .end : r.start + r.end > was.start + was.end ? .end : .start
            if was.collapsed || !r.collapsed { select(r) }
        }
        touchDrag = t
        ui.setDragging(t.acting, root)
    }
    func endSelection() {
        guard let t = touchDrag else { return }
        touchDrag = nil; host?.selecting = nil; ui.clearDragging(); ui.direct = false
        if t.only { suggestSelection() }
    }

    // MARK: Mouse (TextFieldMouseSelectionObserver)

    /// Where the drag began, shown offsets, and the unit: 0 characters, 1 words, 2 paragraphs.
    private var mouseFrom: (at: Int, unit: Int)?
    func mousePress(_ root: CGPoint, clicks: Int, extend: Bool) {
        guard enabled, let l = layout else { return }
        ui.mouse = true; ui.showCursorHandle = false; ui.toolbar = .none
        mouseFrom = extend ? (mouseFrom?.at ?? d(state.selection.start), 0) : (l.getOffsetForPosition(toText(root)), Swift.min(clicks, 3) - 1)
        mouseDrag(to: root)
    }
    func mouseDrag(to root: CGPoint) {
        guard let from = mouseFrom, let l = layout else { return }
        // Not held inside the field: dragging past an edge scrolls the text.
        let b = l.getOffsetForPosition(CGPoint(x: root.x - textOrigin.x, y: root.y - textOrigin.y))
        let low = Swift.min(from.at, b), high = Swift.max(from.at, b)
        switch from.unit {
        case 0: select(TextRange(s(low), s(high)))
        case 1: select(words(low, high))
        default: select(TextRange(paragraph(s(low)).min, paragraph(s(high)).max))
        }
    }
    /// The middle button: the caret goes where it clicks.
    func mouseCaret(_ root: CGPoint) {
        guard enabled, let l = layout else { return }
        ui.mouse = true; ui.showCursorHandle = false; ui.toolbar = .none
        select(TextRange(s(l.getOffsetForPosition(toText(root)))))
    }
    func mouseReleased() { if let f = mouseFrom, f.unit > 0 { suggestSelection() } }
    /// A right click: the menu at the pointer, for the selection it is in, else for the cursor put there.
    func mouseMenu(_ root: CGPoint) {
        guard enabled, let l = layout else { return }
        ui.mouse = true; ui.showCursorHandle = false
        let o = s(l.getOffsetForPosition(toText(root))), sel = state.selection
        if sel.collapsed || o < sel.min || o > sel.max { select(TextRange(o)) }
        ui.toolbar = state.selection.collapsed ? .cursor : .selection
        ui.menuPoint = root
    }

    // MARK: Keys (TextFieldKeyEventHandler with the default key mapping)

    /// `code` and `meta` are Android's; `unicode` is what the key types, 0 for none.
    func key(_ code: Int32, meta: Int32, unicode: UInt32) -> Bool {
        let shift = meta & 1 != 0, alt = meta & 2 != 0, ctrl = meta & 0x1000 != 0
        if unicode >= 32, !(127..<160).contains(unicode), !ctrl, let u = UnicodeScalar(unicode) {
            guard editable else { return false }
            return type(String(Character(u)))
        }
        if code == 4 { if state.selection.collapsed { return false }; ui.deselect(); return true }
        let sel = state.selection, u = Array(state.text.utf16), text = state.text
        func clampLine(_ o: Int, end: Bool) -> Int {
            guard let l = layout else { return o }
            let line = l.getLineForOffset(d(o))
            return s(end ? l.getLineEnd(line, visibleEnd: true) : l.getLineStart(line))
        }
        func vertical(_ by: Int) -> Int {
            guard let l = layout else { return sel.end }
            let line = l.getLineForOffset(d(sel.end)) + by, x = cachedX ?? l.getCursorRect(d(sel.end)).minX
            cachedX = x
            if line < 0 { cachedX = nil; return 0 }; if line >= l.lineCount { cachedX = nil; return u.count }
            if x >= l.getLineRight(line) { return s(l.getLineEnd(line, visibleEnd: true)) }
            return s(l.getOffsetForPosition(CGPoint(x: x, y: l.getLineBottom(line) - 1 / textScale)))
        }
        /// Moves the end of the selection; without shift a selection first collapses to the side of the arrow.
        func move(_ to: Int, keepX: Bool = false) -> Bool {
            if !keepX { cachedX = nil }
            let r = TextRange(shift ? sel.start : to, to)
            defer { select(r) }
            return r != sel
        }
        // Left goes on in text from the right (TextPreparedSelection.moveCursorLeft).
        let rightToLeft = code != 21 && code != 22 ? false : layout.map { $0.lineCount > 0 && $0.getParagraphDirection(d(sel.end)) == .rtl } ?? false
        func erase(_ to: Int) -> Bool {
            guard editable else { return false }
            cachedX = nil
            let r = sel.collapsed ? TextRange(to, sel.end) : sel
            editAsUser(restartIfChanged: false) { b in b.composition = nil; b.delete(r.min, r.max); b.selection = TextRange(r.min) }
            return true
        }
        if [19, 20, 21, 22, 61].contains(code), !ctrl, !alt, singleLine || code != 61 { return edit() || moveFocus(code, shift) }
        return edit()
        func edit() -> Bool { switch code {
        case 21 where rightToLeft, 22 where !rightToLeft: return ctrl ? { _ = move(nextWord(sel.end)); return true }() : !shift && !sel.collapsed ? move(sel.max) : move(nextCharacter(text, sel.end))
        case 21, 22: return ctrl ? { _ = move(previousWord(sel.end)); return true }() : !shift && !sel.collapsed ? move(sel.min) : move(previousCharacter(text, sel.end))
        case 19: return move(vertical(-1), keepX: true)
        case 20: return move(vertical(1), keepX: true)
        case 92, 93:
            guard let l = layout, l.lineCount > 0 else { return false }
            // jumpByPagesOffset: the line that the moved cursor covers most.
            let r = l.getCursorRect(d(sel.end)).offsetBy(dx: 0, dy: (code == 92 ? -1 : 1) * innerBounds.height)
            let edge = l.getLineBottom(l.getLineForVerticalPosition(r.minY))
            _ = move(s(l.getOffsetForPosition(CGPoint(x: r.minX, y: abs(r.minY - edge) > abs(r.maxY - edge) ? r.minY : r.maxY))), keepX: true); return true
        case 122: _ = move(ctrl ? 0 : clampLine(sel.min, end: false)); return true
        case 123: _ = move(ctrl ? u.count : clampLine(sel.max, end: true)); return true
        case 67: return erase(ctrl ? previousWord(sel.end) : alt ? clampLine(sel.end, end: false) : previousCodePointOrEmoji(text, sel.end))
        case 112: return erase(ctrl ? nextWord(sel.end) : alt ? clampLine(sel.end, end: true) : nextCharacter(text, sel.end))
        case 66, 160:
            if !singleLine { return editable && type("\n") }
            imeAction(.unspecified); return true
        case 61: return singleLine || !editable || ctrl || alt ? false : type("\t")
        case 29 where ctrl: cachedX = nil; select(TextRange(0, u.count)); return true
        case 31 where ctrl, 278: copy(); return true
        case 52 where ctrl, 277: guard editable else { return false }; cut(); return true
        case 50 where ctrl, 279: guard editable else { return false }; paste(); return true
        case 54 where ctrl: guard editable else { return false }; if shift { state.undoState.redo() } else { state.undoState.undo() }; notifyKeyboard(restart: true); onValueChange?(state); return true
        default: return false
        } }
    }
    /// Arrows and Tab that the field has no use for go to the next field.
    private func moveFocus(_ code: Int32, _ shift: Bool) -> Bool {
        let to: FocusDirection = code == 19 ? .up : code == 20 ? .down : code == 21 ? .left : code == 22 ? .right : shift ? .previous : .next
        return focusManager?.moveFocus(to) ?? false
    }
    /// After a long press or double tap Android may widen the word to what it takes for one thing, such as an address.
    func suggestSelection() {
        let was = state.selection, text = state.text
        guard !secure, !text.isEmpty, !was.collapsed else { return }
        host?.suggestSelection(text, was) { [weak self] r in
            guard let self, self.state.text.sameCharacters(text), self.state.selection == was, r != was, r.max <= text.utf16.count else { return }
            self.select(r)
        }
    }
    private func type(_ t: String) -> Bool {
        cachedX = nil
        editAsUser(restartIfChanged: true) { b in
            let r = b.selection
            b.composition = nil; b.replace(r.min, r.max, t); b.selection = TextRange(r.min + t.utf16.count)
        }
        return true
    }
    func replaceSelection(_ t: String) { _ = type(t) }
    func cut() { copy(); if !state.selection.collapsed, !secure { replaceSelection("") } }
    func paste() { if let t = host?.clipboard(nil), !t.isEmpty { replaceSelection(t) } }
    func copy() {
        let r = state.selection
        if !r.collapsed, !secure { _ = host?.clipboard(NSString(string: state.text).substring(with: NSRange(location: r.min, length: r.length))) }
    }
    /// Words are looked for in what is shown.
    private func previousWord(_ o: Int) -> Int {
        guard let l = layout else { return o }
        let n = l.layoutInput.text.length, from = d(o)
        var i = from
        while i > 0 { let w = l.getWordBoundary(Swift.min(i, n - 1)); if w.min < i, s(w.min) < o { return s(w.min) }; i -= 1 }
        return 0
    }
    private func nextWord(_ o: Int) -> Int {
        guard let l = layout else { return o }
        let n = l.layoutInput.text.length
        var i = d(o)
        while i < n { let w = l.getWordBoundary(i); if w.max > i, s(w.max) > o { return s(w.max) }; i += 1 }
        return state.text.utf16.count
    }
}

/// An iOS content type given to a field on Android, as the Android hint.
private func contentType(_ t: UITextContentType) -> ContentType {
    switch t.rawValue {
    case "email": return .EmailAddress
    case "new-password": return .NewPassword
    case "one-time-code": return .SmsOtpCode
    case "tel": return .PhoneNumber
    default: return ContentType(t.rawValue)
    }
}

func previousCharacter(_ t: String, _ o: Int) -> Int {
    let i = String.Index(utf16Offset: o, in: t)
    guard i > t.startIndex else { return 0 }
    return t.index(before: i).utf16Offset(in: t)
}
func nextCharacter(_ t: String, _ o: Int) -> Int {
    let i = String.Index(utf16Offset: o, in: t)
    guard i < t.endIndex else { return t.utf16.count }
    return t.index(after: i).utf16Offset(in: t)
}
/// Backspace takes a whole emoji, but only the last code point of anything else (a letter's accent).
func previousCodePointOrEmoji(_ t: String, _ o: Int) -> Int {
    guard o > 0 else { return 0 }
    let from = previousCharacter(t, o), i = String.Index(utf16Offset: from, in: t), c = t[i]
    if c.unicodeScalars.contains(where: { $0.properties.isEmojiPresentation || $0.value == 0xFE0F || $0.value == 0x200D }) { return from }
    return o - (c.unicodeScalars.last.map { $0.value > 0xFFFF ? 2 : 1 } ?? 1)
}

func CoreTextField(state: TextFieldState, modifier: Modifier, enabled: Bool, readOnly: Bool, inputTransformation: InputTransformation?,
                   textStyle: TextStyle, keyboardOptions given: KeyboardOptions, onKeyboardAction: KeyboardActionHandler?,
                   lineLimits: TextFieldLineLimits, onTextLayout: ((TextLayoutResult) -> Void)?, cursorBrush: Brush?,
                   outputTransformation: OutputTransformation?, decorator: TextFieldDecorator?, secure: (TextObfuscationMode, Character)?,
                   onValueChange: ((TextFieldState) -> Void)?, interactionSource: MutableInteractionSource? = nil, file: StaticString, line: UInt, column: UInt) {
    let given = given, always: () -> Void = { _ = state }
    restartable(siteKey(file, line, column &+ 9), [always as Any]) {
        let keyboardOptions = secure != nil && given == .Default ? KeyboardOptions(autoCorrectEnabled: false, keyboardType: .password) : given
        let c = remember(file: file, line: line, column: column) { AndroidTextField(state) }
        let requester = remember(file: file, line: line, column: column &+ 1) { FocusRequester() }
        let focused = remember(file: file, line: line, column: column &+ 2) { mutableStateOf(false) }
        let blink = remember(file: file, line: line, column: column &+ 3) { mutableStateOf(true) }
        let bringer = remember(file: file, line: line, column: column &+ 5) { BringIntoViewRequester() }
        let colors = LocalTextSelectionColors.current
        c.state = state; c.singleLine = lineLimits == .singleLine; c.secure = secure != nil; c.obfuscation = secure?.0 ?? .hidden; c.enabled = enabled; c.readOnly = readOnly
        c.options = (inputTransformation?.keyboardOptions).map { $0.merge(keyboardOptions) } ?? keyboardOptions
        c.transformation = inputTransformation; c.onImeAction = onKeyboardAction; c.onValueChange = onValueChange
        c.focusManager = LocalFocusManager.current; c.ui.handleColor = Int32(bitPattern: colors.handleColor.toArgb())

        DisposableEffect(ObjectIdentifier(c), file: file, line: line, column: column) { { if c.focused { c.focusChanged(false, showKeyboard: false) }; c.autofillDisposed() } }

        let (minLines, maxLines): (Int, Int) = { if case let .multiLine(a, b) = lineLimits { return (a, b) }; return (1, 1) }()
        let vertical = !c.singleLine
        let scroller = rememberScrollableState(file: file, line: line, column: column &+ 7) { c.scrollBy($0) }
        // A key restarts only this part, as in Compose, where the text is measured and drawn without the field around it.
        let always: () -> Void = { _ = c }
        let inner: () -> Void = {
            restartable(siteKey(file, line, column &+ 8), [always as Any]) {
                let raw = state.text
                var display = raw, styled: AnnotatedString?
                c.offsetMap = nil; c.shown = { $0 }
                if let (mode, ch) = secure, mode != .visible {
                    var units = [UInt16](repeating: String(ch).utf16.first!, count: raw.utf16.count)
                    let r = c.reveal.value; if r >= 0, r < units.count { units[r] = Array(raw.utf16)[r] }
                    display = String(decoding: units, as: UTF16.self)
                    c.shown = { String(repeating: String(ch), count: $0.utf16.count) }
                } else if let v = outputTransformation as? VisualOutput {
                    let r = v.shown(raw)
                    styled = r.0; display = r.0.text; c.offsetMap = r.1
                    c.shown = { v.shown($0).0.text }
                } else if let t = outputTransformation {
                    let b = TextFieldBuffer(text: raw, selection: state.selection)
                    t.transformOutput(b); display = b.text; c.offsetMap = OffsetMap(edits: b.edits)
                    c.shown = { let b = TextFieldBuffer(text: $0, selection: TextRange(0)); t.transformOutput(b); return b.text }
                }
                if c.singleLine, secure == nil {
                    func flat(_ s: String) -> String {
                        s.utf16.contains { $0 == 10 || $0 == 13 } ? String(decoding: s.utf16.map { $0 == 10 ? 32 : $0 == 13 ? 0xFEFF : $0 }, as: UTF16.self) : s
                    }
                    display = flat(display); c.shown = { [shown = c.shown] in flat(shown($0)) }
                }
                var shown = styled.map { AnnotatedString(display, spanStyles: $0.spanStyles, paragraphStyles: $0.paragraphStyles) } ?? AnnotatedString(display)
                if let k = state.composition, c.offsetMap == nil, secure == nil {
                    shown = buildAnnotatedString { $0.append(display); $0.addStyle(SpanStyle(textDecoration: .underline), start: k.min, end: k.max) }
                }

                // The cursor is on for 500 ms after every change, then blinks.
                LaunchedEffect(focused.value, raw, state.selection, file: file, line: line, column: column) { _ in
                    blink.value = true
                    while focused.value { try? await Task.sleep(nanoseconds: 500_000_000); if Task.isCancelled { return }; blink.value.toggle() }
                }
                // The cursor stays visible: when it moves, and when the keyboard comes up over it.
                let keyboard = focused.value ? WindowInsets.imeAnimationTarget.bottom : 0
                LaunchedEffect(focused.value, raw, state.selection, keyboard, file: file, line: line, column: column &+ 6) { _ in
                    guard focused.value, c.editable, let l = c.layout else { return }
                    await bringer.bringIntoView(l.getCursorRect(min(c.d(state.selection.end), l.layoutInput.text.length)))
                }
                SideEffect { if c.focused { c.notifyKeyboard(restart: false) }; c.autofillTextChanged() }
                let density = LocalDensity.current
                let text = Modifier
                    .semantics { $0.isInsideField = true }
                    .onGloballyPositioned { c.innerBounds = $0.layoutRect; let o = c.canScroll; if c.overflows.untrackedValue != o { c.overflows.value = o } }
                    .clipToBounds()
                    .layout { m, cons in
                        // The least width reaches the text too (`textFieldMinSize`, propagateMinConstraints).
                        var ten = TextLayoutInput(text: AnnotatedString("HHHHHHHHHH"), style: textStyle, maxLines: 1, softWrap: false, constraints: Constraints(minW: 0, maxW: .infinity, minH: 0, maxH: .infinity))
                        ten.fontScale = TextLayouter.shared.override(density)
                        let least = TextLayouter.shared.layout(ten).size
                        let p = m.measure(Constraints(minW: max(cons.minW, min(least.width, cons.maxW)), maxW: vertical ? cons.maxW : .infinity, minH: vertical ? 0 : cons.minH, maxH: vertical ? .infinity : cons.maxH))
                        _ = state.selection; _ = focused.value; _ = c.scrolled.value
                        var most = cons.maxH
                        if let l = c.layout, maxLines < l.lineCount { most = min(most, l.getLineBottom(maxLines - 1)) }
                        let w = min(max(p.width, cons.minW, min(least.width, cons.maxW)), cons.maxW), h = max(cons.minH, min(max(p.height, least.height), most))
                        let s = vertical ? c.follow(container: h, text: p.height, vertical: true) : c.follow(container: w, text: p.width, vertical: false)
                        return MeasureResult(width: w, height: h, contentOffset: vertical ? CGPoint(x: 0, y: -s) : CGPoint(x: -s, y: 0))
                    }
                    .bringIntoViewRequester(bringer)
                    .onGloballyPositioned { c.textCoordinates = $0; c.textOrigin = $0.layoutRect.origin; c.textSize = $0.size }
                    .drawWithContent { s in
                        let sel = state.selection
                        c.textNode = s.recorder.node
                        if !sel.collapsed, let l = c.layout {
                            s.drawPath(l.getPathForRange(c.d(sel.min), c.d(sel.max)), color: colors.backgroundColor)
                        }
                        s.drawContent()
                        if sel.collapsed, focused.value, c.editable, blink.value {
                            let r = c.cursorRect()
                            s.drawRect(cursorBrush ?? .solid(Color(0, 0, 0)), topLeft: r.origin, size: r.size)
                        }
                    }
                let drawn: () -> Void = {
                    BasicText(shown, modifier: text, style: textStyle, onTextLayout: { c.layout = $0; onTextLayout?($0) },
                              softWrap: vertical, maxLines: vertical ? .max : 1, minLines: minLines, file: file, line: line, column: column)
                }
                // A field selects its own text: a SelectionContainer around it leaves it alone.
                if LocalSelectionRegistrar.current == nil { drawn() }
                else { CompositionLocalProvider(LocalSelectionRegistrar.provides(nil), file: file, line: line, column: column &+ 9) { drawn() } }
            }
        }

        let highlight = LocalAutofillHighlightColor.current
        let outer = modifier
            .drawWithContent { s in
                s.drawContent()
                if c.autofilled.value { s.drawRect(.solid(highlight), topLeft: .zero, size: s.size) }
            }
            .pointerHoverIcon(.text)
            .focusRequester(requester)
            .onFocusChanged { f in
                guard f.isFocused != c.focused else { return }
                focused.value = f.isFocused; if !f.isFocused { c.hideTyped() }
                c.focusChanged(f.isFocused, showKeyboard: c.options.showKeyboardOnFocus != false)
            }
            .scrollable(scroller, orientation: vertical ? .vertical : .horizontal, enabled: enabled && c.overflows.value, reverseDirection: true)
            .focusable(enabled, interactionSource: interactionSource, file: file, line: line, column: column)
            .semantics(mergeDescendants: true) { s in
                // A password is marked as one, services decide what to say.
                s.editableText = secure == nil ? c.shownText : state.text; s.textSelectionRange = c.d(state.selection.min)..<c.d(state.selection.max)
                if c.secure { s.password() }
                if !enabled { s.disabled() }
                if c.editable { s.setText { t in c.editAsUser(restartIfChanged: true) { b in b.replace(0, b.length, t); b.placeCursorAtEnd() }; return true } }
                if c.editable {
                    s.insertTextAtCursor { t in
                        c.editAsUser(restartIfChanged: true) { b in
                            let at = b.selection
                            b.replace(at.min, at.max, t); b.selection = TextRange(at.min + t.utf16.count)
                        }
                        return true
                    }
                }
                s.setSelection { a, b, _ in
                    let n = state.text.utf16.count
                    guard a != state.selection.start || b != state.selection.end, min(a, b) >= 0, max(a, b) <= n else { return false }
                    c.ui.toolbar = .none; c.select(TextRange(a, b)); return true
                }
                s.onImeAction { c.imeAction(c.effectiveAction); return true }
                s.contentDataType = .Text
                s.fillableData = .createFromText(s.editableText ?? "")
                s.onFillData { c.fill($0) }
                // What the app said stands; otherwise the field's own type, then what the keyboard type says.
                if s.contentType == nil {
                    if let t = c.options.textContentType { s.contentType = contentType(t) }
                    else if c.secure { s.contentType = .Password }
                    else {
                        switch c.options.keyboardType {
                        case .email: s.contentType = .EmailAddress
                        case .password, .passwordVisible, .numberPassword, .decimalPassword, .numberPasswordSigned, .decimalPasswordSigned: s.contentType = .Password
                        case .phone: s.contentType = .PhoneNumber
                        default: break
                        }
                    }
                }
                if !state.selection.collapsed, !c.secure {
                    s.copyText { c.copy(); return true }
                    if c.editable { s.cutText { c.cut(); return true } }
                }
                if c.editable { s.pasteText { c.paste(); return true } }
                s.onClick { if !c.focused { requester.requestFocus() } else if c.editable { c.host?.ime(.showKeyboard) }; return true }
                s.onLongClick { if !c.focused { requester.requestFocus() }; c.ui.toolbar = .selection; return true }
            }
            // Modifier.stylusHandwriting: a pen that moves starts Android's handwriting.
            // What the keyboard writes arrives as text; its gestures (select, delete) are not taken.
            .pointerInput(ObjectIdentifier(c)) { scope in
                try await scope.awaitEachGesture { s in
                    let down = try await s.awaitFirstDown(requireUnconsumed: true, pass: .initial)
                    guard down.type == .stylus || down.type == .eraser else { return }
                    var slop: CGFloat = 0, on = false
                    assumeMainActor { slop = c.host?.handwritingSlop ?? 0; on = c.enabled }
                    guard on, slop > 0 else { return }
                    let pass: PointerEventPass = down.position.x >= 0 && down.position.x < s.size.width && down.position.y >= 0 && down.position.y < s.size.height ? .initial : .main
                    while true {
                        let e = try await s.awaitPointerEvent(pass)
                        guard let ch = e.changes.first(where: { !$0.isConsumed && $0.id == down.id && $0.pressed }),
                              ch.uptimeMillis - down.uptimeMillis < s.viewConfiguration.longPressTimeoutMillis else { return }
                        if hypot(ch.position.x - down.position.x, ch.position.y - down.position.y) > slop { ch.consume(); break }
                    }
                    assumeMainActor {
                        if !c.focused { requester.requestFocus() }
                        // Not for passwords: they get the keyboard, as any focus does.
                        if !c.secure && c.editable { c.host?.ime(.startStylusHandwriting) }
                    }
                    while true {
                        let e = try await s.awaitPointerEvent(.initial)
                        guard let ch = e.changes.first(where: { !$0.isConsumed && $0.id == down.id && $0.pressed }) else { return }
                        ch.consume()
                    }
                }
            }
            .pointerInput(ObjectIdentifier(c)) { scope in
                var last: (up: Int64, at: CGPoint, count: Int) = (-10_000, .zero, 0)
                try await scope.awaitEachGesture { s in
                    // Not awaitFirstDown: that leaves out a right click.
                    var press: PointerEvent
                    repeat { press = try await s.awaitPointerEvent() } while !press.changes.allSatisfy { $0.changedToDownIgnoreConsumed }
                    let down = press.changes[0], buttons = press.buttons
                    func root(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + c.outerOrigin.x, y: p.y + c.outerOrigin.y) }
                    let near = hypot(down.position.x - last.at.x, down.position.y - last.at.y) < 100
                    let count = near && down.uptimeMillis - last.up < s.viewConfiguration.doubleTapTimeoutMillis ? last.count + 1 : 1
                    /// The word (or paragraph) at the finger, then every word it moves over.
                    @PointerInputActor func select(_ from: CGPoint, paragraph: Bool) async throws {
                        assumeMainActor { c.startSelection(root(from), paragraph: paragraph) }
                        _ = try await s.drag(down.id) { ch in ch.consume(); MainActor.assumeIsolated { c.dragSelection(to: root(ch.position)) } }
                        for ch in s.currentEvent.changes { ch.consume() }
                        assumeMainActor { if !c.focused { requester.requestFocus() }; c.endSelection() }
                    }
                    if down.type == .mouse {
                        down.consume()
                        if buttons.isTertiaryPressed {
                            assumeMainActor { if !c.focused { requester.requestFocus() }; c.mouseCaret(root(down.position)) }
                        } else if buttons.isSecondaryPressed {
                            assumeMainActor { if !c.focused { requester.requestFocus() }; c.mouseMenu(root(down.position)) }
                        } else if buttons.isPrimaryPressed || !buttons.areAnyPressed {
                            assumeMainActor { if !c.focused { requester.requestFocus() }; c.mousePress(root(down.position), clicks: count, extend: (c.host?.touchMeta ?? 0) & 1 != 0) }
                            _ = try await s.drag(down.id) { ch in ch.consume(); MainActor.assumeIsolated { c.mouseDrag(to: root(ch.position)) } }
                            for ch in s.currentEvent.changes { ch.consume() }
                            assumeMainActor { c.mouseReleased() }
                            last = (s.currentEvent.changes.first?.uptimeMillis ?? down.uptimeMillis, down.position, count)
                        }
                        return
                    }
                    if count > 1 {
                        down.consume()
                        try await select(down.position, paragraph: count > 2)
                        last = (s.currentEvent.changes.first?.uptimeMillis ?? down.uptimeMillis, down.position, count)
                        return
                    }
                    switch try await s.awaitPressOutcome(down.id) {
                    case .moved: last = (-10_000, .zero, 0)
                    case .held: last = (-10_000, .zero, 0); try await select(down.position, paragraph: false)
                    case .up(let up) where up.isConsumed: last = (-10_000, .zero, 0)       // cancelled: a list scrolls instead
                    case .up(let up):
                        up.consume(); last = (up.uptimeMillis, up.position, 1)
                        assumeMainActor { if !c.focused { requester.requestFocus() }; c.tap(root(up.position)) }
                    }
                }
            }
            .onGloballyPositioned { c.outerOrigin = $0.layoutRect.origin }
        Box(outer, propagateMinConstraints: true, file: file, line: line, column: column) { if let decorator { decorator(inner) } else { inner() } }
    }
}
#endif
