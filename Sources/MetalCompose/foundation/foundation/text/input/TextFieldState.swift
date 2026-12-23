/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import ComposeFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// androidx.compose.foundation.text.input: TextFieldState, TextFieldBuffer, UndoState,
// InputTransformation / OutputTransformation, TextFieldLineLimits, KeyboardOptions, ImeAction.

/// Swift's == calls "é" and "e" + a combining accent equal. An editor must not: the offsets differ.
extension String {
    func sameCharacters(_ o: String) -> Bool { utf8.count == o.utf8.count && utf8.elementsEqual(o.utf8) }
}

/// Compose's TextFieldState: the text, selection and IME composition of an editable field, in snapshot state.
public final class TextFieldState {
    private let textState: MutableState<String>
    private let selectionState: MutableState<TextRange>
    private let compositionState: MutableState<TextRange?>
    public let undoState: UndoState

    public init(initialText: String = "", initialSelection: TextRange? = nil) {
        let len = initialText.utf16.count
        textState = mutableStateOf(initialText, policy: .init { $0.sameCharacters($1) })
        selectionState = mutableStateOf(initialSelection ?? TextRange(len))
        compositionState = mutableStateOf(nil)
        undoState = UndoState()
        undoState.owner = self
    }

    public var text: String { textState.value }
    public var selection: TextRange { selectionState.value }
    public var composition: TextRange? { compositionState.value }

    /// Compose's `edit { }`: changes are applied together, then the undo history records them.
    public func edit(_ block: (TextFieldBuffer) -> Void) {
        let b = TextFieldBuffer(text: text, selection: selection, composition: composition)
        block(b)
        commit(b, undoable: true, transformation: nil)
    }

    public func setTextAndPlaceCursorAtEnd(_ text: String) { edit { $0.replace(0, $0.length, text); $0.placeCursorAtEnd() } }
    public func setTextAndSelectAll(_ text: String) { edit { $0.replace(0, $0.length, text); $0.selectAll() } }
    public func clearText() { edit { $0.replace(0, $0.length, ""); $0.placeCursorAtEnd() } }

    /// Applies a buffer (keyboard edits go through here with the field's InputTransformation).
    @discardableResult
    func commit(_ b: TextFieldBuffer, undoable: Bool, transformation: InputTransformation?, merge: Bool = false) -> Bool {
        let before = (text, selection)
        if let t = transformation, !b.text.sameCharacters(before.0) {
            t.transformInput(original: TextFieldCharSequence(text: before.0, selection: before.1), buffer: b)
            if b.reverted { return false }
        }
        let len = b.text.utf16.count
        let sel = TextRange(min(max(0, b.selection.start), len), min(max(0, b.selection.end), len))
        if undoable && !b.text.sameCharacters(before.0) { undoState.record(before: before, after: (b.text, sel), merge: merge) }
        _ = try? Snapshot.withMutableSnapshot {
            if !textState.value.sameCharacters(b.text) { textState.value = b.text }
            if selectionState.value != sel { selectionState.value = sel }
            let comp = b.composition.flatMap { $0.max <= len ? $0 : nil }
            if compositionState.value != comp { compositionState.value = comp }
        }
        return true
    }

    func restore(_ text: String, _ sel: TextRange) {
        _ = try? Snapshot.withMutableSnapshot {
            textState.value = text
            selectionState.value = sel
            compositionState.value = nil
        }
    }
}

/// Compose's TextFieldCharSequence (read-only snapshot of text + selection).
public struct TextFieldCharSequence: Equatable, CustomStringConvertible {
    public let text: String
    public let selection: TextRange
    public var length: Int { text.utf16.count }
    public var description: String { text }
}

/// Compose's TextFieldBuffer. Offsets are UTF-16.
public final class TextFieldBuffer {
    public private(set) var text: String
    public var selection: TextRange
    var composition: TextRange?
    fileprivate(set) var reverted = false
    /// Ranges changed by this edit, in buffer coordinates (Compose's `changes`).
    public private(set) var changes: [TextRange] = []
    /// Every replace in order: (start, replaced length, inserted length) in the buffer as it was then.
    private(set) var edits: [(start: Int, old: Int, new: Int)] = []

    init(text: String, selection: TextRange, composition: TextRange? = nil) {
        self.text = text; self.selection = selection; self.composition = composition
    }

