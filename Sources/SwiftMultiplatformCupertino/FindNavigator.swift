#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

// Find and replace in a TextEditor. The bar with the field, the count and the arrows is the system's (`UIFindInteraction`); searching, marking and
// replacing in Compose's text is here. Colours and shapes from SwiftUI's TextEditor (iOS 26.5).

/// What a TextEditor tells its text field about finding.
final class FindOptions: TextFind {
    var isPresented: Binding<Bool>?
    var replaces = true
    func marks(_ c: TextFieldController, _ bringer: BringIntoViewRequester, file: StaticString, line: UInt, column: UInt) -> (any TextFindMarks)? {
        rememberFindMarks(self, c, bringer, file: file, line: line, column: column)
    }
}

enum FindLook {
    /// The page darkens, found words stay light, the chosen one is yellow.
    static let dim = Color(0, 0, 0, 0.2), chosen = Color(1, 217 / 255, 0), radius: CGFloat = 5, reach: CGFloat = 3
}

/// The words that are marked, and what draws them.
final class FindMarks: TextFindMarks {
    var dim: Color { FindLook.dim }
    let chosen = mutableStateOf(Optional<NSRange>.none), shown = mutableStateOf(false)
    /// A set and a count that drawing reads: the system decorates the matches one by one.
    var found = Set<NSRange>()
    let revision = mutableStateOf(0)

    /// Matches of `query` in `text`; `word`: 0 anywhere, 1 where a word begins, 2 whole words.
    static func matches(_ query: String, in text: String, options: NSString.CompareOptions, word: Int) -> [NSRange] {
        let s = text as NSString
        guard !query.isEmpty else { return [] }
        let letters = CharacterSet.alphanumerics
        func isLetter(_ i: Int) -> Bool {       // the whole character: half of a surrogate pair is no scalar
            i >= 0 && i < s.length && s.substring(with: s.rangeOfComposedCharacterSequence(at: i)).unicodeScalars.first.map(letters.contains) == true
        }
        var out: [NSRange] = [], at = 0
        while at < s.length {
            let r = s.range(of: query, options: options.subtracting([.backwards, .anchored]), range: NSRange(location: at, length: s.length - at))
            guard r.location != NSNotFound, r.length > 0 else { break }
            if word == 0 || !isLetter(r.location - 1) && (word == 1 || !isLetter(NSMaxRange(r))) { out.append(r); at = NSMaxRange(r) } else { at = r.location + 1 }
        }
        return out
    }

    /// Behind the text: `offset` from the text's coordinates to the field's.
    func draw(_ s: DrawScope, _ c: TextFieldController, offset: CGPoint, light: Color) {
        guard shown.value, let l = c.layout else { return }
        func mark(_ r: NSRange, _ color: Color, _ reach: CGFloat) {
            guard NSMaxRange(r) <= (c.state.text as NSString).length else { return }
            for q in l.getSelectionRects(c.d(r.location), c.d(NSMaxRange(r))) {
                s.drawRoundRect(color, topLeft: CGPoint(x: q.minX + offset.x - reach, y: q.minY + offset.y - reach / 2),
                                size: CGSize(width: q.width + 2 * reach, height: q.height + reach), cornerRadius: FindLook.radius)
            }
        }
        _ = revision.value
        for r in found where r != chosen.value { mark(r, light, 2) }
        if let r = chosen.value { mark(r, FindLook.chosen, FindLook.reach) }
    }
}

#if !os(tvOS)
/// The view behind the system's find bar: it has no look of its own.
final class FindHostView: UIView, TextFinder, UITextSearching, UIFindInteractionDelegate {
    typealias DocumentIdentifier = AnyHashable
    private(set) var interaction: UIFindInteraction!
    weak var controller: TextFieldController?
    let marks: FindMarks
    var options: FindOptions?
    /// Scrolls a range of the text into view.
    var show: ((NSRange) -> Void)?
    private var replacing = false, searched = ""

