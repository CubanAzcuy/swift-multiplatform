#if canImport(UIKit)
import UIKit

// The iOS side of Compose's AndroidComposeViewAccessibilityDelegateCompat: semantics nodes become
// UIAccessibilityElements of the ComposeView (VoiceOver, Switch Control, Voice Control, Full Keyboard
// Access, UI tests via accessibilityIdentifier = testTag).

final class SemanticsAccessibilityElement: UIAccessibilityElement {
    private(set) var node: SemanticsNode
    weak var view: ComposeView?
    /// What the semantics make of it; an element under alpha 0 is none (Compose's isTransparent), asked each time
    /// because a layer's alpha changes without the semantics changing.
    private(set) var isElement = false
    override var isAccessibilityElement: Bool {
        get { isElement && !node.isTransparent && view?.accessibilityBridge?.isCovered(node.id) != true }
        set { isElement = newValue }
    }

    init(node: SemanticsNode, view: ComposeView, container: Any) {
        self.node = node
        self.view = view
        super.init(accessibilityContainer: container)
        configure(node)
    }

    /// Re-targets a reused element (same layout node) at the rebuilt semantics: VoiceOver keeps its focus
    /// on the same object across rebuilds (scrolling, state changes).
    func configure(_ node: SemanticsNode) {
        self.node = node
        let c = node.config
        accessibilityContainerType = .none
        isAccessibilityElement = !c.isEmptyForAccessibility || !node.children.isEmpty && c.contentDescription != nil
        accessibilityLabel = label(c)
        if let spoken = spokenLabel(c) { accessibilityAttributedLabel = spoken }
        accessibilityValue = value(c)
        accessibilityTraits = traits(c)
        accessibilityIdentifier = c.testTag
        accessibilityFrameInContainerSpace = node.boundsInRoot
        accessibilityHint = c.error ?? c.hint ?? (c.editableText == nil ? c.hintText : nil)
        accessibilityUserInputLabels = c.onClick?.label.map { [$0] }
        accessibilityCustomActions = customActions(c)
        if c.isHeading { accessibilityTraits.insert(.header) }
        if c.isTraversalGroup { accessibilityContainerType = .semanticGroup }
        // Lists and grids: VoiceOver announces "list start/end" and the item's position.
        if c.collectionInfo != nil { accessibilityContainerType = .list }
        if let title = c.paneTitle { accessibilityLabel = title }
    }

