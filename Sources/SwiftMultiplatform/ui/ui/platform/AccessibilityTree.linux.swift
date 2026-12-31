// SPDX-License-Identifier: Apache-2.0
// What a screen reader on Linux is told: the merged semantics tree as the nodes AccessKit takes, and what it asks for back as
// semantics actions. Plain Swift; LinuxAccessibility gives it to AccessKit.
#if os(Linux)
import SwiftMultiplatformFoundation

/// AccessKit's roles that Compose's semantics lead to.
enum AccessibleRole: Equatable {
    case window, generic, group, label, image, heading, link, button, checkBox, switchControl, radioButton, radioGroup, tab, tabList
    case comboBox, spinButton, slider, progressIndicator, textInput, multilineTextInput, passwordInput, searchInput, textRun
    case list, listItem, grid, dialog
}

enum AccessibleAction: Equatable { case click, focus, setValue, setTextSelection, scrollIntoView, scrollUp, scrollDown, scrollLeft, scrollRight }

enum AccessibleToggle: Equatable { case off, on, mixed }

/// A value between two others: a slider or a progress bar.
struct AccessibleRange: Equatable { var value, min, max, step: Double }

/// A place in a text: a text run and the number of its characters before the place.
struct AccessiblePosition: Equatable { var run: UInt64, index: Int }
struct AccessibleSelection: Equatable { var anchor, focus: AccessiblePosition }

struct AccessibleNode: Equatable {
    var id: UInt64
    var role: AccessibleRole
    var label: String?, value: String?, description: String?, placeholder: String?
    /// Pixels of the window.
    var bounds = CGRect.zero
    var children: [UInt64] = []
    var actions: [AccessibleAction] = []
    var isDisabled = false, isReadOnly = false, isModal = false
    var toggled: AccessibleToggle?, selected: Bool?
    var range: AccessibleRange?
    var live: LiveRegionMode?
    var level: Int?
    var position: Int?, setSize: Int?, rowCount: Int?, columnCount: Int?, rowIndex: Int?, columnIndex: Int?
    // A text run.
    var characterLengths: [UInt8] = [], wordStarts: [UInt8] = []
    var previousOnLine: UInt64?, nextOnLine: UInt64?
    // A text field: where the cursor is.
    var selection: AccessibleSelection?
}

struct AccessibleTree: Equatable {
    var nodes: [AccessibleNode]
    var focus: UInt64
    func node(_ id: UInt64) -> AccessibleNode? { nodes.first { $0.id == id } }
}

/// What the screen reader asks for.
struct AccessibleRequest: Equatable {
    var action: AccessibleAction
    var target: UInt64
    var text: String?
    var number: Double?
    var selection: AccessibleSelection?
}

/// One line of a field's text, or a part of a long one. AccessKit counts characters, here Unicode scalars, and Compose UTF-16
/// units.
struct AccessibleRun: Equatable {
    var scalars: [Unicode.Scalar]
    var text: String { String(String.UnicodeScalarView(scalars)) }
    var characterLengths: [UInt8] { scalars.map { UInt8(String($0).utf8.count) } }
    /// AccessKit takes them as bytes, so a run holds 255 characters at most.
    static let longest = 255

    var wordStarts: [UInt8] {
        scalars.indices.dropFirst().filter { !scalars[$0].properties.isWhitespace && scalars[$0 - 1].properties.isWhitespace }.map { UInt8($0) }
    }

    /// Lines end with their newline. Text that ends with one has an empty line after it, for the cursor.
    static func split(_ text: String) -> [AccessibleRun] {
        var out: [AccessibleRun] = [], line: [Unicode.Scalar] = []
        for s in text.unicodeScalars {
            line.append(s)
            if s == "\n" || line.count == longest { out.append(AccessibleRun(scalars: line)); line = [] }
        }
        if !line.isEmpty || out.last.map({ $0.scalars.last == "\n" }) ?? true { out.append(AccessibleRun(scalars: line)) }
        return out
    }