    public var length: Int { text.utf16.count }
    public var hasSelection: Bool { !selection.collapsed }
    public func asCharSequence() -> String { text }
    public func charAt(_ i: Int) -> Character {
        Character(UnicodeScalar(NSString(string: text).character(at: i)) ?? " ")
    }

    public func replace(_ start: Int, _ end: Int, _ replacement: String) {
        let ns = NSString(string: text)
        let a = min(max(0, min(start, end)), ns.length), b = min(max(0, max(start, end)), ns.length)
        text = ns.replacingCharacters(in: NSRange(location: a, length: b - a), with: replacement)
        let delta = replacement.utf16.count - (b - a)
        func shift(_ o: Int) -> Int { o <= a ? o : (o >= b ? o + delta : a + replacement.utf16.count) }
        selection = TextRange(shift(selection.start), shift(selection.end))
        composition = nil
        changes.append(TextRange(a, a + replacement.utf16.count))
        edits.append((a, b - a, replacement.utf16.count))
    }
    public func append(_ s: String) { replace(length, length, s) }
    public func insert(_ index: Int, _ s: String) { replace(index, index, s) }
    public func delete(_ start: Int, _ end: Int) { replace(start, end, "") }
    public func placeCursorAtEnd() { selection = TextRange(length) }
    public func placeCursorBeforeCharAt(_ i: Int) { selection = TextRange(i) }
    public func placeCursorAfterCharAt(_ i: Int) { selection = TextRange(min(length, i + 1)) }
    public func selectAll() { selection = TextRange(0, length) }
    /// Compose's `revertAllChanges()`: rejects the edit.
    public func revertAllChanges() { reverted = true }
}

/// Compose's UndoState (TextFieldState.undoState). Consecutive typing merges into one entry.
public final class UndoState {
    weak var owner: TextFieldState?
    private struct Entry { let before: (String, TextRange); var after: (String, TextRange); let at: CFTimeInterval }
    private var undoStack: [Entry] = []
    private var redoStack: [Entry] = []
    private let version = mutableStateOf(0)

    public var canUndo: Bool { _ = version.value; return !undoStack.isEmpty }
    public var canRedo: Bool { _ = version.value; return !redoStack.isEmpty }

    func record(before: (String, TextRange), after: (String, TextRange), merge: Bool) {
        let now = CACurrentMediaTime()
        if merge, var last = undoStack.last, now - last.at < 1.0, last.after.0 == before.0 {
            last.after = after
            undoStack[undoStack.count - 1] = last
        } else {
            undoStack.append(Entry(before: before, after: after, at: now))
            if undoStack.count > 100 { undoStack.removeFirst() }
        }
        redoStack.removeAll()
        version.value += 1
    }

    public func undo() {
        guard let e = undoStack.popLast() else { return }
        redoStack.append(e)
        owner?.restore(e.before.0, e.before.1)
        version.value += 1
    }
    public func redo() {
        guard let e = redoStack.popLast() else { return }
        undoStack.append(e)
        owner?.restore(e.after.0, e.after.1)
        version.value += 1
    }
    public func clearHistory() { undoStack.removeAll(); redoStack.removeAll(); version.value += 1 }
}

