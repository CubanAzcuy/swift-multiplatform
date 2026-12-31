/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// androidx.compose.foundation.text.input: TextFieldState, TextFieldBuffer, UndoState,
// InputTransformation / OutputTransformation, TextFieldLineLimits, KeyboardOptions, ImeAction.

/// Swift's == calls "é" and "e" + a combining accent equal. An editor must not: the offsets differ.
extension String {
    package func sameCharacters(_ o: String) -> Bool { utf8.count == o.utf8.count && utf8.elementsEqual(o.utf8) }
}

/// Compose's TextFieldState: the text, selection and IME composition of an editable field, in snapshot state.
public final class TextFieldState {
    private let textState: MutableState<String>
    private let selectionState: MutableState<TextRange>
    private let compositionState: MutableState<TextRange?>
#if os(Android) || os(Linux)
    var restartInputPending = false
#endif
    /// Never changed once it is in here: an edit works on a copy.
    private let stylesState: MutableState<TextFieldTextStyles>
    public let undoState: UndoState

    public init(initialText: String = "", initialSelection: TextRange? = nil) {
        let len = initialText.utf16.count
        textState = mutableStateOf(initialText, policy: .init { $0.sameCharacters($1) })
        selectionState = mutableStateOf(initialSelection ?? TextRange(len))
        compositionState = mutableStateOf(nil)
        stylesState = mutableStateOf(TextFieldTextStyles(buffer: nil, length: len))
        undoState = UndoState()
        undoState.owner = self
    }

    private var isEditing = false
    /// The text and selection an input method began to compose in.
    private var composedFrom: (String, TextRange)?

    public var text: String { textState.value }
    public var selection: TextRange { selectionState.value }
    public var composition: TextRange? { compositionState.value }
    /// The styles added with `TextFieldBuffer.addStyle`.
    public var textStyles: TextFieldTextStyles { stylesState.value }
    var styleBuffer: TextFieldStyleBuffer? { stylesState.value.buffer }
    fileprivate func setStyles(_ buffer: TextFieldStyleBuffer?, _ length: Int) {
        buffer?.sealed = true     // the state's now: a `TrackedRange` kept from the edit writes no more
        let new = TextFieldTextStyles(buffer: buffer.flatMap { $0.isEmpty ? nil : $0 }, length: length)
        if stylesState.value != new { stylesState.value = new }
    }

    /// Compose's `edit { }`: changes are applied together, then the undo history records them.
    public func edit(_ block: (TextFieldBuffer) -> Void) {
        precondition(!isEditing, "TextFieldState does not support concurrent or nested editing.")
        isEditing = true
        defer { isEditing = false }
        let b = TextFieldBuffer(text: text, selection: selection, composition: composition)
        b.seedStyles(styleBuffer)
        let old = b.text, was = b.selection
        block(b)
        // The app's own text or selection ends what an input method was composing.
        if !b.text.sameCharacters(old) || b.selection != was { b.composition = nil }
        commit(b, undoable: true, transformation: nil)
    }

    public func setTextAndPlaceCursorAtEnd(_ text: String) { edit { $0.replace(0, $0.length, text); $0.placeCursorAtEnd() } }
    public func setTextAndSelectAll(_ text: String) { edit { $0.replace(0, $0.length, text); $0.selectAll() } }
    public func clearText() { edit { $0.replace(0, $0.length, ""); $0.placeCursorAtEnd() } }

    /// Applies a buffer (keyboard edits go through here with the field's InputTransformation).
    @discardableResult
    package func commit(_ b: TextFieldBuffer, undoable: Bool, transformation: InputTransformation?, merge: Bool = false) -> Bool {
#if os(Android) || os(Linux)
        // A keyboard here composes nearly every word, and as in Compose each step is an edit of its own (BasicTextField.android.swift).
        let before = (text, selection), composing = false
#else
        var before = (text, selection), b = b
        let composing = composition != nil
        if b.composition != nil {
            if !composing { composedFrom = before }
        } else if composing, let from = composedFrom {
            // An input method finished a word. For the undo history and the transformation it is one edit of the text it began in.
            composedFrom = nil
            if undoable, !from.0.sameCharacters(before.0) {
                let composed = b.textStyleBuffer ?? styleBuffer
                b = TextFieldBuffer(from: from.0, to: b.text, selection: b.selection); before = from
                // The styles moved with every step of the composing already.
                b.seedStyles(composed)
            }
        }
#endif
        // As in Compose, a move of the selection alone goes through the transformation too.
        if let t = transformation, !b.text.sameCharacters(before.0) || b.selection != before.1 {
            b.originalText = before.0; b.originalSelection = before.1
            t.transformInput(original: TextFieldCharSequence(text: before.0, selection: before.1, composition: composition), buffer: b)
            if b.reverted {
                if composing { restore(before.0, before.1) }
                return false
            }
        }
        let len = b.text.utf16.count
        let sel = TextRange(min(max(0, b.selection.start), len), min(max(0, b.selection.end), len))
        if undoable && !b.text.sameCharacters(before.0) {
            undoState.record(pre: TextFieldCharSequence(text: before.0, selection: before.1),
                             post: TextFieldCharSequence(text: b.text, selection: sel), changes: b.changes,
                             behavior: merge ? .MergeIfPossible : .NeverMerge)
        }
        // A buffer that did not start from the styles: they move as its edits say.
        var styles = b.textStyleBuffer
        if !b.hasStyles, let now = styleBuffer {
            let moved = now.copy()
            for e in b.edits { moved.replaceText(e.start, e.start + e.old, e.new) }
            for e in b.textStyleBuffer?.getAllStyles() ?? [] { moved.addStyle(e.item, Interval(e.start, e.end, e.startExpands, e.endExpands)) }
            styles = moved
        }
        _ = try? Snapshot.withMutableSnapshot {
            setStyles(styles, len)
            if !textState.value.sameCharacters(b.text) { textState.value = b.text }
            if selectionState.value != sel { selectionState.value = sel }
            let comp = b.composition.flatMap { $0.max <= len ? $0 : nil }
            if compositionState.value != comp { compositionState.value = comp }
        }
        return true
    }

