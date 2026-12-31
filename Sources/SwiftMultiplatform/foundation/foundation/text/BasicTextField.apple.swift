/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit

// androidx.compose.foundation.text.BasicTextField / BasicSecureTextField (state-based) and the legacy
// value-based overloads. Editing goes through TextInputHostView (UITextInput); Compose draws the
// text, iOS-style caret (tint, 2 pt), selection highlight and lollipop handles, and handles touches:
// tap places the caret, double tap selects a word, long press selects + shows the edit menu,
// dragging a handle or the caret moves it.

/// A tapped misspelled word, selected and offering replacements, and the text it was found in.
struct TextCorrection: Equatable {
    let range: NSRange
    let text: String
}

package final class TextFieldController: PlatformTextInputClient {
    package var state: TextFieldState
    var options = KeyboardOptions.Default
    var singleLine = false
    var secure = false
    package var editable = true
    var enabled = true
    var transformation: InputTransformation?
    var onImeAction: KeyboardActionHandler?
    weak var focusManager: FocusManager?
    /// It looks and works as a Mac's field: Return doesn't end the typing.
    var isMac = false
    var service: TextInputService?
    /// The interceptors around the field, and its session while one of them has a say.
    var interceptor: ChainedPlatformTextInputInterceptor?
    private var inputTask: Task<Void, Never>?
    package var layout: TextLayoutResult?
    /// The text's origin in the root, as laid out; `textCoordinates` maps to the screen (graphicsLayers around the field).
    package var textOrigin = CGPoint.zero
    var textCoordinates: LayoutCoordinates?
    /// The keyboard starts through a session, so that `InterceptPlatformTextInput` can change or keep the request. With
    /// no interceptor it starts at once, in the same turn as the focus.
    func startInput(_ service: TextInputService?, showKeyboard: Bool) {
        inputTask?.cancel(); inputTask = nil
        guard let service else { return }
        let view = service.view as? ComposeView
        view?.textInputSessions.end()
        guard let interceptor, let view else { service.start(self, showKeyboard: showKeyboard); return }
        inputTask = view.textInputSessions.launch(interceptor, TextFieldInputRequest(self, service, showKeyboard: showKeyboard))
    }
    func stopInput(_ service: TextInputService?) {
        inputTask?.cancel(); inputTask = nil
        inputFloat(nil)
        service?.stop(self)
    }
    func shown(_ p: CGPoint) -> CGPoint { textCoordinates?.shown(p) ?? p }
    func shown(_ r: CGRect) -> CGRect { textCoordinates?.shown(r) ?? r }
    func unshown(_ p: CGPoint) -> CGPoint { textCoordinates?.unshown(p) ?? p }
    /// A point of the text's own coordinates, on the screen.
    func onScreen(_ p: CGPoint) -> CGPoint { shown(CGPoint(x: textOrigin.x + p.x, y: textOrigin.y + p.y)) }
    /// The field's `scrollState`: how far a one line field's text is pushed left, any other's up.
    package var scrollState = ScrollState()
    /// More lines than the field shows: only then its edges cut the text and a finger scrolls it.
    let overflows = mutableStateOf(false)
    var viewportHeight: CGFloat = .infinity
    private var textHeight: CGFloat = 0
    /// The selection and the sizes the lines were last scrolled for.
    private var followedLines: (selection: TextRange, text: CGFloat, viewport: CGFloat)?
    var viewportWidth: CGFloat = .infinity
    /// The selection the field last scrolled to: a cursor that moves without new text is followed too.
    var followedSelection: TextRange?
    let caretEpoch = mutableStateOf(0)
    let handlesVisible = mutableStateOf(false)
    let revealIndex = mutableStateOf(-1)
    var focused = false { didSet { if focused { wasFocused = true } } }
    package private(set) var wasFocused = false
    var onValueChange: ((TextFieldState) -> Void)?
    let correction = mutableStateOf(TextCorrection?.none)
    #if !os(tvOS)
    package weak var find: (any TextFinder)?
    package func inputFind(replace: Bool) -> Bool { guard let find else { return false }; find.present(replace: replace); return true }
    package var inputFinds: Bool { find != nil }
    #endif

    init(_ s: TextFieldState) { state = s }

    package var inputText: String { state.text }
    package var inputSelection: NSRange { NSRange(location: state.selection.min, length: state.selection.length) }
    package var inputMarked: NSRange? { state.composition.map { NSRange(location: $0.min, length: $0.length) } }
    package var inputEditable: Bool { editable }
    package var inputSecure: Bool { secure }
    package var inputSingleLine: Bool { singleLine }
    // The field's own options count over the transformation's.
    package var inputOptions: KeyboardOptions { transformation?.keyboardOptions.map { $0.merge(options) } ?? options }
    private var traits: (KeyboardOptions, Bool, Bool)?
    /// UIKit reads the keyboard's traits when the input views load: a focused field whose options change loads them again.
    func reloadIfTraitsChanged() {
        let now = (inputOptions, secure, editable), old = traits
        traits = now
        guard focused, let old, old != now else { return }
        startInput(service, showKeyboard: editable)
        service?.host.reloadInputViews()
    }
    @WeakNode var node: LayoutNode?
    package var inputContentType: UITextContentType? { node?.ownSemantics()?.contentType?.uiTextContentType }
    package var inputLayout: TextLayoutResult? { layout }
    package var inputTextOrigin: CGPoint { shown(textOrigin) }
    package var inputCanUndo: Bool { state.undoState.canUndo }
    package var inputCanRedo: Bool { state.undoState.canRedo }

    package func inputReplace(_ range: NSRange, _ text: String, selection: NSRange, marked: NSRange?, typing: Bool) {
        inputEndCorrection()
        let b = TextFieldBuffer(text: state.text, selection: state.selection, composition: state.composition)
        b.seedStyles(state.styleBuffer)
        if range.length > 0 || !text.isEmpty { b.replace(range.location, range.location + range.length, text) }
        b.selection = TextRange(selection.location, selection.location + selection.length)
        b.composition = marked.map { TextRange($0.location, $0.location + $0.length) }
        let committed = state.commit(b, undoable: marked == nil, transformation: marked == nil ? transformation : nil, merge: typing)
        if !committed { service?.notifyChanged(self) }
        if secure, typing, text.utf16.count == 1, marked == nil { revealIndex.value = range.location } else if secure { revealIndex.value = -1 }
        handlesVisible.value = false
        bumpCaret()
        onValueChange?(state)
    }
    package func inputSetSelection(_ range: NSRange) {
        // The keyboard may set the same range back; anything else ends the correction.
        if let k = correction.value, k.range != range { inputEndCorrection() }
        service?.willChange(self)
        let b = TextFieldBuffer(text: state.text, selection: TextRange(range.location, range.location + range.length),
                                composition: state.composition)
        // A move of the cursor alone goes through the InputTransformation too, as in Compose.
        if !state.commit(b, undoable: false, transformation: state.composition == nil ? transformation : nil) { service?.notifyChanged(self) }
        bumpCaret()
        onValueChange?(state)
    }
    /// Keeps what an input method was composing as it stands. The keyboard does this itself; here for when it had no chance to.
    func finishComposing() {
        guard state.composition != nil else { return }
        inputReplace(NSRange(location: state.selection.min, length: 0), "", selection: inputSelection, marked: nil, typing: false)
    }
    package func inputImeAction() {
        finishComposing()
        let action = inputOptions.imeAction
        let fm = focusManager
        let isMac = isMac
        let perform: (ImeAction) -> Void = {
            switch $0 {
            case .next: fm?.moveFocus(.next)
            case .previous: fm?.moveFocus(.previous)
            case .done, .go, .search, .send, .default, .unspecified, .none: if !isMac { fm?.clearFocus() }
            }
        }
        let def: () -> Void = { perform(action) }
        // As onImeActionPerformed: the handler is not asked about None or Default. Nothing set at all is the keyboard's Done, as Android's keyboards send it.
        if let h = onImeAction, action != .none, action != .default { KeyboardActionRunner.running(perform) { h(def) } } else { def() }
        // Whatever Return did, a Mac's field that is still typed in has all its text selected (NSTextField, measured on macOS 27).
        if isMac, focused { inputSetSelection(NSRange(location: 0, length: state.text.utf16.count)); service?.notifyChanged(self) }
    }
    package func inputUndo() { inputEndCorrection(); state.undoState.undo(); onValueChange?(state) }
    package func inputRedo() { inputEndCorrection(); state.undoState.redo(); onValueChange?(state) }

    package var inputNode: LayoutNode? { node }
    let floating = mutableStateOf(CGPoint?.none)
    package func inputFloat(_ point: CGPoint?) {
        if floating.untrackedValue == point { return }
        floating.value = point
        if point == nil { bumpCaret() }
    }
    /// The floating cursor where `size` is the room for text: its middle at the finger, kept inside.
    static func floatingCaret(at p: CGPoint, height: CGFloat, in size: CGSize) -> CGRect {
        CGRect(x: min(max(p.x - 1, -1), max(-1, size.width - 1)), y: min(max(p.y - height / 2, 0), max(0, size.height - height)), width: 2, height: height)
    }
    let dropTarget = TextFieldDropTarget()
    let dropHovering = mutableStateOf(false)
    var interactions: MutableInteractionSource?
    package var inputCorrections: [String]? {
        guard let k = correction.value, k.text == state.text else { return nil }
        return Array(SpellChecker.shared.guesses(k.text, k.range).prefix(3))
    }
    package func inputCorrect(_ range: NSRange, word: String, with replacement: String) {
        let text = state.text as NSString
        guard editable, NSMaxRange(range) <= text.length, text.substring(with: range) == word else { return }
        service?.willChange(self)
        let caret = NSRange(location: range.location + (replacement as NSString).length, length: 0)
        inputReplace(range, replacement, selection: caret, marked: nil, typing: false)
        service?.notifyChanged(self)
    }
    package func inputEndCorrection() { if correction.value != nil { correction.value = nil } }

    /// Spell checking applies: not in secure fields or with autocorrection off.
    var checksSpelling: Bool { !secure && inputOptions.autoCorrectEnabled != false }

    /// The underlined word at `p` (text coordinates), if a tap there may replace it.
    func misspelledWord(at p: CGPoint) -> NSRange? {
        guard editable, checksSpelling, let l = layout else { return nil }
        return misspelledAwayFrom(state.selection.max).first { r in
            l.getSelectionRects(d(r.location), d(NSMaxRange(r))).contains { $0.contains(p) }
        }
    }

    func bumpCaret() { caretEpoch.value &+= 1 }

    /// The lines of a field that is not a single line one were measured: `text` high, of which `viewport` shows.
    func linesMeasured(text: CGFloat, viewport: CGFloat) {
        textHeight = text; viewportHeight = viewport
        scrollState.setMax(max(0, text - viewport), viewport: viewport)
        let over = text - viewport > 0.5
        if overflows.untrackedValue != over { overflows.value = over }
        followLines()
    }
    /// Scrolls to the end of the selection that moved, as TextFieldCoreModifier's `calculateOffsetToFollow` has it: a finger may
    /// scroll the cursor away, the next change brings it back.
    private func followLines() {
        guard focused, viewportHeight.isFinite, let l = layout else { return }
        let sel = state.selection, was = followedLines
        followedLines = (sel, textHeight, viewportHeight)
        let end: Int
        if was?.selection.end != sel.end { end = sel.end } else if was?.selection.start != sel.start || was?.text != textHeight || was?.viewport != viewportHeight { end = sel.start } else { return }
        show(l.getCursorRect(d(end)))
    }
    /// Scrolls the lines as little as it takes to show `r`, in the text's coordinates.
    package func show(_ r: CGRect) {
        guard !singleLine, viewportHeight.isFinite else { return }
        var s = scrollState.valueState.untrackedValue
        if r.maxY - s > viewportHeight { s = r.maxY - viewportHeight }
        if r.minY < s { s = r.minY }
        scrollState.set(s)
    }
    /// Whether some of a line at `r`, in the text's coordinates, shows in the field.
    func isShown(_ r: CGRect) -> Bool {
        guard !singleLine, overflows.untrackedValue else { return true }
        let s = scrollState.valueState.untrackedValue
        return r.maxY - 1 > s && r.minY + 1 < s + viewportHeight
    }

    /// Keeps the caret inside the visible width of a single-line field, or among the lines that show.
    func ensureCaretVisible() {
        guard singleLine else { followLines(); return }
        guard let l = layout, viewportWidth.isFinite else { return }
        let x = l.getHorizontalPosition(d(state.selection.end))
        var s = scrollState.valueState.untrackedValue
        let maxScroll = max(0, l.size.width - viewportWidth + 2)
        if x - s > viewportWidth - 2 { s = x - viewportWidth + 2 }
        if x - s < 0 { s = x }
        s = min(max(0, s), maxScroll)
        scrollState.setMax(maxScroll, viewport: viewportWidth)
        scrollState.set(s)
    }

    /// The caret line in the field's own coordinates, with `margin` above and below, inside the field.
    @MainActor
    private func caretRect(in field: CGRect, margin: CGFloat) -> CGRect? {
        guard let l = layout else { return nil }
        let r = l.getCursorRect(d(state.selection.end)).offsetBy(dx: textOrigin.x - field.minX, dy: textOrigin.y - field.minY)
        let x = min(max(0, r.minX - 1), max(0, field.width - 2))
        let top = min(max(0, r.minY - margin), field.height), bottom = min(max(0, r.maxY + margin), field.height)
        return CGRect(x: x, y: top, width: 2, height: bottom - top)
    }

    /// Scrolls the caret line (a one-line field: the whole field) above the keyboard.
    /// `onlyIfHidden`: typing and caret moves leave a visible caret where it is.
    @MainActor
    func bringCaretIntoView(_ requester: BringIntoViewRequester, onlyIfHidden: Bool) async {
        await requester.awaitLayout()
        guard !Task.isCancelled, focused, let field = requester.frame else { return }
        if onlyIfHidden, let caret = caretRect(in: field, margin: 0), !requester.needsScroll(caret) { return }
        await requester.bringIntoView(singleLine ? nil : caretRect(in: field, margin: 8))
    }

    /// Origin of the field's inner box (wrapping the text) in root coordinates.
    var innerOrigin = CGPoint.zero
    /// Misspelled ranges away from the caret, memoized so caret blinks and handle drags never re-run
    /// UITextChecker.
    private var spellMemo: (text: String, caret: Int, composing: TextRange?, ranges: [NSRange])?
    func misspelledAwayFrom(_ caret: Int) -> [NSRange] {
        let text = state.text
        let composing = state.composition
        if let m = spellMemo, m.text == text, m.caret == caret, m.composing == composing { return m.ranges }
        let out = SpellChecker.shared.misspelled(text).filter { r in
            !(caret >= r.location && caret <= NSMaxRange(r)) && !(composing.map { r.location < $0.max && NSMaxRange(r) > $0.min } ?? false)
        }
        spellMemo = (text, caret, composing, out)
        return out
    }

    /// The selection's line-rect union in root coordinates (the edit menu's targetRect: UIKit centers the
    /// menu above it instead of pinning its arrow to one caret). `expandedForHandles` grows it so
    /// the menu clears the top lollipop knob.
    func selectionBounds(expandedForHandles: Bool = false) -> CGRect? {
        guard let l = layout else { return nil }
        let sel = state.selection
        let rects: [CGRect]
        if sel.collapsed {
            rects = [l.getCursorRect(d(sel.start))]
        } else {
            rects = l.getSelectionRects(d(sel.min), d(sel.max))
        }
        guard let first = rects.first else { return nil }
        var u = first
        for r in rects.dropFirst() { u = u.union(r) }
        var g = u.offsetBy(dx: textOrigin.x, dy: textOrigin.y)
        if expandedForHandles { g = g.insetBy(dx: 0, dy: -(SelectionMetrics.knobOffset + SelectionMetrics.knobRadius)) }
        return shown(g)
    }

    /// Top-center of the selection in root coordinates — where the edit menu is anchored.
    func selectionMenuPoint() -> CGPoint? {
        guard let g = selectionBounds() else { return nil }
        return CGPoint(x: g.midX, y: g.minY)
    }

    /// Set when an OutputTransformation changes the displayed text.
    var offsetMap: OffsetMap?
    package var inputOffsetMap: OffsetMap? { offsetMap }

    /// The last taps on the field, on the text or beside it.
    final class Taps { var lastTapUptime: Int64 = -10_000, lastTapPos = CGPoint.zero, tapCount = 0 }
    let taps = Taps()
    /// A tap's menu waits until no other tap can follow: an open menu takes the next one for itself.
    private var menuSoon: Task<Void, Never>?
    func menuAfterTaps(_ millis: Int64, _ show: @escaping @MainActor () -> Void) {
        menuSoon?.cancel()
        menuSoon = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(max(0, millis)) * 1_000_000)
            if !Task.isCancelled { show() }
        }
    }
    func noMenuAfterTaps() { menuSoon?.cancel(); menuSoon = nil }

    /// The latest touch that began on the text itself.
    var touchOnText: PointerId?

    /// Where a tap puts the cursor: as UITextView at an edge of the word (`TextWords.tapped`), at the end for one under the text. A long
    /// press goes between any two letters.
    func tapOffset(at p: CGPoint) -> Int {
        guard let l = layout, l.lineCount > 0 else { return state.text.utf16.count }
        if p.y > l.getLineBottom(l.lineCount - 1) { return state.text.utf16.count }
        let o = offset(at: p)
        guard !secure else { return o }
        let to = TextWords.tapped(o, in: state.text as NSString)
        return abs(l.getCursorRect(d(o)).midY - l.getCursorRect(d(to)).midY) < 1 ? to : o       // else the word is broken over two lines
    }

    func offset(at p: CGPoint) -> Int {
        guard let l = layout else { return state.text.utf16.count }
        return min(max(0, s(l.getOffsetForPosition(p))), state.text.utf16.count)
    }
}

