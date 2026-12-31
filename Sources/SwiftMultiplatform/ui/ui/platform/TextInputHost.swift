#if canImport(UIKit)
import UIKit

// The iOS side of Compose's PlatformTextInputSession: one real UITextInput responder per ComposeView.
// It becomes first responder while a text field is focused, so the system keyboard, IME composition
// (marked text: CJK, dictation), autocorrect, autofill (textContentType), Scribble, hardware keyboards
// and the edit menu all talk to it. Compose draws the text, caret, selection and handles itself.

/// What a focused text field exposes to the host. Offsets are UTF-16.
package protocol PlatformTextInputClient: AnyObject {
    var inputText: String { get }
    var inputSelection: NSRange { get }
    var inputMarked: NSRange? { get }
    var inputEditable: Bool { get }
    var inputSecure: Bool { get }
    var inputSingleLine: Bool { get }
    var inputOptions: KeyboardOptions { get }
    /// What `Modifier.contentType` says the field holds.
    var inputContentType: UITextContentType? { get }
    /// Where the field is in the tree, for what `appendTextContextMenuComponents` around it adds to the menu.
    var inputNode: LayoutNode? { get }
    var inputLayout: TextLayoutResult? { get }
    /// Origin of the text layout in ComposeView coordinates (includes field scroll).
    var inputTextOrigin: CGPoint { get }
    func inputReplace(_ range: NSRange, _ text: String, selection: NSRange, marked: NSRange?, typing: Bool)
    func inputSetSelection(_ range: NSRange)
    func inputImeAction()
    func inputUndo()
    func inputRedo()
    var inputCanUndo: Bool { get }
    var inputCanRedo: Bool { get }
    /// Source ↔ display offsets when an OutputTransformation changes the shown text.
    var inputOffsetMap: OffsetMap? { get }
    /// Replacements for the tapped misspelled word while it is selected; nil: the edit menu is the normal one.
    var inputCorrections: [String]? { get }
    /// Replaces the misspelled `word` at `range` with the chosen one.
    func inputCorrect(_ range: NSRange, word: String, with replacement: String)
    /// The replacement menu closed.
    func inputEndCorrection()
    /// Opens the find bar, where the field has one.
    func inputFind(replace: Bool) -> Bool
    var inputFinds: Bool { get }
    /// Where the finger on the keyboard's space bar has the floating cursor, in ComposeView coordinates; nil: it landed.
    func inputFloat(_ point: CGPoint?)
}
extension PlatformTextInputClient {
    package var inputOffsetMap: OffsetMap? { nil }
    package var inputContentType: UITextContentType? { nil }
    package var inputNode: LayoutNode? { nil }
    package var inputCorrections: [String]? { nil }
    package func inputCorrect(_ range: NSRange, word: String, with replacement: String) {}
    package func inputEndCorrection() {}
    package func inputFind(replace: Bool) -> Bool { false }
    package var inputFinds: Bool { false }
    package func inputFloat(_ point: CGPoint?) {}
    /// Source offset → offset in `inputLayout`.
    package func d(_ o: Int) -> Int { inputOffsetMap?.toDisplay(o) ?? o }
    /// Offset in `inputLayout` → source offset.
    func s(_ o: Int) -> Int { inputOffsetMap?.toSource(o) ?? o }
}

final class TextPos: UITextPosition {
    let o: Int
    init(_ o: Int) { self.o = o }
    override var description: String { "TextPos(\(o))" }
}
package final class TextRng: UITextRange {
    package let a: Int, b: Int
    package init(_ a: Int, _ b: Int) { self.a = Swift.min(a, b); self.b = Swift.max(a, b) }
    package override var start: UITextPosition { TextPos(a) }
    package override var end: UITextPosition { TextPos(b) }
    package override var isEmpty: Bool { a == b }
    package var ns: NSRange { NSRange(location: a, length: b - a) }
}
final class TextSelRect: UITextSelectionRect {
    let r: CGRect; let s: Bool; let e: Bool
    init(_ r: CGRect, start: Bool, end: Bool) { self.r = r; s = start; e = end }
    override var rect: CGRect { r }
    override var writingDirection: NSWritingDirection { .natural }
    override var containsStart: Bool { s }
    override var containsEnd: Bool { e }
    override var isVertical: Bool { false }
}

#if !os(tvOS)
extension TextInputHostView: UIEditMenuInteractionDelegate {}
#endif