    /// Undo while an input method composes takes back what it has composed so far.
    func cancelComposing() -> Bool {
        guard composition != nil, let from = composedFrom else { return false }
        restore(from.0, from.1)
        return true
    }

    /// One step of the history: `length` characters at `index` become `replacement`.
    func apply(_ index: Int, _ length: Int, _ replacement: String, _ sel: TextRange) {
        let ns = NSString(string: text), a = min(index, ns.length), n = min(length, ns.length - a)
        let new = ns.replacingCharacters(in: NSRange(location: a, length: n), with: replacement)
        restore(new, sel.coerceIn(0, new.utf16.count), replaced: (a, a + n, replacement.utf16.count))
    }

    /// The value-based field's text with its styles (`TextFieldValue.annotatedString`), on Android and Linux.
    var valueAnnotated: AnnotatedString?

    /// A value-based field's app gave another text than the field has.
    func replaceByApp(_ text: String, _ sel: TextRange) {
#if os(Android) || os(Linux)
        restartInputPending = true       // TextInputServiceAndroid.updateState restarts the keyboard for this
#endif
        restore(text, sel)
    }

    func restore(_ text: String, _ sel: TextRange, replaced: (Int, Int, Int)? = nil, composition: TextRange? = nil) {
        composedFrom = nil
        var styles = styleBuffer
        if let now = styles, !self.text.sameCharacters(text) {
            var r = replaced
            if r == nil { let b = TextFieldBuffer(text: self.text, selection: TextRange(0)); b.setTextIfChanged(text); r = b.edits.first.map { ($0.start, $0.start + $0.old, $0.new) } }
            if let r { let moved = now.copy(); moved.replaceText(r.0, r.1, r.2); styles = moved }
        }
        _ = try? Snapshot.withMutableSnapshot {
            setStyles(styles, text.utf16.count)
            textState.value = text
            selectionState.value = sel
            compositionState.value = composition
        }
    }
}

extension TextFieldState {
    /// What a field shows of the state's styles: `display` is the text after the offset map `d`; `styled` what the
    /// transformation styled itself. Nil when neither has any.
    func shownStyles(_ display: String, _ styled: AnnotatedString?, _ d: (Int) -> Int) -> AnnotatedString? {
        let styles = textStyles
        guard styles.buffer != nil else { return styled }
        let all = TextRange(0, styles.length)
        func move<T>(_ r: AnnotatedString.Range<T>) -> AnnotatedString.Range<T> { AnnotatedString.Range(r.item, start: d(r.start), end: d(r.end)) }
        return AnnotatedString(display, spanStyles: styles.getSpanStyles(all).map(move) + (styled?.spanStyles ?? []),
                               paragraphStyles: styles.getParagraphStyles(all).map(move) + (styled?.paragraphStyles ?? []))
    }
}

/// Compose's TextFieldCharSequence (read-only snapshot of text + selection).
public struct TextFieldCharSequence: Equatable, CustomStringConvertible {
    public let text: String
    public let selection: TextRange
    /// What an input method is composing.
    public let composition: TextRange?
    init(text: String, selection: TextRange, composition: TextRange? = nil) {
        let n = text.utf16.count
        self.text = text; self.selection = selection.coerceIn(0, n); self.composition = composition?.coerceIn(0, n)
    }
    public var length: Int { text.utf16.count }
    public var description: String { text }
}

/// Compose's TextFieldBuffer. Offsets are UTF-16.
public final class TextFieldBuffer {
    public private(set) var text: String
    public var selection: TextRange {
        didSet {
#if os(Android) || os(Linux)
            // requireValidRange
            precondition(selection.min >= 0 && selection.max <= length, "Expected \(selection) to be in TextRange(0, \(length))")
#endif
        }
    }
    var composition: TextRange?
    fileprivate(set) var reverted = false
    private var changeTracker = ChangeTracker()
    /// What this edit changed.
    public var changes: ChangeList { changeTracker }
    /// Every replace in order: (start, replaced length, inserted length) in the buffer as it was then.
    private(set) var edits: [(start: Int, old: Int, new: Int)] = []

    package init(text: String, selection: TextRange, composition: TextRange? = nil) {
        self.text = text; self.selection = selection; self.composition = composition
        originalText = text; originalSelection = selection
    }
    /// The styles, when the edit has any; `hasStyles` when they started as the state's.
    private(set) var textStyleBuffer: TextFieldStyleBuffer?
    private(set) var hasStyles = false
    private var originalStyles: TextFieldStyleBuffer?
    func seedStyles(_ styles: TextFieldStyleBuffer?) {
        textStyleBuffer = styles?.copy(); originalStyles = styles; hasStyles = true
    }

    /// What it was before the edit.
    public fileprivate(set) var originalText: String
    public fileprivate(set) var originalSelection: TextRange

#if canImport(UIKit)
    /// `old` with the one replacement that makes it `new`.
    convenience init(from old: String, to new: String, selection: TextRange) {
        self.init(text: old, selection: selection)
        let a = Array(old.utf16), b = Array(new.utf16)
        var start = 0, end = 0
        while start < min(a.count, b.count), a[start] == b[start] { start += 1 }
        while end < min(a.count, b.count) - start, a[a.count - 1 - end] == b[b.count - 1 - end] { end += 1 }
        // Never through the middle of a character.
        let o = old as NSString, n = new as NSString
        if start < a.count { start = min(start, o.rangeOfComposedCharacterSequence(at: start).location) }
        if start < b.count { start = min(start, n.rangeOfComposedCharacterSequence(at: start).location) }
        if end > 0 {
            let i = o.rangeOfComposedCharacterSequence(at: a.count - end), j = n.rangeOfComposedCharacterSequence(at: b.count - end)
            if i.location < a.count - end || j.location < b.count - end { end = min(a.count - NSMaxRange(i), b.count - NSMaxRange(j)) }
        }
        replace(start, a.count - end, n.substring(with: NSRange(location: start, length: b.count - end - start)))
        self.selection = selection
    }
#endif

