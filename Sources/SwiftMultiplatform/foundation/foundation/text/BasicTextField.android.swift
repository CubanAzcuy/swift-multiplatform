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

/// What Swift asks of Android's input method (and Kotlin does in `Bridge.ime`).
public enum ImeCall: Int32 { case start = 0, stop, updateSelection, restart, showKeyboard, hapticTextHandleMove, hapticLongPress, haptic, hideKeyboard, systemBarIcons,
    autofillEntered, autofillExited, autofillChanged, autofillRequest, autofillCommit, autofillCancel, autofillGone, startStylusHandwriting, keepScreenOn, contentSensitive, clickSound,
    addGestureExclusion, removeGestureExclusion, addKeepClear, removeKeepClear, secureWindow, textChanged,
    prepareStylusHandwritingDelegation, acceptStylusHandwritingDelegation, requestLayout, focusView, invalidKeySound, textToolbar = 60, autofillToggled, requestRectangle, navigationSound = 64 }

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
    /// The value-based field (Compose's CoreTextField): its keyboard, its keys and its accessibility services work on the
    /// text as the app gave it, not as the VisualTransformation shows it.
    var valueBased = false
    /// An offset of the state's text as the keyboard counts it.
    func k(_ o: Int) -> Int { valueBased ? o : d(o) }
    var keyboardText: String { valueBased ? state.text : shownText }
    /// The value-based field's text with its styles: what copy, cut and paste keep (TextFieldSelectionManager).
    var annotatedText: AnnotatedString {
        if let a = state.valueAnnotated, a.text.sameCharacters(state.text) { return a }
        return AnnotatedString(state.text)
    }
    /// What a handwriting gesture would select or delete, in the offsets of the text as shown.
    struct GesturePreview: Equatable { var range: TextRange; var deletion: Bool }
    let gesturePreview = mutableStateOf(GesturePreview?.none)
    /// ViewConfiguration.handwritingGestureLineMargin, where the field is.
    var handwritingLineMargin: CGFloat = 16
    /// The text's origin, scrolling included, and the inner field's box, in root coordinates.
    /// In the root, as laid out; what goes to Android goes through `shown` (graphicsLayers around the field).
    var textOrigin = CGPoint.zero, innerBounds = CGRect.zero, outerOrigin = CGPoint.zero, outerSize = CGSize.zero
    var textCoordinates: LayoutCoordinates?
    func shown(_ p: CGPoint) -> CGPoint { textCoordinates?.shown(p) ?? p }
    func shown(_ r: CGRect) -> CGRect { textCoordinates?.shown(r) ?? r }
    var focused = false
    /// The interceptors around the field, and its session while one of them has a say.
    var interceptor: ChainedPlatformTextInputInterceptor?
    private var inputTask: Task<Void, Never>?
    lazy var commands = ImeEditCommandScope(self)
    lazy var ui = AndroidTextFieldSelection(self)
    @WeakNode var textNode: LayoutNode?
    let dropTarget = TextFieldDropTarget()
    let dropHovering = mutableStateOf(false)
    var interactions: MutableInteractionSource?
    var textSize = CGSize.zero
    /// The part of the text that shows, in root coordinates.
    var visibleText: CGRect {
        var r = innerBounds.intersection(CGRect(origin: textOrigin, size: textSize)), n = textNode?.parent
        while let p = n, !r.isNull { for c in SemanticsSnapshot.clips(p) { r = r.intersection(c) }; n = p.parent }
        return r
    }
    private var sent: (TextRange, TextRange?)?
    private var sentText = ""

    // Autofill (AndroidAutofillManager.android.kt is the other half).
    let autofilled = mutableStateOf(false)
    /// What the keyboard's next setComposingText carries (Bridge.imeEdit 12), and the looks of what it composes.
    var nextComposingStyles: [AnnotatedString.Range<SpanStyle>] = []
    let composingStyles = mutableStateOf(ComposingStyles?.none)
    private var filledText = "", autofillSent = ""
    /// The semantics id the services know this field by; 0 until it has been drawn.
    private var autofillId: Int32 = 0
    private var autofillAsked = false
    /// Fields and other nodes with a content type that are on screen: when the last one leaves, what was typed is committed.
    nonisolated(unsafe) static var committable = Set<Int32>()
    private var autofillNode: LayoutNode? {
        var n = textNode
        while let x = n { if x.androidSemantics()?.config.editableText != nil { return x }; n = x.parent }
        return nil
    }
    private func autofillBounds() -> (Int, Int, Int) {
        let px = textScale, r = shown(innerBounds)
        return (Int(r.minX * px), Int(r.minY * px), Int(min(r.width * px, 32767)) << 16 | Int(min(r.height * px, 65535)))
    }
    /// Tells a running autofill session that the field is on screen (AndroidAutofillManager's onPostAttach and the first values of
    /// onSemanticsChanged). After this draw: the semantics are read then.
    func autofillAppearedOnce() {
        guard !autofillAsked else { return }
        autofillAsked = true
        DispatchQueue.main.async { [weak self] in
            guard let self, let node = self.autofillNode, let c = node.androidSemantics()?.config else { return }
            self.autofillId = node.semanticsId
            if c.contentType != nil { Self.committable.insert(self.autofillId) }
            host?.ime(.autofillGone, Int(self.autofillId), 1)
        }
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
    /// The field's `scrollState`; the layout reads it.
    var scrollState = ScrollState()
    private(set) var scroll: CGFloat {
        get { scrollState.valueState.untrackedValue }
        set { scrollState.set(newValue) }
    }
    private var limit: CGFloat { scrollState.limit.isFinite ? scrollState.limit : 0 }
    var canScroll: Bool { limit > 0 }
    /// There is something to scroll.
    let overflows = mutableStateOf(false)
    /// Scrolls the text by `delta` (forward is positive) as far as it goes; returns how far that was.
    func scrollBy(_ delta: CGFloat) -> CGFloat {
        let old = scroll
        scroll = Swift.min(Swift.max(0, scroll + delta), limit)
        return scroll - old
    }
    private var followed: (sel: TextRange, container: CGFloat, text: CGFloat, start: CGFloat)?
    var preparedSelectionState = TextFieldPreparedSelectionState()
    /// Keys whose press the field took: their release is its too.
    var consumedDownKeys = Set<Int32>()

    init(_ s: TextFieldState) { state = s }
    var host: ComposeView? { ComposeView.owning(focusManager) }
    /// Compose's selectionWedgeAffinity: on which side of text an OutputTransformation added the ends of the selection
    /// are shown; false is before it.
    let wedge = mutableStateOf(SelectionWedgeAffinity(start: false, end: false))
    func d(_ o: Int) -> Int {
        guard let map = offsetMap else { return o }
        if map.mapping != nil { return map.toDisplay(o) }
        let r = map.toDisplayRange(o)
        if r.collapsed { return r.min }
        let s = state.selection
        return (!s.collapsed && o == s.end ? wedge.value.end : wedge.value.start) ? r.max : r.min
    }
    /// A cursor takes `end` for both its ends, a selection for the end that moved.
    func setWedge(end: Bool) {
        let new = state.selection.collapsed ? SelectionWedgeAffinity(start: end, end: end) : SelectionWedgeAffinity(start: wedge.untrackedValue.start, end: end)
        guard wedge.untrackedValue != new else { return }
        wedge.value = new
        notifyKeyboard(restart: false)
    }
    /// TextFieldSelectionState's placeCursorAtNearestOffset: in added text the nearer side.
    func placeCursor(_ o: Int, at point: CGPoint) {
        guard let map = offsetMap, map.mapping == nil, let l = layout else { select(TextRange(s(o))); return }
        let source = map.toSourceRange(o), a = map.toDisplayRange(source.min), b = map.toDisplayRange(source.max)
        let shown = TextRange(Swift.min(a.min, b.min), Swift.max(a.max, b.max))
        if shown.collapsed { select(TextRange(source.min)); return }
        func distance(_ i: Int) -> CGFloat {
            let r = l.getCursorRect(Swift.min(i, l.layoutInput.text.length))
            return hypot(r.midX - point.x, r.midY - point.y)
        }
        let atEnd = distance(shown.max) < distance(shown.min)
        if source.collapsed { select(TextRange(source.min)); setWedge(end: atEnd) } else { select(TextRange(atEnd ? source.max : source.min)) }
    }
    func s(_ o: Int) -> Int { offsetMap?.toSource(o) ?? o }

    /// An edit by the user: the input transformation sees it, undo remembers it and the keyboard hears what it doesn't know.
    func editAsUser(restartIfChanged: Bool, merge: Bool = true, _ block: (TextFieldBuffer) -> Void) {
        let units = secure ? Array(state.text.utf16) : []
        defer { if secure { revealTyped(units) } }
        let b = TextFieldBuffer(text: state.text, selection: state.selection, composition: state.composition)
        b.seedStyles(state.styleBuffer)
        block(b)
        let wanted = b.text, before = state.text
        if !state.commit(b, undoable: true, transformation: transformation, merge: merge) {
            state.commit(TextFieldBuffer(text: state.text, selection: state.selection), undoable: false, transformation: nil)
        }
        let filtered = !state.text.sameCharacters(wanted)
        // updateWedgeAffinity: after an edit the cursor stands before what is added at it.
        if !state.text.sameCharacters(before), state.selection.collapsed { wedge.value = SelectionWedgeAffinity(start: false, end: false) }
        notifyKeyboard(restart: filtered || restartIfChanged && !state.text.sameCharacters(before))
        onValueChange?(state)
    }

    /// The edit under way comes from a physical keyboard (ChangeTracker's isFromHardwareSource): passwords have a setting of its own for it.
    var fromHardwareKeyboard = false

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
        let shows = obfuscation == .revealLastTyped || obfuscation == .system && (fromHardwareKeyboard ? androidShowsKeyboardPasswords : androidShowsPasswords)
        guard new.count - a - b == 1, state.selection.collapsed, shows else { hideTyped(); return }
        // Next to the same character the texts alone don't say which one is new: the cursor does.
        let cursor = state.selection.min, at = cursor > 0 && new[cursor - 1] == new[a] ? cursor - 1 : a
        guard reveal.value != at else { return }
        reveal.value = at; hiding?.cancel()
        hiding = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            if !Task.isCancelled { self?.hideTyped() }
        }
    }
    func hideTyped() { hiding?.cancel(); hiding = nil; if reveal.value != -1 { reveal.value = -1 } }
    func select(_ r: TextRange) {
        guard r != state.selection else { return }
        state.commit(TextFieldBuffer(text: state.text, selection: r, composition: state.composition), undoable: false, transformation: transformation)
        notifyKeyboard(restart: false)
        onValueChange?(state)
    }
    func notifyKeyboard(restart: Bool) {
        guard focused, host?.textField === self else { return }
        let sel = TextRange(k(state.selection.min), k(state.selection.max)), comp = state.composition.map { TextRange(k($0.min), k($0.max)) }
        if restart { host?.ime(.restart) }
        else if sent == nil || sent!.0 != sel || sent!.1 != comp { host?.ime(.updateSelection, sel.min, sel.max, comp?.min ?? -1, comp?.max ?? -1) }
        // A keyboard that watches the extracted text hears about new text also where the selection stayed.
        else if !state.text.sameCharacters(sentText) { host?.ime(.textChanged) }
        sent = (sel, comp); sentText = state.text
    }
    /// What the keyboard's session was started for.
    private var inputFor: (state: ObjectIdentifier, options: KeyboardOptions, editable: Bool)?
    /// After a composition: a focused field that is another one now, or may no longer be edited (TextFieldDecoratorModifierNode.updateNode).
    func inputSettingsChanged() {
        let now = (state: ObjectIdentifier(state), options: options, editable: editable)
        let old = inputFor
        inputFor = now
        guard focused, let old, old != now else { return }
        if editable {
            sent = nil; host?.textField = self
            startInput(showKeyboard: !old.editable)
        } else if host?.textField === self {
            inputTask?.cancel(); inputTask = nil
            host?.textField = nil; host?.inputRequest = nil; host?.ime(.stop)
            commands.closeConnection()
        }
    }
    func focusChanged(_ on: Bool, showKeyboard: Bool) {
        focused = on
        if on { host?.selectionField = self } else if host?.selectionField === self { host?.selectionField = nil }
        ui.focusChanged(on)
        if on {
            guard editable else { return }
            sent = nil; host?.textField = self
            startInput(showKeyboard: showKeyboard)
        } else {
            if autofillId != 0 { host?.ime(.autofillExited, Int(autofillId)) }
            inputTask?.cancel(); inputTask = nil
            if host?.textField === self { host?.textField = nil; host?.inputRequest = nil; host?.ime(.stop) }
            commands.closeConnection()
            // What was being composed stays as it is (finishComposingText).
            state.commit(TextFieldBuffer(text: state.text, selection: TextRange(state.selection.max)), undoable: false, transformation: transformation)
            notifyKeyboard(restart: false)
            onValueChange?(state)
        }
    }
    /// The keyboard starts through a session, so that `InterceptPlatformTextInput` can change or keep the request. With
    /// no interceptor it starts at once.
    private func startInput(showKeyboard: Bool) {
        inputTask?.cancel(); inputTask = nil
        guard let view = host else { return }
        let request = TextFieldInputRequest(self)
        guard let interceptor else {
            view.textInputSessions.end()
            view.inputRequest = request
            view.ime(.start)
            autofillEntered()
            if showKeyboard { view.ime(.showKeyboard) }
            return
        }
        autofillEntered()
        if showKeyboard { request.onConnected = { [weak view] in view?.ime(.showKeyboard) } }
        view.textInputSessions.end()
        inputTask = view.textInputSessions.launch(interceptor, request)
    }
    /// What the field shows is all the keyboard gets: dots for a password, a space for a newline on a single line.
    var shownText: String { shown(state.text) }
    var shown: (String) -> String = { $0 }
    /// The words of EditorInfo that are not numbers: private options, the languages to hint at, and whether content other
    /// than text is taken. Apart by 1F.
    func editorStrings() -> String {
        [options.platformImeOptions?.privateImeOptions ?? "", options.hintLocales?.tags.joined(separator: ",") ?? "",
         textNode?.receiveContentConfiguration() != nil ? "1" : ""].joined(separator: "\u{1F}")
    }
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
        return [Int32(k(s.min)), Int32(k(s.max)), Int32(k(s.start)), Int32(k(s.end)), type, action, caps, o.autoCorrectEnabled != false ? 1 : 0, singleLine ? 1 : 0]
    }
    func imeAction(_ a: ImeAction) {
        let fm = focusManager, action = a == .default || a == .unspecified ? effectiveAction : a
        let perform: (ImeAction) -> Void = {
            switch $0 {
            case .next: fm?.moveFocus(.next)
            case .previous: fm?.moveFocus(.previous)
            case .done: ComposeView.current?.ime(.stop)
            default: break
            }
        }
        let def: () -> Void = { perform(action) }
        // As onImeActionPerformed: the handler is not asked about no action (Enter where none was set).
        if let h = onImeAction, action != .none, action != .default { KeyboardActionRunner.running(perform) { h(def) } } else { def() }
    }
    var effectiveAction: ImeAction { options.imeAction == .unspecified ? .default : options.imeAction }

    // MARK: Cursor

    /// In text coordinates, whole pixels (`calculateCursorRect`).
    func cursorRect() -> CGRect {
        guard let l = layout, state.selection.collapsed else { return .zero }
        let r = l.getCursorRect(d(state.selection.start)), px = textScale
        let w = Swift.max(1, (2 * px).rounded(.down))
        // Right to left, the caret lies left of its place.
        var c = Swift.max(Swift.min(rtl ? r.maxX * px - w / 2 : r.minX * px + w / 2, (l.size.width * px).rounded() - w / 2), w / 2)
        c = Int(w) % 2 == 1 ? c.rounded(.down) + 0.5 : c.rounded()
        return CGRect(x: (c - w / 2) / px, y: r.minY, width: w / px, height: r.height)
    }
    /// TextFieldSelectionState.getFocusRect, in the field's own coordinates; nil for the whole field.
    func fieldFocusRect() -> CGRect? {
        guard focused, let l = layout else { return nil }
        let sel = state.selection, length = l.layoutInput.text.length
        let r = sel.collapsed ? cursorRect() : l.getPathForRange(Swift.min(d(sel.min), length), Swift.min(d(sel.max), length)).getBounds()
        return r.offsetBy(dx: textOrigin.x - outerOrigin.x, dy: textOrigin.y - outerOrigin.y)
    }
    private var shownFor: TextRange?
    /// The end of the selection that moved since the last call, as `follow` has it (calculateOffsetToFollow): asking for the other one
    /// would scroll the text back from where `follow` put it.
    func endToShow() -> Int {
        let sel = state.selection, was = shownFor
        shownFor = sel
        return sel.end != was?.end ? sel.end : sel.start
    }
    /// How far the text is scrolled so that the end of the selection that moved is visible.
    func follow(container: CGFloat, text: CGFloat, vertical: Bool) -> CGFloat {
        let sel = TextRange(d(state.selection.start), d(state.selection.end)), limit = Swift.max(0, text - container)
        scrollState.setMax(limit, viewport: container)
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
        let p = toText(root)
        placeCursor(l.getOffsetForPosition(p), at: p)
    }
    /// First and last offset of the words the finger touched so far; Compose's SelectionAdjustment.Word.
    func words(_ from: Int, _ to: Int) -> TextRange { let r = shownWords(from, to); return TextRange(s(r.min), s(r.max)) }
    func shownWords(_ from: Int, _ to: Int) -> TextRange {
        guard let l = layout else { return TextRange(0) }
        let a = l.getWordBoundary(Swift.min(from, to)), b = l.getWordBoundary(Swift.max(from, to))
        return from > to ? TextRange(b.max, a.min) : TextRange(a.min, b.max)
    }
    func paragraph(_ o: Int) -> TextRange { state.text.getParagraphBoundary(o) }
    /// A finger that selects in the text, from a long press or a second quick tap until it is up (TextFieldTextDragObserver).
    /// `from` is -1 while it only moved past the end of a line.
    private var touchDrag: (at: CGPoint, from: Int, whole: Bool, only: Bool, acting: TextHandleKind)?
    func startSelection(_ root: CGPoint, paragraph whole: Bool = false, held: Bool = false) {
        guard enabled, let l = layout else { return }
        ui.mouse = false; cursorDrag = false
        if held, holdsCursor(root) { startCursorDrag(root); return }
        touchDrag = (root, -1, whole, true, .end); host?.selecting = self
        ui.setDragging(.end, root); ui.showCursorHandle = false; ui.direct = true
        let p = toText(root), line = l.getLineForVerticalPosition(p.y), o = l.getOffsetForPosition(p)
        host?.ime(.hapticLongPress)
        guard p.x >= l.getLineLeft(line), p.x <= l.getLineRight(line) else {
            placeCursor(o, at: p); ui.showCursorHandle = true; ui.toolbar = .cursor; touchDrag?.only = false
            return
        }
        guard !state.text.isEmpty else { return }
        let r = whole ? paragraph(s(o)) : words(o, o)
        ui.remember(raw: o, o); select(r); ui.toolbar = .selection
        touchDrag?.from = d(r.start)
    }
    /// A finger that was held beside the text, or on the cursor at the end of its line, moves the cursor, as in Android's own text
    /// fields (Editor.performLongClick, InsertionPointCursorController). Compose selects words once such a finger is over the text.
    private var cursorDrag = false
    private func holdsCursor(_ root: CGPoint) -> Bool {
        guard let l = layout else { return false }
        let p = toText(root), line = l.getLineForVerticalPosition(p.y)
        if p.x < l.getLineLeft(line) || p.x > l.getLineRight(line) { return true }
        // On the text itself only near a cursor at the end of its line. Whether its handle shows doesn't matter: typing hides it,
        // and a finger put on the cursor covers the last letter as much as the place behind it.
        guard focused, state.selection.collapsed else { return false }
        let o = d(state.selection.start)
        return l.getLineForOffset(o) == line && o >= l.getLineEnd(line, visibleEnd: true) && abs(p.x - cursorRect().midX) <= 20
    }
    private func startCursorDrag(_ root: CGPoint) {
        guard let l = layout else { return }
        let p = toText(root)
        cursorDrag = true; host?.selecting = self
        host?.ime(.hapticLongPress)
        placeCursor(l.getOffsetForPosition(p), at: p)
        // A field that gets the focus only when the finger is up shows its magnifier by `direct`.
        ui.direct = !focused; ui.showCursorHandle = true; ui.toolbar = .cursor
        ui.setDragging(.cursor, root)
    }
    /// A finger that slides sideways in the focused field takes the cursor along at once, from wherever it went down
    /// (InsertionPointCursorController.startCursorDrag, on by default in Android). Compose scrolls a long line instead.
    var slidesCursor: Bool { editable && focused && !state.text.isEmpty }
    func slideCursor(_ root: CGPoint) {
        guard slidesCursor, layout != nil else { return }
        ui.mouse = false; cursorDrag = true; host?.selecting = self
        ui.direct = false; ui.showCursorHandle = true; ui.toolbar = .none
        dragCursor(to: root)
    }
    private func dragCursor(to root: CGPoint) {
        guard let l = layout else { return }
        let r = TextRange(s(l.getOffsetForPosition(CGPoint(x: root.x - textOrigin.x, y: root.y - textOrigin.y))))
        if r != state.selection { select(r); host?.ime(.hapticTextHandleMove) }
        ui.setDragging(.cursor, root)
    }
    func dragSelection(to root: CGPoint) {
        if cursorDrag { dragCursor(to: root); return }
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
        if t.from < 0, !r.collapsed { t.from = d(r.start) }
        if r != was {
            host?.ime(.hapticTextHandleMove); t.only = false
            t.acting = r.start != was.start && r.end == was.end ? .start : r.start == was.start && r.end != was.end ? .end : r.start + r.end > was.start + was.end ? .end : .start
            if was.collapsed || !r.collapsed { select(r) }
        }
        touchDrag = t
        ui.setDragging(t.acting, root)
    }
    func endSelection() {
        if cursorDrag { cursorDrag = false; host?.selecting = nil; ui.clearDragging(); ui.direct = false; return }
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
        let p = toText(root)
        placeCursor(l.getOffsetForPosition(p), at: p)
    }
    func mouseReleased() { if let f = mouseFrom, f.unit > 0 { suggestSelection() } }
    /// The menu a right click opens.
    var contextMenu: ContextMenuState?
    /// The layout direction the field is composed in.
    var rtl = false
    /// TextStyle's locale list, else LocalLocaleList: what the text classifier is told.
    var textLocales = LocaleList.current
    /// A right click: the menu at the pointer, for the selection it is in, else for the cursor put there.
    func mouseMenu(_ root: CGPoint) {
        guard enabled, let l = layout else { return }
        ui.mouse = true; ui.showCursorHandle = false
        let p = toText(root), sel = state.selection
        if !l.isPositionInsideSelection(p, TextRange(d(sel.min), d(sel.max))) { select(TextRange(s(l.getOffsetForPosition(p)))) }
        ui.toolbar = .none
        if ui.showDropdownMenu(root) { return }
        contextMenu?.status = .open(offset: CGPoint(x: root.x - outerOrigin.x, y: root.y - outerOrigin.y))
    }

    /// After a long press or double tap Android may widen the word to what it takes for one thing, such as an address.
    func suggestSelection() {
        // Compose asks about the text as shown (a VisualTransformation's or OutputTransformation's) and maps the answer back.
        // In a value-based field it takes the answer only where that text is the value's own, as TextFieldSelectionManager.
        let was = state.selection, text = state.text, shown = shownText
        guard !secure, !shown.isEmpty, !was.collapsed else { return }
        let visual = TextRange(d(was.min), d(was.max))
        host?.suggestSelection(shown, visual) { [weak self] r in
            guard let self, self.state.text.sameCharacters(text), self.shownText.sameCharacters(shown), self.state.selection == was,
                  !self.valueBased || shown.sameCharacters(text), r != visual, r.max <= shown.utf16.count else { return }
            self.select(TextRange(self.s(r.min), self.s(r.max)))
        }
    }
    /// `merge`: typing joins the undo step before it; cut and paste are steps of their own (NeverMerge).
    func replaceSelection(_ t: String, merge: Bool = true, restart: Bool = true) {
        // TextFieldSelectionManager's cut and paste keep the styles around what they change; typing drops them all.
        if valueBased, !merge { let old = annotatedText, r = state.selection; state.valueAnnotated = old.replacing(r.min, r.max, with: AnnotatedString(t)) }
        preparedSelectionState.resetCachedX()
        editAsUser(restartIfChanged: restart, merge: merge) { b in
            let r = b.selection
            b.composition = nil; b.replace(r.min, r.max, t); b.selection = TextRange(r.min + t.utf16.count)
        }
    }
    func cut() { copy(); if !state.selection.collapsed, !secure { replaceSelection("", merge: false) } }
    func paste() {
        // A contentReceiver around the field gets the clip first, whatever it holds.
        if let configuration = textNode?.receiveContentConfiguration(), let host, let entry = AndroidClipboardManager(view: host).getClip() {
            receiveContent(configuration, TransferableContent(clipEntry: entry, clipMetadata: entry.clipMetadata, source: .clipboard)) { [weak self] in self?.replaceSelection($0, merge: false) }
        } else if valueBased, let host, let a = AndroidClipboardManager(view: host).getAnnotatedText(), !a.text.isEmpty {
            paste(a)
        } else if let t = host?.clipboard(nil), !t.isEmpty { replaceSelection(t, merge: false) }
    }
    /// TextFieldSelectionManager.paste(AnnotatedString): the pasted text keeps its styles.
    private func paste(_ a: AnnotatedString) {
        let r = state.selection
        state.valueAnnotated = annotatedText.replacing(r.min, r.max, with: a)
        preparedSelectionState.resetCachedX()
        editAsUser(restartIfChanged: true, merge: false) { b in
            let r = b.selection
            b.composition = nil; b.replace(r.min, r.max, a.text); b.selection = TextRange(r.min + a.length)
        }
    }
    /// What a keyboard sends that is not text, such as a picture. True when a contentReceiver took some of it.
    /// TextFieldState's userCommit and suggestionSelected: the text as the keyboard last left it. Any other edit makes it differ.
    var imeCommit: (text: String, suggestion: Bool)?
    func committedByKeyboard(suggestion: Bool) { imeCommit = (state.text, suggestion) }
    func commitContent(_ clip: ClipData, _ platform: PlatformTransferableContent? = nil) -> Bool {
        guard editable, let configuration = textNode?.receiveContentConfiguration() else { return false }
        let entry = ClipEntry(clip)
        return configuration.onCommitContent(TransferableContent(clipEntry: entry, clipMetadata: entry.clipMetadata, source: .keyboard, platformTransferableContent: platform))
    }
    func copy() {
        let r = state.selection
        guard !r.collapsed, !secure else { return }
        if valueBased, let host, !annotatedText.spanStyles.isEmpty {
            AndroidClipboardManager(view: host).setText(annotatedText.subSequence(r.min, r.max))
        } else {
            _ = host?.clipboard(NSString(string: state.text).substring(with: NSRange(location: r.min, length: r.length)))
        }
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

struct SelectionWedgeAffinity: Equatable { var start, end: Bool }

/// CoreTextField's `undoManager.snapshotIfNeeded(value)`, at every composition of a value-based field.
private func keepLegacyHistory(_ state: TextFieldState) {
    let history = state.undoState.legacy ?? LegacyUndoManager()
    state.undoState.legacy = history
    history.snapshotIfNeeded(TextFieldValue(annotatedString: state.valueAnnotated ?? AnnotatedString(state.text), selection: state.selection))
}

package func CoreTextField(state: TextFieldState, modifier: Modifier, enabled: Bool, readOnly: Bool, inputTransformation: InputTransformation?,
                   textStyle: TextStyle, keyboardOptions given: KeyboardOptions, onKeyboardAction: KeyboardActionHandler?,
                   lineLimits: TextFieldLineLimits, onTextLayout: ((TextLayoutResult) -> Void)?, cursorBrush: Brush?,
                   outputTransformation: OutputTransformation?, decorator: TextFieldDecorator?, secure: (TextObfuscationMode, Character)?,
                   onValueChange: ((TextFieldState) -> Void)?, interactionSource: MutableInteractionSource? = nil, scrollState: ScrollState? = nil,
                   file: StaticString, line: UInt, column: UInt) {
    let given = given, always: () -> Void = { _ = state }
    restartable(siteKey(file, line, column &+ 9), [always as Any]) {
        let keyboardOptions = secure != nil && given == .Default ? KeyboardOptions(autoCorrectEnabled: false, keyboardType: .password) : given
        let c = remember(file: file, line: line, column: column) { AndroidTextField(state) }
        c.dropTarget.host = c
        let requester = remember(file: file, line: line, column: column &+ 1) { FocusRequester() }
        let focused = remember(file: file, line: line, column: column &+ 2) { mutableStateOf(false) }
        let blink = remember(file: file, line: line, column: column &+ 3) { mutableStateOf(true) }
        let bringer = remember(file: file, line: line, column: column &+ 5) { BringIntoViewRequester() }
        let colors = LocalTextSelectionColors.current
        c.state = state; c.singleLine = lineLimits == .singleLine; c.secure = secure != nil; c.obfuscation = secure?.0 ?? .hidden; c.enabled = enabled; c.readOnly = readOnly
        c.options = (inputTransformation?.keyboardOptions).map { $0.merge(keyboardOptions) } ?? keyboardOptions
        SideEffect { c.inputSettingsChanged() }
        c.transformation = inputTransformation; c.onImeAction = onKeyboardAction; c.onValueChange = onValueChange
        c.valueBased = onValueChange != nil
        if c.valueBased {
            state.valueAnnotated = (outputTransformation as? VisualOutput)?.source
            Snapshot.withoutReadObservation { keepLegacyHistory(state) }       // what recomposes the field is its value
        }
        c.rtl = LocalLayoutDirection.current == .rtl
        c.textLocales = textStyle.localeList ?? LocalLocaleList.current
        c.interceptor = LocalChainedPlatformTextInputInterceptor.current
        c.handwritingLineMargin = LocalViewConfiguration.current.handwritingGestureLineMargin
        c.scrollState = scrollState ?? rememberScrollState(file: file, line: line, column: column &+ 41)
        c.focusManager = LocalFocusManager.current; c.interactions = interactionSource; c.ui.handleColor = Int32(bitPattern: colors.handleColor.toArgb())

        DisposableEffect(ObjectIdentifier(c), file: file, line: line, column: column) { { if c.focused { c.focusChanged(false, showKeyboard: false) }; c.autofillDisposed() } }

        let (minLines, maxLines): (Int, Int) = { if case let .multiLine(a, b) = lineLimits { return (a, b) }; return (1, 1) }()
        let vertical = !c.singleLine
        // rememberTextFieldOverscrollEffect: the platform's (none on Linux).
        let overscroll = rememberOverscrollEffect(file: file, line: line, column: column &+ 42)
        let scroller = rememberScrollableState(file: file, line: line, column: column &+ 7) { c.scrollBy($0) }
        // A key restarts only this part, as in Compose, where the text is measured and drawn without the field around it.
        let always: () -> Void = { _ = c }
        let inner: () -> Void = {
            restartable(siteKey(file, line, column &+ 8), [always as Any]) {
                let raw = state.text
                var display = raw, styled: AnnotatedString?
                c.offsetMap = nil; c.shown = { $0 }
                if let (mode, ch) = secure, mode != .visible {
                    (display, c.offsetMap) = passwordCodepointTransformation(raw, ch, reveal: c.reveal.value)
                    c.shown = { String(repeating: String(ch), count: $0.unicodeScalars.count) }
                } else if let v = outputTransformation as? VisualOutput {
                    let r = v.shown(raw)
                    styled = r.0; display = r.0.text; c.offsetMap = r.1
                    c.shown = { v.shown($0).0.text }
                } else if let t = outputTransformation {
                    let b = TextFieldBuffer(text: raw, selection: state.selection)
                    b.seedStyles(state.styleBuffer)
                    t.transformOutput(b); display = b.text; c.offsetMap = OffsetMap(edits: b.edits); styled = b.styledText
                    c.shown = { let b = TextFieldBuffer(text: $0, selection: TextRange(0)); t.transformOutput(b); return b.text }
                }
                if c.singleLine, secure == nil {
                    display = singleLineCodepointTransformation(display); c.shown = { [shown = c.shown] in singleLineCodepointTransformation(shown($0)) }
                }
                // The state's own styles; an OutputTransformation that wrote into a buffer has them already.
                if secure == nil, outputTransformation == nil || outputTransformation is VisualOutput { styled = state.shownStyles(display, styled, c.d) }
                var shown = styled.map { AnnotatedString(display, spanStyles: $0.spanStyles, paragraphStyles: $0.paragraphStyles) } ?? AnnotatedString(display)
                // TextFieldState's finalizeComposingAnnotations: the keyboard's looks, or else an underline.
                if let k = state.composition, secure == nil, c.d(k.min) < c.d(k.max) {
                    let asked = c.composingStyles.value.flatMap { $0.range == k ? $0.styles : nil }
                    shown = buildAnnotatedString { b in
                        b.append(shown)
                        guard let asked else { b.addStyle(SpanStyle(textDecoration: .underline), start: c.d(k.min), end: c.d(k.max)); return }
                        for r in asked where k.min + r.start < k.max {
                            b.addStyle(r.item, start: c.d(k.min + r.start), end: c.d(Swift.min(k.max, k.min + r.end)))
                        }
                    }
                }
                // A phone number runs the way the locale's digits do: left to right, but for Adlam's and N'Ko's.
                var fieldStyle = textStyle
                if c.options.keyboardType == .phone {
                    let tag = LocaleList.current.tags.first ?? ""
                    fieldStyle.textDirection = tag.hasPrefix("nqo") || tag.contains("Adlm") ? .rtl : .ltr
                }

                // The cursor is on for 500 ms after every change, then blinks. None in a window without focus.
                let windowFocused = LocalWindowInfo.current.isWindowFocused, blinks = LocalCursorBlinkEnabled.current
                LaunchedEffect(focused.value, raw, state.selection, windowFocused, blinks, file: file, line: line, column: column) { _ in
                    blink.value = true
                    // As the decorator node: in a window without focus the cursor's handle and the menu go.
                    if !windowFocused { c.ui.showCursorHandle = false; c.ui.toolbar = .none }
                    while focused.value && windowFocused && blinks { try? await Task.sleep(nanoseconds: 500_000_000); if Task.isCancelled { return }; blink.value.toggle() }
                }
                // The cursor stays visible: when it moves, and when the keyboard comes up over it.
                let keyboard = focused.value ? WindowInsets.imeAnimationTarget.bottom : 0
                LaunchedEffect(focused.value, raw, state.selection, keyboard, file: file, line: line, column: column &+ 6) { _ in
                    guard focused.value, c.editable, let l = c.layout else { return }
                    await bringer.bringIntoView(l.getCursorRect(min(c.d(c.endToShow()), l.layoutInput.text.length)))
                }
                SideEffect {
                    let restart = state.restartInputPending
                    state.restartInputPending = false
                    if c.focused { c.notifyKeyboard(restart: restart) }
                    c.autofillTextChanged()
                }
                let density = LocalDensity.current
                let text = Modifier
                    .semantics { $0.isInsideField = true }
                    .onGloballyPositioned { c.innerBounds = $0.layoutRect; let o = c.canScroll; if c.overflows.untrackedValue != o { c.overflows.value = o } }
                    .overscroll(overscroll, orientation: vertical ? .vertical : .horizontal)
                    .clipToBounds()
                    .layout { m, cons in
                        // The least width reaches the text too (`textFieldMinSize`, propagateMinConstraints).
                        var ten = TextLayoutInput(text: AnnotatedString("HHHHHHHHHH"), style: textStyle, maxLines: 1, softWrap: false, constraints: Constraints(minW: 0, maxW: .infinity, minH: 0, maxH: .infinity))
                        ten.fontScale = TextLayouter.shared.override(density)
                        let least = TextLayouter.shared.layout(ten).size
                        var most = cons.maxH, lowest = cons.minH
                        // HeightInLinesModifier: from three lines of the style, whatever is typed.
                        if vertical && (minLines > 1 || maxLines != .max) {
                            var three = TextLayoutInput(text: AnnotatedString("HHHHHHHHHH\nHHHHHHHHHH\nHHHHHHHHHH"), style: textStyle, maxLines: 3, softWrap: true, constraints: Constraints(minW: 0, maxW: .infinity, minH: 0, maxH: .infinity))
                            three.fontScale = TextLayouter.shared.override(density)
                            let l = TextLayouter.shared.layout(three)
                            let top = l.getLineBottom(0) - l.getLineTop(0), middle = l.getLineBottom(1) - l.getLineTop(1), bottom = l.getLineBottom(2) - l.getLineTop(2)
                            if minLines > 1 { lowest = min(max(heightFromThreeLines(top, middle, bottom, minLines), cons.minH), cons.maxH) }
                            if maxLines != .max { most = min(max(heightFromThreeLines(top, middle, bottom, maxLines), cons.minH), cons.maxH) }
                        }
                        let p = m.measure(Constraints(minW: max(cons.minW, min(least.width, cons.maxW)), maxW: vertical ? cons.maxW : .infinity, minH: vertical ? 0 : cons.minH, maxH: vertical ? .infinity : cons.maxH))
                        // TextFieldTextLayoutModifier: a state field is told at every measure; a value field (CoreTextField) only of a new layout.
                        if !c.valueBased, let l = c.layout { onTextLayout?(l) }
                        _ = state.selection; _ = focused.value
                        let w = min(max(p.width, cons.minW, min(least.width, cons.maxW)), cons.maxW), h = max(lowest, min(max(p.height, least.height), most))
                        let s = vertical ? c.follow(container: h, text: p.height, vertical: true) : c.follow(container: w, text: p.width, vertical: false)
                        _ = c.scrollState.value       // after `follow` wrote it: an app's scrollTo lays the field out again
                        return MeasureResult(width: w, height: h, contentOffset: vertical ? CGPoint(x: 0, y: -s) : CGPoint(x: -s, y: 0))
                    }
                    .bringIntoViewRequester(bringer)
                    .onGloballyPositioned { c.textCoordinates = $0; c.textOrigin = $0.layoutRect.origin; c.textSize = $0.size }
                    .drawWithContent { s in
                        let sel = state.selection
                        c.textNode = s.recorder.node
                        c.autofillAppearedOnce()
                        if !sel.collapsed, let l = c.layout {
                            s.drawPath(l.getPathForRange(c.d(sel.min), c.d(sel.max)), color: colors.backgroundColor)
                        }
                        if let g = c.gesturePreview.value, let l = c.layout, g.range.max <= l.layoutInput.text.length {
                            // A deletion is greyed with the text's colour, a selection shows as one.
                            let ink = textStyle.color ?? LocalContentColor.current
                            let tint = g.deletion ? ink.copy(alpha: ink.alpha * 0.2) : colors.backgroundColor
                            s.drawPath(l.getPathForRange(g.range.min, g.range.max), color: tint)
                        }
                        s.drawContent()
                        // An unspecified color hides the cursor.
                        let hidden = cursorBrush.map { $0.kind == .solid && !$0.start.isSpecified } ?? false
                        if sel.collapsed, focused.value && windowFocused && blink.value || c.dropHovering.value, c.editable, !hidden {
                            let r = c.cursorRect()
                            s.drawRect(cursorBrush ?? .solid(Color(0, 0, 0)), topLeft: r.origin, size: r.size)
                        }
                    }
                let drawn: () -> Void = {
                    BasicText(shown, modifier: text, style: fieldStyle, onTextLayout: { c.layout = $0; if c.valueBased { onTextLayout?($0) } },
                              softWrap: vertical, maxLines: vertical ? .max : 1, minLines: minLines, file: file, line: line, column: column)
                }
                // A field selects its own text: a SelectionContainer around it leaves it alone.
                if LocalSelectionRegistrar.current == nil { drawn() }
                else { CompositionLocalProvider(LocalSelectionRegistrar.provides(nil), file: file, line: line, column: column &+ 9) { drawn() } }
            }
        }

        let highlight = resolveAutofillHighlight(brush: LocalAutofillHighlightBrush.current, color: LocalAutofillHighlightColor.current)
        let outer = modifier
            .drawWithContent { s in
                s.drawContent()
                if c.autofilled.value { s.drawRect(highlight, topLeft: .zero, size: s.size) }
            }
            .pointerHoverIcon(.text)
            .focusRequester(requester)
            // TextFieldDecoratorModifier.applyFocusProperties: a focus search starts from the cursor or the selection.
            .focusProperties { [weak c] p in if let r = c?.fieldFocusRect() { p.focusRect = r } }
            .onFocusChanged { f in
                guard f.isFocused != c.focused else { return }
                focused.value = f.isFocused; if !f.isFocused { c.hideTyped() }
                c.focusChanged(f.isFocused, showKeyboard: c.options.showKeyboardOnFocus != false)
            }
            .focusable(enabled, interactionSource: interactionSource, file: file, line: line, column: column)
            // After the field's own focus target, as Google has it: a scroll area is a focus group, which would come between.
            .scrollable(scroller, orientation: vertical ? .vertical : .horizontal, enabled: enabled && c.overflows.value, reverseDirection: true, overscrollEffect: overscroll)
            .semantics(mergeDescendants: true) { s in
                // A password is marked as one, services decide what to say.
                s.editableText = c.shownText; s.textSelectionRange = TextRange(c.k(state.selection.start), c.k(state.selection.end))
                // The text before any transformation, a password's too, as Compose gives it; and the layout.
                s.inputText = AnnotatedString(state.text)
                s.getTextLayoutResult { results in
                    guard let layout = c.layout else { return false }
                    results.append(layout); return true
                }
                s.textCompositionRange = state.composition.map { TextRange(c.k($0.min), c.k($0.max)) }
                s.inputTextSuggestionState = InputTextSuggestionState(isCommittedByInputMethodEditor: c.imeCommit?.text == state.text,
                                                                      isTransliterationSuggestionSelected: c.imeCommit?.suggestion == true)
                c.transformation?.applySemantics(s)
                if c.secure { s.password() }
                s.isEditable = c.editable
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
                s.setSelection { from, to, relativeToOriginalText in
                    let a = relativeToOriginalText ? from : c.s(from), b = relativeToOriginalText ? to : c.s(to)
                    let n = state.text.utf16.count
                    guard a != state.selection.start || b != state.selection.end, min(a, b) >= 0, max(a, b) <= n else { return false }
                    c.ui.toolbar = .none; c.select(TextRange(a, b)); return true
                }
                s.onImeAction(c.effectiveAction) { c.imeAction(c.effectiveAction); return true }
                s.contentDataType = .Text
                s.fillableData = .createFromText(state.text)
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
            .stylusHandwriting(ObjectIdentifier(c), showHoverIcon: c.enabled && !c.secure, focused: { c.focused }, slop: { c.enabled ? c.host?.handwritingSlop ?? 0 : 0 }) {
                if !c.focused { requester.requestFocus() }
                // Not for passwords: they get the keyboard, as any focus does.
                if !c.secure && c.editable { c.host?.ime(.startStylusHandwriting) }
            }
            .pointerInput(ObjectIdentifier(c)) { scope in
                var last: (up: Int64, at: CGPoint, count: Int) = (-10_000, .zero, 0)
                try await scope.awaitEachGesture { s in
                    // Not awaitFirstDown: that leaves out a right click.
                    var press: PointerEvent
                    repeat { press = try await s.awaitPointerEvent() } while !press.changes.allSatisfy { $0.changedToDownIgnoreConsumed }
                    let down = press.changes[0], buttons = press.buttons
                    func root(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + c.outerOrigin.x, y: p.y + c.outerOrigin.y) }
                    let near = hypot(down.position.x - last.at.x, down.position.y - last.at.y) < s.viewConfiguration.pointerSlop(down.type)
                    let count = near && down.uptimeMillis - last.up < s.viewConfiguration.doubleTapTimeoutMillis ? last.count + 1 : 1
                    /// The word (or paragraph) at the finger, then every word it moves over.
                    @PointerInputActor func select(_ from: CGPoint, paragraph: Bool, held: Bool = false) async throws {
                        assumeMainActor { c.startSelection(root(from), paragraph: paragraph, held: held) }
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
                    // Said before the finger moves: a list, a pager or the line's own scrolling leaves the sideways way to the cursor.
                    if down.type == .touch, assumeMainActor({ c.slidesCursor }) { scope.claimGestures(.horizontal) }
                    defer { scope.node.clearClaims() }
                    switch try await s.awaitPressOutcome(down.id) {
                    case .moved:
                        last = (-10_000, .zero, 0)
                        // More sideways than up or down: CURSOR_DRAG_MIN_ANGLE_FROM_VERTICAL is 45 degrees.
                        guard down.type == .touch, let now = s.currentEvent.changes.first(where: { $0.id == down.id }), now.pressed, !now.isConsumed,
                              abs(now.position.x - down.position.x) > abs(now.position.y - down.position.y), assumeMainActor({ c.slidesCursor }) else { break }
                        now.consume()
                        assumeMainActor { c.slideCursor(root(now.position)) }
                        defer { assumeMainActor { c.endSelection() } }
                        _ = try await s.drag(down.id) { ch in ch.consume(); MainActor.assumeIsolated { c.dragSelection(to: root(ch.position)) } }
                        for ch in s.currentEvent.changes { ch.consume() }
                    case .held: last = (-10_000, .zero, 0); try await select(down.position, paragraph: false, held: true)
                    case .up(let up) where up.isConsumed: last = (-10_000, .zero, 0)       // cancelled: a list scrolls instead
                    case .up(let up):
                        up.consume(); last = (up.uptimeMillis, up.position, 1)
                        assumeMainActor { if !c.focused { requester.requestFocus() }; c.tap(root(up.position)) }
                    }
                }
            }
            // TextFieldPressGestureFilter: a finger on the field presses its interaction source. Innermost, to see the up before it is taken.
            .pointerInput(interactionSource.map { ObjectIdentifier($0) }) { scope in
                guard let interactionSource else { return }
                try await scope.awaitEachGesture { s in
                    let down = try await s.awaitFirstDown(requireUnconsumed: false)
                    let press = PressInteraction.Press(pressPosition: down.position)
                    assumeMainActor { interactionSource.emit(press) }
                    do {
                        let up = try await s.waitForUpOrCancellation()
                        assumeMainActor { interactionSource.emit(up != nil ? PressInteraction.Release(press: press) : PressInteraction.Cancel(press: press)) }
                    } catch {
                        assumeMainActor { interactionSource.emit(PressInteraction.Cancel(press: press)) }
                        throw error
                    }
                }
            }
            .onGloballyPositioned { c.outerOrigin = $0.layoutRect.origin; c.outerSize = $0.size }
            .dragAndDropTarget(file: file, line: line, column: column, shouldStartDragAndDrop: { c.dropTarget.shouldStart($0) }, target: c.dropTarget)
        let menu = remember(file: file, line: line, column: column &+ 11) { ContextMenuState() }
        c.contextMenu = menu
        Box(outer, propagateMinConstraints: true, file: file, line: line, column: column) {
            if let decorator { decorator(inner) } else { inner() }
            ContextMenu(state: menu, onDismiss: { menu.close() }, file: file, line: line, column: column &+ 12,
                        contextMenuBuilderBlock: contextMenuRows(menu) { c.ui.contextMenuData() })
        }
    }
}

extension AndroidTextField: TextFieldDropHost {
    var dropNode: LayoutNode? { textNode }
    var dropEditable: Bool { editable }
    var dropInteractions: MutableInteractionSource? { interactions }
    func dropMoved(_ positionInRoot: CGPoint?) {
        dropHovering.value = positionInRoot != nil
        if let positionInRoot, let l = layout { select(TextRange(s(l.getOffsetForPosition(toText(positionInRoot))))) }
    }
    func dropInsert(_ text: String) { replaceSelection(singleLine ? text.split(separator: "\n", omittingEmptySubsequences: false).joined(separator: " ") : text, merge: false) }
}

/// A built-in field's request.
final class TextFieldInputRequest: PlatformTextInputMethodRequest {
    weak var field: AndroidTextField?
    /// Run once, after the first connection: an intercepted session shows the keyboard only then.
    var onConnected: (() -> Void)?
    init(_ field: AndroidTextField) { self.field = field }
    func createInputConnection(_ outAttributes: EditorInfo) -> any InputConnection {
        if let run = onConnected { onConnected = nil; DispatchQueue.main.async(execute: run) }
        return TextFieldInputConnection(field)
    }
}

/// The calls of the keyboard, on a built-in field.
final class TextFieldInputConnection: InputConnection {
    weak var field: AndroidTextField?
    init(_ field: AndroidTextField?) { self.field = field }
    var text: String { field?.keyboardText ?? "" }
    var selection: TextRange {
        guard let f = field else { return TextRange(0) }
        return TextRange(f.k(f.state.selection.min), f.k(f.state.selection.max))
    }
    private func run(_ call: (ImeEditCommandScope) -> Void) -> Bool {
        guard let f = field else { return false }
        call(f.commands); return true
    }
    func beginBatchEdit() -> Bool { field?.commands.beginBatchEdit() ?? false }
    func endBatchEdit() -> Bool { field?.commands.endBatchEdit() ?? false }
    func closeConnection() { field?.commands.closeConnection() }
    func commitText(_ text: String, _ newCursorPosition: Int) -> Bool { run { $0.commitText(text, newCursorPosition) } }
    func setComposingRegion(_ start: Int, _ end: Int) -> Bool { run { $0.setComposingRegion(start, end) } }
    func setComposingText(_ text: String, _ newCursorPosition: Int) -> Bool { run { $0.setComposingText(text, newCursorPosition) } }
    func deleteSurroundingText(_ beforeLength: Int, _ afterLength: Int) -> Bool { run { $0.deleteSurroundingText(beforeLength, afterLength) } }
    func deleteSurroundingTextInCodePoints(_ beforeLength: Int, _ afterLength: Int) -> Bool { run { $0.deleteSurroundingTextInCodePoints(beforeLength, afterLength) } }
    func setSelection(_ start: Int, _ end: Int) -> Bool { run { $0.setSelection(start, end) } }
    func finishComposingText() -> Bool { run { $0.finishComposingText() } }
    /// EditorInfo.IME_ACTION_*
    func performEditorAction(_ editorAction: Int) -> Bool {
        guard let f = field else { return false }
        f.imeAction([1: .none, 2: .go, 3: .search, 4: .send, 5: .next, 6: .done, 7: .previous][editorAction] ?? .default)
        return true
    }
}
#endif