/// UITextView's marks under words (iOS 26.5, at 12, 17, 28 and 40 pt).
enum TextMarks {
    /// The line under text an input method is composing: 2 pt, in the tint. A Mac's is thin and has the text's color.
    static func composing(size: CGFloat, lineBottom: CGFloat, mac: Bool) -> Range<CGFloat> {
        let bottom = lineBottom - min(2, (size / 14).rounded(.down))
        return bottom - (mac ? 1 : 2) ..< bottom
    }
    /// The dots under a misspelled word: from the baseline down, 1 pt apart, in the middle of the word.
    static func spelling(size: CGFloat, width: CGFloat) -> (diameter: CGFloat, count: Int, first: CGFloat) {
        let d = max(2, 3 + (size - 17) / 11), n = max(1, Int((width + 1) / (d + 1)))
        return (d, n, (width - CGFloat(n) * (d + 1) + 1 + d) / 2)
    }
}

/// The dots of NSSecureTextField at 13 pt (macOS 26.5): 5.75 across, 8.07 apart.
enum MacDots {
    static func diameter(_ size: CGFloat) -> CGFloat { size * 5.75 / 13 }
    static func pitch(_ size: CGFloat) -> CGFloat { size * 8.07 / 13 }
    /// What the font's bullet (6.06 wide) lacks.
    static func spacing(_ size: CGFloat) -> CGFloat { size * 2.01 / 13 }
}