    public var length: Int { text.utf16.count }
    public var hasSelection: Bool { !selection.collapsed }
    public func asCharSequence() -> String { text }
    public func charAt(_ i: Int) -> Character {
        Character(UnicodeScalar(NSString(string: text).character(at: i)) ?? "\u{FFFD}")      // half a pair is not whitespace
    }

    public func replace(_ start: Int, _ end: Int, _ replacement: String) {
#if os(Android) || os(Linux)
        precondition(start <= end, "Expected start=\(start) <= end=\(end)")
#endif
        let ns = NSString(string: text)
        let a = min(max(0, min(start, end)), ns.length), b = min(max(0, max(start, end)), ns.length)
        text = ns.replacingCharacters(in: NSRange(location: a, length: b - a), with: replacement)
        selection = adjustTextRange(selection, a, b, replacement.utf16.count)
        composition = nil
        reverted = false
        textStyleBuffer?.replaceText(a, b, replacement.utf16.count)
        changeTracker.trackChange(a, b, replacement.utf16.count)
        edits.append((a, b - a, replacement.utf16.count))
    }
    public func append(_ s: String) { replace(length, length, s) }
    public func insert(_ index: Int, _ s: String) { replace(index, index, s) }
    public func delete(_ start: Int, _ end: Int) { replace(start, end, "") }
    public func placeCursorAtEnd() { selection = TextRange(length) }
    public func placeCursorBeforeCharAt(_ i: Int) {
        requireValidIndex(i, from: 0, below: length + 1)
        selection = TextRange(i)
    }
    public func placeCursorAfterCharAt(_ i: Int) {
        requireValidIndex(i, from: -1, below: length)
        selection = TextRange(min(length, i + 1))
    }
    private func requireValidIndex(_ i: Int, from: Int, below: Int) {
#if os(Android) || os(Linux)
        precondition(i >= from && i < below, "Expected \(i) to be in [\(from), \(below))")
#endif
    }
    public func selectAll() { selection = TextRange(0, length) }
    /// Compose's `revertAllChanges()`: rejects the edit.
    public func revertAllChanges() {
        replace(0, length, originalText)
        textStyleBuffer = originalStyles?.copy()
        selection = originalSelection
        changeTracker.clearChanges()
        reverted = true
    }
    // MARK: Styles

    /// Styles `start..<end`; text typed at its end takes the style too. In an OutputTransformation it styles what is shown.
    public func addStyle(_ spanStyle: SpanStyle, _ start: Int, _ end: Int) { _ = addStyle(spanStyle, range: TextRange(start, end), expandPolicy: .AtEnd) }
    public func addStyle(_ paragraphStyle: ParagraphStyle, _ start: Int, _ end: Int) { _ = addStyle(paragraphStyle, range: TextRange(start, end), expandPolicy: .AtEnd) }
    @discardableResult
    public func addStyle(_ spanStyle: SpanStyle, range: TextRange, expandPolicy: ExpandPolicy) -> TrackedRange<SpanStyle> { add(spanStyle, range, expandPolicy) }
    @discardableResult
    public func addStyle(_ paragraphStyle: ParagraphStyle, range: TextRange, expandPolicy: ExpandPolicy) -> TrackedRange<ParagraphStyle> { add(paragraphStyle, range, expandPolicy) }
    private func add<T: Hashable>(_ style: T, _ range: TextRange, _ policy: ExpandPolicy) -> TrackedRange<T> {
        precondition(range.start >= 0 && range.start <= range.end && range.end <= length, "Expected \(range) to be a range of the text, not reversed.")
        // addAnnotationToBuffer: a new style is a change of its range.
        changeTracker.trackChange(range.start, range.end, range.end - range.start)
        let styles = ownStyles()
        return TrackedRange(styles, styles.addStyle(AnyHashable(style), Interval(range.start, range.end, policy.startExpands, policy.endExpands)))
    }
    private func ownStyles() -> TextFieldStyleBuffer {
        if let textStyleBuffer { return textStyleBuffer }
        let s = TextFieldStyleBuffer(); textStyleBuffer = s; return s
    }
    public func getSpanStyles(_ range: TextRange) -> [TrackedRange<SpanStyle>] { tracked(range) }
    public func getParagraphStyles(_ range: TextRange) -> [TrackedRange<ParagraphStyle>] { tracked(range) }
    private func tracked<T: Hashable>(_ range: TextRange) -> [TrackedRange<T>] {
        guard let s = textStyleBuffer else { return [] }
        return s.getStyles(min(max(0, range.min), length), min(max(0, range.max), length)).filter { $0.item.base is T }.map { TrackedRange(s, $0.handle) }
    }
    @discardableResult
    public func removeStyle<T>(_ trackedRange: TrackedRange<T>) -> Bool {
        trackedRange.buffer === textStyleBuffer && trackedRange.buffer.removeStyle(trackedRange.handle)
    }

    /// The text with its styles, for showing.
    var styledText: AnnotatedString? {
        guard let s = textStyleBuffer, !s.isEmpty else { return nil }
        let styles = TextFieldTextStyles(buffer: s, length: length), all = TextRange(0, length)
        return AnnotatedString(text, spanStyles: styles.getSpanStyles(all), paragraphStyles: styles.getParagraphStyles(all))
    }