/// Compose's `rememberTextFieldState(initialText, initialSelection)` (saveable, as TextFieldState.Saver:
/// text and selection are read when the registry saves, so edits that recompose only the field are kept).
public func rememberTextFieldState(_ initialText: String = "", initialSelection: TextRange? = nil,
                                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> TextFieldState {
    rememberSaveable(file: file, line: line, column: column) {
        TextFieldState(initialText: initialText, initialSelection: initialSelection)
    }
}

/// TextFieldState.Saver: [text, selectionStart, selectionEnd] (property-list values, so process restoration works).
extension TextFieldState: RestorableValue {
    public var savedValue: Any { [text, selection.start, selection.end] as [Any] }
    public func restore(from saved: Any) {
        guard let a = saved as? [Any], let t = a.first as? String else { return }
        let len = t.utf16.count
        let start = (a.count > 1 ? a[1] as? Int : nil).map { min(max(0, $0), len) } ?? len
        let end = (a.count > 2 ? a[2] as? Int : nil).map { min(max(0, $0), len) } ?? start
        textState.value = t
        selectionState.value = TextRange(start, end)
        compositionState.value = nil
    }
}

// MARK: - Transformations

/// Compose's InputTransformation: filters or changes user edits before they reach the state.
public protocol InputTransformation {
    func transformInput(original: TextFieldCharSequence, buffer: TextFieldBuffer)
    var keyboardOptions: KeyboardOptions? { get }
}
public extension InputTransformation {
    var keyboardOptions: KeyboardOptions? { nil }
    func then(_ next: InputTransformation) -> InputTransformation { ChainedInputTransformation(first: self, second: next) }
    func maxLength(_ n: Int) -> InputTransformation { then(MaxLengthTransformation(maxLength: n)) }
    func allCaps() -> InputTransformation { then(AllCapsTransformation()) }
}
struct ChainedInputTransformation: InputTransformation {
    let first: InputTransformation, second: InputTransformation
    func transformInput(original: TextFieldCharSequence, buffer: TextFieldBuffer) {
        first.transformInput(original: original, buffer: buffer)
        if !buffer.reverted { second.transformInput(original: original, buffer: buffer) }
    }
    var keyboardOptions: KeyboardOptions? { second.keyboardOptions ?? first.keyboardOptions }
}
struct MaxLengthTransformation: InputTransformation {
    let maxLength: Int
    func transformInput(original: TextFieldCharSequence, buffer: TextFieldBuffer) {
        if buffer.length > maxLength { buffer.revertAllChanges() }
    }
}
struct AllCapsTransformation: InputTransformation {
    func transformInput(original: TextFieldCharSequence, buffer: TextFieldBuffer) {
        let up = buffer.text.uppercased()
        if !up.sameCharacters(buffer.text) && up.utf16.count == buffer.length { let s = buffer.selection; buffer.replace(0, buffer.length, up); buffer.selection = s }
    }
    var keyboardOptions: KeyboardOptions? { KeyboardOptions(capitalization: .characters) }
}
/// `InputTransformation.byValue { current, proposed -> String }`.
public struct ByValueTransformation: InputTransformation {
    let transform: (String, String) -> String
    public init(_ transform: @escaping (_ current: String, _ proposed: String) -> String) { self.transform = transform }
    public func transformInput(original: TextFieldCharSequence, buffer: TextFieldBuffer) {
        let out = transform(original.text, buffer.text)
        if !out.sameCharacters(buffer.text) { buffer.replace(0, buffer.length, out); buffer.placeCursorAtEnd() }
    }
}
public enum InputTransformations {
    public static func maxLength(_ n: Int) -> InputTransformation { MaxLengthTransformation(maxLength: n) }
    public static func allCaps() -> InputTransformation { AllCapsTransformation() }
    public static func byValue(_ f: @escaping (String, String) -> String) -> InputTransformation { ByValueTransformation(f) }
}

/// Offsets between the state text and an OutputTransformation's display text (Compose's
/// OffsetMappingCalculator): a source offset at an insertion point maps after the inserted text, and a
/// display offset inside inserted text maps back to the insertion point.
public struct OffsetMap {
    let edits: [(start: Int, old: Int, new: Int)]
    public func toDisplay(_ offset: Int) -> Int {
        var o = offset
        for e in edits {
            if o >= e.start + e.old { o += e.new - e.old }
            else if o > e.start || (o == e.start && e.old == 0) { o = e.start + e.new }
        }
        return o
    }
    public func toSource(_ offset: Int) -> Int {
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
public protocol VisualTransformation { func filter(_ text: AnnotatedString) -> AnnotatedString }
public struct PasswordVisualTransformation: VisualTransformation {
    public let mask: Character
    public init(mask: Character = "\u{2022}") { self.mask = mask }
    public func filter(_ text: AnnotatedString) -> AnnotatedString {
        AnnotatedString(String(NSString(string: text.text).length > 0 ? String(repeating: mask, count: NSString(string: text.text).length) : ""))
    }
}
public struct NoneVisualTransformation: VisualTransformation {
    public init() {}
    public func filter(_ text: AnnotatedString) -> AnnotatedString { text }
}

// MARK: - Options

/// Compose's TextFieldLineLimits.
public enum TextFieldLineLimits: Equatable {
    case singleLine
    case multiLine(minHeightInLines: Int = 1, maxHeightInLines: Int = .max)
    public static let SingleLine = TextFieldLineLimits.singleLine
    public static let Default = TextFieldLineLimits.multiLine()
    public static func MultiLine(minHeightInLines: Int = 1, maxHeightInLines: Int = .max) -> TextFieldLineLimits {
        .multiLine(minHeightInLines: minHeightInLines, maxHeightInLines: maxHeightInLines)
    }
}

/// Compose's ImeAction → `returnKeyType`.
public enum ImeAction: Hashable {
    case `default`, none, go, search, send, previous, next, done, unspecified
    public static let Default = ImeAction.default, None = ImeAction.none, Go = ImeAction.go, Search = ImeAction.search
    public static let Send = ImeAction.send, Previous = ImeAction.previous, Next = ImeAction.next, Done = ImeAction.done
    var returnKey: UIReturnKeyType {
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
    public static let Text = KeyboardType.text, Ascii = KeyboardType.ascii, Number = KeyboardType.number
    public static let Phone = KeyboardType.phone, Uri = KeyboardType.uri, Email = KeyboardType.email
    public static let Password = KeyboardType.password, NumberPassword = KeyboardType.numberPassword
    public static let Decimal = KeyboardType.decimal
    var ui: UIKeyboardType {
        switch self {
        case .ascii: return .asciiCapable
        case .number, .numberPassword: return .numberPad
        case .phone: return .phonePad
        case .uri: return .URL
        case .email: return .emailAddress
        case .decimal: return .decimalPad
        default: return .default
        }
    }
}

/// Compose's KeyboardCapitalization.
public enum KeyboardCapitalization: Hashable {
    case none, characters, words, sentences, unspecified
    public static let None = KeyboardCapitalization.none, Characters = KeyboardCapitalization.characters
    public static let Words = KeyboardCapitalization.words, Sentences = KeyboardCapitalization.sentences
    var ui: UITextAutocapitalizationType {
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
    public init(capitalization: KeyboardCapitalization = .unspecified, autoCorrectEnabled: Bool? = nil,
                keyboardType: KeyboardType = .unspecified, imeAction: ImeAction = .unspecified,
                showKeyboardOnFocus: Bool? = nil, textContentType: UITextContentType? = nil, showsSuggestions: Bool? = nil) {
        self.capitalization = capitalization; self.autoCorrectEnabled = autoCorrectEnabled
        self.keyboardType = keyboardType; self.imeAction = imeAction; self.showKeyboardOnFocus = showKeyboardOnFocus
        self.textContentType = textContentType; self.showsSuggestions = showsSuggestions
    }
    public static let Default = KeyboardOptions()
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
        return s
    }
}

/// Compose's KeyboardActionHandler (`onKeyboardAction`): call `performDefaultAction()` for the default
/// (Next/Previous move focus, Done hides the keyboard).
public typealias KeyboardActionHandler = (_ performDefaultAction: () -> Void) -> Void

/// Compose's legacy KeyboardActions.
public struct KeyboardActions {
    public var onDone, onGo, onNext, onPrevious, onSearch, onSend: (() -> Void)?
    public init(onDone: (() -> Void)? = nil, onGo: (() -> Void)? = nil, onNext: (() -> Void)? = nil,
                onPrevious: (() -> Void)? = nil, onSearch: (() -> Void)? = nil, onSend: (() -> Void)? = nil) {
        self.onDone = onDone; self.onGo = onGo; self.onNext = onNext; self.onPrevious = onPrevious
        self.onSearch = onSearch; self.onSend = onSend
    }
    public static let Default = KeyboardActions()
    func handler(for a: ImeAction) -> (() -> Void)? {
        switch a { case .done: return onDone; case .go: return onGo; case .next: return onNext
        case .previous: return onPrevious; case .search: return onSearch; case .send: return onSend; default: return nil }
    }
}

/// Compose's TextFieldValue (legacy value-based fields).
public struct TextFieldValue: Hashable {
    public var text: String
    public var selection: TextRange
    public var composition: TextRange?
    public init(text: String = "", selection: TextRange? = nil, composition: TextRange? = nil) {
        self.text = text; self.selection = selection ?? TextRange(text.utf16.count); self.composition = composition
    }
    public var annotatedString: AnnotatedString { AnnotatedString(text) }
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