    private func label(_ c: SemanticsPropertyReceiver) -> String? {
        var parts: [String] = []
        if let d = c.contentDescription { parts.append(d) }
        // A text the description already says (a tab's name under its symbol) is not said again, as TalkBack doesn't.
        if c.editableText == nil { parts += c.text.filter { t in c.contentDescription.map { $0 != t && !$0.hasPrefix(t + ", ") } ?? true } }
        // A field is named by its placeholder, filled or not.
        else if parts.isEmpty, let p = c.textPlaceholder ?? c.hintText { parts.append(p) }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    /// The same label where one of its texts, its own or a merged child's, has a TtsAnnotation.
    private func spokenLabel(_ c: SemanticsPropertyReceiver) -> NSAttributedString? {
        guard c.editableText == nil, let texts = c.getOrNull(SemanticsProperties.Text), texts.contains(where: { !$0.ttsAnnotations.isEmpty }) else { return nil }
        let out = NSMutableAttributedString(string: c.contentDescription ?? "")
        for t in texts {
            if out.length > 0 { out.append(NSAttributedString(string: ", ")) }
            out.append(t.spokenLabel())
        }
        return out
    }

    private func value(_ c: SemanticsPropertyReceiver) -> String? {
        if let s = c.stateDescription { return s }
        if let e = c.editableText { return e.isEmpty ? nil : c.isPassword ? String(repeating: "•", count: e.count) : e }
        if let t = c.toggleableState {
            switch t { case .on: return "1"; case .off: return "0"; case .indeterminate: return "2" }
        }
        if let p = c.progressBarRangeInfo, p.range.upperBound > p.range.lowerBound {
            let f = (p.current - p.range.lowerBound) / (p.range.upperBound - p.range.lowerBound)
            return NumberFormatter.localizedString(from: NSNumber(value: f), number: .percent)
        }
        return nil
    }

    private func traits(_ c: SemanticsPropertyReceiver) -> UIAccessibilityTraits {
        var t: UIAccessibilityTraits = []
        switch c.role {
        case .button?, .dropdownList?: t.insert(.button)
        case .checkbox?, .switch?:
            t.insert(.button)
            if #available(iOS 17.0, *) { t.insert(.toggleButton) }
        case .radioButton?, .tab?: t.insert(.button)
        case .image?: t.insert(.image)
        case nil: if c.onClick != nil { t.insert(.button) }
        default: if c.onClick != nil { t.insert(.button) }
        }
        if c.selected == true || c.toggleableState == .on && c.role == .radioButton { t.insert(.selected) }
        if c.isDisabled { t.insert(.notEnabled) }
        if c.setProgress != nil { t.insert(.adjustable) }
        if c.liveRegion != nil { t.insert(.updatesFrequently) }
        if c.editableText != nil { t.formUnion(Self.fieldTraits(c)) }
        if c.text.isEmpty == false, c.onClick == nil, c.role == nil { t.insert(.staticText) }
        return t
    }

    /// The traits UIKit's own fields carry (what VoiceOver and XCUITest know a text field by has no public name).
    private static func fieldTraits(_ c: SemanticsPropertyReceiver) -> UIAccessibilityTraits {
        c.isMultilineText ? viewTraits : c.isSearchField ? plainTraits.union(.searchField) : c.isPassword ? secureTraits : plainTraits
    }
    private static let viewTraits = UITextView().accessibilityTraits, plainTraits = UITextField().accessibilityTraits
    private static let secureTraits = { let f = UITextField(); f.isSecureTextEntry = true; return f.accessibilityTraits }()

    private func customActions(_ c: SemanticsPropertyReceiver) -> [UIAccessibilityCustomAction] {
        var out = c.customActions.map { a in UIAccessibilityCustomAction(name: a.label) { _ in a.action() } }
        if let l = c.onLongClick { out.append(UIAccessibilityCustomAction(name: l.label ?? "Long press") { _ in l.action?() ?? false }) }
        if let e = c.expand { out.append(UIAccessibilityCustomAction(name: e.label ?? "Expand") { _ in e.action?() ?? false }) }
        if let e = c.collapse { out.append(UIAccessibilityCustomAction(name: e.label ?? "Collapse") { _ in e.action?() ?? false }) }
        return out
    }

    override var accessibilityFrame: CGRect {
        get {
            guard let v = view else { return .zero }
            // Live position: nodes that only move (offset lambdas, drags, scrolling) don't rebuild semantics.
            let r = node.layoutNode.map { $0.shownRect($0.semanticsRect(node.config), upTo: node.config.boundsElementIndex) } ?? node.boundsInRoot
            return UIAccessibility.convertToScreenCoordinates(r, in: v)
        }
        set {}
    }

    override func accessibilityActivate() -> Bool {
        if let a = node.config.onClick { return a.action?() ?? false }
        return false
    }

    override func accessibilityIncrement() { adjust(+1) }
    override func accessibilityDecrement() { adjust(-1) }

    private func adjust(_ dir: Float) {
        let c = node.config
        guard let set = c.setProgress, let p = c.progressBarRangeInfo else { return }
        let span = p.range.upperBound - p.range.lowerBound
        let step = p.steps > 0 ? span / Float(p.steps + 1) : span / 10
        _ = set.action?(min(p.range.upperBound, max(p.range.lowerBound, p.current + dir * step)))
    }

    override func accessibilityScroll(_ direction: UIAccessibilityScrollDirection) -> Bool {
        guard node.config.scrollBy != nil else { return false }
        let page = node.boundsInRoot.size
        switch direction {
        case .up: return node.config.scrollOnScreen(0, -page.height * 0.8)
        case .down: return node.config.scrollOnScreen(0, page.height * 0.8)
        case .left: return node.config.scrollOnScreen(-page.width * 0.8, 0)
        case .right: return node.config.scrollOnScreen(page.width * 0.8, 0)
        default: return false
        }
    }

    // Container role (lists/grids): iOS's traversal (VoiceOver, XCUITest) asks through these methods.
    var children: [SemanticsAccessibilityElement] = []
    override func accessibilityElementCount() -> Int { children.count }
    override func accessibilityElement(at index: Int) -> Any? { index < children.count ? children[index] : nil }
    override func index(ofAccessibilityElement element: Any) -> Int {
        children.firstIndex { $0 === element as AnyObject } ?? NSNotFound
    }
    override var accessibilityElements: [Any]? { get { children.isEmpty ? nil : children } set {} }

    override func accessibilityPerformEscape() -> Bool {
        node.config.dismiss?.action?() ?? false
    }

    override func accessibilityElementDidBecomeFocused() {
        _ = node.config.requestFocus?.action?()
        scrollIntoContainer()
    }

    /// Like UITableView: an item outside (or partly outside) its scrollable list is scrolled in when VoiceOver
    /// or Switch Control moves to it (beyond-bounds items exist for exactly this).
    @discardableResult
    func scrollIntoContainer() -> Bool {
        guard let list = accessibilityContainer as? SemanticsAccessibilityElement,
              list.node.config.scrollBy != nil else { return false }
        let r = node.layoutNode.map { $0.semanticsRect(node.config) } ?? node.boundsInRoot
        let c = list.node.layoutNode.map { $0.semanticsRect(list.node.config) } ?? list.node.boundsInRoot
        func delta(_ lo: CGFloat, _ hi: CGFloat, _ clo: CGFloat, _ chi: CGFloat) -> CGFloat {
            if lo < clo || hi - lo > chi - clo { return lo - clo }    // above, or taller: align the start
            if hi > chi { return hi - chi }
            return 0
        }
        let dx = delta(r.minX, r.maxX, c.minX, c.maxX), dy = delta(r.minY, r.maxY, c.minY, c.maxY)
        guard abs(dx) > 0.5 || abs(dy) > 0.5 else { return false }
        return list.node.config.scrollOnScreen(dx, dy)
    }
}

/// Rebuilds the element list when semantics change (only while assistive tech asks for it).
final class AccessibilityBridge {
    unowned let view: ComposeView
    private var elements: [SemanticsAccessibilityElement] = []
    private weak var focusedHost: TextInputHostView?
    private(set) weak var focusedField: SemanticsAccessibilityElement?
    private var dirty = true
    private var liveValues: [Int32: String] = [:]
    private var paneTitles: Set<String> = []
    /// Elements by layout node, reused across rebuilds (stable identity for VoiceOver focus).
    private var cache: [Int32: SemanticsAccessibilityElement] = [:]