    /// Replaces only what differs, so that the cursor stays where it is.
    func setTextIfChanged(_ new: String) {
        let a = Array(text.utf16), b = Array(new.utf16)
        var start = 0, aEnd = a.count, bEnd = b.count
        while start < aEnd, start < bEnd, a[start] == b[start] { start += 1 }
        while aEnd > start, bEnd > start, a[aEnd - 1] == b[bEnd - 1] { aEnd -= 1; bEnd -= 1 }
        if start >= aEnd, start >= bEnd { return }
        // Never between the halves of a character.
        func splits(_ u: [UInt16], _ i: Int) -> Bool { i > 0 && i < u.count && u[i] & 0xFC00 == 0xDC00 }
        if splits(a, start) || splits(b, start) { start -= 1 }
        if splits(a, aEnd) || splits(b, bEnd) { aEnd += 1; bEnd += 1 }
        replace(start, aEnd, String(decoding: b[start..<bEnd], as: UTF16.self))
    }
}

/// Where a range is after `start..<end` was replaced by `length` characters (TextFieldBuffer.kt).
func adjustTextRange(_ range: TextRange, _ start: Int, _ end: Int, _ length: Int) -> TextRange {
    var a = range.min, b = range.max
    let diff = length - (end - start)
    if b < start { return range }
    if a <= start, end <= b {
        if a == b { a += diff }
        b += diff
    } else if a > start, b < end {
        a = start + length; b = a
    } else if a >= end {
        a += diff; b += diff
    } else if start < a {
        a = start + length; b += diff
    } else {
        b = start
    }
    return TextRange(a, b)
}

/// Compose's UndoState (TextFieldState.undoState).
public final class UndoState {
    weak var owner: TextFieldState?
    var textUndoManager = TextUndoManager()
    /// Set by the value-based BasicTextField on Android and Linux, which keeps Compose's UndoManager instead.
    var legacy: LegacyUndoManager?
    private let version = mutableStateOf(0)
    private func changed() { version.value = version.untrackedValue &+ 1 }

    public var canUndo: Bool { _ = version.value; return legacy?.canUndo ?? textUndoManager.canUndo || owner?.composition != nil }
    public var canRedo: Bool { _ = version.value; return legacy?.canRedo ?? textUndoManager.canRedo }

    func record(pre: TextFieldCharSequence, post: TextFieldCharSequence, changes: ChangeList, behavior: TextFieldEditUndoBehavior) {
        // UndoManager snapshots values as they are composed; a paste or a cut is one of its own.
        if let legacy {
            if behavior != .MergeIfPossible { legacy.forceNextSnapshot() }
            changed()
            return
        }
        switch behavior {
        case .ClearHistory: textUndoManager.clearHistory()
        case .MergeIfPossible, .NeverMerge:
            textUndoManager.recordChanges(pre: pre, post: post, changes: changes, allowMerge: behavior == .MergeIfPossible)
        }
        changed()
    }

    public func undo() {
        if owner?.cancelComposing() == true { return }
        if let legacy, let owner {
            legacy.makeSnapshot(TextFieldValue(annotatedString: owner.valueAnnotated.flatMap { $0.text.sameCharacters(owner.text) ? $0 : nil } ?? AnnotatedString(owner.text),
                                               selection: owner.selection))
            if let value = legacy.undo() { owner.valueAnnotated = value.annotatedString; owner.restore(value.text, value.selection) }
            changed()
            return
        }
        guard let op = textUndoManager.undo() else { return }
        owner?.apply(op.index, op.postText.utf16.count, op.preText, op.preSelection)
        changed()
    }
    public func redo() {
        if let legacy, let owner {
            if let value = legacy.redo() { owner.valueAnnotated = value.annotatedString; owner.restore(value.text, value.selection) }
            changed()
            return
        }
        guard let op = textUndoManager.redo() else { return }
        owner?.apply(op.index, op.preText.utf16.count, op.postText, op.postSelection)
        changed()
    }
    public func clearHistory() { textUndoManager.clearHistory(); changed() }
}