    /// The run and the character at a UTF-16 offset. A place between two runs is the start of the second.
    static func position(utf16 offset: Int, in runs: [AccessibleRun]) -> (run: Int, index: Int) {
        var left = max(0, offset)
        for (i, run) in runs.enumerated() {
            for (k, s) in run.scalars.enumerated() {
                if left <= 0 { return (i, k) }
                left -= UTF16.width(s)
            }
        }
        return (max(0, runs.count - 1), runs.last?.scalars.count ?? 0)
    }

    static func utf16(run: Int, index: Int, in runs: [AccessibleRun]) -> Int {
        var out = 0
        for (i, r) in runs.enumerated() where i <= run {
            for s in i < run ? r.scalars[...] : r.scalars.prefix(max(0, index)) { out += UTF16.width(s) }
        }
        return out
    }
}

/// Builds one tree and remembers which semantics node each of its nodes came from.
final class AccessibilityTreeBuilder {
    static let windowId: UInt64 = 0
    /// Pixels per dp.
    private let scale: CGFloat
    private var nodes: [AccessibleNode] = []
    private var focus = AccessibilityTreeBuilder.windowId
    /// The semantics node behind a node, and the scroll container around it.
    private var targets: [UInt64: (node: SemanticsNode, scroller: SemanticsNode?)] = [:]
    private var runs: [UInt64: [AccessibleRun]] = [:]
    /// Compose's reading order of the window that is being read.
    private var order: [Int32: Int] = [:]

    init(scale: CGFloat) { self.scale = scale }

    /// `windows`: the semantics roots of the content, then of each popup and dialog. `size` is in pixels.
    func build(title: String, size: CGSize, windows: [[SemanticsNode]]) -> AccessibleTree {
        nodes = []; targets = [:]; runs = [:]; focus = Self.windowId
        var window = AccessibleNode(id: Self.windowId, role: .window, label: title)
        window.bounds = CGRect(origin: .zero, size: size)
        for roots in windows {
            let sorted = SemanticsSort.subtreeSortedByGeometryGrouping(roots,
                isVisible: { !$0.config.isHiddenFromAccessibility },
                isFocusableContainer: { !$0.config.isEmptyForAccessibility },
                isRtl: { $0.layoutNode?.layoutDirection == .rtl })
            order = [:]
            for (i, n) in sorted.enumerated() where order[n.id] == nil { order[n.id] = i }
            for root in inOrder(roots) { window.children += visit(root, field: nil, scroller: nil) }
        }
        return AccessibleTree(nodes: [window] + nodes, focus: focus)
    }

    private func firstPlace(_ n: SemanticsNode) -> Int {
        n.children.reduce(order[n.id] ?? .max) { min($0, firstPlace($1)) }
    }
    private func inOrder(_ list: [SemanticsNode]) -> [SemanticsNode] {
        list.enumerated().map { (place: firstPlace($0.element), at: $0.offset, node: $0.element) }
            .sorted { ($0.place, $0.at) < ($1.place, $1.at) }.map(\.node)
    }

    /// Adds the node and what is below it. The answer is what its parent lists as children.
    private func visit(_ n: SemanticsNode, field: SemanticsConfiguration?, scroller: SemanticsNode?) -> [UInt64] {
        let c = n.config
        // A link's box is for the keyboard and tests; the screen reader has the text (Compose's isAccessibilityIgnoredLink).
        if c.isHiddenFromAccessibility || n.isTransparent || c.getOrNull(SemanticsProperties.LinkTestMarker) != nil { return [] }
        // The text a field draws (its own, or the placeholder) is not a node of its own.
        if let field, c.onClick == nil, c.editableText == nil, !c.text.isEmpty,
           c.text.allSatisfy({ $0 == field.editableText || $0 == field.textPlaceholder }) { return [] }
        let id = UInt64(UInt32(bitPattern: n.id))
        if targets[id] != nil { return [] }      // AccessKit stops the app on a node listed twice
        targets[id] = (n, scroller)
        var children: [UInt64] = []
        let inside = c.scrollBy != nil ? n : scroller, fieldHere = c.editableText != nil ? c : field
        for child in inOrder(n.children) { children += visit(child, field: fieldHere, scroller: inside) }
        var out = describe(n, id: id, children: children, scrolled: scroller != nil)
        out.children = children
        if let text = c.editableText { addText(text, c, to: &out) }
        if c.focused == true { focus = id }
        nodes.append(out)
        return [id]
    }