    init(_ c: TextFieldController, _ marks: FindMarks) {
        controller = c; self.marks = marks
        super.init(frame: .zero)
        isAccessibilityElement = false
        interaction = UIFindInteraction(sessionDelegate: self)
        addInteraction(interaction)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool { false }

    func present(replace: Bool = false) { interaction.presentFindNavigator(showingReplace: replace && supportsTextReplacement) }
    func dismiss() { if interaction.isFindNavigatorVisible { interaction.dismissFindNavigator() } }
    /// The text changed under the results.
    func textChanged() {
        guard let c = controller, !replacing, interaction.isFindNavigatorVisible, c.state.text != searched else { return }
        searched = c.state.text
        interaction.activeFindSession?.invalidateFoundResults()
    }

    // MARK: UIFindInteractionDelegate
    func findInteraction(_ interaction: UIFindInteraction, sessionFor view: UIView) -> UIFindSession? { UITextSearchingFindSession(searchableObject: self) }
    func findInteraction(_ interaction: UIFindInteraction, didBegin session: UIFindSession) {
        marks.shown.value = true
        if options?.isPresented?.wrappedValue == false { options?.isPresented?.wrappedValue = true }
    }
    func findInteraction(_ interaction: UIFindInteraction, didEnd session: UIFindSession) {
        clearAllDecoratedFoundText(); marks.shown.value = false
        if options?.isPresented?.wrappedValue == true { options?.isPresented?.wrappedValue = false }
    }

    // MARK: UITextSearching
    private var text: String { controller?.state.text ?? "" }
    /// Where the search begins: at the caret, or at the top of a text nobody has typed in.
    var selectedTextRange: UITextRange? { controller.map { guard $0.wasFocused else { return TextRng(0, 0) };
        return TextRng($0.inputSelection.location, NSMaxRange($0.inputSelection)) } }
    var selectedTextSearchDocument: AnyHashable? { nil }
    var supportsTextReplacement: Bool { options?.replaces != false && controller?.editable == true }
    func compare(_ foundRange: UITextRange, toRange: UITextRange, document: AnyHashable?) -> ComparisonResult {
        guard let a = foundRange as? TextRng, let b = toRange as? TextRng, a.a != b.a else { return .orderedSame }
        return a.a < b.a ? .orderedAscending : .orderedDescending
    }
    func performTextSearch(queryString: String, options: UITextSearchOptions, resultAggregator: UITextSearchAggregator<AnyHashable>) {
        searched = text
        for r in FindMarks.matches(queryString, in: text, options: options.stringCompareOptions, word: options.wordMatchMethod.rawValue) {
            resultAggregator.foundRange(TextRng(r.location, NSMaxRange(r)), searchString: queryString, document: AnyHashable(0))
        }
        resultAggregator.finishedSearching()
    }
    func decorate(foundTextRange: UITextRange, document: AnyHashable?, usingStyle style: UITextSearchFoundTextStyle) {
        guard let r = (foundTextRange as? TextRng)?.ns else { return }
        switch style {
        case .found: if marks.chosen.untrackedValue == r { marks.chosen.value = nil }; if marks.found.insert(r).inserted { marks.revision.value += 1 }
        case .highlighted: marks.chosen.value = r
        default: if marks.found.remove(r) != nil { marks.revision.value += 1 }; if marks.chosen.untrackedValue == r { marks.chosen.value = nil }
        }
    }
    func clearAllDecoratedFoundText() { marks.found = []; marks.revision.value += 1; marks.chosen.value = nil }
    func willHighlight(foundTextRange: UITextRange, document: AnyHashable?) {}
    func scrollRangeToVisible(_ range: UITextRange, inDocument: AnyHashable?) { if let r = (range as? TextRng)?.ns { show?(r) } }
    func shouldReplace(foundTextRange: UITextRange, document: AnyHashable?, withText: String) -> Bool { supportsTextReplacement }
    func replace(foundTextRange: UITextRange, document: AnyHashable?, withText new: String) {
        guard let r = (foundTextRange as? TextRng)?.ns, NSMaxRange(r) <= (text as NSString).length else { return }
        put(r, new)
    }
    func replaceAll(queryString: String, options: UITextSearchOptions, withText new: String) {
        let all = FindMarks.matches(queryString, in: text, options: options.stringCompareOptions, word: options.wordMatchMethod.rawValue)
        guard let first = all.first, let last = all.last else { return }
        // One change, so that one undo brings everything back.
        let part = NSRange(location: first.location, length: NSMaxRange(last) - first.location), s = NSMutableString(string: (text as NSString).substring(with: part))
        for r in all.reversed() { s.replaceCharacters(in: NSRange(location: r.location - first.location, length: r.length), with: new) }
        put(part, s as String)
    }
    private func put(_ r: NSRange, _ new: String) {
        replacing = true; defer { replacing = false }
        clearAllDecoratedFoundText()
        controller?.inputReplace(r, new, selection: NSRange(location: r.location + (new as NSString).length, length: 0), marked: nil, typing: false)
        searched = text
    }
}
#endif

/// The find bar of one text field, in the view that shows it. nil where there is nothing to find in, and on a TV.
func rememberFindMarks(_ options: FindOptions, _ c: TextFieldController, _ bringer: BringIntoViewRequester, file: StaticString, line: UInt, column: UInt) -> FindMarks? {
    #if os(tvOS)
    return nil
    #else
    let view = LocalView.current
    let host = remember(file: file, line: line, column: column) { FindHostView(c, FindMarks()) }
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    host.options = options
    c.find = host
    host.show = { [weak c, weak bringer] r in
        _ = scope.launch { @MainActor in
            guard let c, let bringer, let field = bringer.frame, let l = c.layout, let q = l.getSelectionRects(c.d(r.location), c.d(NSMaxRange(r))).first else { return }
            // The field's own lines first; they are laid out in the next frame.
            let before = c.scrollState.valueState.untrackedValue
            c.show(q)
            let moved = c.scrollState.valueState.untrackedValue - before
            await bringer.bringIntoView(q.offsetBy(dx: c.textOrigin.x - field.minX, dy: c.textOrigin.y - field.minY - moved).insetBy(dx: 0, dy: -24))
        }
    }
    DisposableEffect(ObjectIdentifier(host), file: file, line: line, column: column) { [weak view] in
        view?.addSubview(host)
        return { host.dismiss(); host.removeFromSuperview() }
    }
    let wanted = options.isPresented?.wrappedValue
    LaunchedEffect(wanted, file: file, line: line, column: column &+ 21) { _ in
        if wanted == true { host.present() } else if wanted == false { host.dismiss() }
    }
    SideEffect { host.textChanged() }
    return host.marks
    #endif
}
#endif