/// Compose's `rememberTextFieldState(initialText, initialSelection)` (saveable, as TextFieldState.Saver:
/// text and selection are read when the registry saves, so edits that recompose only the field are kept).
public func rememberTextFieldState(_ initialText: String = "", initialSelection: TextRange? = nil,
                                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> TextFieldState {
    rememberSaveable(file: file, line: line, column: column) {
        TextFieldState(initialText: initialText, initialSelection: initialSelection)
    }
}

/// TextFieldState.Saver: [text, selectionStart, selectionEnd, history, styles] (property-list values, so process restoration works).
extension TextFieldState: RestorableValue {
    public var savedValue: Any { [text, selection.start, selection.end, undoState.textUndoManager.saved, styleBuffer?.saved ?? []] as [Any] }
    public func restore(from saved: Any) {
        guard let a = saved as? [Any], let t = a.first as? String else { return }
        let len = t.utf16.count
        let start = (a.count > 1 ? a[1] as? Int : nil).map { min(max(0, $0), len) } ?? len
        let end = (a.count > 2 ? a[2] as? Int : nil).map { min(max(0, $0), len) } ?? start
        if a.count > 3, let history = TextUndoManager(saved: a[3]) { undoState.textUndoManager = history }
        textState.value = t
        selectionState.value = TextRange(start, end)
        compositionState.value = nil
        if a.count > 4, let styles = a[4] as? [Any], !styles.isEmpty { setStyles(TextFieldStyleBuffer(saved: styles), len) }
    }
}

// MARK: - Transformations

/// Compose's InputTransformation: filters or changes user edits before they reach the state.
public protocol InputTransformation {
    func transformInput(original: TextFieldCharSequence, buffer: TextFieldBuffer)
    /// What the transformation tells accessibility services about the field, such as its maximum length.
    func applySemantics(_ semantics: SemanticsPropertyReceiver)
    var keyboardOptions: KeyboardOptions? { get }
}
public extension InputTransformation {
    var keyboardOptions: KeyboardOptions? { nil }
    func applySemantics(_ semantics: SemanticsPropertyReceiver) {}
    func then(_ next: InputTransformation) -> InputTransformation { ChainedInputTransformation(first: self, second: next) }
    func maxLength(_ n: Int) -> InputTransformation { then(MaxLengthTransformation(maxLength: n)) }
    /// An edit that would make the text longer than `n` is refused.
    func maxLengthReject(_ n: Int) -> InputTransformation { then(MaxLengthTransformation(maxLength: n)) }
    /// What doesn't fit in `n` is cut off what was typed or pasted.
    func maxLengthTrim(_ n: Int) -> InputTransformation { then(MaxLengthTrimTransformation(maxLength: n)) }
    func allCaps() -> InputTransformation { then(AllCapsTransformation()) }
}
struct ChainedInputTransformation: InputTransformation {
    let first: InputTransformation, second: InputTransformation
    func transformInput(original: TextFieldCharSequence, buffer: TextFieldBuffer) {
        first.transformInput(original: original, buffer: buffer)
        second.transformInput(original: original, buffer: buffer)
    }
    // What the later one leaves unsaid comes from the earlier one (Compose's FilterChain).
    var keyboardOptions: KeyboardOptions? { second.keyboardOptions.map { (first.keyboardOptions ?? .Default).merge($0) } ?? first.keyboardOptions }
    func applySemantics(_ semantics: SemanticsPropertyReceiver) { first.applySemantics(semantics); second.applySemantics(semantics) }
}
struct MaxLengthTransformation: InputTransformation {
    let maxLength: Int
    func transformInput(original: TextFieldCharSequence, buffer: TextFieldBuffer) {
        if buffer.length > maxLength { buffer.revertAllChanges() }
    }
    func applySemantics(_ semantics: SemanticsPropertyReceiver) { semantics.maxTextLength = maxLength }
}
struct MaxLengthTrimTransformation: InputTransformation {
    let maxLength: Int
    func transformInput(original: TextFieldCharSequence, buffer: TextFieldBuffer) {
        var excess = buffer.length - maxLength
        if excess <= 0 { return }
        var ranges: [TextRange] = []
        buffer.changes.forEachChangeReversed { r, _ in ranges.append(r) }
        for r in ranges {
            let n = min(excess, r.length)
            if n > 0 { buffer.delete(r.max - n, r.max); excess -= n }
        }
        if buffer.length > maxLength { buffer.delete(maxLength, buffer.length) }
    }
    func applySemantics(_ semantics: SemanticsPropertyReceiver) { semantics.maxTextLength = maxLength }
}
struct AllCapsTransformation: InputTransformation {
    func transformInput(original: TextFieldCharSequence, buffer: TextFieldBuffer) {
        if buffer.text.sameCharacters(buffer.originalText) { return }      // only the selection moved
        // Compose's: only what changed, so the styles and the undo steps around it stay.
        var ranges: [TextRange] = []
        buffer.changes.forEachChange { r, _ in if !r.collapsed { ranges.append(r) } }
        let selection = buffer.selection, length = buffer.length
        for r in ranges.reversed() {
            let old = String(decoding: Array(buffer.text.utf16)[r.min..<r.max], as: UTF16.self), up = old.uppercased()
            if !up.sameCharacters(old) { buffer.replace(r.min, r.max, up) }
        }
        if buffer.length == length { buffer.selection = selection }      // else it has moved along with what grew
    }
    var keyboardOptions: KeyboardOptions? { KeyboardOptions(capitalization: .characters) }
}
/// `InputTransformation.byValue { current, proposed -> String }`.
public struct ByValueTransformation: InputTransformation {
    let transform: (String, String) -> String
    public init(_ transform: @escaping (_ current: String, _ proposed: String) -> String) { self.transform = transform }
    public func transformInput(original: TextFieldCharSequence, buffer: TextFieldBuffer) {
        let out = transform(original.text, buffer.text)
        if out.sameCharacters(buffer.text) { return }
        if out.sameCharacters(original.text) { buffer.revertAllChanges() } else { buffer.setTextIfChanged(out) }
    }
}
public enum InputTransformations {
    public static func maxLength(_ n: Int) -> InputTransformation { MaxLengthTransformation(maxLength: n) }
    public static func maxLengthReject(_ n: Int) -> InputTransformation { MaxLengthTransformation(maxLength: n) }
    public static func maxLengthTrim(_ n: Int) -> InputTransformation { MaxLengthTrimTransformation(maxLength: n) }
    public static func allCaps() -> InputTransformation { AllCapsTransformation() }
    public static func byValue(_ f: @escaping (String, String) -> String) -> InputTransformation { ByValueTransformation(f) }
}

/// Offsets between the state text and an OutputTransformation's display text (Compose's
/// OffsetMappingCalculator): a source offset at an insertion point maps after the inserted text, and a
/// display offset inside inserted text maps back to the insertion point.
public struct OffsetMap {
    var edits: [(start: Int, old: Int, new: Int)] = []
    /// A VisualTransformation's own answers.
    var mapping: OffsetMapping? = nil
    public func toDisplay(_ offset: Int) -> Int {
        if let mapping { return mapping.originalToTransformed(offset) }
        var o = offset
        for e in edits {
            if o >= e.start + e.old { o += e.new - e.old }
            else if o > e.start || (o == e.start && e.old == 0) { o = e.start + e.new }
        }
        return o
    }
    /// Where an offset is shown: both ends of the wedge where the offset is where text was put in, or in replaced text
    /// (Compose's OffsetMappingCalculator.mapFromSource).
    func toDisplayRange(_ offset: Int) -> TextRange {
        if let mapping { return TextRange(mapping.originalToTransformed(offset)) }
        var low = offset, high = offset
        for e in edits {
            if !(low <= e.start) { low = low >= e.start + e.old ? low + e.new - e.old : e.start }
            if high >= e.start + e.old { high += e.new - e.old } else if high > e.start { high = e.start + e.new }
        }
        return TextRange(low, high)
    }
    /// The source offsets behind a shown one: all of what was replaced, for an offset inside its replacement (mapFromDest).
    func toSourceRange(_ offset: Int) -> TextRange {
        if let mapping { return TextRange(mapping.transformedToOriginal(offset)) }
        var low = offset, high = offset
        for e in edits.reversed() {
            if low > e.start { low = low >= e.start + e.new ? low - (e.new - e.old) : e.start }
            if high >= e.start + e.new && high > e.start { high -= e.new - e.old } else if high > e.start { high = e.start + e.old }
        }
        return TextRange(low, high)
    }
    /// The cursor move to `proposed` from `cursor` (both shown offsets), with the side of a wedge it then stands on
    /// (Compose's calculateNextCursorPositionAndWedgeAffinity). `end` true: after the added text.
    func nextCursor(_ proposed: Int, from cursor: Int) -> (cursor: Int, end: Bool?) {
        let forward = proposed > cursor, source = toSourceRange(proposed)
        let a = toDisplayRange(source.min), b = toDisplayRange(source.max)
        let shown = TextRange(min(a.min, b.min), max(a.max, b.max))
        if shown.collapsed { return source.collapsed ? (proposed, !forward) : (proposed, nil) }
        if !source.collapsed { return forward ? (shown.max, false) : (shown.min, true) }
        if forward { return proposed == shown.min ? (proposed, false) : (shown.max, true) }
        return proposed == shown.max ? (proposed, true) : (shown.min, false)
    }
    public func toSource(_ offset: Int) -> Int {
        if let mapping { return mapping.transformedToOriginal(offset) }
        var o = offset
        for e in edits.reversed() {
            if o >= e.start + e.new { o -= e.new - e.old }
            else if o > e.start { o = e.start + min(o - e.start, e.old) }
        }
        return o
    }
}

/// Compose's OutputTransformation: changes what is displayed (not the state); cursor and selection map
/// through `OffsetMap`.
public protocol OutputTransformation {
    func transformOutput(_ buffer: TextFieldBuffer)
}

/// Compose's (legacy) VisualTransformation, e.g. PasswordVisualTransformation.
public protocol VisualTransformation { func filter(_ text: AnnotatedString) -> TransformedText }
public extension VisualTransformation { static var None: VisualTransformation { NoneVisualTransformation() } }

/// Where each character of the text is in what is shown, and back (androidx.compose.ui.text.input.OffsetMapping).
public protocol OffsetMapping {
    func originalToTransformed(_ offset: Int) -> Int
    func transformedToOriginal(_ offset: Int) -> Int
}
public struct IdentityOffsetMapping: OffsetMapping {
    public init() {}
    public func originalToTransformed(_ offset: Int) -> Int { offset }
    public func transformedToOriginal(_ offset: Int) -> Int { offset }
}
public extension OffsetMapping where Self == IdentityOffsetMapping {
    static var Identity: IdentityOffsetMapping { IdentityOffsetMapping() }
    static var identity: IdentityOffsetMapping { IdentityOffsetMapping() }
}
/// What a VisualTransformation shows (androidx.compose.ui.text.input.TransformedText).
public struct TransformedText {
    public let text: AnnotatedString, offsetMapping: OffsetMapping
    public init(_ text: AnnotatedString, _ offsetMapping: OffsetMapping) { self.text = text; self.offsetMapping = offsetMapping }
}
/// A VisualTransformation where the fields take an OutputTransformation.
package struct VisualOutput: OutputTransformation {
    let visual: VisualTransformation
    /// The value's text with its styles (`TextFieldValue.annotatedString`), while the field still holds it.
    let source: AnnotatedString?
    package init?(_ v: VisualTransformation?, styled: AnnotatedString? = nil) {
        if v is PasswordVisualTransformation { return nil }
        let styled = styled.flatMap { $0.spanStyles.isEmpty && $0.paragraphStyles.isEmpty ? nil : $0 }
        if v == nil || v is NoneVisualTransformation, styled == nil { return nil }
        visual = v ?? NoneVisualTransformation(); source = styled
    }
    private func input(_ text: String) -> AnnotatedString {
        if let source, source.text.sameCharacters(text) { return source }
        return AnnotatedString(text)
    }
    package func transformOutput(_ buffer: TextFieldBuffer) { buffer.replace(0, buffer.length, visual.filter(input(buffer.text)).text.text) }
    package func shown(_ text: String) -> (AnnotatedString, OffsetMap) {
        let r = visual.filterWithValidation(input(text))
        return (r.text, OffsetMap(mapping: r.offsetMapping))
    }
}
public struct PasswordVisualTransformation: VisualTransformation {
    public let mask: Character
    public init(mask: Character = "\u{2022}") { self.mask = mask }
    public func filter(_ text: AnnotatedString) -> TransformedText {
        TransformedText(AnnotatedString(String(repeating: mask, count: text.length)), .identity)
    }
}
public struct NoneVisualTransformation: VisualTransformation {
    public init() {}
    public func filter(_ text: AnnotatedString) -> TransformedText { TransformedText(text, .identity) }
}

// MARK: - Options

/// Compose's TextFieldLineLimits.
public enum TextFieldLineLimits: Equatable {
    case singleLine
    case multiLine(minHeightInLines: Int = 1, maxHeightInLines: Int = .max)
    public static let SingleLine = TextFieldLineLimits.singleLine
    public static let Default = TextFieldLineLimits.multiLine()
    public static func MultiLine(minHeightInLines: Int = 1, maxHeightInLines: Int = .max) -> TextFieldLineLimits {
        precondition(minHeightInLines >= 1 && minHeightInLines <= maxHeightInLines,
                     "Expected 1 <= minHeightInLines <= maxHeightInLines, were \(minHeightInLines), \(maxHeightInLines)")
        return .multiLine(minHeightInLines: minHeightInLines, maxHeightInLines: maxHeightInLines)
    }
}

/// Compose's ImeAction → `returnKeyType`.
public enum ImeAction: Hashable {
    case `default`, none, go, search, send, previous, next, done, unspecified
    public static let Default = ImeAction.default, None = ImeAction.none, Go = ImeAction.go, Search = ImeAction.search
    public static let Send = ImeAction.send, Previous = ImeAction.previous, Next = ImeAction.next, Done = ImeAction.done
    package var returnKey: UIReturnKeyType {
        switch self {
        case .go: return .go
        case .search: return .search
        case .send: return .send
        case .next, .previous: return .next
        case .done: return .done
        default: return .default
        }
    }
}

/// Compose's KeyboardType → `UIKeyboardType`.
public enum KeyboardType: Hashable {
    case text, ascii, number, phone, uri, email, password, numberPassword, decimal, unspecified
    case passwordVisible, postalAddress, personName, emailSubject, shortMessage, longMessage, filter, phonetic, dateTime, date, time,
         numberSigned, decimalSigned, decimalPassword, numberPasswordSigned, decimalPasswordSigned
    public static let Unspecified = KeyboardType.unspecified, PasswordVisible = KeyboardType.passwordVisible
    public static let PostalAddress = KeyboardType.postalAddress, PersonName = KeyboardType.personName
    public static let EmailSubject = KeyboardType.emailSubject, ShortMessage = KeyboardType.shortMessage
    public static let LongMessage = KeyboardType.longMessage, Filter = KeyboardType.filter, Phonetic = KeyboardType.phonetic
    public static let DateTime = KeyboardType.dateTime, Date = KeyboardType.date, Time = KeyboardType.time
    public static let NumberSigned = KeyboardType.numberSigned, DecimalSigned = KeyboardType.decimalSigned
    public static let DecimalPassword = KeyboardType.decimalPassword, NumberPasswordSigned = KeyboardType.numberPasswordSigned
    public static let DecimalPasswordSigned = KeyboardType.decimalPasswordSigned
    public static let Text = KeyboardType.text, Ascii = KeyboardType.ascii, Number = KeyboardType.number
    public static let Phone = KeyboardType.phone, Uri = KeyboardType.uri, Email = KeyboardType.email
    public static let Password = KeyboardType.password, NumberPassword = KeyboardType.numberPassword
    public static let Decimal = KeyboardType.decimal
    package var ui: UIKeyboardType {
        switch self {
        case .ascii: return .asciiCapable
        case .number, .numberPassword: return .numberPad
        case .phone: return .phonePad
        case .uri: return .URL
        case .email: return .emailAddress
        case .decimal, .decimalPassword: return .decimalPad
        // The only keyboard with digits that also has a sign and date and time separators.
        case .dateTime, .date, .time, .numberSigned, .decimalSigned, .numberPasswordSigned, .decimalPasswordSigned:
            return .numbersAndPunctuation
        default: return .default
        }
    }
}

/// Compose's KeyboardCapitalization.
public enum KeyboardCapitalization: Hashable {
    case none, characters, words, sentences, unspecified
    public static let None = KeyboardCapitalization.none, Characters = KeyboardCapitalization.characters
    public static let Words = KeyboardCapitalization.words, Sentences = KeyboardCapitalization.sentences
    package var ui: UITextAutocapitalizationType {
        switch self { case .none: return .none; case .characters: return .allCharacters; case .words: return .words
        default: return .sentences }
    }
}

/// Compose's KeyboardOptions plus the iOS-only `textContentType` (autofill, one-time codes) and `showsSuggestions`.
public struct KeyboardOptions: Hashable {
    public var capitalization: KeyboardCapitalization
    public var autoCorrectEnabled: Bool?
    public var keyboardType: KeyboardType
    public var imeAction: ImeAction
    public var showKeyboardOnFocus: Bool?
    public var textContentType: UITextContentType?
    /// The words offered above the keyboard and the gray completion in the text. nil follows autocorrection. `true` with autocorrection
    /// off offers words but never changes what was typed, as Apple's search fields do. Secure fields never have them.
    public var showsSuggestions: Bool?
    /// The languages the field expects: it opens the first of the user's keyboards for one of them. The user can still change it.
    public var hintLocales: LocaleList?
    /// Compose's `platformImeOptions`: on an iPad, what the field puts into the shortcuts bar over the keyboard.
    public var platformImeOptions: PlatformImeOptions?
    public init(capitalization: KeyboardCapitalization = .unspecified, autoCorrectEnabled: Bool? = nil,
                keyboardType: KeyboardType = .unspecified, imeAction: ImeAction = .unspecified,
                showKeyboardOnFocus: Bool? = nil, textContentType: UITextContentType? = nil, showsSuggestions: Bool? = nil,
                hintLocales: LocaleList? = nil, platformImeOptions: PlatformImeOptions? = nil) {
        self.capitalization = capitalization; self.autoCorrectEnabled = autoCorrectEnabled
        self.keyboardType = keyboardType; self.imeAction = imeAction; self.showKeyboardOnFocus = showKeyboardOnFocus
        self.textContentType = textContentType; self.showsSuggestions = showsSuggestions; self.hintLocales = hintLocales
        self.platformImeOptions = platformImeOptions
    }
    public static let Default = KeyboardOptions()
    /// Kotlin's data-class copy. nil keeps the value (set an optional one to nil through its property).
    public func copy(capitalization: KeyboardCapitalization? = nil, autoCorrectEnabled: Bool? = nil, keyboardType: KeyboardType? = nil,
                     imeAction: ImeAction? = nil, showKeyboardOnFocus: Bool? = nil, hintLocales: LocaleList? = nil,
                     platformImeOptions: PlatformImeOptions? = nil) -> KeyboardOptions {
        var s = self
        if let v = capitalization { s.capitalization = v }
        if let v = autoCorrectEnabled { s.autoCorrectEnabled = v }
        if let v = keyboardType { s.keyboardType = v }
        if let v = imeAction { s.imeAction = v }
        if let v = showKeyboardOnFocus { s.showKeyboardOnFocus = v }
        if let v = hintLocales { s.hintLocales = v }
        if let v = platformImeOptions { s.platformImeOptions = v }
        return s
    }
    public func merge(_ o: KeyboardOptions?) -> KeyboardOptions {
        guard let o else { return self }
        var s = self
        if o.capitalization != .unspecified { s.capitalization = o.capitalization }
        if let v = o.autoCorrectEnabled { s.autoCorrectEnabled = v }
        if o.keyboardType != .unspecified { s.keyboardType = o.keyboardType }
        if o.imeAction != .unspecified { s.imeAction = o.imeAction }
        if let v = o.showKeyboardOnFocus { s.showKeyboardOnFocus = v }
        if let v = o.textContentType { s.textContentType = v }
        if let v = o.showsSuggestions { s.showsSuggestions = v }
        if let v = o.hintLocales { s.hintLocales = v }
        if let v = o.platformImeOptions { s.platformImeOptions = v }
        return s
    }
}

#if canImport(UIKit)
/// `UITextInputAssistantItem`'s button groups: at the leading and trailing end of the system's shortcuts bar.
public struct PlatformImeOptions: Hashable {
    public var leading: [KeyboardToolbarItem], trailing: [KeyboardToolbarItem]
    public init(leading: [KeyboardToolbarItem] = [], trailing: [KeyboardToolbarItem] = []) { self.leading = leading; self.trailing = trailing }
    // Equal when they look the same: the actions can't be compared.
    private var looks: [[String]] { [leading, trailing].map { $0.map { "\($0.title ?? "")|\($0.systemImage ?? "")|\($0.enabled)" } } }
    public static func == (a: Self, b: Self) -> Bool { a.looks == b.looks }
    public func hash(into h: inout Hasher) { h.combine(looks) }
}
#else
/// Compose's `PlatformImeOptions` on Android: `EditorInfo.privateImeOptions`, for one particular keyboard.
public struct PlatformImeOptions: Hashable {
    public var privateImeOptions: String?
    public init(privateImeOptions: String? = nil) { self.privateImeOptions = privateImeOptions }
}
#endif

/// Compose's KeyboardActionHandler (`onKeyboardAction`): call `performDefaultAction()` for the default
/// (Next/Previous move focus, Done hides the keyboard).
public typealias KeyboardActionHandler = (_ performDefaultAction: () -> Void) -> Void

/// Compose's TextFieldValue (legacy value-based fields).
public struct TextFieldValue: Hashable {
    /// The text with its styles, which a field draws until the text is edited.
    public var annotatedString: AnnotatedString
    public var text: String {
        get { annotatedString.text }
        set { if !annotatedString.text.sameCharacters(newValue) { annotatedString = AnnotatedString(newValue) } }
    }
    public var selection: TextRange
    public var composition: TextRange?
    public init(text: String = "", selection: TextRange? = nil, composition: TextRange? = nil) {
        self.init(annotatedString: AnnotatedString(text), selection: selection, composition: composition)
    }
    public init(annotatedString: AnnotatedString, selection: TextRange? = nil, composition: TextRange? = nil) {
        // As Compose: the cursor starts at 0, and what reaches past the text is pulled into it.
        let length = annotatedString.length
        self.annotatedString = annotatedString
        self.selection = (selection ?? .Zero).coerceIn(0, length); self.composition = composition?.coerceIn(0, length)
    }
    public func copy(text: String? = nil, selection: TextRange? = nil, composition: TextRange?? = nil) -> TextFieldValue {
        TextFieldValue(annotatedString: text.map { AnnotatedString($0) } ?? annotatedString, selection: selection ?? self.selection,
                       composition: composition ?? self.composition)
    }
    public func copy(annotatedString: AnnotatedString, selection: TextRange? = nil, composition: TextRange?? = nil) -> TextFieldValue {
        TextFieldValue(annotatedString: annotatedString, selection: selection ?? self.selection, composition: composition ?? self.composition)
    }
    /// At most `maxChars` UTF-16 units before the selection.
    public func getTextBeforeSelection(_ maxChars: Int) -> AnnotatedString { piece(selection.min - maxChars, selection.min) }
    public func getTextAfterSelection(_ maxChars: Int) -> AnnotatedString { piece(selection.max, selection.max + min(maxChars, text.utf16.count)) }
    public func getSelectedText() -> AnnotatedString { piece(selection.min, selection.max) }
    private func piece(_ start: Int, _ end: Int) -> AnnotatedString {
        let a = max(0, min(start, annotatedString.length))
        return annotatedString.subSequence(a, max(a, min(end, annotatedString.length)))
    }
}

/// Compose's TextObfuscationMode for BasicSecureTextField.
public enum TextObfuscationMode: Hashable {
    case revealLastTyped, hidden, visible
    #if os(Android) || os(Linux)
    /// Follows "Show passwords" in Android's settings.
    case system
    public static let System = TextObfuscationMode.system, Default = TextObfuscationMode.system
    #else
    public static let Default = TextObfuscationMode.revealLastTyped
    #endif
    public static let RevealLastTyped = TextObfuscationMode.revealLastTyped
    public static let Hidden = TextObfuscationMode.hidden, Visible = TextObfuscationMode.visible
}
#endif