/// A built-in field's request: the field's own `UITextInput` view, set up for it.
final class TextFieldInputRequest: PlatformTextInputMethodRequest {
    weak var field: TextFieldController?
    weak var service: TextInputService?
    let showKeyboard: Bool
    init(_ field: TextFieldController, _ service: TextInputService, showKeyboard: Bool) {
        self.field = field; self.service = service; self.showKeyboard = showKeyboard
    }
    func createInputView() -> any UIView & UIKeyInput {
        // The field is gone: a view that takes no keyboard.
        guard let field, let service else { return NoKeyboardInput() }
        if field.focused { service.start(field, showKeyboard: showKeyboard) }
        return service.host
    }
}

private final class NoKeyboardInput: UIView, UIKeyInput {
    var hasText: Bool { false }
    func insertText(_ text: String) {}
    func deleteBackward() {}
}

func CoreTextField(state: TextFieldState, modifier: Modifier, enabled: Bool, readOnly: Bool,
                   inputTransformation: InputTransformation?, textStyle: TextStyle, keyboardOptions: KeyboardOptions,
                   onKeyboardAction: KeyboardActionHandler?, lineLimits: TextFieldLineLimits,
                   onTextLayout: ((TextLayoutResult) -> Void)?, cursorBrush: Brush?,
                   outputTransformation: OutputTransformation?, decorator: TextFieldDecorator?,
                   secure: (TextObfuscationMode, Character)?, onValueChange: ((TextFieldState) -> Void)?, interactionSource: MutableInteractionSource? = nil,
                   scrollState: ScrollState? = nil,
                   file: StaticString, line: UInt, column: UInt) {
    // A scope of its own, as Android's: each key and each move of the cursor runs the field again, not the screen that holds it.
    let always: () -> Void = { _ = state }
    restartable(siteKey(file, line, column &+ 50), [always as Any]) {
        TextFieldBody(state: state, modifier: modifier, enabled: enabled, readOnly: readOnly, inputTransformation: inputTransformation, textStyle: textStyle,
                      keyboardOptions: keyboardOptions, onKeyboardAction: onKeyboardAction, lineLimits: lineLimits, onTextLayout: onTextLayout,
                      cursorBrush: cursorBrush, outputTransformation: outputTransformation, decorator: decorator, secure: secure, onValueChange: onValueChange,
                      interactionSource: interactionSource, scrollState: scrollState, file: file, line: line, column: column)
    }
}

/// Find and replace in a text field, plugged in by the editor that offers it (cupertino/FindNavigator.swift): the host
/// that has the system's find bar, and the marks drawn behind the text.
@preconcurrency @MainActor package protocol TextFinder: AnyObject { func present(replace: Bool) }
package protocol TextFindMarks: AnyObject {
    var shown: MutableState<Bool> { get }
    /// What darkens the page while finding.
    var dim: Color { get }
    func draw(_ s: DrawScope, _ c: TextFieldController, offset: CGPoint, light: Color)
}
/// The editor's say: called while the field composes.
package protocol TextFind: AnyObject {
    func marks(_ c: TextFieldController, _ bringer: BringIntoViewRequester, file: StaticString, line: UInt, column: UInt) -> (any TextFindMarks)?
}
package let LocalTextFind = compositionLocalOf { nil as (any TextFind)? }