    init(view: ComposeView) { self.view = view }

    private var covered: Set<Int32> = []
    /// What was covered when VoiceOver was last told to look again.
    private var announced: Set<Int32>?
    private var coveredAt: (frame: Int, layout: Int)?

    /// Compose leaves out what something drawn over it hides completely. It is asked here for each element rather than when the list
    /// is made: a layout or a layer that only moves uncovers without changing the semantics. Worked out at most once a frame, and
    /// only while someone reads the elements.
    func isCovered(_ id: Int32) -> Bool {
        let now = (view.renderedFrameCount, view.layoutGeneration)
        if coveredAt.map({ $0 != now }) ?? true {
            coveredAt = now
            covered = coveredNodes()
        }
        return covered.contains(id)
    }

    private var coverQueued = false
    /// `coverMayHaveChanged`, at most every 100 ms and once more after the last frame: it goes through all nodes.
    func queueCoverCheck() {
        guard !coverQueued else { return }
        coverQueued = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.coverQueued = false
            self?.coverMayHaveChanged()
        }
    }

    /// Called after a frame that moved something without changing the semantics: true when that covered or uncovered an element,
    /// and VoiceOver was told.
    @discardableResult
    func coverMayHaveChanged() -> Bool {
        let now = coveredNodes()
        defer { announced = now }
        guard let announced, announced != now else { return false }
        coveredAt = nil
        UIAccessibility.post(notification: .layoutChanged, argument: nil)
        return true
    }

    /// Compose's `getAllUncoveredSemanticsNodesToIntObjectMap`, topmost first, with what is left of the screen.
    private func coveredNodes() -> Set<Int32> {
        let screen = view.bounds
        var free = [screen], out: Set<Int32> = []
        func visit(_ n: SemanticsNode, scrolls: Bool) {
            if n.config.isHiddenFromAccessibility { return }
            let r = n.boundsInRoot.intersection(screen)
            // What a list holds can be scrolled out from under a bar: VoiceOver goes on to it, and it is brought into view.
            if !scrolls, !r.isEmpty, !free.contains(where: { $0.intersects(r) }) { out.insert(n.id) }
            let inside = scrolls || n.config.scrollBy != nil
            for c in n.children.reversed() { visit(c, scrolls: inside) }
            guard !r.isEmpty, !n.isTransparent, !n.config.isEmptyForAccessibility || n.config.isMergingSemanticsOfDescendants else { return }
            free = free.flatMap { a -> [CGRect] in
                let cut = a.intersection(r)
                if cut.isEmpty { return [a] }
                return [CGRect(x: a.minX, y: a.minY, width: a.width, height: cut.minY - a.minY),
                        CGRect(x: a.minX, y: cut.maxY, width: a.width, height: a.maxY - cut.maxY),
                        CGRect(x: a.minX, y: cut.minY, width: cut.minX - a.minX, height: cut.height),
                        CGRect(x: cut.maxX, y: cut.minY, width: a.maxX - cut.maxX, height: cut.height)]
                    .filter { $0.width > 0.5 && $0.height > 0.5 }        // slivers that rounding leaves
            }
        }
        let windows = [view.rootNode.semanticsNodes(mergingEnabled: false)] + view.overlayNodes.map { $0.semanticsNodes(mergingEnabled: false) }
        for roots in windows.reversed() { for n in roots.reversed() { visit(n, scrolls: false) } }
        return out
    }