    private func role(_ c: SemanticsConfiguration, children: [UInt64]) -> AccessibleRole {
        if c.editableText != nil || c.setText != nil {
            return c.isPassword ? .passwordInput : c.isSearchField ? .searchInput
                : c.isMultilineText || c.editableText?.contains("\n") == true ? .multilineTextInput : .textInput
        }
        if c.contains(SemanticsProperties.IsDialog) { return .dialog }
        switch c.role {
        case .button?: return .button
        case .checkbox?: return .checkBox
        case .switch?: return .switchControl
        case .radioButton?: return .radioButton
        case .tab?: return .tab
        case .image?: return .image
        case .dropdownList?: return .comboBox
        case .valuePicker?: return .spinButton
        default: break
        }
        if c.setProgress != nil { return .slider }
        if c.progressBarRangeInfo != nil { return .progressIndicator }
        if c.toggleableState != nil { return .checkBox }
        if let info = c.collectionInfo { return info.rowCount > 1 && info.columnCount > 1 ? .grid : .list }
        if c.collectionItemInfo != nil { return .listItem }
        if c.onClick != nil { return .button }
        if c.isHeading { return .heading }
        if c.isSelectableGroup {
            return children.contains(where: { id in targets[id]?.node.config.role == .tab }) ? .tabList : .radioGroup
        }
        let says = !c.text.isEmpty || c.contentDescription != nil || c.stateDescription != nil
        if says { return children.isEmpty ? .label : .group }
        return c.paneTitle != nil || c.liveRegion != nil ? .group : .generic
    }