private func TextFieldBody(state: TextFieldState, modifier: Modifier, enabled: Bool, readOnly: Bool,
                   inputTransformation: InputTransformation?, textStyle: TextStyle, keyboardOptions: KeyboardOptions,
                   onKeyboardAction: KeyboardActionHandler?, lineLimits: TextFieldLineLimits,
                   onTextLayout: ((TextLayoutResult) -> Void)?, cursorBrush: Brush?,
                   outputTransformation: OutputTransformation?, decorator: TextFieldDecorator?,
                   secure: (TextObfuscationMode, Character)?, onValueChange: ((TextFieldState) -> Void)?, interactionSource: MutableInteractionSource? = nil,
                   scrollState: ScrollState? = nil,
                   file: StaticString, line: UInt, column: UInt) {
    if TV.isOn {
        return TVBasicField(state: state, modifier: modifier, enabled: enabled, readOnly: readOnly, inputTransformation: inputTransformation, textStyle: textStyle,
                            keyboardOptions: keyboardOptions, onKeyboardAction: onKeyboardAction, lineLimits: lineLimits, decorator: decorator,
                            outputTransformation: outputTransformation, mask: secure.flatMap { $0.0 == .visible ? nil : $0.1 }, onValueChange: onValueChange,
                            interactionSource: interactionSource, file: file, line: line, column: column)
    }
    let textStyle = locallyAdjustedWeights(AnnotatedString(""), textStyle.atTextSize(LocalDensity.current.fontScale)).1
    let c = remember(file: file, line: line, column: column) { TextFieldController(state) }
    let service = LocalTextInputService.current
    let focusManager = LocalFocusManager.current
    let tint = LocalColorScheme.current.tint
    let selectionColors = LocalTextSelectionColors.current
    let handleColor = selectionColors.handleColor.takeOrElse { tint }, highlight = selectionColors.backgroundColor
    let mac = MacSelection.current, isMac = mac != nil
    // A Mac's password dots are larger than the font's: they are drawn where the font's would stand.
    let dots = isMac && secure?.0 == .hidden && secure?.1 == "\u{2022}"
    // Weak: closures in this tree capture it, and the view owns the tree.
    let hostView = WeakView(LocalView.current)
    let loupe = remember(file: file, line: line, column: column &+ 7) { TextLoupe() }
    let requester = remember(file: file, line: line, column: column) { FocusRequester() }
    let isFocused = remember(file: file, line: line, column: column) { mutableStateOf(false) }
    let bringer = remember(file: file, line: line, column: column &+ 9) { BringIntoViewRequester() }
    let insets = LocalWindowInsetsHolder.current
    let marks = LocalTextFind.current?.marks(c, bringer, file: file, line: line, column: column &+ 31), page = LocalColorScheme.current.isDark ? Color(1, 1, 1, 0.3) : Color(1, 1, 1)
    c.state = state
    c.options = keyboardOptions
    c.singleLine = lineLimits == .singleLine
    c.enabled = enabled
    c.secure = secure != nil
    c.editable = enabled && !readOnly
    c.transformation = inputTransformation
    c.onImeAction = onKeyboardAction
    c.focusManager = focusManager
    c.isMac = isMac
    c.service = service
    c.scrollState = scrollState ?? rememberScrollState(file: file, line: line, column: column &+ 41)
    if c.scrollState.clock == nil { c.scrollState.clock = Composer.current?.composition.recomposer?.frameClock }
    let overscroll = rememberOverscrollEffect(file: file, line: line, column: column &+ 43)
    if let bounce = overscroll?.bounce {
        bounce.viewport = { [weak c] in c?.scrollState.viewportSize ?? 0 }
        bounce.canScroll = { [weak c] in c?.overflows.untrackedValue ?? false }
    }
    c.interceptor = LocalChainedPlatformTextInputInterceptor.current
    c.dropTarget.host = c
    c.interactions = interactionSource
    c.onValueChange = onValueChange

    // Display text: secure masking (reveal last typed) / output transformation.
    let raw = state.text
    var display = raw, styled: AnnotatedString?
    var outputMap: OffsetMap?
    if let (mode, ch) = secure, mode != .visible {
        (display, outputMap) = passwordCodepointTransformation(raw, ch, reveal: mode == .revealLastTyped ? c.revealIndex.value : -1)
    } else if let v = outputTransformation as? VisualOutput {
        let r = v.shown(raw)
        styled = r.0; display = r.0.text; outputMap = r.1
    } else if let ot = outputTransformation {
        let b = TextFieldBuffer(text: raw, selection: state.selection)
        b.seedStyles(state.styleBuffer)
        ot.transformOutput(b)
        display = b.text
        outputMap = OffsetMap(edits: b.edits)
        styled = b.styledText
    }
    if c.singleLine, secure == nil {
        display = singleLineCodepointTransformation(display)
        styled = styled.map { AnnotatedString(display, spanStyles: $0.spanStyles, paragraphStyles: $0.paragraphStyles) }
    }
    c.offsetMap = outputMap
    // The state's own styles; an OutputTransformation that wrote into a buffer has them already.
    if secure == nil, outputTransformation == nil || outputTransformation is VisualOutput { styled = state.shownStyles(display, styled, { outputMap?.toDisplay($0) ?? $0 }) }

    LaunchedEffect(c.revealIndex.value, file: file, line: line, column: column) { _ in
        guard c.revealIndex.value >= 0 else { return }
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        c.revealIndex.value = -1
    }
    // Stay above the keyboard: on focus, when the keyboard's height changes, and when the caret moves out
    // of view. A user scrolling the field away changes none of these keys.
    let keyboardHeight = isFocused.value ? insets.imeTarget.value : 0
    // Not while text is selected: dragging a handle must not move the page.
    let caretKey: [AnyHashable] = isFocused.value && state.selection.collapsed ? [raw, state.selection.start] : []
    LaunchedEffect(isFocused.value, file: file, line: line, column: column &+ 11) { _ in
        if isFocused.value { await c.bringCaretIntoView(bringer, onlyIfHidden: false) }
    }
    LaunchedEffect(keyboardHeight, file: file, line: line, column: column &+ 12) { _ in
        if keyboardHeight > 0 { await c.bringCaretIntoView(bringer, onlyIfHidden: false) }
    }
    LaunchedEffect(caretKey, file: file, line: line, column: column &+ 13) { _ in
        if !caretKey.isEmpty { await c.bringCaretIntoView(bringer, onlyIfHidden: true) }
    }
    // Programmatic changes (edit {}, undo, legacy value updates) must reach the IME.
    SideEffect {
        if let k = c.correction.untrackedValue,
           k.text != state.text || k.range != NSRange(location: state.selection.min, length: state.selection.length) {
            c.inputEndCorrection()
        }
        c.reloadIfTraitsChanged()
        if c.focused { service?.notifyChanged(c) }
    }
    DisposableEffect(ObjectIdentifier(c), file: file, line: line, column: column) {
        return { c.stopInput(service) }
    }
    let markSize = textStyle.size, markInk = textStyle.color ?? LocalContentColor.current
    let misspelledColor = Color(UIColor.systemRed.resolvedColor(with: UITraitCollection(userInterfaceStyle: LocalColorScheme.current.isDark ? .dark : .light)))
    let caretColor: Brush = cursorBrush ?? .solid(tint)

    let (minLines, maxLines): (Int, Int) = {
        switch lineLimits {
        case .singleLine: return (1, 1)
        case .multiLine(let a, let b): return (a, b)
        }
    }()

    // Text-selection gestures: taps, long presses, double / triple taps, and the drag on a caret or
    // selection handle. A helper is shared with the hit targets below.
    func selectWord(at p: CGPoint, menuAfter millis: Int64? = nil) {
        guard let l = c.layout else { return }
        c.inputEndCorrection()
        // Two taps under the text take its last word, as in UITextView.
        let under = millis != nil && l.lineCount > 0 && p.y > l.getLineBottom(l.lineCount - 1)
        let w = l.getWordBoundary(c.d(under ? max(0, c.state.text.utf16.count - 1) : c.offset(at: p)))
        let (wa, wb) = (c.s(w.min), c.s(w.max))
        c.inputSetSelection(NSRange(location: wa, length: wb - wa))
        service?.notifyChanged(c)
        let show = { @MainActor in
            service?.showMenu(c, at: c.selectionMenuPoint() ?? c.onScreen(p), targetRect: c.selectionBounds(expandedForHandles: true))
            return
        }
        guard let millis else { return assumeMainActor { show() } }
        let selected = c.state.selection
        c.menuAfterTaps(millis) { if c.focused, c.state.selection == selected { show() } }
    }
    /// Third tap: the paragraph / line under the tap (whole text in a single-line field).
    func selectLine(at p: CGPoint) {
        guard let l = c.layout else { return }
        c.inputEndCorrection()
        let o = c.offset(at: p)
        if c.singleLine {
            c.inputSetSelection(NSRange(location: 0, length: (c.state.text as NSString).length))
        } else {
            let line = l.getLineForOffset(c.d(o))
            let a = c.s(l.getLineStart(line)), b = c.s(l.getLineEnd(line, visibleEnd: true))
            c.inputSetSelection(NSRange(location: a, length: max(0, b - a)))
        }
        service?.notifyChanged(c)
        service?.showMenu(c, at: c.selectionMenuPoint() ?? c.onScreen(p),
                          targetRect: c.selectionBounds(expandedForHandles: true))
    }
    /// Long press (UITextField): the cursor goes to the finger and follows it under the loupe; the menu opens on release.
    func longPressCursor(_ scope: PointerInputScope, _ s: AwaitPointerEventScope, _ down: PointerInputChange, _ at: @escaping (PointerInputChange) -> CGPoint) async throws {
        guard !c.state.text.isEmpty else { return }
        // Claimed at once, so a scroll container's pan never takes the drag.
        scope.claimGestures(.drag)
        defer { scope.node.clearClaims() }
        assumeMainActor {
            if !c.focused { requester.requestFocus() }
            service?.hideMenu()
            Haptics.impact(.light)
        }
        try await moveCursor(s, down, from: at(down), at)
        assumeMainActor {
            service?.showMenu(c, at: c.selectionMenuPoint() ?? c.shown(c.textOrigin), targetRect: c.selectionBounds())
        }
    }
    /// The cursor follows the finger under the loupe until it lifts.
    func moveCursor(_ s: AwaitPointerEventScope, _ down: PointerInputChange, from start: CGPoint, _ at: @escaping (PointerInputChange) -> CGPoint) async throws {
        @MainActor func put(_ p: CGPoint) {
            c.inputSetSelection(NSRange(location: c.offset(at: p), length: 0))
            service?.notifyChanged(c)
            c.bumpCaret()
            c.ensureCaretVisible()
            guard let l = c.layout, let v = hostView.view else { return }
            let caret = c.shown(l.getCursorRect(c.d(c.state.selection.start)).offsetBy(dx: c.textOrigin.x, dy: c.textOrigin.y))
            let finger = c.onScreen(p)
            if loupe.isActive { loupe.move(to: finger, caret: caret) } else { loupe.begin(at: finger, caret: caret, in: v) }
        }
        assumeMainActor { put(start) }
        defer { assumeMainActor { loupe.end() } }
        _ = try await s.drag(down.id) { change in
            change.consume()
            MainActor.assumeIsolated { put(at(change)) }
        }
    }

    // Taps: the caret moves on the frame the finger lifts (no 300 ms double-tap delay), a
    // second tap selects the word, a third the line. A long press moves the cursor under the loupe.
    // Dragging near the focused caret moves the caret smoothly with loupe!
    /// One touch anywhere in the field, on the text or beside it (TextFieldDecoratorModifier listens on all of it too). `at` gives a
    /// touch in the text's coordinates.
    @PointerInputActor func touch(_ scope: PointerInputScope, _ s: AwaitPointerEventScope, _ down: PointerInputChange, _ at: @escaping (PointerInputChange) -> CGPoint) async throws {
        let taps = c.taps, start = at(down)
        guard c.enabled else { return }
        c.noMenuAfterTaps()
        let nearCaret: Bool = assumeMainActor {
            guard c.focused, c.state.selection.collapsed, let l = c.layout else { return false }
            let r = l.getCursorRect(c.d(c.state.selection.start))
            return abs(start.x - r.minX) < 22 && start.y > r.minY - 22 && start.y < r.maxY + 22
        }
        if nearCaret { scope.claimGestures(.horizontal) }
        switch try await s.awaitPressOutcome(down.id, longPressTimeoutMillis: TextLongPressMillis) {
        case .moved:
            taps.tapCount = 0
            // If the drag started on the focused collapsed caret and moved horizontally, scrub the caret!
            if nearCaret, let cur = s.currentEvent.changes.first(where: { $0.id == down.id }), cur.pressed, !cur.isConsumed {
                let to = at(cur), dx = abs(to.x - start.x), dy = abs(to.y - start.y)
                if dx >= dy {
                    cur.consume()
                    assumeMainActor { service?.hideMenu() }
                    try await moveCursor(s, down, from: at(cur), at)
                }
            }
            return
        case .up(let up):
            up.consume()
            let p = at(up)
            let dt = down.uptimeMillis - taps.lastTapUptime
            let near = hypot(p.x - taps.lastTapPos.x, p.y - taps.lastTapPos.y) <= 24
            // No minimum gap (Compose waits 40 ms after the first tap): UIKit counts quick taps too.
            if dt >= 0, dt <= s.viewConfiguration.doubleTapTimeoutMillis, near {
                taps.tapCount += 1
            } else {
                taps.tapCount = 1
            }
            taps.lastTapUptime = up.uptimeMillis
            taps.lastTapPos = p
            let wasFocused = c.focused
            if !wasFocused { requester.requestFocus() }
            if taps.tapCount == 1 {
                let sel = c.state.selection
                // A tap where the cursor already is leaves it there (UITextView), also after a word, where any other tap goes on to the next.
                let o = wasFocused && sel.collapsed && sel.start == c.offset(at: p) ? sel.start : c.tapOffset(at: p)
                // A tap on the selected text keeps it and brings the menu back.
                if wasFocused, !sel.collapsed, let l = c.layout,
                   l.getSelectionRects(c.d(sel.min), c.d(sel.max)).contains(where: { $0.contains(p) }) {
                    service?.showMenu(c, at: c.selectionMenuPoint() ?? c.shown(c.textOrigin),
                                      targetRect: c.selectionBounds(expandedForHandles: true))
                    return
                }
                // A tap on an underlined word selects it and offers replacements.
                if wasFocused, let word = c.misspelledWord(at: p) {
                    service?.hideMenu()
                    c.inputSetSelection(word)
                    service?.notifyChanged(c)
                    c.correction.value = TextCorrection(range: word, text: c.state.text)
                    service?.showMenu(c, at: c.selectionMenuPoint() ?? c.shown(c.textOrigin), targetRect: c.selectionBounds())
                    return
                }
                if wasFocused && c.state.selection.collapsed && c.state.selection.start == o {
                    c.menuAfterTaps(s.viewConfiguration.doubleTapTimeoutMillis) {
                        guard c.focused, c.state.selection.collapsed, c.state.selection.start == o else { return }
                        service?.showMenu(c, at: c.selectionMenuPoint() ?? c.onScreen(p), targetRect: c.selectionBounds())
                    }
                } else {
                    service?.hideMenu()
                }
                c.inputSetSelection(NSRange(location: o, length: 0))
                service?.notifyChanged(c)
            } else if taps.tapCount == 2 {
                selectWord(at: p, menuAfter: s.viewConfiguration.doubleTapTimeoutMillis)
            } else {
                selectLine(at: p)
                taps.tapCount = 0
            }
        case .held:
            taps.tapCount = 0
            // It rests on a handle before it moves it.
            if onHandle(c, c.unshown(down.rootPosition)) { return }
            try await longPressCursor(scope, s, down, at)
        }
    }

    /// A Mac's mouse: the caret goes where the button goes down, dragging selects, a double click takes words, a triple click the
    /// line, a right click opens the menu.
    func selectWithMouse(_ scope: PointerInputScope) async throws {
        var clicks = ClickCounter()
        try await scope.awaitEachGesture { s in
            let down = try await s.awaitFirstDown(requireUnconsumed: false)
            guard c.enabled else { return }
            let right = s.currentEvent.buttons.isSecondaryPressed
            scope.claimGestures(.drag)
            defer { scope.node.clearClaims() }
            down.consume()
            if !c.focused { requester.requestFocus() }
            if right {
                let sel = c.state.selection
                let hit = c.layout.map { l in !sel.collapsed && l.getSelectionRects(c.d(sel.min), c.d(sel.max)).contains { $0.contains(down.position) } } ?? false
                if !hit { selectWord(at: down.position) }
                if service?.showDropdownMenu(c, at: c.onScreen(down.position)) != true { service?.showMenu(c, at: c.onScreen(down.position), targetRect: c.selectionBounds()) }
                return
            }
            service?.hideMenu()
            switch clicks.click(down, within: s.viewConfiguration.doubleTapTimeoutMillis) {
            case 1:
                c.inputSetSelection(NSRange(location: c.offset(at: down.position), length: 0))
                service?.notifyChanged(c)
                c.bumpCaret()
            case 2: selectWord(at: down.position)
            default: selectLine(at: down.position)
            }
            let from = c.state.selection
            _ = try await s.drag(down.id) { change in
                change.consume()
                let o = c.offset(at: change.position), a = min(from.min, o), b = max(from.max, o)
                guard a != c.state.selection.min || b != c.state.selection.max else { return }
                c.inputSetSelection(NSRange(location: a, length: b - a))
                service?.notifyChanged(c)
            }
        }
    }

    let inner: () -> Void = {
        let scroll = c.scrollState
        let textMod = Modifier
            .layout { m, cons in
                // The least width, ten letters, reaches the text too (`textFieldMinSize`, propagateMinConstraints).
                let ten = TextLayoutInput(text: AnnotatedString("HHHHHHHHHH"), style: textStyle, maxLines: 1, softWrap: false, constraints: Constraints(minW: 0, maxW: .infinity, minH: 0, maxH: .infinity))
                let least = max(cons.minW, min(TextLayouter.shared.layout(ten).size.width, cons.maxW))
                let p = m.measure(Constraints(minW: least, maxW: c.singleLine ? .infinity : cons.maxW, minH: cons.minH, maxH: c.singleLine ? cons.maxH : .infinity))
                // TextFieldTextLayoutModifier: a state field is told at every measure; a value field (CoreTextField) only of a new layout.
                if onValueChange == nil, let l = c.layout { onTextLayout?(l) }
                c.viewportWidth = cons.maxW
                if !c.singleLine {
                    // All lines are laid out, whatever the limit: those that don't fit are scrolled to.
                    var most = cons.maxH
                    if let l = c.layout, l.lineCount > maxLines { most = min(most, max(cons.minH, l.getLineBottom(maxLines - 1).rounded(.up))) }
                    let height = min(p.height, most)
                    _ = c.state.selection
                    c.linesMeasured(text: p.height, viewport: height)
                    return MeasureResult(width: min(max(p.width, least), cons.maxW), height: height, contentOffset: CGPoint(x: 0, y: -scroll.value))
                }
                if c.followedSelection != c.state.selection { c.followedSelection = c.state.selection; c.ensureCaretVisible() }
                return MeasureResult(width: min(max(p.width, least), cons.maxW), height: p.height,
                                     contentOffset: CGPoint(x: -scroll.value, y: 0))
            }
            .onGloballyPositioned { coords in c.textCoordinates = coords; c.textOrigin = coords.layoutRect.origin }
            .pointerInput(ObjectIdentifier(c)) { scope in
                if isMac { try await selectWithMouse(scope); return }
                try await scope.awaitEachGesture { s in
                    let down = try await s.awaitFirstDown(requireUnconsumed: false)
                    c.touchOnText = down.id
                    defer { c.touchOnText = nil }       // the next touch may have the same id
                    try await touch(scope, s, down) { $0.position }
                }
            }
        // The text's own node never draws selection, caret or handles again: they live on the isolated
        // overlay layers below, so blinking and handle drags never re-record the glyphs.
        Box(Modifier.onGloballyPositioned { c.innerOrigin = $0.layoutRect.origin }) {
            // Selection highlight + spell-check underlines behind the glyphs (own RenderNode).
            // A one line field's text is pushed left under it: cut at the box, the handles' knobs are not.
            let highlights = Modifier.matchParentSize()
            Spacer((c.singleLine ? highlights.clipToBounds() : highlights).graphicsLayer { $0.clip = c.overflows.value }.drawBehind { s in
                marks?.draw(s, c, offset: CGPoint(x: c.textOrigin.x - c.innerOrigin.x, y: c.textOrigin.y - c.innerOrigin.y), light: page)
                guard isFocused.value, let l = c.layout else { return }
                let dx = c.textOrigin.x - c.innerOrigin.x, dy = c.textOrigin.y - c.innerOrigin.y
                _ = c.scrollState.value; _ = overscroll?.displacement   // redraw when the field scrolls
                let sel = c.state.selection
                if !sel.collapsed {
                    // A word offering replacements is highlighted red.
                    let own = c.correction.value == nil && highlight.isSpecified
                    let color = c.correction.value != nil ? Color(1, 0.23, 0.19) : highlight.takeOrElse { tint }
                    if let mac, c.correction.value == nil, !own { mac.draw(s, l.getSelectionRects(c.d(sel.min), c.d(sel.max)), offset: CGPoint(x: dx, y: dy)) }
                    else { s.drawSelectionHighlight(color, l.getSelectionRects(c.d(sel.min), c.d(sel.max)), offset: CGPoint(x: dx, y: dy), exact: own) }
                }
                // What an input method (Japanese, Chinese, Korean, dictation) is still composing.
                if let k = c.state.composition, !k.collapsed {
                    for rect in l.getSelectionRects(c.d(k.min), c.d(k.max)) {
                        let line = TextMarks.composing(size: markSize, lineBottom: rect.maxY, mac: isMac)
                        s.drawRect(isMac ? markInk : tint, topLeft: CGPoint(x: rect.minX + dx, y: line.lowerBound + dy), size: CGSize(width: rect.width, height: line.upperBound - line.lowerBound))
                    }
                }
                // iOS spell check: red dotted underline under misspelled words (not the one being typed).
                if c.checksSpelling {
                    for r in c.misspelledAwayFrom(sel.max) {
                        for rect in l.getSelectionRects(c.d(r.location), c.d(NSMaxRange(r))) {
                            let dots = TextMarks.spelling(size: markSize, width: rect.width)
                            let base = l.getLineBaseline(l.getLineForVerticalPosition(rect.midY)) + dy
                            for i in 0..<dots.count {
                                s.drawCircle(misspelledColor, radius: dots.diameter / 2, center: CGPoint(x: rect.minX + dx + dots.first + CGFloat(i) * (dots.diameter + 1), y: base + dots.diameter / 2))
                            }
                        }
                    }
                }
            })
            var shown = textStyle
            let dotColor = textStyle.color ?? LocalContentColor.current
            if dots { shown.letterSpacing = .sp(MacDots.spacing(textStyle.size)); shown.color = Color(0, 0, 0, 0) }
            let textMod = dots ? textMod.drawBehind { s in
                guard let l = c.layout else { return }
                let r = l.getCursorRect(0)          // evenly apart from there: carets stand on whole pixels
                for i in 0..<(display as NSString).length {
                    s.drawCircle(dotColor, radius: MacDots.diameter(textStyle.size) / 2, center: CGPoint(x: r.minX + MacDots.pitch(textStyle.size) * (CGFloat(i) + 0.5), y: r.midY + 0.5))
                }
            } : textMod
            let edges = c.singleLine ? Modifier.clipToBounds() : Modifier.graphicsLayer { $0.clip = c.overflows.value }.overscroll(overscroll)
            BasicText(styled ?? AnnotatedString(display), modifier: edges.then(textMod), style: shown, onTextLayout: { l in
                c.layout = l
                c.ensureCaretVisible()
                if onValueChange != nil { onTextLayout?(l) }
            }, softWrap: !c.singleLine, maxLines: c.singleLine ? 1 : .max, minLines: minLines, color: nil)
            // Caret + handles above the glyphs (own RenderNode): blinks and drags re-record only this.
            Spacer(Modifier.matchParentSize().graphicsLayer { _ in }.drawBehind { s in
                let dropping = c.dropHovering.value
                guard isFocused.value || dropping, let l = c.layout else { return }
                let dx = c.textOrigin.x - c.innerOrigin.x, dy = c.textOrigin.y - c.innerOrigin.y
                _ = c.scrollState.value; _ = overscroll?.displacement
                let sel = c.state.selection
                if sel.collapsed {
                    // The space bar as a trackpad: a cursor under the finger, and a gray one where it will land.
                    if let p = c.floating.value {
                        let r = l.getCursorRect(c.d(sel.start)), at = c.unshown(p)
                        if c.isShown(r) { s.drawRect(.solid(Color(0.56, 0.56, 0.58, 0.6)), topLeft: CGPoint(x: r.minX - 1 + dx, y: r.minY + dy), size: CGSize(width: 2, height: r.height)) }
                        let f = TextFieldController.floatingCaret(at: CGPoint(x: at.x - c.innerOrigin.x, y: at.y - c.innerOrigin.y), height: r.height, in: CGSize(width: c.viewportWidth.isFinite ? max(s.size.width, c.viewportWidth) : s.size.width, height: s.size.height))
                        s.drawRect(caretColor, topLeft: f.origin, size: f.size)
                        return
                    }
                    _ = c.caretEpoch.value
                    let isManual = (hostView.view as? ComposeView)?.manualFrames == true
                    guard dropping || CaretBlink.shared.visible(since: c.caretEpoch.value, manual: isManual,
                                                                frameNanos: (hostView.view as? ComposeView)?.recomposer.frameClock.lastFrameNanos) else { return }
                    let r = l.getCursorRect(c.d(sel.start))
                    guard c.isShown(r) else { return }
                    // Half a line at the field's edge has half a caret.
                    let over = c.overflows.value, top = over ? max(0, r.minY + dy) : r.minY + dy, bottom = over ? min(s.size.height, r.maxY + dy) : r.maxY + dy
                    s.drawRect(caretColor, topLeft: CGPoint(x: r.minX - 1 + dx, y: top), size: CGSize(width: 2, height: max(0, bottom - top)))
                } else if c.correction.value == nil, !isMac {
                    let a = l.getCursorRect(c.d(sel.min)), b = l.getCursorRect(c.d(sel.max))
                    if c.isShown(a) { s.drawSelectionHandle(handleColor, caret: a.offsetBy(dx: dx, dy: dy), isStart: true) }
                    if c.isShown(b) { s.drawSelectionHandle(handleColor, caret: b.offsetBy(dx: dx, dy: dy), isStart: false) }
                }
            })
            // 44x44 hit targets on the handles' knobs. They share the touch with the text beneath, which takes the taps:
            // over a short word the two targets cover all of it.
            let mode = remember(file: file, line: line, column: column) {
                derivedStateOf { isFocused.value && !c.state.selection.collapsed && c.correction.value == nil }
            }
            if mode.value, !isMac {
                // In a layer that takes the text's size: as direct children, the 44 pt targets made the field
                // taller while text was selected, and its text jumped to the top.
                Box(Modifier.matchParentSize()) {
                    fieldHandleHitTarget(c, service: service, loupe: loupe, hostView: hostView, isEnd: false)
                    fieldHandleHitTarget(c, service: service, loupe: loupe, hostView: hostView, isEnd: true)
                }
            }
        }
    }

    let outer = (marks == nil ? modifier : modifier.drawBehind { s in if marks?.shown.value == true { s.drawRect(marks?.dim ?? .transparent) } })
        .bringIntoViewRequester(bringer)
        .focusRequester(requester)
        .onFocusChanged { fs in
            guard fs.isFocused != c.focused else { return }
            c.focused = fs.isFocused
            isFocused.value = fs.isFocused
            if fs.isFocused {
                c.startInput(service, showKeyboard: c.editable && keyboardOptions.showKeyboardOnFocus != false)
                c.bumpCaret()
            } else {
                c.stopInput(service)
                c.finishComposing()
                if c.secure { c.revealIndex.value = -1 }
                if !c.state.selection.collapsed { c.inputSetSelection(NSRange(location: c.state.selection.end, length: 0)) }
            }
        }
        .focusable(enabled, interactionSource: interactionSource, file: file, line: line, column: column &+ 40)
        .then(c.singleLine ? Modifier() : Modifier.scrollable(c.scrollState, orientation: .vertical, enabled: enabled && c.overflows.value, reverseDirection: true, overscrollEffect: overscroll))
        .then(textFieldPressGestureFilter(interactionSource))
        .then(FieldNodeElement(controller: c))
        .dragAndDropTarget(file: file, line: line, column: column, shouldStartDragAndDrop: { c.dropTarget.shouldStart($0) }, target: c.dropTarget)
        .semantics { s in
            s.editableText = c.secure ? String(repeating: "\u{2022}", count: c.state.text.unicodeScalars.count) : c.state.text
            // The text before any transformation (a password stays masked), and the layout (for tests).
            s.inputText = AnnotatedString(c.secure ? String(repeating: "\u{2022}", count: c.state.text.unicodeScalars.count) : c.state.text)
            s.getTextLayoutResult { results in
                guard let layout = c.layout else { return false }
                results.append(layout); return true
            }
            s.focused = c.focused
            if c.secure { s.password() }
            s.isMultilineText = !c.singleLine
            if !enabled { s.disabled() }
            // Compose's text field actions (accessibility and ui-test): through the input transformation.
            if enabled, c.editable {
                s.setText { new in
                    let len = (c.state.text as NSString).length
                    c.inputReplace(NSRange(location: 0, length: len), new,
                                   selection: NSRange(location: (new as NSString).length, length: 0), marked: nil, typing: false)
                    return true
                }
            }
            if enabled, c.editable {
                s.insertTextAtCursor { new in
                    let at = c.state.selection
                    c.inputReplace(NSRange(location: at.min, length: at.max - at.min), new,
                                   selection: NSRange(location: at.min + (new as NSString).length, length: 0), marked: nil, typing: false)
                    return true
                }
            }
            s.onImeAction(c.inputOptions.imeAction == .unspecified ? .default : c.inputOptions.imeAction) { c.inputImeAction(); return true }
            s.textSelectionRange = TextRange(c.d(c.state.selection.start), c.d(c.state.selection.end))
            s.textCompositionRange = c.state.composition.map { TextRange(c.d($0.min), c.d($0.max)) }
            s.isEditable = c.editable
            if enabled {
                let host: () -> TextInputHostView? = { if !c.focused { requester.requestFocus() }; return service?.host }
                if !c.state.selection.collapsed, !c.secure {
                    s.copyText { host()?.copy(nil); return true }
                    if c.editable { s.cutText { host()?.cut(nil); return true } }
                }
                if c.editable { s.pasteText { host()?.paste(nil); return true } }
            }
            s.setSelection { from, to, original in
                let a = original ? from : c.s(from), b = original ? to : c.s(to)
                guard min(a, b) >= 0, max(a, b) <= c.state.text.utf16.count else { return false }
                c.inputSetSelection(NSRange(location: min(a, b), length: abs(b - a))); service?.notifyChanged(c); return true
            }
        }
        .pointerInput(ObjectIdentifier(c), "outer") { scope in
            // Touches beside the text: the decoration, the padding and the empty part of the field. The text, which is asked first, has its own.
            try await scope.awaitEachGesture { s in
                let down = try await s.awaitFirstDown()
                guard c.enabled, c.touchOnText != down.id else { return }
                if !isMac {
                    // A finger on a selection's knob, which stands out of the text, is the handle's.
                    guard !onHandle(c, c.unshown(down.rootPosition)) else { return }
                    try await touch(scope, s, down) { let p = c.unshown($0.rootPosition); return CGPoint(x: p.x - c.textOrigin.x, y: p.y - c.textOrigin.y) }
                    return
                }
                guard let up = try await s.waitForUpOrCancellation() else { return }
                up.consume()
                if !c.focused { requester.requestFocus() }
                c.inputSetSelection(NSRange(location: c.state.text.utf16.count, length: 0))
                service?.notifyChanged(c)
            }
        }
    Box(outer, contentAlignment: c.singleLine ? .centerStart : .topStart) {
        if let decorator { decorator(inner) } else { inner() }
    }
}