    func invalidate() { dirty = true }

    var accessibilityElements: [SemanticsAccessibilityElement] {
        if dirty { rebuild() }
        return elements
    }

    private func rebuild() {
        dirty = false
        coveredAt = nil
        var out: [SemanticsAccessibilityElement] = []
        var live: [Int32: String] = [:]
        var panes: Set<String> = []
        var announcements: [NSAttributedString] = []
        var screenChanged = false
        var nextCache: [Int32: SemanticsAccessibilityElement] = [:]
        // The focused field's element is the view that types into it: keyboard focus (XCUITest, VoiceOver) is its.
        var typing: (element: SemanticsAccessibilityElement, host: TextInputHostView)?
        func visit(_ n: SemanticsNode, _ out: inout [SemanticsAccessibilityElement], _ container: Any, field: SemanticsPropertyReceiver? = nil) {
            // A link's box is for the keyboard and tests; VoiceOver has the text (Compose's isAccessibilityIgnoredLink).
            if n.config.isHiddenFromAccessibility || n.config.getOrNull(SemanticsProperties.LinkTestMarker) != nil { return }
            // The text a field draws (its own, or the placeholder) is not an element of its own.
            if let field, n.config.onClick == nil, n.config.editableText == nil, !n.config.text.isEmpty,
               n.config.text.allSatisfy({ $0 == field.editableText || $0 == field.textPlaceholder }) { return }
            let e: SemanticsAccessibilityElement
            if let old = cache[n.id], (old.accessibilityContainer as AnyObject?) === (container as AnyObject) {
                old.configure(n)
                old.children = []
                e = old
            } else {
                e = SemanticsAccessibilityElement(node: n, view: view, container: container)
            }
            nextCache[n.id] = e
            // Lists and grids are real containers (UIAccessibilityContainerType.list): VoiceOver enters them,
            // announces list start/end, and three-finger scrolls reach the container's accessibilityScroll.
            let isCollection = n.config.collectionInfo != nil
            if isCollection { e.isAccessibilityElement = false }
            if n.config.editableText != nil, n.config.focused == true, view.textInputService.isTyping { typing = (e, view.textInputService.host) }
            if e.isElement { out.append(e) }
            if let mode = n.config.liveRegion {
                let text = [e.accessibilityLabel, e.accessibilityValue].compactMap { $0 }.joined(separator: ", ")
                live[n.id] = text
                if let old = liveValues[n.id], old != text, !text.isEmpty {
                    // A polite one waits for what is being said.
                    announcements.append(NSAttributedString(string: text, attributes: mode == .polite ? [.accessibilitySpeechQueueAnnouncement: true] : [:]))
                }
            }
            if let title = n.config.paneTitle {
                panes.insert(title)
                if !paneTitles.contains(title) { screenChanged = true }
            }
            if isCollection {
                var inner: [SemanticsAccessibilityElement] = []
                for c in n.children { visit(c, &inner, e) }
                e.children = inner
                out.append(e)
            } else {
                for c in n.children { visit(c, &out, container, field: n.config.editableText != nil ? n.config : field) }
            }
        }
        // Behind a dialog nothing can be reached.
        let modal = view.overlayNodes.lastIndex { $0.overlay?.focusable == true }
        var windows = modal == nil ? [view.rootNode.semanticsNodes()] : []
        windows += view.overlayNodes[(modal ?? 0)...].map { $0.semanticsNodes() }
        for roots in windows {
            let first = out.count
            for r in roots { visit(r, &out, view) }
            // Compose's reading order (SemanticsSort), within the window and within each list.
            let sorted = SemanticsSort.subtreeSortedByGeometryGrouping(roots,
                isVisible: { !$0.config.isHiddenFromAccessibility },
                isFocusableContainer: { nextCache[$0.id].map { $0.isElement || $0.node.config.collectionInfo != nil } ?? false },
                isRtl: { $0.layoutNode?.layoutDirection == .rtl })
            var order: [Int32: Int] = [:]
            for (i, n) in sorted.enumerated() where order[n.id] == nil { order[n.id] = i }
            func inOrder(_ list: [SemanticsAccessibilityElement]) -> [SemanticsAccessibilityElement] {
                list.enumerated().sorted { (order[$0.element.node.id] ?? .max, $0.offset) < (order[$1.element.node.id] ?? .max, $1.offset) }.map(\.element)
            }
            out.replaceSubrange(first..., with: inOrder(Array(out[first...])))
            for e in nextCache.values where !e.children.isEmpty { e.children = inOrder(e.children) }
        }
        elements = out
        focusedField = typing?.element
        focusedHost?.element = nil
        typing?.host.element = typing?.element
        focusedHost = typing?.host
        cache = nextCache
        liveValues = live
        if screenChanged { UIAccessibility.post(notification: .screenChanged, argument: nil) }
        paneTitles = panes
        for a in announcements { UIAccessibility.post(notification: .announcement, argument: a) }
    }