    /// The content description and the texts. A field is named by what labels it, or by its placeholder.
    private func spokenName(_ c: SemanticsConfiguration) -> String? {
        if let title = c.paneTitle { return title }
        var parts: [String] = []
        if let d = c.contentDescription { parts.append(d) }
        // A text the description already says is not said again, as TalkBack doesn't.
        parts += c.text.filter { t in
            t != c.editableText && (c.editableText == nil || t != c.textPlaceholder)
                && (c.contentDescription.map { $0 != t && !$0.hasPrefix(t + ", ") } ?? true)
        }
        if parts.isEmpty, c.editableText != nil, let p = c.textPlaceholder ?? c.hintText { parts.append(p) }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    private func describe(_ n: SemanticsNode, id: UInt64, children: [UInt64], scrolled: Bool) -> AccessibleNode {
        let c = n.config
        var out = AccessibleNode(id: id, role: role(c, children: children))
        let name = spokenName(c)
        // AccessKit reads a label's name from its value.
        if out.role == .label { out.value = name ?? c.stateDescription } else { out.label = name }
        let hint = c.hint ?? (c.editableText == nil || c.hintText != name ? c.hintText : nil)
        let said = [c.stateDescription, c.error, hint].compactMap { $0 }.filter { $0 != out.value }
        out.description = said.isEmpty ? nil : said.joined(separator: ". ")
        if c.editableText != nil { out.placeholder = c.textPlaceholder }
        out.bounds = bounds(n)
        out.isDisabled = c.isDisabled
        out.isReadOnly = c.editableText != nil && c.setText == nil
        out.isModal = out.role == .dialog
        if let t = c.toggleableState { out.toggled = t == .on ? .on : t == .off ? .off : .mixed }
        // AT-SPI has radio buttons checked, not selected.
        if let s = c.selected { if out.role == .radioButton { out.toggled = s ? .on : .off } else { out.selected = s } }
        if let p = c.progressBarRangeInfo, p.range.upperBound > p.range.lowerBound {
            let span = Double(p.range.upperBound - p.range.lowerBound)
            out.range = AccessibleRange(value: Double(p.current), min: Double(p.range.lowerBound), max: Double(p.range.upperBound),
                                        step: span / Double(p.steps > 0 ? p.steps + 1 : 10))
        }
        out.live = c.liveRegion
        if out.role == .heading { out.level = 1 }
        place(c, in: &out)
        out.actions = actions(c, scrolled: scrolled)
        return out
    }

    /// Where an item is in its list or grid, and how long that is.
    private func place(_ c: SemanticsConfiguration, in out: inout AccessibleNode) {
        if let info = c.collectionInfo {
            if info.rowCount > 1 && info.columnCount > 1 { out.rowCount = info.rowCount; out.columnCount = info.columnCount }
            // -1 is "not known" (staggered lists and lazy grids): then no size is told.
            else if min(info.rowCount, info.columnCount) >= 0 { out.setSize = max(info.rowCount, info.columnCount) }
        }
        if let item = c.collectionItemInfo {
            out.rowIndex = item.rowIndex >= 0 ? item.rowIndex : nil
            out.columnIndex = item.columnIndex >= 0 ? item.columnIndex : nil
            let along = max(item.rowIndex, item.columnIndex)
            out.position = along >= 0 ? along : nil
        }
    }

    private func actions(_ c: SemanticsConfiguration, scrolled: Bool) -> [AccessibleAction] {
        var out: [AccessibleAction] = []
        if !c.isDisabled {
            if c.onClick?.action != nil { out.append(.click) }
            if c.requestFocus?.action != nil { out.append(.focus) }
            if c.setProgress?.action != nil || c.setText?.action != nil { out.append(.setValue) }
            if c.setSelection?.action != nil { out.append(.setTextSelection) }
        }
        if c.scrollBy?.action != nil { out += [.scrollUp, .scrollDown, .scrollLeft, .scrollRight] }
        if scrolled { out.append(.scrollIntoView) }
        return out
    }

    private func bounds(_ n: SemanticsNode) -> CGRect {
        var r = n.boundsInWindow
        // Scrolled out of sight: where it is, so that it keeps its place in the reading order.
        if r.isEmpty { r = n.unclippedBoundsInRoot }
        let parts = [r.minX, r.minY, r.width, r.height]
        guard !r.isNull, parts.allSatisfy({ $0.isFinite }) else { return .zero }
        return CGRect(x: r.minX * scale, y: r.minY * scale, width: r.width * scale, height: r.height * scale)
    }

    /// A field's text as text runs below it, which is how AccessKit offers a text and its cursor.
    private func addText(_ text: String, _ c: SemanticsConfiguration, to field: inout AccessibleNode) {
        // A hidden password is never handed over, whatever the semantics hold.
        let shown = c.isPassword && c.isPasswordObfuscated ? String(repeating: "\u{2022}", count: text.utf16.count) : text
        let split = AccessibleRun.split(shown)
        runs[field.id] = split
        let ids = split.indices.map { runId(field.id, $0) }
        for (i, run) in split.enumerated() {
            var node = AccessibleNode(id: ids[i], role: .textRun, value: run.text)
            node.bounds = field.bounds
            node.characterLengths = run.characterLengths
            node.wordStarts = run.wordStarts
            if i > 0, split[i - 1].scalars.last != "\n" { node.previousOnLine = ids[i - 1] }
            if i + 1 < split.count, run.scalars.last != "\n" { node.nextOnLine = ids[i + 1] }
            nodes.append(node)
        }
        field.children += ids
        if let range = c.textSelectionRange {
            let from = AccessibleRun.position(utf16: range.start, in: split), to = AccessibleRun.position(utf16: range.end, in: split)
            field.selection = AccessibleSelection(anchor: AccessiblePosition(run: ids[from.run], index: from.index),
                                                  focus: AccessiblePosition(run: ids[to.run], index: to.index))
        }
    }

    /// Semantics ids are 32 bits; a run has its field's in the low half.
    private func runId(_ field: UInt64, _ i: Int) -> UInt64 { field | UInt64(i + 1) << 32 }

    private func offset(of p: AccessiblePosition, field: UInt64) -> Int? {
        guard let split = runs[field], p.run & 0xFFFF_FFFF == field else { return nil }
        let i = Int(p.run >> 32) - 1
        return split.indices.contains(i) ? AccessibleRun.utf16(run: i, index: p.index, in: split) : nil
    }

    /// Runs the semantics action a request stands for, on the tree that was built last.
    @discardableResult func perform(_ r: AccessibleRequest) -> Bool {
        guard let target = targets[r.target] else { return false }
        let n = target.node, c = n.config, page = n.boundsInRoot.size
        switch r.action {
        case .click: return !c.isDisabled && c.onClick?.action?() ?? false
        case .focus: return !c.isDisabled && c.requestFocus?.action?() ?? false
        case .setValue: return !c.isDisabled && setValue(c, r)
        case .setTextSelection:
            guard !c.isDisabled, let s = r.selection, let from = offset(of: s.anchor, field: r.target), let to = offset(of: s.focus, field: r.target) else { return false }
            return c.setSelection?.action?(from, to, false) ?? false
        case .scrollUp: return c.scrollOnScreen(0, -page.height * 0.8)
        case .scrollDown: return c.scrollOnScreen(0, page.height * 0.8)
        case .scrollLeft: return c.scrollOnScreen(-page.width * 0.8, 0)
        case .scrollRight: return c.scrollOnScreen(page.width * 0.8, 0)
        case .scrollIntoView:
            guard let list = target.scroller else { return false }
            return scrollIntoView(n, of: list)
        }
    }

    private func setValue(_ c: SemanticsConfiguration, _ r: AccessibleRequest) -> Bool {
        if let set = c.setProgress?.action, let p = c.progressBarRangeInfo, let v = r.number ?? r.text.flatMap({ Double($0) }), v.isFinite {
            return set(min(p.range.upperBound, max(p.range.lowerBound, Float(v))))
        }
        guard let text = r.text else { return false }
        return c.setText?.action?(text) ?? false
    }

    private func scrollIntoView(_ n: SemanticsNode, of list: SemanticsNode) -> Bool {
        let r = n.unclippedBoundsInRoot, c = list.boundsInRoot
        let dx = distance(r.minX, r.maxX, c.minX, c.maxX), dy = distance(r.minY, r.maxY, c.minY, c.maxY)
        guard abs(dx) > 0.5 || abs(dy) > 0.5 else { return false }
        return list.config.scrollOnScreen(dx, dy)
    }
    /// How far to scroll for lo...hi to be inside clo...chi: the start first when it is the longer one.
    private func distance(_ lo: CGFloat, _ hi: CGFloat, _ clo: CGFloat, _ chi: CGFloat) -> CGFloat {
        if lo < clo || hi - lo > chi - clo { return lo - clo }
        if hi > chi { return hi - chi }
        return 0
    }
}

extension ComposeView {
    /// The semantics roots of the content and of each popup and dialog. Behind a dialog nothing can be reached.
    func accessibilityWindows() -> [[SemanticsNode]] {
        let modal = overlayNodes.lastIndex { $0.overlay?.focusable == true }
        var out = modal == nil ? [rootNode.semanticsNodes()] : []
        out += overlayNodes[(modal ?? 0)...].map { $0.semanticsNodes() }
        return out
    }
}
#endif