/// The 44x44 drag target of a selection handle.
/// Tells the controller which node is the field's.
private struct FieldNodeElement: ModifierNodeElement {
    let controller: TextFieldController
    final class Node: ModifierNode {
        var controller: TextFieldController
        init(_ c: TextFieldController) { controller = c }
        override func onAttach() { controller.node = owner }
    }
    static func == (a: Self, b: Self) -> Bool { a.controller === b.controller }
    func create() -> Node { Node(controller) }
    func update(_ node: Node) { node.controller = controller; controller.node = node.owner }
}

struct WeakView {
    weak var view: UIView?
    init(_ v: UIView?) { view = v }
}

private func fieldHandleHitTarget(_ c: TextFieldController, service: TextInputService?, loupe: TextLoupe, hostView: WeakView, isEnd: Bool) {
    Box(Modifier
        .empty.absoluteOffset { handleHitOffset(c, isEnd: isEnd) }
        .wrapContentSize(.topStart, unbounded: true)
        .requiredSize(44)
        .graphicsLayer { _ in }   // moving the handle changes this layer's matrix only
        .pointerInputSharingWithSiblings(ObjectIdentifier(c), isEnd) { scope in
            scope.claimGestures(.drag)
            try await scope.awaitEachGesture { s in
                let down = try await s.awaitFirstDown(requireUnconsumed: false)
                // Of two overlapping targets the nearer knob has the finger.
                guard assumeMainActor({ nearerHandle(c, c.unshown(down.rootPosition)) == isEnd }) else { return }
                var active = false
                var grab = CGPoint.zero   // finger to caret, kept for the whole drag (see SelectionContainer)
                let ended = try await s.drag(down.id) { change in
                    change.consume()
                    guard let l = c.layout else { return }
                    let sel = c.state.selection
                    if !active {
                        active = true
                        service?.hideMenu()
                        let r = l.getCursorRect(c.d(isEnd ? sel.max : sel.min))
                        let pressed = c.unshown(down.rootPosition)
                        grab = CGPoint(x: pressed.x - c.textOrigin.x - r.minX, y: pressed.y - c.textOrigin.y - r.midY)
                        if let v = hostView.view {
                            loupe.begin(at: change.rootPosition, caret: c.shown(r.offsetBy(dx: c.textOrigin.x, dy: c.textOrigin.y)), in: v)
                        }
                    }
                    let finger = c.unshown(change.rootPosition)
                    let p = CGPoint(x: finger.x - c.textOrigin.x - grab.x, y: finger.y - c.textOrigin.y - grab.y)
                    let o = c.offset(at: p)
                    // At least one character stays selected, whole: an emoji is two units.
                    let ns = c.state.text as NSString
                    let low = sel.max > 0 ? ns.rangeOfComposedCharacterSequence(at: sel.max - 1).location : 0
                    let high = sel.min < ns.length ? NSMaxRange(ns.rangeOfComposedCharacterSequence(at: sel.min)) : ns.length
                    let a = isEnd ? sel.min : min(o, low), b = isEnd ? max(o, high) : sel.max
                    c.inputSetSelection(NSRange(location: a, length: max(0, b - a)))
                    service?.notifyChanged(c)
                    c.ensureCaretVisible()
                    let caret = l.getCursorRect(c.d(isEnd ? c.state.selection.max : c.state.selection.min))
                    loupe.move(to: c.onScreen(p),
                               caret: c.shown(caret.offsetBy(dx: c.textOrigin.x, dy: c.textOrigin.y)))
                }
                loupe.end()
                if active, ended {
                    service?.showMenu(c, at: c.selectionMenuPoint() ?? c.shown(c.textOrigin), targetRect: c.selectionBounds(expandedForHandles: true))
                }
            }
        })
}