    private var lastRebuild: CFTimeInterval = 0, rebuildPending = false
    /// Called after a frame whose semantics changed.
    func semanticsChanged() {
        guard UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning || dirty == false else { return }
        dirty = true
        guard UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning, !rebuildPending else { return }
        // At most every 100 ms, as Compose: text that changes every frame would rebuild the tree every frame.
        rebuildPending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0, lastRebuild + 0.1 - CACurrentMediaTime())) { [weak self] in
            guard let self else { return }
            self.rebuildPending = false
            self.lastRebuild = CACurrentMediaTime()
            self.rebuild()
            self.announced = self.coveredNodes()
            UIAccessibility.post(notification: .layoutChanged, argument: nil)
        }
    }
}

extension ComposeView {
    public override var isAccessibilityElement: Bool { get { false } set {} }

    /// Compose's semantics elements, with the visible native interop views (UIDatePicker, UIColorWell,
    /// UISwitch, …) merged in by position: VoiceOver reads and activates them in place, as it would in a
    /// UIKit screen. Without them native controls inside Compose were unreachable by VoiceOver and UI tests.
    public override var accessibilityElements: [Any]? {
        get {
            guard let bridged = accessibilityBridge?.accessibilityElements else { return nil }
            var elements: [Any] = bridged
            // (A field inside a list's container keeps its own element.)
            if let field = accessibilityBridge?.focusedField, let i = bridged.firstIndex(where: { $0 === field }) {
                elements[i] = textInputService.host
            }
            let natives = interopContainers.filter { !$0.isHidden && !$0.frame.isEmpty }.flatMap(\.subviews)
                .filter { !$0.isHidden && $0.alpha > 0.01 }
            guard !natives.isEmpty else { return elements }
            func frame(_ e: Any) -> CGRect {
                if let v = e as? UIView { return v.convert(v.bounds, to: nil) }
                return (e as? UIAccessibilityElement)?.accessibilityFrame ?? .zero
            }
            for v in natives {
                let f = frame(v)
                // Before the first element that starts below this view's top (or level with it, to its right).
                let i = elements.firstIndex { e in
                    let g = frame(e)
                    return g.minY > f.midY || (abs(g.midY - f.midY) < f.height / 2 && g.minX > f.minX)
                } ?? elements.count
                elements.insert(v, at: i)
            }
            return elements
        }
        set {}
    }

    /// Semantics tree root (for tests; Compose's `onRoot()`).
    public var semanticsRoots: [SemanticsNode] { rootNode.semanticsNodes() }

    /// Finds the node with `testTag` (Compose's `onNodeWithTag`).
    public func semanticsNode(withTag tag: String) -> SemanticsNode? {
        func find(_ n: SemanticsNode) -> SemanticsNode? {
            if n.config.testTag == tag { return n }
            for c in n.children { if let f = find(c) { return f } }
            return nil
        }
        for r in semanticsRoots { if let f = find(r) { return f } }
        return nil
    }
}

extension AnnotatedString {
    /// Each part with a verbatim TtsAnnotation replaced by what it says, spelled out (Compose's VerbatimTtsSpan).
    func spokenLabel() -> NSAttributedString {
        let out = NSMutableAttributedString(string: text)
        for a in ttsAnnotations.sorted(by: { $0.start > $1.start }) where a.start >= 0 && a.start < a.end && a.end <= out.length {
            out.replaceCharacters(in: NSRange(location: a.start, length: a.end - a.start),
                                  with: NSAttributedString(string: a.item.verbatim, attributes: [.accessibilitySpeechSpellOut: true]))
        }
        return out
    }
}
#endif