final class TextInputHostView: UIView, UITextInput {
    weak var client: PlatformTextInputClient?
    weak var inputDelegate: UITextInputDelegate?
    lazy var tokenizer: UITextInputTokenizer = LineTokenizer(self)
    var markedTextStyle: [NSAttributedString.Key: Any]?
    /// Genmoji and the stickers of the keyboard: offered where a `contentReceiver` can take them.
    @objc var supportsAdaptiveImageGlyph = false
    #if !os(tvOS)
    private lazy var editMenu = UIEditMenuInteraction(delegate: self)
    /// The app's own menu, where it provides one.
    private lazy var appMenu = ToolbarRequester()
    #endif
    /// Set while the host itself changes the client, so change notifications aren't echoed back.
    private(set) var isApplying = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        #if !os(tvOS)
        addInteraction(editMenu)
        #endif
    }
    required init?(coder: NSCoder) { fatalError() }

    var customInputAccessoryView: UIView?
    /// The focused field's semantics: while set, this view is that field to VoiceOver and UI tests.
    weak var element: SemanticsAccessibilityElement?
    override var isAccessibilityElement: Bool { get { element != nil } set {} }
    override var accessibilityLabel: String? { get { element?.accessibilityLabel } set {} }
    override var accessibilityValue: String? { get { element?.accessibilityValue } set {} }
    // Bit 21 is what UIKit's own field adds while it is edited: XCUITest takes it for keyboard focus and only then types. It has no public
    // name, so an app for the store goes without.
    #if DEBUG
    private static let keyboardFocus = UIAccessibilityTraits(rawValue: 1 << 21)
    #else
    private static let keyboardFocus: UIAccessibilityTraits = []
    #endif
    override var accessibilityTraits: UIAccessibilityTraits {
        get { element.map { $0.accessibilityTraits.union(Self.keyboardFocus) } ?? [] }
        set {}
    }
    override var accessibilityIdentifier: String? { get { element?.accessibilityIdentifier } set {} }
    override var accessibilityFrame: CGRect { get { element?.accessibilityFrame ?? .zero } set {} }
    /// Touches go to ComposeView (Compose handles taps, drags and handles); the host only takes input.
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? { nil }
    override var canBecomeFirstResponder: Bool { client != nil }
    /// Another view took the keyboard, or Done dismissed it: the field gives up its focus, cursor and selection too.
    var onResigned: () -> Void = {}
    override func resignFirstResponder() -> Bool {
        let done = super.resignFirstResponder()
        if done, client != nil { onResigned() }
        return done
    }
    override var inputAccessoryView: UIView? { customInputAccessoryView }

    private var text: NSString { (client?.inputText ?? "") as NSString }
    private var len: Int { text.length }
    private func clamp(_ o: Int) -> Int { Swift.min(Swift.max(0, o), len) }
    private func off(_ p: UITextPosition?) -> Int { clamp((p as? TextPos)?.o ?? 0) }

    /// The field changed its text or selection on its own (programmatic edit, undo): tell the IME.
    func clientDidChange() {
        if let options = client?.inputOptions, isFirstResponder {
            // Another keyboard type or return key on the focused field: the keyboard is asked again.
            if let shownOptions, shownOptions != options { reloadInputViews() }
            shownOptions = options
        }
        guard !isApplying else { return }
        report()
    }

    private var reported: (text: String, selection: NSRange)?
    private var announced = false, reporting = false
    private var shownOptions: KeyboardOptions?

    /// Before the field moves its own cursor or selection. The keyboard finishes a pending autocorrection now and
    /// collapses the selection: told only afterwards, it collapsed the new one, and a word selected by a double-tap was
    /// gone at once.
    func clientWillChange() {
        guard !isApplying, !announced, isFirstResponder else { return }
        announced = true
        inputDelegate?.selectionWillChange(self)
    }

    /// Tells the keyboard what changed.
    private func report() {
        guard let client else { return }
        let old = reported, now = (text: client.inputText, selection: client.inputSelection)
        let wasAnnounced = announced
        announced = false
        guard wasAnnounced || old == nil || !old!.text.sameCharacters(now.text) || old!.selection != now.selection else { return }
        reported = now
        reporting = true
        defer { reporting = false }
        if !wasAnnounced { inputDelegate?.selectionWillChange(self) }
        if old.map({ !$0.text.sameCharacters(now.text) }) ?? true { inputDelegate?.textWillChange(self); inputDelegate?.textDidChange(self) }
        inputDelegate?.selectionDidChange(self)
    }

    private func apply(_ range: NSRange, _ s: String, selection: NSRange, marked: NSRange?, typing: Bool) {
        guard let client, client.inputEditable else { return }
        #if !os(tvOS)
        if typing { appMenu.hide() }
        #endif
        let expected = text.replacingCharacters(in: range, with: s)
        isApplying = true
        client.inputReplace(range, s, selection: selection, marked: marked, typing: typing)
        isApplying = false
        // The keyboard knows what it did itself; an input transformation that made something else of it gets reported.
        if client.inputText == expected, client.inputSelection == selection { reported = (expected, selection) }
    }

    var isComposing: Bool { (client?.inputMarked?.length ?? 0) > 0 }
    // Keys belong to the input method while it composes: Tab, Escape and the arrows must not reach focus or key handlers.
    private var composingKeys: Set<UIPress> = []
    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        if isComposing { composingKeys.formUnion(presses) } else { super.pressesBegan(presses, with: event) }
    }
    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        let own = presses.subtracting(composingKeys)
        composingKeys.subtract(presses)
        if !own.isEmpty { super.pressesEnded(own, with: event) }
    }
    override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        let own = presses.subtracting(composingKeys)
        composingKeys.subtract(presses)
        if !own.isEmpty { super.pressesCancelled(own, with: event) }
    }

    // MARK: UIKeyInput
    var hasText: Bool { len > 0 }

    func insertText(_ s: String) {
        guard let client else { return }
        if s == "\n" && (client.inputSingleLine || ![.default, .unspecified, .none].contains(client.inputOptions.imeAction)) {
            client.inputImeAction(); return
        }
        let r = client.inputMarked ?? client.inputSelection
        apply(r, s, selection: NSRange(location: r.location + (s as NSString).length, length: 0), marked: nil, typing: true)
    }

    func deleteBackward() {
        guard let client else { return }
        var r = client.inputMarked ?? client.inputSelection
        if r.length == 0 {
            guard r.location > 0 else { return }
            r = text.rangeOfComposedCharacterSequence(at: r.location - 1)
        }
        apply(r, "", selection: NSRange(location: r.location, length: 0), marked: nil, typing: true)
    }

    // MARK: UITextInput text
    func text(in range: UITextRange) -> String? {
        guard let r = range as? TextRng else { return nil }
        let a = clamp(r.a), b = clamp(r.b)
        return text.substring(with: NSRange(location: a, length: b - a))
    }

    func replace(_ range: UITextRange, withText s: String) {
        guard let r = range as? TextRng else { return }
        // The caret goes behind the new text, wherever it was: UITextView's does (ImeTests.testSameAsUITextView).
        let a = clamp(r.a), b = clamp(r.b)
        apply(NSRange(location: a, length: b - a), s, selection: NSRange(location: a + (s as NSString).length, length: 0), marked: nil, typing: false)
    }

    var selectedTextRange: UITextRange? {
        get { client.map { TextRng($0.inputSelection.location, $0.inputSelection.location + $0.inputSelection.length) } }
        set {
            guard !reporting, let r = newValue as? TextRng, let client else { return }
            isApplying = true
            client.inputSetSelection(NSRange(location: clamp(r.a), length: clamp(r.b) - clamp(r.a)))
            isApplying = false
            reported = (client.inputText, client.inputSelection)
        }
    }

    var markedTextRange: UITextRange? {
        guard let m = client?.inputMarked, m.length > 0 else { return nil }
        return TextRng(m.location, m.location + m.length)
    }

    func setMarkedText(_ markedText: String?, selectedRange: NSRange) {
        guard let client else { return }
        let s = markedText ?? ""
        let r = client.inputMarked ?? client.inputSelection
        let marked = s.isEmpty ? nil : NSRange(location: r.location, length: (s as NSString).length)
        let sel = NSRange(location: r.location + Swift.min(selectedRange.location, (s as NSString).length),
                          length: Swift.min(selectedRange.length, Swift.max(0, (s as NSString).length - selectedRange.location)))
        apply(r, s, selection: sel, marked: marked, typing: true)
    }

    /// The caret goes to the start of what was selected in the marked text, as UITextView's.
    func unmarkText() {
        guard let client, client.inputMarked != nil else { return }
        let r = client.inputSelection
        isApplying = true
        client.inputReplace(NSRange(location: r.location, length: 0), "", selection: NSRange(location: r.location, length: 0), marked: nil, typing: false)
        isApplying = false
    }

    // MARK: Floating cursor (a long press on the space bar). UIKit moves the real cursor; the field draws the one under the finger.
    func beginFloatingCursor(at point: CGPoint) { hideEditMenu(); client?.inputFloat(point) }
    func updateFloatingCursor(at point: CGPoint) { client?.inputFloat(point) }
    func endFloatingCursor() { client?.inputFloat(nil) }

    var beginningOfDocument: UITextPosition { TextPos(0) }
    var endOfDocument: UITextPosition { TextPos(len) }

    func textRange(from fromPosition: UITextPosition, to toPosition: UITextPosition) -> UITextRange? {
        TextRng(off(fromPosition), off(toPosition))
    }
    func position(from position: UITextPosition, offset: Int) -> UITextPosition? {
        let o = (position as? TextPos)?.o ?? 0
        let n = o + offset
        return n < 0 || n > len ? nil : TextPos(n)
    }
    func position(from position: UITextPosition, in direction: UITextLayoutDirection, offset: Int) -> UITextPosition? {
        let o = off(position)
        switch direction {
        case .left, .right:
            var p = o
            for _ in 0..<abs(offset) {
                let fwd = (direction == .right) == (client?.inputLayout?.getParagraphDirection(client?.d(p) ?? p) != .rtl)
                if fwd { if p < len { p = NSMaxRange(text.rangeOfComposedCharacterSequence(at: p)) } }
                else if p > 0 { p = text.rangeOfComposedCharacterSequence(at: p - 1).location }
            }
            return TextPos(p)
        case .up, .down:
            guard let l = client?.inputLayout, l.lineCount > 0 else { return TextPos(direction == .up ? 0 : len) }
            let line = l.getLineForOffset(client?.d(o) ?? o)
            let target = line + (direction == .down ? offset : -offset)
            if target < 0 { return TextPos(0) }
            if target >= l.lineCount { return TextPos(len) }
            let x = l.getHorizontalPosition(client?.d(o) ?? o)
            let hit = l.getOffsetForPosition(CGPoint(x: x, y: (l.getLineTop(target) + l.getLineBottom(target)) / 2))
            return TextPos(clamp(client?.s(hit) ?? hit))
        @unknown default: return nil
        }
    }
    func compare(_ position: UITextPosition, to other: UITextPosition) -> ComparisonResult {
        let a = off(position), b = off(other)
        return a < b ? .orderedAscending : a > b ? .orderedDescending : .orderedSame
    }
    func offset(from: UITextPosition, to toPosition: UITextPosition) -> Int { off(toPosition) - off(from) }

    func position(within range: UITextRange, farthestIn direction: UITextLayoutDirection) -> UITextPosition? {
        guard let r = range as? TextRng else { return nil }
        return TextPos(direction == .left || direction == .up ? r.a : r.b)
    }
    func characterRange(byExtending position: UITextPosition, in direction: UITextLayoutDirection) -> UITextRange? {
        let o = off(position), back = direction == .left || direction == .up
        if back ? o == 0 : o == len { return TextRng(o, o) }
        let r = text.rangeOfComposedCharacterSequence(at: back ? o - 1 : o)      // never half an emoji
        return back ? TextRng(r.location, o) : TextRng(o, NSMaxRange(r))
    }
    func baseWritingDirection(for position: UITextPosition, in direction: UITextStorageDirection) -> NSWritingDirection {
        client?.inputLayout?.getParagraphDirection(client?.d(off(position)) ?? off(position)) == .rtl ? .rightToLeft : .leftToRight
    }
    func setBaseWritingDirection(_ writingDirection: NSWritingDirection, for range: UITextRange) {}

    // MARK: Geometry (ComposeView == host coordinates)
    private var origin: CGPoint { client?.inputTextOrigin ?? .zero }

    func firstRect(for range: UITextRange) -> CGRect {
        guard let r = range as? TextRng, let l = client?.inputLayout else { return .zero }
        if r.isEmpty { return caretRect(for: TextPos(r.a)) }
        let rects = l.getSelectionRects(client?.d(r.a) ?? r.a, client?.d(r.b) ?? r.b)
        guard let first = rects.first else { return caretRect(for: TextPos(r.a)) }
        let line = rects.filter { abs($0.minY - first.minY) < 0.5 }.reduce(first) { $0.union($1) }
        return line.offsetBy(dx: origin.x, dy: origin.y)
    }
    func caretRect(for position: UITextPosition) -> CGRect {
        guard let l = client?.inputLayout else { return CGRect(origin: origin, size: CGSize(width: 2, height: 20)) }
        let c = l.getCursorRect(client?.d(off(position)) ?? off(position))
        return CGRect(x: c.minX - 1 + origin.x, y: c.minY + origin.y, width: 2, height: c.height)
    }
    func selectionRects(for range: UITextRange) -> [UITextSelectionRect] {
        guard let r = range as? TextRng, let l = client?.inputLayout else { return [] }
        let rects = l.getSelectionRects(client?.d(r.a) ?? r.a, client?.d(r.b) ?? r.b)
        return rects.enumerated().map { i, rect in
            TextSelRect(rect.offsetBy(dx: origin.x, dy: origin.y), start: i == 0, end: i == rects.count - 1)
        }
    }
    func closestPosition(to point: CGPoint) -> UITextPosition? {
        guard let l = client?.inputLayout else { return TextPos(0) }
        let hit = l.getOffsetForPosition(CGPoint(x: point.x - origin.x, y: point.y - origin.y))
        return TextPos(clamp(client?.s(hit) ?? hit))
    }
    func closestPosition(to point: CGPoint, within range: UITextRange) -> UITextPosition? {
        guard let r = range as? TextRng, let p = closestPosition(to: point) as? TextPos else { return nil }
        return TextPos(Swift.min(Swift.max(p.o, r.a), r.b))
    }
    func characterRange(at point: CGPoint) -> UITextRange? {
        guard let p = closestPosition(to: point) as? TextPos else { return nil }
        if p.o >= len { return TextRng(len, len) }
        let r = text.rangeOfComposedCharacterSequence(at: p.o)      // an emoji is one, however many units it takes
        return TextRng(r.location, NSMaxRange(r))
    }

    override var textInputMode: UITextInputMode? {
        guard let tags = client?.inputOptions.hintLocales?.tags else { return super.textInputMode }
        return Self.mode(for: tags, among: UITextInputMode.activeInputModes.map(\.primaryLanguage)).map { UITextInputMode.activeInputModes[$0] } ?? super.textInputMode
    }
    /// The first keyboard for the first hinted language that has one: the same region, else the same script or language.
    static func mode(for tags: [String], among languages: [String?]) -> Int? {
        for t in tags {
            let want = Locale.Language(identifier: t)
            let all = languages.enumerated().compactMap { i, l in l.map { (i, $0) } }
            if let m = all.first(where: { $0.1.caseInsensitiveCompare(t) == .orderedSame }) { return m.0 }
            if let m = all.first(where: { let l = Locale.Language(identifier: $0.1); return l.languageCode == want.languageCode && l.script == want.script }) { return m.0 }
        }
        return nil
    }

    // MARK: UITextInputTraits
    var keyboardType: UIKeyboardType {
        get { client?.inputOptions.keyboardType.ui ?? .default } set {}
    }
    var returnKeyType: UIReturnKeyType {
        get { client?.inputOptions.imeAction.returnKey ?? .default } set {}
    }
    var autocapitalizationType: UITextAutocapitalizationType {
        get {
            guard let c = client else { return .sentences }
            if c.inputSecure || [.email, .uri, .password, .passwordVisible].contains(c.inputOptions.keyboardType) { return .none }
            return c.inputOptions.capitalization.ui
        } set {}
    }
    var autocorrectionType: UITextAutocorrectionType {
        get {
            guard let c = client else { return .default }
            if c.inputSecure { return .no }
            // Without suggestions iOS may only correct where that was asked for: correcting brings the words back.
            return c.inputOptions.autoCorrectEnabled.map { $0 ? .yes : .no } ?? (c.inputOptions.showsSuggestions == false ? .no : .default)
        } set {}
    }
    var spellCheckingType: UITextSpellCheckingType {
        // UIKit has no switch for the words above the keyboard: they go when both this and autocorrection are off.
        get {
            guard let c = client else { return .default }
            if c.inputSecure { return .no }
            switch c.inputOptions.showsSuggestions {
            case true?: return .yes
            case false?: return .no
            case nil: return c.inputOptions.autoCorrectEnabled == false ? .no : .default
            }
        } set {}
    }
    var inlinePredictionType: UITextInlinePredictionType {
        get { client?.inputSecure == true || client?.inputOptions.showsSuggestions == false ? .no : .default } set {}
    }
    var isSecureTextEntry: Bool { get { client?.inputSecure ?? false } set {} }
    var textContentType: UITextContentType! {
        get { client?.inputOptions.textContentType ?? client?.inputContentType ?? (client?.inputSecure == true ? .password : nil) } set {}
    }
    /// The search key waits for something to search for, as UISearchBar's does.
    var enablesReturnKeyAutomatically: Bool { get { client?.inputOptions.imeAction == .search } set {} }
    var smartQuotesType: UITextSmartQuotesType { get { client?.inputSecure == true ? .no : .default } set {} }
    var smartDashesType: UITextSmartDashesType { get { client?.inputSecure == true ? .no : .default } set {} }
    #if !os(tvOS)
    /// Writing Tools (iOS 18): proofread / rewrite through this UITextInput (plain text; not in secure fields).
    @available(iOS 18.0, tvOS 18.0, macCatalyst 18.0, *)
    var writingToolsBehavior: UIWritingToolsBehavior {
        get { client == nil || client?.inputSecure == true || client?.inputEditable == false ? .none : .default } set {}
    }
    @available(iOS 18.0, tvOS 18.0, macCatalyst 18.0, *)
    var allowedWritingToolsResultOptions: UIWritingToolsResultOptions { get { [.plainText] } set {} }
    #endif

    // MARK: Edit actions, hardware keys, undo
    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        guard let c = client else { return false }
        let hasSel = c.inputSelection.length > 0
        switch action {
        case #selector(copy(_:)): return hasSel && !c.inputSecure
        case #selector(cut(_:)): return hasSel && !c.inputSecure && c.inputEditable
        case #selector(paste(_:)):
            #if !os(tvOS)
            // A contentReceiver around the field takes other things than text.
            if c.inputEditable, c.inputNode?.receiveContentConfiguration() != nil, UIPasteboard.general.numberOfItems > 0 { return true }
            #endif
            return c.inputEditable && PlatformClipboard().hasText()
        case #selector(selectAll(_:)): return len > 0 && c.inputSelection.length < len
        case #selector(select(_:)): return len > 0 && !hasSel
        #if !os(tvOS)
        case #selector(find(_:)), #selector(findAndReplace(_:)): return c.inputFinds
        #endif
        default: return super.canPerformAction(action, withSender: sender)
        }
    }
    override func copy(_ sender: Any?) {
        guard let c = client, c.inputSelection.length > 0 else { return }
        PlatformClipboard().setText(text.substring(with: c.inputSelection))
    }
    override func cut(_ sender: Any?) {
        guard let c = client, c.inputSelection.length > 0 else { return }
        copy(sender)
        let r = c.inputSelection
        apply(r, "", selection: NSRange(location: r.location, length: 0), marked: nil, typing: false)
        reported = nil      // the keyboard did not make this change: it is told
        clientDidChangeForced()
    }
    override func paste(_ sender: Any?) {
        guard let c = client else { return }
        #if !os(tvOS)
        if let configuration = c.inputNode?.receiveContentConfiguration() {
            let entry = ClipEntry(UIPasteboard.general.itemProviders)
            receiveContent(configuration, TransferableContent(clipEntry: entry, clipMetadata: entry.clipMetadata, source: .clipboard)) { [weak self] in self?.pasteText($0) }
            return
        }
        #endif
        if let s = PlatformClipboard().getText() { pasteText(s) }
    }
    #if !os(tvOS)
    /// What the keyboard inserts that is not text goes to the `contentReceiver` around the field, as on Android.
    @available(iOS 18.0, *)
    @objc(insertAdaptiveImageGlyph:replacementRange:)
    func insert(_ adaptiveImageGlyph: NSAdaptiveImageGlyph, replacementRange: UITextRange) {
        guard let c = client, c.inputEditable, let configuration = c.inputNode?.receiveContentConfiguration() else { return }
        let data = adaptiveImageGlyph.imageContent
        let provider = NSItemProvider()
        for type in [NSAdaptiveImageGlyph.contentType, .heic] {
            provider.registerDataRepresentation(forTypeIdentifier: type.identifier, visibility: .all) { done in done(data, nil); return nil }
        }
        let entry = ClipEntry([provider])
        receiveContent(configuration, TransferableContent(clipEntry: entry, clipMetadata: entry.clipMetadata, source: .keyboard)) { _ in }
    }
    #endif
    private func pasteText(_ s: String) {
        guard let c = client else { return }
        var s2 = s
        if c.inputSingleLine { s2 = s.replacingOccurrences(of: "\n", with: " ") }
        let r = c.inputSelection
        // Not in a password, an address or a number, nor where the app wants no correction.
        if !c.inputSecure, c.inputOptions.autoCorrectEnabled != false, [.unspecified, .text].contains(c.inputOptions.keyboardType) { s2 = TextWords.apart(s2, over: r, in: text) }
        apply(r, s2, selection: NSRange(location: r.location + (s2 as NSString).length, length: 0), marked: nil, typing: false)
        reported = nil
        clientDidChangeForced()
    }
    override func selectAll(_ sender: Any?) { client?.inputSetSelection(NSRange(location: 0, length: len)); clientDidChangeForced() }
    override func select(_ sender: Any?) {
        guard let c = client else { return }
        let o = Swift.min(c.inputSelection.location, Swift.max(0, len - 1))
        var found = NSRange(location: o, length: 0)
        text.enumerateSubstrings(in: NSRange(location: 0, length: len), options: [.byWords, .substringNotRequired]) { _, r, _, stop in
            if o >= r.location && o <= NSMaxRange(r) { found = r; stop.pointee = true }
        }
        c.inputSetSelection(found)
        clientDidChangeForced()
    }
    private func clientDidChangeForced() { report() }
    #if !os(tvOS)
    override func find(_ sender: Any?) { _ = client?.inputFind(replace: false) }
    override func findAndReplace(_ sender: Any?) { _ = client?.inputFind(replace: true) }
    #endif

    /// Compose's key handlers go first: a field's `onPreviewKeyEvent` may take the arrows and Command-Z.
    var offer: ((Key, UIKeyModifierFlags) -> Bool)?
    private func taken(_ key: Key, _ mods: UIKeyModifierFlags = []) -> Bool { offer?(key, mods) == true }
    @objc func undoCmd() { if !taken(.Z, .command) { client?.inputUndo(); clientDidChangeForced() } }
    @objc func redoCmd() { if !taken(.Z, [.command, .shift]) { client?.inputRedo(); clientDidChangeForced() } }

    /// Shake to undo, three-finger swipe/double tap and the Edit menu go through the first responder's
    /// UndoManager: this one forwards to the field's UndoState.
    private lazy var clientUndoManager = ClientUndoManager(host: self)
    override var undoManager: UndoManager? { client == nil ? super.undoManager : clientUndoManager }
    @objc private func moveLeft() { if !taken(.DirectionLeft) { move(.left, extend: false) } }
    @objc private func moveRight() { if !taken(.DirectionRight) { move(.right, extend: false) } }
    @objc private func moveUp() { if !taken(.DirectionUp) { move(.up, extend: false) } }
    @objc private func moveDown() { if !taken(.DirectionDown) { move(.down, extend: false) } }
    @objc private func extendLeft() { if !taken(.DirectionLeft, .shift) { move(.left, extend: true) } }
    @objc private func extendRight() { if !taken(.DirectionRight, .shift) { move(.right, extend: true) } }
    @objc private func extendUp() { if !taken(.DirectionUp, .shift) { move(.up, extend: true) } }
    @objc private func extendDown() { if !taken(.DirectionDown, .shift) { move(.down, extend: true) } }
    @objc private func lineStart() { if !taken(.DirectionLeft, .command) { lineEdge(start: true, extend: false) } }
    @objc private func lineEnd() { if !taken(.DirectionRight, .command) { lineEdge(start: false, extend: false) } }
    @objc private func docStart() { if !taken(.DirectionUp, .command) { client?.inputSetSelection(NSRange(location: 0, length: 0)); clientDidChangeForced() } }
    @objc private func docEnd() { if !taken(.DirectionDown, .command) { client?.inputSetSelection(NSRange(location: len, length: 0)); clientDidChangeForced() } }
    @objc private func wordLeft() { if !taken(.DirectionLeft, .alternate) { word(back: true) } }
    @objc private func wordRight() { if !taken(.DirectionRight, .alternate) { word(back: false) } }

    /// Anchor of a keyboard-extended selection (the end that stays put).
    private var anchor: Int?

    private func move(_ d: UITextLayoutDirection, extend: Bool) {
        guard let c = client else { return }
        let sel = c.inputSelection
        let a = sel.location, b = NSMaxRange(sel)
        if !extend {
            anchor = nil
            if sel.length > 0 && (d == .left || d == .right) {
                c.inputSetSelection(NSRange(location: d == .left ? a : b, length: 0))
            } else if let p = position(from: TextPos(d == .left || d == .up ? a : b), in: d, offset: 1) as? TextPos {
                c.inputSetSelection(NSRange(location: p.o, length: 0))
            }
        } else {
            // An anchor left from before the selection was changed another way is none.
            let anch = anchor.flatMap { $0 == a || $0 == b ? $0 : nil } ?? (sel.length == 0 ? a : (d == .left || d == .up ? b : a))
            anchor = anch
            let focus = anch == a ? b : a
            guard let p = position(from: TextPos(focus), in: d, offset: 1) as? TextPos else { return }
            c.inputSetSelection(NSRange(location: Swift.min(anch, p.o), length: abs(p.o - anch)))
        }
        clientDidChangeForced()
    }
    /// Moves the end of the selection that a key moves, or the cursor; `extend` leaves the other end where it is.
    private func move(back: Bool, extend: Bool, to target: (Int) -> Int) {
        guard let c = client else { return }
        let sel = c.inputSelection, a = sel.location, b = NSMaxRange(sel)
        if extend {
            let anch = anchor.flatMap { $0 == a || $0 == b ? $0 : nil } ?? (sel.length == 0 || !back ? a : b)
            anchor = anch
            let o = target(anch == a ? b : a)
            c.inputSetSelection(NSRange(location: Swift.min(anch, o), length: abs(o - anch)))
        } else {
            anchor = nil
            c.inputSetSelection(NSRange(location: target(back ? a : b), length: 0))
        }
        clientDidChangeForced()
    }
    /// The line or paragraph around a position, without the break that ends it.
    fileprivate func unit(at position: UITextPosition, line: Bool) -> UITextRange? {
        let o = off(position)
        if line {
            guard let c = client, let l = c.inputLayout, l.lineCount > 0 else { return nil }
            let n = l.getLineForOffset(c.d(o))
            return TextRng(c.s(l.getLineStart(n)), c.s(l.getLineEnd(n, visibleEnd: true)))
        }
        var from = 0, end = 0
        text.getParagraphStart(&from, end: nil, contentsEnd: &end, for: NSRange(location: o, length: 0))
        return TextRng(from, end)
    }
    private func lineEdge(start: Bool, extend: Bool) {
        guard let c = client, let l = c.inputLayout, l.lineCount > 0 else { return }
        move(back: start, extend: extend) { o in
            let line = l.getLineForOffset(c.d(o))
            return c.s(start ? l.getLineStart(line) : l.getLineEnd(line, visibleEnd: true))
        }
    }
    /// Words as the system takes them: "don't" is one, and languages without spaces have them too. An emoji is one too.
    private func word(back: Bool, extend: Bool = false) {
        let text = text
        move(back: back, extend: extend) { o in
            TextWords.stop(from: o, back: back, in: text)
        }
    }
    @objc private func extendLineStart() { if !taken(.DirectionLeft, [.command, .shift]) { lineEdge(start: true, extend: true) } }
    @objc private func extendLineEnd() { if !taken(.DirectionRight, [.command, .shift]) { lineEdge(start: false, extend: true) } }
    @objc private func extendDocStart() { if !taken(.DirectionUp, [.command, .shift]) { move(back: true, extend: true) { _ in 0 } } }
    @objc private func extendDocEnd() { let end = len; if !taken(.DirectionDown, [.command, .shift]) { move(back: false, extend: true) { _ in end } } }
    @objc private func extendWordLeft() { if !taken(.DirectionLeft, [.alternate, .shift]) { word(back: true, extend: true) } }
    @objc private func extendWordRight() { if !taken(.DirectionRight, [.alternate, .shift]) { word(back: false, extend: true) } }

    override var keyCommands: [UIKeyCommand]? {
        // The arrows choose among an input method's candidates while it composes.
        if isComposing { return super.keyCommands }
        func k(_ input: String, _ mods: UIKeyModifierFlags, _ sel: Selector) -> UIKeyCommand {
            let c = UIKeyCommand(input: input, modifierFlags: mods, action: sel)
            c.wantsPriorityOverSystemBehavior = true
            return c
        }
        return [
            k("z", .command, #selector(undoCmd)), k("z", [.command, .shift], #selector(redoCmd)),
            k(UIKeyCommand.inputLeftArrow, [], #selector(moveLeft)), k(UIKeyCommand.inputRightArrow, [], #selector(moveRight)),
            k(UIKeyCommand.inputUpArrow, [], #selector(moveUp)), k(UIKeyCommand.inputDownArrow, [], #selector(moveDown)),
            k(UIKeyCommand.inputLeftArrow, .shift, #selector(extendLeft)), k(UIKeyCommand.inputRightArrow, .shift, #selector(extendRight)),
            k(UIKeyCommand.inputUpArrow, .shift, #selector(extendUp)), k(UIKeyCommand.inputDownArrow, .shift, #selector(extendDown)),
            k(UIKeyCommand.inputLeftArrow, .command, #selector(lineStart)), k(UIKeyCommand.inputRightArrow, .command, #selector(lineEnd)),
            k(UIKeyCommand.inputUpArrow, .command, #selector(docStart)), k(UIKeyCommand.inputDownArrow, .command, #selector(docEnd)),
            k(UIKeyCommand.inputLeftArrow, .alternate, #selector(wordLeft)), k(UIKeyCommand.inputRightArrow, .alternate, #selector(wordRight)),
            k(UIKeyCommand.inputLeftArrow, [.command, .shift], #selector(extendLineStart)), k(UIKeyCommand.inputRightArrow, [.command, .shift], #selector(extendLineEnd)),
            k(UIKeyCommand.inputUpArrow, [.command, .shift], #selector(extendDocStart)), k(UIKeyCommand.inputDownArrow, [.command, .shift], #selector(extendDocEnd)),
            k(UIKeyCommand.inputLeftArrow, [.alternate, .shift], #selector(extendWordLeft)), k(UIKeyCommand.inputRightArrow, [.alternate, .shift], #selector(extendWordRight)),
        ]
    }

    // MARK: Edit menu
    /// Explicit targetRect for the next presentation (the selection union, when the caller computed one).
    private var menuTargetRect: CGRect?

    /// Names the latest replacement menu: a menu dismissed to make room for it must not end the correction.
    private(set) var correctionMenu: String?
    private var menuCount = 0

    #if os(tvOS)
    func showEditMenu(at point: CGPoint, targetRect: CGRect? = nil) {}
    func hideEditMenu() {}
    func showDropdownMenu(at rootPoint: CGPoint) -> Bool { false }
    #else
    func showEditMenu(at point: CGPoint, targetRect: CGRect? = nil) {
        menuTargetRect = targetRect
        menuCount += 1
        correctionMenu = client?.inputCorrections == nil ? nil : "correction-\(menuCount)"
        // An app's own menu takes its place; replacements for a misspelled word stay the system's.
        if correctionMenu == nil, showAppMenu(at: point) { return }
        editMenu.presentEditMenu(with: UIEditMenuConfiguration(identifier: correctionMenu as NSString?, sourcePoint: point))
    }
    func editMenuInteraction(_ interaction: UIEditMenuInteraction, willDismissMenuFor configuration: UIEditMenuConfiguration,
                             animator: any UIEditMenuInteractionAnimating) {
        if let correctionMenu, configuration.identifier as? String == correctionMenu { client?.inputEndCorrection() }
    }
    func hideEditMenu() { editMenu.dismissMenu(); appMenu.hide(); menuTargetRect = nil }

    private func showAppMenu(at point: CGPoint) -> Bool {
        let r = menuTargetRect ?? CGRect(origin: point, size: .zero)
        appMenu.rootContentBounds = { r }
        appMenu.systemItems = { [weak self] in self?.systemMenuItems() ?? [] }
        return appMenu.show(client?.inputNode)
    }
    private func systemMenuItems() -> [TextContextMenuItem] {
        var items: [TextContextMenuItem] = []
        func add(_ key: TextContextMenuKeys, _ selector: Selector, _ action: @escaping (TextInputHostView) -> Void) {
            if canPerformAction(selector, withSender: nil) { items.append(textContextMenuSystemItem(key) { [weak self] in if let self { action(self) } }) }
        }
        add(.cut, #selector(cut(_:))) { $0.cut(nil) }
        add(.copy, #selector(copy(_:))) { $0.copy(nil) }
        add(.paste, #selector(paste(_:))) { $0.paste(nil) }
        add(.selectAll, #selector(selectAll(_:))) { $0.selectAll(nil); $0.showEditMenu(at: $0.menuTargetRect?.origin ?? .zero, targetRect: $0.menuTargetRect) }
        return items
    }
    /// A right click with the app's own dropdown menu; false without one.
    func showDropdownMenu(at rootPoint: CGPoint) -> Bool {
        client?.inputNode?.showTextContextMenuOnSecondaryClick(rootPoint) { [weak self] in self?.systemMenuItems() ?? [] } ?? false
    }

    /// UIKit centers the menu above the whole selection (flipping below it near the top of the screen)
    /// instead of pinning its arrow to the source point.
    func editMenuInteraction(_ interaction: UIEditMenuInteraction, targetRectFor configuration: UIEditMenuConfiguration) -> CGRect {
        if let menuTargetRect { return menuTargetRect }
        guard let c = client, let l = c.inputLayout, c.inputSelection.length > 0 else {
            return CGRect(origin: configuration.sourcePoint, size: CGSize(width: 1, height: 1))
        }
        let sel = c.inputSelection
        let rects = l.getSelectionRects(c.d(sel.location), c.d(NSMaxRange(sel)))
        guard let first = rects.first else {
            return CGRect(origin: configuration.sourcePoint, size: CGSize(width: 1, height: 1))
        }
        var u = first
        for r in rects.dropFirst() { u = u.union(r) }
        let g = u.offsetBy(dx: origin.x, dy: origin.y)
        // Clear the top lollipop knob by 6 pt.
        return CGRect(x: g.minX, y: g.minY - 6, width: g.width, height: g.height + 6)
    }

    /// Standard actions plus Look Up and Share for a selection (what UITextView's menu adds).
    func editMenuInteraction(_ interaction: UIEditMenuInteraction, menuFor configuration: UIEditMenuConfiguration,
                             suggestedActions: [UIMenuElement]) -> UIMenu? {
        guard let c = client, c.inputSelection.length > 0, !c.inputSecure else { return UIMenu(children: withOwnItems(suggestedActions)) }
        let selected = text.substring(with: c.inputSelection)
        // A tapped misspelled word offers replacements and nothing else, as UIKit.
        if let guesses = c.inputCorrections {
            if guesses.isEmpty {
                return UIMenu(children: [UIAction(title: NSLocalizedString("No Replacements Found", comment: ""),
                                                  attributes: .disabled) { _ in }])
            }
            let range = c.inputSelection
            return UIMenu(children: guesses.map { guess in
                UIAction(title: guess) { [weak self] _ in self?.client?.inputCorrect(range, word: selected, with: guess) }
            })
        }
        var extra: [UIMenuElement] = []
        #if !targetEnvironment(macCatalyst)
        if UIReferenceLibraryViewController.dictionaryHasDefinition(forTerm: selected) || selected.count < 40 {
            extra.append(UIAction(title: NSLocalizedString("Look Up", comment: "")) { [weak self] _ in
                self?.presentFromHost(UIReferenceLibraryViewController(term: selected))
            })
        }
        #endif
        if let translate = TranslateAction.make(selected, present: { [weak self] in self?.presentFromHost($0) }) { extra.append(translate) }
        extra.append(UIAction(title: NSLocalizedString("Share…", comment: "")) { [weak self] _ in
            guard let self else { return }
            let vc = UIActivityViewController(activityItems: [selected], applicationActivities: nil)
            vc.popoverPresentationController?.sourceView = self
            vc.popoverPresentationController?.sourceRect = CGRect(origin: configuration.sourcePoint, size: CGSize(width: 1, height: 1))
            self.presentFromHost(vc)
        })
        return UIMenu(children: withOwnItems(suggestedActions + extra))
    }
    /// With the app's items and without those it filters out. UIKit groups its own: Cut, Copy, Paste are commands inside menus.
    private func withOwnItems(_ actions: [UIMenuElement]) -> [UIMenuElement] {
        guard let node = client?.inputNode else { return actions }
        let keys: [Selector: TextContextMenuKeys] = [#selector(cut(_:)): .cut, #selector(copy(_:)): .copy, #selector(paste(_:)): .paste, #selector(selectAll(_:)): .selectAll]
        let kept = node.collectTextContextMenuData(own: Array(keys.values)).components.filter { !($0 is TextContextMenuItem) }.map(\.key)
        func filter(_ e: UIMenuElement) -> UIMenuElement? {
            if let m = e as? UIMenu { return m.replacingChildren(m.children.compactMap(filter)) }
            if let k = (e as? UICommand).flatMap({ keys[$0.action] }), !kept.contains(AnyHashable(k)) { return nil }
            return e
        }
        let system = kept.filter { $0 != TextContextMenuSeparator.shared.key }.count == keys.count ? actions : actions.compactMap(filter)
        return system + node.editMenu([]) { [weak self] in self?.hideEditMenu() }
    }
    #endif

    func presentFromHost(_ vc: UIViewController) {
        var top = window?.rootViewController
        while let p = top?.presentedViewController { top = p }
        top?.present(vc, animated: true)
    }
}

/// One item of the bar above the keyboard (SwiftUI's `ToolbarItemGroup(placement: .keyboard)`).
public struct KeyboardToolbarItem {
    public var title: String?
    public var systemImage: String?
    public var enabled: Bool
    public var action: () -> Void
    public init(title: String? = nil, systemImage: String? = nil, enabled: Bool = true, action: @escaping () -> Void) {
        self.title = title; self.systemImage = systemImage; self.enabled = enabled; self.action = action
    }
}

/// The keyboard toolbar items currently declared (collected by the app UI's `KeyboardToolbar`); read when
/// a field becomes first responder to build its `inputAccessoryView`.
public final class KeyboardToolbarItems {
    public static let shared = KeyboardToolbarItems()
    public private(set) var items: [KeyboardToolbarItem] = []
    public func replace(_ items: [KeyboardToolbarItem]) { self.items = items }
}

final class TextInputService {
    weak var view: UIView?
    private(set) lazy var host: TextInputHostView = {
        let h = TextInputHostView(frame: view?.bounds ?? .zero)
        h.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view?.addSubview(h)
        h.offer = { [weak self] key, mods in
            (self?.view as? ComposeView)?.focusOwner.dispatchKeyEvent(KeyEvent(key: key, type: .keyDown, shift: mods.contains(.shift),
                                                                                alt: mods.contains(.alternate), meta: mods.contains(.command))) ?? false
        }
        h.onResigned = { [weak self] in (self?.view as? ComposeView)?.focusOwner.clearFocus(force: true) }
        return h
    }()
    init(view: UIView) { self.view = view }

    func show() { if host.client != nil, !host.isFirstResponder { _ = host.becomeFirstResponder() } }

    func start(_ client: PlatformTextInputClient, showKeyboard: Bool = true) {
        let h = host
        h.customInputAccessoryView = Self.keyboardAccessory(for: h)
        #if !os(tvOS)
        Self.assist(h, client.inputOptions.platformImeOptions)
        #endif
        #if !os(tvOS)
        h.supportsAdaptiveImageGlyph = client.inputEditable && client.inputNode?.receiveContentConfiguration() != nil
        #endif
        if h.client !== client {
            h.client = client
            if h.isFirstResponder { h.reloadInputViews() }
        }
        if showKeyboard, !h.isFirstResponder { _ = h.becomeFirstResponder() }
    }

    #if !os(tvOS)
    /// The field's own buttons in the iPad's shortcuts bar.
    private static func assist(_ host: TextInputHostView, _ options: PlatformImeOptions?) {
        func groups(_ items: [KeyboardToolbarItem]) -> [UIBarButtonItemGroup] {
            guard !items.isEmpty else { return [] }
            let buttons = items.map { item in
                let b = UIBarButtonItem(title: item.title, image: item.systemImage.flatMap { UIImage(systemName: $0) },
                                        primaryAction: UIAction { _ in MainActor.assumeIsolated { item.action() } })
                b.isEnabled = item.enabled
                return b
            }
            return [UIBarButtonItemGroup(barButtonItems: buttons, representativeItem: nil)]
        }
        host.inputAssistantItem.leadingBarButtonGroups = groups(options?.leading ?? [])
        host.inputAssistantItem.trailingBarButtonGroups = groups(options?.trailing ?? [])
    }
    #endif

    /// The bar above the keyboard: a 44 pt UIToolbar (the system Liquid Glass chrome on iOS 26) with the
    /// collected items spread out and a Done button; nil when none were declared, so the system keyboard
    /// shows alone.
    private static func keyboardAccessory(for host: TextInputHostView) -> UIView? {
        #if os(tvOS)
        return nil                      // a TV's keyboard is a screen of its own
        #else
        let items = KeyboardToolbarItems.shared.items
        guard !items.isEmpty else { return nil }
        let bar = UIToolbar(frame: CGRect(x: 0, y: 0, width: max(320, UIScreen.main.bounds.width), height: 44))
        bar.autoresizingMask = [.flexibleWidth]
        bar.isTranslucent = true
        var barItems: [UIBarButtonItem] = []
        for item in items {
            let enabled = item.enabled
            let action = UIAction { _ in guard enabled else { return }; MainActor.assumeIsolated { item.action() } }
            let btn: UIBarButtonItem
            if let symbol = item.systemImage, let image = UIImage(systemName: symbol) {
                btn = UIBarButtonItem(image: image, primaryAction: action)
            } else {
                btn = UIBarButtonItem(title: item.title, primaryAction: action)
            }
            btn.isEnabled = enabled
            barItems.append(btn)
            barItems.append(.flexibleSpace())
        }
        let doneBtn = UIBarButtonItem(title: NSLocalizedString("Done", comment: ""),
                                      primaryAction: UIAction { _ in _ = host.resignFirstResponder() })
        doneBtn.style = .done
        barItems.append(doneBtn)
        bar.items = barItems
        return bar
        #endif
    }

    func stop(_ client: PlatformTextInputClient) {
        guard host.client === client else { return }
        host.hideEditMenu()
        let wasFirst = host.isFirstResponder
        host.client = nil
        if wasFirst {
            _ = host.resignFirstResponder()
            _ = view?.becomeFirstResponder()   // keep hardware-keyboard focus handling in ComposeView
        }
    }
    var isTyping: Bool { host.client != nil && host.isFirstResponder }
    func isActive(_ client: PlatformTextInputClient) -> Bool { host.client === client }
    func willChange(_ client: PlatformTextInputClient) { if host.client === client { host.clientWillChange() } }
    func notifyChanged(_ client: PlatformTextInputClient) { if host.client === client { host.clientDidChange() } }
    func showMenu(_ client: PlatformTextInputClient, at p: CGPoint, targetRect: CGRect? = nil) {
        if host.client === client { host.showEditMenu(at: p, targetRect: targetRect) }
    }
    func hideMenu() { host.hideEditMenu() }
    func showDropdownMenu(_ client: PlatformTextInputClient, at p: CGPoint) -> Bool { host.client === client && host.showDropdownMenu(at: p) }
}

let LocalTextInputService = staticCompositionLocalOf { nil as TextInputService? }
#endif

#if canImport(UIKit)
/// UndoManager facade over a text field's UndoState (Compose keeps its own undo history; iOS asks for an
/// UndoManager for shake-to-undo and the three-finger gestures).
final class ClientUndoManager: UndoManager {
    private weak var host: TextInputHostView?
    init(host: TextInputHostView) { self.host = host; super.init() }
    override var canUndo: Bool { host?.client?.inputCanUndo ?? false }
    override var canRedo: Bool { host?.client?.inputCanRedo ?? false }
    override func undo() { host?.undoCmd() }
    override func redo() { host?.redoCmd() }
    override var undoActionName: String { NSLocalizedString("Typing", comment: "") }
    override var redoActionName: String { NSLocalizedString("Typing", comment: "") }
    override var undoMenuItemTitle: String { NSLocalizedString("Undo Typing", comment: "") }
    override var redoMenuItemTitle: String { NSLocalizedString("Redo Typing", comment: "") }
}
#endif

#if canImport(UIKit)
/// The words of a text, for the keys that go by word and for taps.
enum TextWords {
    /// The words of `text` and what else is a stop, in order.
    private static func each(_ text: NSString, _ found: @escaping (NSRange) -> Bool) {
        var at = 0, going = true
        text.enumerateSubstrings(in: NSRange(location: 0, length: text.length), options: [.byWords, .substringNotRequired]) { _, r, _, stop in
            going = between(text, NSRange(location: at, length: r.location - at), found) && found(r)
            at = NSMaxRange(r)
            if !going { stop.pointee = true }
        }
        if going { _ = between(text, NSRange(location: at, length: text.length - at), found) }
    }
    /// What else is a stop between two words: an emoji, and signs that stand alone between spaces (a dash). False when `found` has enough.
    private static func between(_ text: NSString, _ range: NSRange, _ found: @escaping (NSRange) -> Bool) -> Bool {
        var going = true, signs: NSRange?
        guard range.length > 0 else { return going }
        func alone(_ r: NSRange) -> Bool { (r.location == 0 || isSpace(text, r.location - 1)) && (NSMaxRange(r) == text.length || isSpace(text, NSMaxRange(r))) }
        text.enumerateSubstrings(in: range, options: .byComposedCharacterSequences) { s, r, _, stop in
            guard let first = s?.unicodeScalars.first else { return }
            let isEmoji = first.properties.isEmojiPresentation || first.properties.isEmoji && r.length > 1
            if isEmoji || first.properties.isWhitespace {
                if let k = signs, alone(k) { going = found(k) }
                signs = nil
                if going, isEmoji { going = found(r) }
            } else { signs = signs.map { NSUnionRange($0, r) } ?? r }
            if !going { stop.pointee = true }
        }
        if going, let k = signs, alone(k) { going = found(k) }
        return going
    }
    private static func isSpace(_ text: NSString, _ i: Int) -> Bool { UnicodeScalar(text.character(at: i))?.properties.isWhitespace == true }
    private static func isWord(_ text: NSString, _ i: Int) -> Bool {
        text.substring(with: text.rangeOfComposedCharacterSequence(at: i)).unicodeScalars.first.map { $0.properties.isAlphabetic || $0.properties.numericType != nil } ?? false
    }
    /// What is pasted, with a space where it would run into a word before or after it, as UIKit's smart insertion: inside a word on both sides.
    static func apart(_ pasted: String, over r: NSRange, in text: NSString) -> String {
        let new = pasted as NSString, end = NSMaxRange(r)
        guard new.length > 0 else { return pasted }
        let before = r.location > 0 && isWord(text, r.location - 1), after = end < text.length && isWord(text, end)
        return (before && isWord(new, 0) ? " " : "") + pasted + (after && isWord(new, new.length - 1) ? " " : "")
    }
    /// Where the cursor at `o` goes by a word: the start of the one before, or the end of the next.
    static func stop(from o: Int, back: Bool, in text: NSString) -> Int {
        var to = back ? 0 : text.length
        each(text) { r in
            if back { if r.location < o { to = r.location }; return r.location < o }
            if NSMaxRange(r) > o { to = NSMaxRange(r); return false }
            return true
        }
        return to
    }
    /// Where a tap nearest to the place `o` puts the cursor, as measured in UITextView (iOS 26.5, `testWhereTapsGo`): at the word's start for
    /// its first letter, at its end from the second on, and from its end over a space to the next word.
    static func tapped(_ o: Int, in text: NSString) -> Int {
        if let w = around(o, in: text) {
            return o <= NSMaxRange(text.rangeOfComposedCharacterSequence(at: w.location)) ? w.location : NSMaxRange(w)
        }
        return o > 0 && o < text.length && isWord(text, o - 1) && text.character(at: o) == 0x20 ? o + 1 : o
    }
    /// The word that has `o` inside it, not at an edge. None where words aren't set apart by spaces: there a tap goes between any two letters.
    static func around(_ o: Int, in text: NSString) -> NSRange? {
        guard o > 0, o < text.length else { return nil }
        let line = text.paragraphRange(for: NSRange(location: o, length: 0))
        var word: NSRange?
        text.enumerateSubstrings(in: line, options: [.byWords, .substringNotRequired]) { _, r, _, stop in
            if r.location < o, o < NSMaxRange(r) { word = r }
            if NSMaxRange(r) >= o { stop.pointee = true }
        }
        return word.flatMap { text.substring(with: $0).unicodeScalars.contains { $0.value >= 0x2E80 } ? nil : $0 }
    }
}

/// Apple's own finds lines by where the cursor stands, and took the place behind an emoji for the start of one (Control-A).
private final class LineTokenizer: UITextInputStringTokenizer {
    private weak var host: TextInputHostView?
    init(_ host: TextInputHostView) { self.host = host; super.init(textInput: host) }

    private static func isBack(_ d: UITextDirection) -> Bool {
        d.rawValue == UITextStorageDirection.backward.rawValue || d.rawValue == UITextLayoutDirection.left.rawValue || d.rawValue == UITextLayoutDirection.up.rawValue
    }
    override func position(from position: UITextPosition, toBoundary granularity: UITextGranularity, inDirection direction: UITextDirection) -> UITextPosition? {
        guard granularity == .line || granularity == .paragraph, let r = host?.unit(at: position, line: granularity == .line) else {
            return super.position(from: position, toBoundary: granularity, inDirection: direction)
        }
        return Self.isBack(direction) ? r.start : r.end
    }
}
#endif

#if canImport(UIKit) && canImport(Translation) && canImport(SwiftUI) && !targetEnvironment(macCatalyst) && !os(tvOS)
import SwiftUI
import Translation

/// "Translate" edit-menu item: the system translation sheet (Translation framework, iOS 17.4+).
enum TranslateAction {
    static func make(_ text: String, present: @escaping (UIViewController) -> Void) -> UIAction? {
        guard #available(iOS 17.4, *) else { return nil }
        return UIAction(title: NSLocalizedString("Translate", comment: "")) { _ in
            let vc = UIHostingController(rootView: TranslationSheetHost(text: text))
            vc.view.backgroundColor = .clear
            vc.modalPresentationStyle = .overFullScreen
            present(vc)
        }
    }
}

@available(iOS 17.4, *)
private struct TranslationSheetHost: SwiftUI.View {
    let text: String
    @State private var shown = false
    @Environment(\.dismiss) private var dismiss
    var body: some SwiftUI.View {
        SwiftUI.Color.clear
            .translationPresentation(isPresented: $shown, text: text)
            .onAppear { shown = true }
            .onChange(of: shown) { _, now in if now == false { dismiss() } }
    }
}
#elseif canImport(UIKit)
enum TranslateAction {
    static func make(_ text: String, present: @escaping (UIViewController) -> Void) -> UIAction? { nil }
}
#endif