/// Centre of a handle's knob in root coordinates: above the start of the selection, below its end.
private func knob(_ c: TextFieldController, isEnd: Bool) -> CGPoint? {
    guard let l = c.layout else { return nil }
    let r = l.getCursorRect(c.d(isEnd ? c.state.selection.max : c.state.selection.min))
    guard c.isShown(r) else { return nil }
    return CGPoint(x: c.textOrigin.x + r.minX, y: c.textOrigin.y + (isEnd ? r.maxY + 8 : r.minY - 8))
}

/// A finger where one of the selection's handles takes it.
private func onHandle(_ c: TextFieldController, _ p: CGPoint) -> Bool {
    guard c.focused, !c.state.selection.collapsed, c.correction.value == nil else { return false }
    return [false, true].contains { end in knob(c, isEnd: end).map { abs(p.x - $0.x) <= 22 && abs(p.y - $0.y) <= 22 } ?? false }
}
/// true = the end handle.
private func nearerHandle(_ c: TextFieldController, _ p: CGPoint) -> Bool {
    guard let a = knob(c, isEnd: false) else { return true }
    guard let b = knob(c, isEnd: true) else { return false }
    return hypot(p.x - b.x, p.y - b.y) <= hypot(p.x - a.x, p.y - a.y)
}

/// Top-left of a handle's target, in the inner box's coordinates (state read here re-places the target, it never
/// recomposes).
private func handleHitOffset(_ c: TextFieldController, isEnd: Bool) -> CGPoint {
    _ = c.scrollState.value
    guard let k = knob(c, isEnd: isEnd) else { return CGPoint(x: -1000, y: -1000) }
    return CGPoint(x: k.x - c.innerOrigin.x - 22, y: k.y - c.innerOrigin.y - 22)
}

/// iOS 17 text loupe (`UITextLoupeSession`) while dragging the caret or a selection handle.
final class TextLoupe {
    private var session: AnyObject?
    func begin(at p: CGPoint, caret: CGRect, in view: UIView) {
        #if !targetEnvironment(macCatalyst)
        if #available(iOS 17.0, *) {
            (session as? UITextLoupeSession)?.invalidate()
            let s = UITextLoupeSession.begin(at: p, fromSelectionWidgetView: nil, in: view)
            s?.move(to: p, withCaretRect: caret, trackingCaret: true)
            session = s
        }
        #endif
    }
    func move(to p: CGPoint, caret: CGRect) {
        #if !targetEnvironment(macCatalyst)
        if #available(iOS 17.0, *) { (session as? UITextLoupeSession)?.move(to: p, withCaretRect: caret, trackingCaret: true) }
        #endif
    }
    func end() {
        #if !targetEnvironment(macCatalyst)
        if #available(iOS 17.0, *) { (session as? UITextLoupeSession)?.invalidate() }
        #endif
        session = nil
    }
    var isActive: Bool { session != nil }
}

/// UITextChecker results per text (the last few texts are cached; checking runs on the main thread, as
/// UITextView's does, and only for focused fields).
final class SpellChecker {
    static let shared = SpellChecker()
    private let checker = UITextChecker()
    private var cache: [String: [NSRange]] = [:]
    private var guessCache: [String: [String]] = [:]
    private lazy var language: String = {
        let langs = UITextChecker.availableLanguages
        let pref = Locale.preferredLanguages.map { $0.replacingOccurrences(of: "-", with: "_") }
        return pref.first { langs.contains($0) } ?? pref.compactMap { p in langs.first { $0.hasPrefix(String(p.prefix(2))) } }.first ?? "en_US"
    }()

    /// By paragraph, so that a key in a long text checks only the paragraph it is in.
    func misspelled(_ text: String) -> [NSRange] {
        var out: [NSRange] = [], base = 0
        for p in text.components(separatedBy: "\n") {
            for r in misspelledParagraph(p) { out.append(NSRange(location: base + r.location, length: r.length)) }
            base += p.utf16.count + 1
        }
        return out
    }
    private func misspelledParagraph(_ text: String) -> [NSRange] {
        if let r = cache[text] { return r }
        var out: [NSRange] = []
        let ns = text as NSString
        var start = 0
        while start < ns.length {
            let r = checker.rangeOfMisspelledWord(in: text, range: NSRange(location: 0, length: ns.length),
                                                  startingAt: start, wrap: false, language: language)
            if r.location == NSNotFound { break }
            out.append(r)
            start = NSMaxRange(r)
        }
        if cache.count > 512 { cache.removeAll() }
        cache[text] = out
        return out
    }

    /// Replacements for the word at `range`, in the checker's order.
    func guesses(_ text: String, _ range: NSRange) -> [String] {
        let word = (text as NSString).substring(with: range)
        if let g = guessCache[word] { return g }
        let out = checker.guesses(forWordRange: range, in: text, language: language) ?? []
        if guessCache.count > 32 { guessCache.removeAll() }
        guessCache[word] = out
        return out
    }
}

/// Shared caret blink clock (iOS: 0.5 s on / 0.5 s off after a 0.5 s solid period). Reads a frame-time
/// state so only the draw phase re-runs.
final class CaretBlink {
    static let shared = CaretBlink()
    private var epoch = -1
    private var start: CFTimeInterval = 0
    private let tick = mutableStateOf(0)
    private var timer: Timer?

    func bumpTick() { tick.value &+= 1 }

    func visible(since e: Int, manual: Bool = false, frameNanos: Int64? = nil) -> Bool {
        if manual {
            _ = tick.value
            if e != epoch { epoch = e; manualStartNanos = frameNanos ?? 0 }
            let elapsed = Double(max(0, (frameNanos ?? manualStartNanos) - manualStartNanos)) / 1e9
            return elapsed < 0.5 || Int((elapsed - 0.5) / 0.5) % 2 == 1
        }
        if e != epoch { epoch = e; start = CACurrentMediaTime() }
        lastVisibleCall = CACurrentMediaTime()
        _ = tick.value
        ensureTimer()
        let t = CACurrentMediaTime() - start
        return t < 0.5 || Int((t - 0.5) / 0.5) % 2 == 1
    }
    private var manualStartNanos: Int64 = 0
    private func ensureTimer() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] t in
            guard let self else { t.invalidate(); return }
            self.tick.value &+= 1
            if CACurrentMediaTime() - self.lastVisibleCall > 1 { t.invalidate(); self.timer = nil }
        }
    }
    private var lastVisibleCall: CFTimeInterval = 0
}
#endif

#if canImport(UIKit)
extension TextFieldController: TextFieldDropHost {
    package var dropNode: LayoutNode? { node }
    package var dropEditable: Bool { editable }
    package var dropInteractions: MutableInteractionSource? { interactions }
    package func dropMoved(_ positionInRoot: CGPoint?) {
        dropHovering.value = positionInRoot != nil
        guard let positionInRoot else { return }
        let p = unshown(positionInRoot)
        service?.willChange(self)
        inputSetSelection(NSRange(location: offset(at: CGPoint(x: p.x - textOrigin.x, y: p.y - textOrigin.y)), length: 0))
        service?.notifyChanged(self)
    }
    package func dropInsert(_ text: String) {
        let t = singleLine ? text.replacingOccurrences(of: "\n", with: " ") : text, r = state.selection
        service?.willChange(self)
        inputReplace(NSRange(location: r.min, length: r.max - r.min), t,
                     selection: NSRange(location: r.min + (t as NSString).length, length: 0), marked: nil, typing: false)
        service?.notifyChanged(self)
    }
}
#endif

#if canImport(UIKit)
/// TextFieldPressGestureFilter: a finger on the field presses its interaction source. It listens before the field's own
/// gestures take the up.
private func textFieldPressGestureFilter(_ interactionSource: MutableInteractionSource?) -> Modifier {
    guard let interactionSource else { return .empty }
    return Modifier.pointerInput(ObjectIdentifier(interactionSource)) { scope in
        try await scope.awaitEachGesture { s in
            let down = try await s.awaitFirstDown(requireUnconsumed: false, pass: .initial)
            let press = PressInteraction.Press(pressPosition: down.position)
            assumeMainActor { interactionSource.emit(press) }
            do {
                let up = try await s.waitForUpOrCancellation(pass: .initial)
                assumeMainActor { interactionSource.emit(up != nil ? PressInteraction.Release(press: press) : PressInteraction.Cancel(press: press)) }
            } catch {
                assumeMainActor { interactionSource.emit(PressInteraction.Cancel(press: press)) }
                throw error
            }
        }
    }
}
#endif
