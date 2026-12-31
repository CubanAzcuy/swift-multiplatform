#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

// List / Form / Section, as SwiftUI lays them out with UITableView/UICollectionView list metrics
// (inset grouped on iOS 26: 20 pt margins, 53 pt rows, 16 pt cell padding, separators inset to the text).

public enum ListStyle: Equatable {
    /// The platform's own: `.insetGrouped` on iOS, `.inset` on the Mac.
    case automatic
    /// Rounded sections on the grouped background (SwiftUI's default for List/Form on iOS).
    case insetGrouped
    /// Full-width sections on the grouped background.
    case grouped
    /// Rows edge to edge on the plain background.
    case plain
    /// Rows without cards, a little in from the edges (Mac; the same as `.plain` on iOS).
    case inset
    /// iPad / Catalyst sidebar: collapsible headers, 10 pt selection pills, rows on the sidebar background.
    case sidebar

    /// The style drawn on this platform.
    var resolved: ListStyle {
        switch self {
        case .automatic:
            if Mac.isOn { return .inset }
            // In a split view's sidebar and middle column the rows stand on the column itself.
            switch LocalPadRole.current { case .sidebar: return .sidebar; case .content: return .plain; case .inspector, nil: return .insetGrouped }
        case .inset: return Mac.isOn ? .inset : .plain
        default: return self
        }
    }
    var hasCard: Bool { self == .insetGrouped || self == .grouped }
}

/// The measures of a list in one style, on this platform.
struct ListMetrics {
    var margin: CGFloat, pad: CGFloat, rowMin: CGFloat, rowExtra: CGFloat, radius: CGFloat, gap: CGFloat
    static func of(_ style: ListStyle) -> ListMetrics {
        // Every row is 66 pt and stands on its own, 14 apart.
        if TV.isOn { return ListMetrics(margin: 0, pad: TV.rowPadding, rowMin: TV.height, rowExtra: 31, radius: 0, gap: TV.rowGap) }
        if Mac.isOn {
            let card = style.hasCard
            return ListMetrics(margin: card ? 20 : 0, pad: card ? 10 : style == .plain ? 8 : 16, rowMin: card ? 36 : style == .sidebar ? 32 : 24,
                               rowExtra: card ? 20 : 8, radius: card ? 12 : 0, gap: card ? 10 : style == .inset ? 20 : 0)
        }
        let glass = CupertinoMetrics.isGlass
        if LocalPadRole.current != nil, style == .plain || style == .sidebar {
            return ListMetrics(margin: 16, pad: style == .plain ? 8 : 16, rowMin: listRowMinHeight(), rowExtra: 30, radius: 0, gap: style == .plain ? 22 : 18)
        }
        return ListMetrics(margin: style == .insetGrouped ? CupertinoMetrics.listMargin : 0, pad: CupertinoMetrics.listPadding, rowMin: listRowMinHeight(),
                           // iOS 26 keeps 15 pt above and below whatever stands in a row, at every text size.
                           rowExtra: glass ? 30 : 22, radius: style == .insetGrouped ? CupertinoMetrics.listSectionRadius : 0, gap: style == .plain ? 22 : 18)
    }
    /// The space above a list's first section on the Mac.
    static func macTop(_ style: ListStyle, header: Bool) -> CGFloat {
        switch style {
        case .plain: return 0
        case .sidebar: return header ? 0 : 10
        case .inset: return 10
        default: return header ? 10 : 20
        }
    }
    /// The line between rows on the Mac: lighter in a form's cards.
    static func macRule(_ style: ListStyle, _ dark: Bool) -> Color { style.hasCard ? Mac.ink(dark, 0.05) : Mac.rule(dark) }
    /// The card and the ground of a list.
    static func colors(_ style: ListStyle, _ c: ColorScheme) -> (card: Color, ground: Color) {
        if TV.isOn { return (Color(0, 0, 0, 0), Color(0, 0, 0, 0)) }
        if Mac.isOn { return (Mac.ink(c.isDark, 0.03), style == .sidebar ? Color(0, 0, 0, 0) : Mac.ground(c.isDark)) }
        if LocalPadRole.current == .inspector { return (c.isDark ? Color(1, 1, 1, 0.055) : Color(0, 0, 0, 0.06), Color(0, 0, 0, 0)) }
        return (c.secondaryGroupedBackground, style == .plain || style == .sidebar ? c.background : c.groupedBackground)
    }
}

/// The list context rows read: style, and whether they are inside a section (rows then pad themselves).
public struct ListContext: Equatable {
    public var style: ListStyle
    public var inSection: Bool
    /// The row stands in the `List` itself, outside every `Section`.
    var outsideSections = false
    /// The list's `listSectionSpacing`.
    var spacing = ListSectionSpacing.default
}
public let LocalListContext = compositionLocalOf { Optional<ListContext>.none }

/// Tag on a row's modifier for its section: full-bleed rows (tappable rows that draw their own highlight)
/// get no padding from the section; `separatorInset` is where the separator below the row starts.
public struct ListRowInfo: Hashable {
    public var fullBleed: Bool
    public var separatorInset: CGFloat
    public var hidesSeparator: Bool
    /// The row stands on the list's background, outside any card, at its own size.
    public var hidesBackground: Bool
    /// `.listRowInsets`: the space around the row's content; nil = the list's own.
    var insets: EdgeInsets? = nil
    /// `.listRowBackground`: the colour behind the whole row.
    var background: Color? = nil
    /// The height of the switch, slider or stepper in it: a row no higher than that is the lowest row, as in SwiftUI's list.
    var control: CGFloat = 0
    public init(fullBleed: Bool = false, separatorInset: CGFloat = 16, hidesSeparator: Bool = false, hidesBackground: Bool = false) {
        self.fullBleed = fullBleed; self.separatorInset = separatorInset; self.hidesSeparator = hidesSeparator; self.hidesBackground = hidesBackground
    }
}

extension EdgeInsets: Hashable {
    public func hash(into hasher: inout Hasher) { for v in [left, top, right, bottom] { hasher.combine(v) } }
}

/// Tag of a `Section` for its `List`: every other child is a row without a section.
private struct ListSectionMark: Hashable { var hasHeader = false, hasFooter = false, spacing = ListSectionSpacing.default }

/// The lowest row: the body text style's line spacing plus 30, at most 59 (measured on iOS 26 from XS to AX3; a line of
/// larger text is higher by itself).
func listRowMinHeight() -> CGFloat {
    guard CupertinoMetrics.isGlass else { return CupertinoMetrics.listRowHeight }
    let line: CGFloat = switch LocalConfiguration.current.contentSizeCategory {
    case .extraSmall: 19
    case .small: 20
    case .medium: 21
    case .extraLarge: 24
    case .extraExtraLarge: 26
    case .extraExtraExtraLarge: 29
    case .accessibilityMedium: 33.67
    case .accessibilityLarge: 40
    case .accessibilityExtraLarge: 48
    case .accessibilityExtraExtraLarge: 56
    case .accessibilityExtraExtraExtraLarge: 63.33
    default: 22
    }
    return min(line + 30, 59)
}

public extension Modifier {
    /// SwiftUI's `.listRowSeparator(.hidden)` / separator leading inset for this row.
    /// `hidesBackground` is `.listRowBackground(Color.clear)`: no card behind it.
    __consuming func listRow(separatorInset: CGFloat = 16, hidesSeparator: Bool = false, hidesBackground: Bool = false) -> Modifier {
        then(ListRowTrait(separatorInset: separatorInset, hidesSeparator: hidesSeparator, hidesBackground: hidesBackground))
    }
    /// SwiftUI's `.listRowInsets(_:)`: `EdgeInsets()` takes the content to the row's edges (the row keeps its lowest height).
    __consuming func listRowInsets(_ insets: EdgeInsets) -> Modifier { then(ListRowTrait(insets: insets)) }
    /// SwiftUI's `.listRowSeparator(_:)`.
    __consuming func listRowSeparator(_ visibility: Visibility) -> Modifier { then(ListRowTrait(hidesSeparator: visibility == .hidden)) }
    /// SwiftUI's `.listRowBackground(_:)`: a colour behind the whole row.
    __consuming func listRowBackground(_ color: Color) -> Modifier { then(ListRowTrait(background: color)) }
}

extension Modifier {
    /// A switch, a slider or a stepper this high stands in the row.
    __consuming func listRowControl(_ height: CGFloat) -> Modifier { then(ListRowTrait(control: height)) }
}

/// One `listRow…` modifier: it adds to what the others on the row said, whatever their order.
private struct ListRowTrait: ModifierNodeElement {
    var separatorInset: CGFloat?, hidesSeparator: Bool?, hidesBackground: Bool?, insets: EdgeInsets?, background: Color?, control: CGFloat?
    func create() -> Node { Node(self) }
    func update(_ node: Node) { if node.trait != self { node.trait = self; node.invalidateParentData() } }
    private struct Data: LayoutIdParentData { let layoutId: AnyHashable }
    final class Node: ModifierNode, ParentDataModifierNode {
        var trait: ListRowTrait
        init(_ t: ListRowTrait) { trait = t }
        func modifyParentData(_ parentData: Any?) -> Any? {
            var info = (parentData as? LayoutIdParentData)?.layoutId as? ListRowInfo ?? ListRowInfo(separatorInset: -1)
            if let v = trait.separatorInset { info.separatorInset = v }
            if let v = trait.hidesSeparator { info.hidesSeparator = v }
            if let v = trait.hidesBackground { info.hidesBackground = v }
            if let v = trait.insets { info.insets = v }
            if let v = trait.background { info.background = v }
            if let v = trait.control { info.control = v }
            return Data(layoutId: AnyHashable(info))
        }
    }
}

extension ListRowInfo {
    /// Where the row's separator starts: as told, else at the text inset, whatever `.listRowInsets` says (SwiftUI, iOS 26.5).
    func separator(_ pad: CGFloat) -> CGFloat { separatorInset >= 0 ? separatorInset : pad }
    /// Measures a row and says where its content stands in it.
    func row(_ m: Measurable, width: CGFloat, pad: CGFloat, rowMin: CGFloat, extra: CGFloat) -> (p: Placeable, x: CGFloat, y: CGFloat, height: CGFloat) {
        if let e = insets {
            let w = max(0, width - e.left - e.right), p = m.measure(Constraints(minW: 0, maxW: w, minH: 0, maxH: .infinity))
            let h = max(rowMin, p.height + e.top + e.bottom)
            return (p, e.left, e.top + (h - e.top - e.bottom - p.height) / 2, h)
        }
        let p = m.measure(fullBleed ? Constraints(minW: width, maxW: width, minH: 0, maxH: .infinity)
                                    : Constraints(minW: 0, maxW: max(0, width - 2 * pad), minH: 0, maxH: .infinity))
        let h = fullBleed ? p.height : max(rowMin, p.height <= control ? p.height : p.height + extra)
        return (p, fullBleed ? 0 : pad, (h - p.height) / 2, h)
    }
}

/// SwiftUI's `List { Section { … } }`: a vertically scrolling list on the grouped background.
/// For long data-driven lists use `LazyList(items:)`.
public func List(style: ListStyle = .automatic, sectionSpacing: ListSectionSpacing = .default, modifier: Modifier = .empty, state: ScrollState? = nil,
                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    let colors = LocalColorScheme.current
    let scroll = state ?? rememberScrollState(file: file, line: line, column: column)
    let style = style.resolved, metrics = ListMetrics.of(style), background = LocalPadRole.current == .sidebar || LocalPadRole.current == .inspector ? Color(0, 0, 0, 0) : ListMetrics.colors(style, colors).ground
    if let page = LocalNavigationPage.current {
        SideEffect { if page.background.value != background { page.background.value = background } }
    }
    let viewport = remember(file: file, line: line, column: column) { ListViewport(scroll: scroll) }
    viewport.scroll = scroll; viewport.title = LocalNavigationPage.current?.titleCollapse
    let keys = rememberMacListKeys(file: file, line: line, column: column)
    ScrollUnderBar(modifier.macListKeys(keys).sheetBackground(background, LocalSheet.current).then(NodeAnchor.Element(anchor: viewport.anchor)), position: { scroll.value }, by: { _ = scroll.dispatchRawDelta($0) }, file: file, line: line, column: column) { frame, insets in
        CompositionLocalProvider(LocalListViewport.provides(viewport), LocalMacListKeys.provides(keys), LocalColorScheme.provides(colors.insideContainer)) {
        Column(frame.verticalScroll(scroll)
                .padding(horizontal: metrics.margin)
                .padding(top: insets.top, bottom: insets.bottom)) {
            ListBody(style: style, top: isBelowBar(insets) ? listTopSpace(style) : 0, ruled: isBelowBar(insets) && LocalPadRole.current == nil, spacing: sectionSpacing, file: file, line: line, column: column, content: content)
        }
        ListIndexColumn(viewport, insets: insets)
        }
    }
}

/// The separator inset of the row, or of the section's first row, a list starts with; nil below a header.
private func listRowInset(_ m: Measurable, pad: CGFloat) -> CGFloat? {
    let id = (m.parentData as? LayoutIdParentData)?.layoutId
    if let mark = id as? ListSectionMark { return mark.hasHeader ? nil : pad }
    let info = id as? ListRowInfo ?? ListRowInfo()
    return info.hidesSeparator || info.hidesBackground ? nil : info.separator(pad)
}

/// Whether a list begins right under a bar. Searching takes the bar away, and without a status bar (landscape) nothing is left of the inset.
private func isBelowBar(_ insets: EdgeInsets) -> Bool { insets.top > 0 || LocalNavigationPage.current?.searching.value == true }

/// The space above the first row of a list right under a bar with a small title: 35 pt, unless a header stands there (SwiftUI, iOS 26.5).
private func listTopSpace(_ style: ListStyle) -> CGFloat {
    if CupertinoMetrics.isGlass, !Mac.isOn, !TV.isOn, style == .plain, let page = LocalNavigationPage.current, LocalPadRole.current == nil {
        return (page.largeTitle.value || page.searchUnderTitle) && !page.searching.value ? 0 : 22
    }
    guard CupertinoMetrics.isGlass, !Mac.isOn, style == .insetGrouped || style == .grouped, let page = LocalNavigationPage.current else { return 0 }
    page.searchListSpace = 35 - (page.largeTitle.value || page.searchUnderTitle ? 0 : 35)
    return (page.largeTitle.value || page.searchUnderTitle) && !page.searching.value ? 0 : 35
}

/// The sections of a list below each other. Rows without a `Section` that follow each other make up one, as in SwiftUI.
private func ListBody(style: ListStyle, top: CGFloat = 0, ruled: Bool = false, spacing: ListSectionSpacing = .default, file: StaticString, line: UInt, column: UInt, content: @escaping () -> Void) {
    let colors = LocalColorScheme.current, glass = CupertinoMetrics.isGlass
    let mac = Mac.isOn, metrics = ListMetrics.of(style), rule = mac ? ListMetrics.macRule(style, colors.isDark) : colors.separator
    let rowMin = metrics.rowMin, pad = metrics.pad, hairline = glass ? 1 : 1 / LocalDensity.current.density
    let geometry = remember(file: file, line: line, column: column) { SectionGeometry() }
    let tv = TV.isOn, radius = metrics.radius, hasCard = style.hasCard, sheet = LocalSheet.current, cardColor = ListMetrics.colors(style, colors).card
    let rtl = LocalLayoutDirection.current == .rtl      // a line's inset is from the side the text starts at
    CompositionLocalProvider(LocalListContext.provides(ListContext(style: style, inSection: true, outsideSections: true, spacing: spacing)), LocalTextStyle.provides(mac ? Mac.text() : LocalTextStyle.current)) {
        Layout(Modifier.fillMaxWidth().drawWithContent { s in
            if hasCard {
                let card = sheet.map { lerp(SheetGlass.cell(colors.isDark), cardColor, Float($0.solidity)) } ?? cardColor
                for c in geometry.cards {
                    let size = CGSize(width: s.size.width, height: c.height)
                    if radius > 0 { s.drawContinuousRect(card, topLeft: CGPoint(x: 0, y: c.y), size: size, cornerRadius: radius) }
                    else { s.drawRect(card, topLeft: CGPoint(x: 0, y: c.y), size: size) }
                }
            }
            for (y, h, c) in geometry.backgrounds { s.drawRect(c, topLeft: CGPoint(x: 0, y: y), size: CGSize(width: s.size.width, height: h)) }
            s.drawContent()
            for sep in geometry.separators {
                let w = s.size.width - sep.inset - (mac && style == .plain ? 0 : glass ? pad : 0)
                s.drawRect(rule, topLeft: CGPoint(x: rtl ? s.size.width - sep.inset - w : sep.inset, y: sep.y - hairline), size: CGSize(width: w, height: hairline))
            }
        }, content: content) { measurables, constraints in
            let width = constraints.maxW.isFinite ? constraints.maxW : 320
            var placed: [(Placeable, CGFloat, CGFloat)] = [], seps: [(y: CGFloat, inset: CGFloat)] = [], cards: [(y: CGFloat, height: CGFloat)] = []
            var backgrounds: [(CGFloat, CGFloat, Color)] = []
            var y: CGFloat = 0, start: CGFloat?, last: ListRowInfo?, bare = false
            // Cards without a header stand 35 apart, not 18, unless a footer is between them (SwiftUI, iOS 26.5).
            var plainEnd = false
            // Two sections meet half way between their spacings (35 and, compact, 12); a number of its own beats the default (measured).
            var spaced = ListSectionSpacing.default
            func between(_ next: ListSectionSpacing, header: Bool) {
                defer { spaced = next }
                guard glass, !mac, !tv, hasCard, !placed.isEmpty, spaced != .default || next != .default else { return }
                func points(_ s: ListSectionSpacing) -> CGFloat? { switch s { case .default: nil; case .compact: 12; case .custom(let v): v } }
                let a = points(spaced), b = points(next), compact = spaced == .compact || next == .compact
                let want = a == nil || b == nil ? (compact ? (35 + 12) / 2 : a ?? b ?? 35) : (a! + b!) / 2
                y += max(header ? -18 : -35, want - 35)
            }
            func apart() { if plainEnd, glass, !mac, !tv, hasCard { y += 17 }; plainEnd = false }
            // A plain list's first header stands 22 lower there (SwiftUI, iOS 26.5).
            if top > 0, style == .plain { y = ((measurables.first?.parentData as? LayoutIdParentData)?.layoutId as? ListSectionMark)?.hasHeader == true ? top : 0 }
            else if top > 0, let first = measurables.first, ((first.parentData as? LayoutIdParentData)?.layoutId as? ListSectionMark)?.hasHeader != true { y = top }
            let gap = metrics.gap
            func info(_ m: Measurable) -> ListRowInfo { (m.parentData as? LayoutIdParentData)?.layoutId as? ListRowInfo ?? ListRowInfo(separatorInset: pad) }
            if mac, let first = measurables.first {
                y = ListMetrics.macTop(style, header: ((first.parentData as? LayoutIdParentData)?.layoutId as? ListSectionMark)?.hasHeader == true)
            }
            // The Mac separates sections before the next one, so the last has no line and no space below it.
            func nextSection() {
                guard mac, !placed.isEmpty else { return }
                if style == .inset || style == .plain { seps.append((y, pad)) }
                y += gap
            }
            func endCard() {
                guard let from = start else { return }
                cards.append((from, y - from))
                if style != .sidebar, let l = last, !l.hidesSeparator, glass && style == .plain && !mac { seps.append((y, l.separator(pad))) }
                if glass, !mac, style != .sidebar { y += gap }
                start = nil; last = nil
            }
            for m in measurables {
                let id = (m.parentData as? LayoutIdParentData)?.layoutId, info = id as? ListRowInfo ?? ListRowInfo(separatorInset: pad)
                // Rows without a card are a section of their own, with the same space after it.
                if bare, !info.hidesBackground { bare = false; if glass, !mac, style != .sidebar { y += gap } }
                if id is ListSectionMark || info.hidesBackground {
                    plainEnd = plainEnd || start != nil
                    endCard()
                    if !(bare && info.hidesBackground) { nextSection() }
                    let mark = id as? ListSectionMark
                    if mark?.hasHeader == false { apart() }
                    if let mark { between(mark.spacing, header: mark.hasHeader) }
                    plainEnd = mark.map { !$0.hasFooter } ?? false
                    bare = info.hidesBackground
                    let p = m.measure(Constraints(minW: 0, maxW: width, minH: 0, maxH: .infinity))
                    placed.append((p, 0, y)); y += p.height
                    continue
                }
                let row = info.row(m, width: width, pad: pad, rowMin: rowMin, extra: metrics.rowExtra)
                guard row.p.height > 0 else { placed.append((row.p, 0, y)); continue }          // draws nothing: not a row
                if start == nil { nextSection(); apart(); start = y } else if let l = last, style != .sidebar, !l.hidesSeparator, !info.hidesSeparator {
                    if mac, hasCard { y += hairline }
                    seps.append((y, l.separator(pad)))
                }
                if let c = info.background { backgrounds.append((y, row.height, c)) }
                placed.append((row.p, row.x, y + row.y))
                y += row.height; last = info
            }
            endCard()
            // Below a bar a plain list begins with a line, unless a header stands there (SwiftUI, iOS 26.5).
            if glass, !mac, style == .plain, let first = measurables.first, let l = ruled ? listRowInset(first, pad: pad) : nil { seps.append((hairline, l)) }
            geometry.separators = seps; geometry.cards = cards; geometry.backgrounds = backgrounds
            return layout(width, y) { _ in for (p, x, py) in placed { p.placeRelative(x: x, y: py) } }
        }
    }
}

/// SwiftUI's `Form`: an inset grouped List.
public func Form(modifier: Modifier = .empty, state: ScrollState? = nil,
                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    List(style: .insetGrouped, modifier: modifier, state: state, file: file, line: line, column: column, content: content)
}

/// Section geometry measured by the section layout, drawn by its separators.
final class SectionGeometry {
    var separators: [(y: CGFloat, inset: CGFloat)] = []
    var cards: [(y: CGFloat, height: CGFloat)] = []
    var backgrounds: [(CGFloat, CGFloat, Color)] = []
}

/// The scroll area of a `List`, for headers that stay at its top.
final class ListViewport {
    var scroll: ScrollState
    let anchor = NodeAnchor(), index = ListIndex()
    /// How far the large title has collapsed: the visible area starts that much higher.
    var titleShift: CGFloat { title.map { $0.enabled ? $0.value : 0 } ?? 0 }
    var title: LargeTitleConnection?
    init(scroll: ScrollState) { self.scroll = scroll }
}
let LocalListViewport = staticCompositionLocalOf { Optional<ListViewport>.none }

/// `rise` lets the first header, that far below the top, start at the very top (Mac).
private func pinnedHeader(_ list: ListViewport, in section: NodeAnchor, height: CGFloat, rise: CGFloat = 0) -> Modifier {
    Modifier.zIndex(1).graphicsLayer { g in
        let scrolled = CGFloat(list.scroll.value)           // moves with the scroll position
        // The bar's bottom edge comes up with the collapsing title.
        guard let top = list.anchor.frame, let s = section.frame else { return }
        let y = top.minY - list.titleShift - s.minY
        let first = rise > 0 && scrolled - y <= rise + 0.5
        g.translationY = max(first ? -rise : 0, min(y, s.height - height))
    }
}

/// iOS 26 has no background under a stuck header: what scrolls below its text fades and blurs there (`ScrollEdgeTone`, as under a bar).
private func stuckFade(_ list: ListViewport, in section: NodeAnchor, text: NodeAnchor, background: Color, dark: Bool, tone: ScrollEdgeTone) -> Modifier {
    Modifier.drawBehind { s in
        _ = list.scroll.value
        guard let top = list.anchor.frame, let sec = section.frame, let t = text.frame, top.minY - list.titleShift - sec.minY > 0.5 else { return }
        s.drawStuckFade(background, x: t.minX - sec.minX, width: t.width, dark: dark, tone: tone)
    }
}

/// SwiftUI's `Section(header:footer:) { rows }`. Each child is a row; plain rows get the cell padding and
/// minimum height, separators run between rows from the text inset.
/// `headerProminence`, `listSectionSpacing` and `sectionIndexLabel` are SwiftUI's modifiers of a section.
public func Section(_ header: String? = nil, footer: String? = nil, headerProminence: Prominence = .standard, spacing: ListSectionSpacing? = nil, indexLabel: String? = nil,
                    modifier: Modifier = .empty,
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    let ctx = LocalListContext.current ?? ListContext(style: .insetGrouped, inSection: false)
    let mac = Mac.isOn, tv = TV.isOn, metrics = ListMetrics.of(ctx.style)
    let colors = LocalColorScheme.current
    let typography = LocalTypography.current
    let glass = CupertinoMetrics.isGlass
    let geometry = remember(file: file, line: line, column: column) { SectionGeometry() }
    let textInset: CGFloat = mac || tv ? metrics.pad : ctx.style == .insetGrouped ? CupertinoMetrics.listPadding : CupertinoMetrics.listMargin
    // Sidebar (iPad / Catalyst): headers are collapsible. The chevron rotates on the snappy spring (layer
    // phase) and the section folds from its top edge; neither re-runs composition per animation frame.
    let collapsible = ctx.style == .sidebar && header != nil
    let expanded = remember(file: file, line: line, column: column) { mutableStateOf(true) }
    let chevron = animateValueAsState(Float(collapsible && expanded.value ? 90 : 0), converter: .float,
                                      animationSpec: CupertinoMotion.snappy, file: file, line: line, column: column)
    let toggleHeader = rememberCallback(file: file, line: line, column: column) { expanded.value.toggle() }
    let chevronSide: CGFloat = LocalLayoutDirection.current == .rtl ? -1 : 1
    let anchor = remember(file: file, line: line, column: column) { NodeAnchor() }
    let headerHeight: CGFloat = mac ? 28 : glass ? 40.33 : 40
    if let index = LocalListViewport.current?.index {
        DisposableEffect(indexLabel ?? "", file: file, line: line, column: column) {
            guard let indexLabel else { return {} }
            let entry = ListIndex.Entry(label: indexLabel, anchor: anchor)
            index.entries.value.append(entry)
            return { index.entries.value.removeAll { $0 == entry } }
        }
    }
    let prominent = headerProminence == .increased && !mac && !tv
    Column(modifier.layoutId(ListSectionMark(hasHeader: header != nil, hasFooter: footer != nil, spacing: spacing ?? ctx.spacing)).fillMaxWidth().then(NodeAnchor.Element(anchor: anchor))) {
        if let header, tv {
            Text(header, modifier: Modifier.padding(horizontal: textInset).semantics { $0.heading() }, style: typography.headline, color: TV.ink(colors.isDark, 0.4), maxLines: 1)
        } else if let header, mac {
            let pinned = ctx.style == .plain || ctx.style == .inset ? LocalListViewport.current : nil
            MacSectionHeader(header, style: ctx.style, inset: textInset, expanded: collapsible ? expanded.value : nil, toggle: toggleHeader,
                             modifier: pinned.map { pinnedHeader($0, in: anchor, height: headerHeight, rise: ctx.style == .inset ? 10 : 0) } ?? .empty)
        } else if let header {
            let title = glass ? header : (ctx.style == .sidebar ? header : header.uppercased())
            if collapsible {
                Box(Modifier.fillMaxWidth().padding(start: textInset, top: glass ? 10 : 17, end: textInset, bottom: glass ? 10 : 7)
                        .clickable(toggleHeader, role: .button)
                        .semantics {
                            $0.heading()
                            $0.stateDescription = expanded.value ? "expanded" : "collapsed"
                            if expanded.value { $0.collapse { expanded.value = false; return true } }
                            else { $0.expand { expanded.value = true; return true } }
                        }) {
                    Row(Modifier.empty, spacing: 4, verticalAlignment: .center) {
                        Icon(systemName: chevronSide < 0 ? "chevron.left" : "chevron.right", contentDescription: nil,
                             modifier: Modifier.graphicsLayer { $0.rotationZ = chevronSide * CGFloat(chevron.value) },
                             pointSize: 12, weight: .semibold, tint: colors.secondaryLabel)
                        if glass {
                            Text(title, style: typography.headline, fontWeight: .semiBold, color: colors.secondaryLabel)
                        } else {
                            Text(title, style: typography.footnote, color: colors.secondaryLabel)
                        }
                    }
                }
            } else {
                // Plain lists pin the header of the section at the top until the next one pushes it away.
                let pinned = ctx.style == .plain ? LocalListViewport.current : nil
                let words = remember(file: file, line: line, column: column) { NodeAnchor() }, tone = remember(file: file, line: line, column: column) { ScrollEdgeTone() }
                Box(Modifier.fillMaxWidth().then(pinned == nil ? .empty : pinnedHeader(pinned!, in: anchor, height: headerHeight))
                        .then(pinned == nil || !glass ? .empty : stuckFade(pinned!, in: anchor, text: words, background: colors.background, dark: colors.isDark, tone: tone))
                        .padding(start: textInset, top: glass ? 10 : 17, end: textInset, bottom: glass ? 10 : 7)
                        .semantics { $0.heading() }) {
                    if glass {
                        Text(title, modifier: Modifier.empty.then(NodeAnchor.Element(anchor: words)), style: prominent ? typography.title3 : typography.headline, fontWeight: .semiBold, color: prominent ? colors.label : colors.secondaryLabel)
                    } else {
                        Text(title, style: typography.footnote, color: colors.secondaryLabel)
                    }
                }
            }
        } else {
            Box(Modifier.height(mac || glass || ctx.style == .plain || ctx.style == .sidebar ? 0 : 20)) {}
        }
        let rowMin = metrics.rowMin, pad = metrics.pad, rule = mac ? ListMetrics.macRule(ctx.style, colors.isDark) : colors.separator
        // Hairline separators: 1 / density, inset to the row's text leading edge (set per row below).
        let hairline = glass ? 1 : 1 / LocalDensity.current.density, trailing: CGFloat = mac ? (ctx.style == .plain ? 0 : pad) : glass ? CupertinoMetrics.listPadding : 0
        let shape: Shape = metrics.radius > 0 ? .continuous(metrics.radius) : .rectangle
        // Sidebar sections are transparent (rows carry their own selection pills), no card, no separators.
        let drawsCard = !tv && (ctx.style == .insetGrouped || ctx.style == .grouped)
        let rtl = LocalLayoutDirection.current == .rtl
        let sheet = LocalSheet.current
        let sectionBg = mac ? ListMetrics.colors(ctx.style, colors).card : ctx.style == .plain ? colors.background : ListMetrics.colors(ctx.style, colors).card
        let body = {
            CompositionLocalProvider(LocalListContext.provides(ListContext(style: ctx.style, inSection: true)), LocalTextStyle.provides(mac ? Mac.text() : LocalTextStyle.current)) {
                Layout(Modifier.fillMaxWidth()
                                .then(drawsCard ? Modifier.empty.sheetCard(sectionBg, shape: shape, dark: colors.isDark, sheet).clip(shape) : Modifier.empty)
                                .drawWithContent { s in
                                    for (y, h, c) in geometry.backgrounds { s.drawRect(c, topLeft: CGPoint(x: 0, y: y), size: CGSize(width: s.size.width, height: h)) }
                                    s.drawContent()
                                    if ctx.style != .sidebar, !tv {
                                        for sep in geometry.separators {
                                            s.drawRect(rule, topLeft: CGPoint(x: rtl ? trailing : sep.inset, y: sep.y - hairline),
                                                       size: CGSize(width: s.size.width - sep.inset - trailing, height: hairline))
                                        }
                                    }
                                },
                       content: content) { measurables, constraints in
                let width = constraints.maxW.isFinite ? constraints.maxW : 320
                var placed: [(Placeable, CGFloat, CGFloat, CGFloat)] = []   // placeable, x, y, rowHeight
                var seps: [(CGFloat, CGFloat)] = [], backgrounds: [(CGFloat, CGFloat, Color)] = []
                var y: CGFloat = 0
                func hides(_ i: Int) -> Bool { ((measurables[i].parentData as? LayoutIdParentData)?.layoutId as? ListRowInfo)?.hidesSeparator == true }
                for (i, m) in measurables.enumerated() {
                    let info = ((m.parentData as? LayoutIdParentData)?.layoutId as? ListRowInfo) ?? ListRowInfo(separatorInset: pad)
                    let row = info.row(m, width: width, pad: pad, rowMin: rowMin, extra: metrics.rowExtra), rowH = row.height
                    guard row.p.height > 0 else { placed.append((row.p, 0, y, 0)); continue }          // draws nothing: not a row
                    placed.append((row.p, row.x, y + row.y, rowH))
                    if let c = info.background { backgrounds.append((y, rowH, c)) }
                    y += rowH
                    if tv { y += metrics.gap; continue }
                    if i < measurables.count - 1 || (glass && !mac && ctx.style == .plain), ctx.style != .sidebar, !info.hidesSeparator, !(i + 1 < measurables.count && hides(i + 1)) {
                        if mac, drawsCard { y += hairline }
                        seps.append((y, info.separator(pad)))
                    }
                }
                geometry.separators = seps.map { (y: $0.0, inset: $0.1) }; geometry.backgrounds = backgrounds
                return layout(width, y) { _ in
                    for (p, x, py, _) in placed { p.placeRelative(x: x, y: py) }
                }
            }
        }
        }
        if collapsible {
            AnimatedVisibility(expanded.value,
                               enter: fadeIn(animationSpec: CupertinoMotion.snappy) +
                                      expandVertically(animationSpec: CupertinoMotion.snappy, expandFrom: .top),
                               exit: shrinkVertically(animationSpec: CupertinoMotion.snappy, shrinkTowards: .top) +
                                     fadeOut(animationSpec: CupertinoMotion.snappy)) { _ in
                body()
            }
        } else {
            body()
        }
        if tv {
            // One more row, not a stop for the focus.
            if let footer { Box(Modifier.fillMaxWidth().heightIn(min: metrics.rowMin).padding(horizontal: textInset), contentAlignment: .centerStart) { Text(footer, style: typography.body, color: TV.ink(colors.isDark)) } }
        } else if mac {
            if let footer {
                // In a list the footer is one more row, in the header's style.
                let form = drawsCard
                Box(Modifier.fillMaxWidth().heightIn(min: form ? 34 : 28).drawBehind { s in
                    if ctx.style == .inset || ctx.style == .plain {
                        s.drawRect(rule, topLeft: CGPoint(x: rtl ? trailing : pad, y: -hairline), size: CGSize(width: s.size.width - pad - trailing, height: hairline))
                    }
                }.padding(horizontal: textInset, vertical: form ? 10 : 6), contentAlignment: .centerStart) {
                    Text(footer, style: Mac.text(.small), fontWeight: form ? .regular : .semibold, color: Mac.ink(colors.isDark, colors.isDark ? 0.549 : 0.498))
                }
            }
        } else if let footer, glass, ctx.style == .plain {
            // A plain list shows the footer as one more row.
            Box(Modifier.fillMaxWidth().heightIn(min: listRowMinHeight()).padding(horizontal: textInset)
                    .drawBehind { s in
                        s.drawRect(colors.separator, topLeft: CGPoint(x: 0, y: s.size.height - 1), size: CGSize(width: s.size.width, height: 1))
                    }, contentAlignment: .centerStart) {
                Text(footer, style: typography.body, color: colors.label)
            }
            Box(Modifier.height(22)) {}
        } else if let footer {
            Box(Modifier.fillMaxWidth().padding(start: textInset, top: glass ? 8 : 7.67, end: textInset, bottom: glass ? 23.67 : 6.67)) {
                Text(footer, style: typography.footnote, color: colors.secondaryLabel)
            }
        } else if glass, ctx.style != .sidebar {
            Box(Modifier.height(ctx.style == .plain ? 22 : 18)) {}
        }
    }
}

/// A tappable full-bleed list row with the cell highlight (systemGray4 while pressed, as UITableView),
/// optional leading icon (SF Symbol in a tinted rounded square, as Settings) and trailing accessory.
public func ListRow(title: String? = nil, subtitle: String? = nil, systemImage: String? = nil, iconColor: Color? = nil,
                    value: String? = nil, showsChevron: Bool = false, titleColor: Color? = nil, modifier: Modifier = .empty,
                    enabled: Bool = true, role: Role? = .button, selected: Bool = false,
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                    onClick: (() -> Void)? = nil, trailing: (() -> Void)? = nil, content: (() -> Void)? = nil) {
    let colors = LocalColorScheme.current
    let typography = LocalTypography.current
    let ctx = LocalListContext.current
    if Mac.isOn {
        return MacListRow(title: title, subtitle: subtitle, systemImage: systemImage, iconColor: iconColor, value: value, showsChevron: showsChevron,
                          titleColor: titleColor, modifier: modifier, enabled: enabled, role: role, selected: selected, style: ctx?.style ?? .inset,
                          file: file, line: line, column: column, onClick: onClick, trailing: trailing, content: content)
    }
    if TV.isOn {
        return TVListRow(title: title, subtitle: subtitle, systemImage: systemImage, iconColor: iconColor, value: value, showsChevron: showsChevron, titleColor: titleColor,
                         modifier: modifier, enabled: enabled, role: role, selected: selected, file: file, line: line, column: column, onClick: onClick, trailing: trailing, content: content)
    }
    // Plain rows use the 16 pt cell margin (so their separators inset to 16 / 56 with an icon);
    // grouped rows pad 20 inside the full-width section card.
    let pad: CGFloat = ctx?.style == .grouped ? CupertinoMetrics.listMargin : ctx?.style == .plain && LocalPadRole.current != nil ? 8 : CupertinoMetrics.listPadding
    let sidebar = ctx?.style == .sidebar
    // A pill as high as the row: gray with a tinted title in the sidebar, tinted with a white title in the middle column.
    let pill = LocalPadRole.current != nil && (sidebar || ctx?.style == .plain), filled = pill && selected && !sidebar
    let titleColor = pill && selected ? (sidebar ? currentTint : Color(1, 1, 1)) : titleColor
    let cb = rememberCallback(file: file, line: line, column: column) { onClick?() }
    let hasIcon = systemImage != nil
    // Cell highlight: in immediately on touch-down (the UITableView highlight has no delay), fading out
    // ~180 ms ease-out on release. Tinted action rows highlight in the tint instead of gray.
    let tint = currentTint
    let tintedRow = onClick != nil && content == nil && titleColor != nil && titleColor == tint
    let pressedFill = animateValueAsState(Float(cb.isPressed ? 1 : 0), converter: .float,
                                          animationSpec: cb.isPressed ? CupertinoMotion.press : tween(durationMillis: 180, easing: EaseOut),
                                          file: file, line: line, column: column)
    var m = modifier.layoutId(ListRowInfo(fullBleed: true, separatorInset: hasIcon ? pad + 40 : pad))
        .fillMaxWidth().heightIn(min: listRowMinHeight())
        .drawBehind { s in
            // Sidebar selection: a 10 pt capsule in the accent (solid for tinted action rows).
            if pill, selected { s.drawRoundRect(filled ? tint : colors.isDark ? Color(1, 1, 1, 0.11) : Color(0, 0, 0, 0.12), topLeft: .zero, size: s.size, cornerRadius: min(26, s.size.height / 2)) }
            else if sidebar, selected { s.drawRoundRect(tintedRow ? tint : tint.copy(alpha: 0.16), size: s.size, cornerRadius: 10) }
            let a = pressedFill.value
            if a > 0.003 {
                let base = tintedRow ? tint : (colors.isDark ? Color(0.23, 0.23, 0.24) : Color(0.82, 0.82, 0.84))
                if sidebar || pill { s.drawRoundRect(base.copy(alpha: base.alpha * a), size: s.size, cornerRadius: pill ? min(26, s.size.height / 2) : 10) }
                else { s.drawRect(base.copy(alpha: base.alpha * a)) }
            }
        }
    // Inside: the card or the bar around it would cut a ring at the row's edge.
    if onClick != nil, enabled { m = m.focusShape(.rounded(sidebar && !pill ? 10 : 23), inset: sidebar || pill ? 0 : 5).clickable(cb, role: role) }
    let stacked = LocalConfiguration.current.contentSizeCategory.isAccessibilityCategory      // the value goes below the title
    let isButton = onClick != nil
    Row(m.semantics(mergeDescendants: true) {
            if selected { $0.selected = true }
            if isButton, !enabled { $0.disabled(); if let role { $0.role = role } }     // no `clickable` says so then
        }.padding(horizontal: pad, vertical: stacked || CupertinoMetrics.isGlass ? 15 : 11), spacing: 12,
        verticalAlignment: .center) {
        if let systemImage {
            Box(Modifier.size(28).background(iconColor ?? currentTint, shape: .continuous(7)), contentAlignment: .center) {
                Icon(systemName: systemImage, contentDescription: nil, pointSize: 16, weight: .medium, tint: Color(1, 1, 1))
            }
        }
        Column(Modifier.weight(1), spacing: stacked ? 3 : 2) {
            if let content { content() }
            if let title {
                Text(title, style: typography.body,
                     color: enabled ? (titleColor ?? colors.label) : colors.tertiaryLabel)
            }
            if let subtitle { Text(subtitle, style: typography.subheadline, color: colors.secondaryLabel) }
            if let value, stacked { Text(value, style: typography.body, color: colors.secondaryLabel) }
        }
        if let value, !stacked { Text(value, style: typography.body, color: colors.secondaryLabel, maxLines: 1) }
        if let trailing { trailing() }
        if showsChevron {
            RowChevron(tint: colors.tertiaryLabel)
        }
    }
}

/// A Button inside a List section: a full-width row with the tint (or red for destructive) title.
public func ListButton(_ title: String, role: ButtonRole? = nil, systemImage: String? = nil, modifier: Modifier = .empty,
                       enabled: Bool = true,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, action: @escaping () -> Void) {
    let colors = LocalColorScheme.current
    ListRow(title: title, systemImage: systemImage, iconColor: role == .destructive ? colors.red : nil,
            titleColor: role == .destructive ? colors.red : currentTint, modifier: modifier, enabled: enabled,
            file: file, line: line, column: column, onClick: action)
}

// MARK: - Swipe actions (guide §3.1.2: the 4-phase uncover state machine)

/// Full-swipe arm/disarm spring (response ≈ 0.25 s, ζ 0.85): drives the primary pill's stretch.
private let swipeArmSpring = AnimationSpec.spring(dampingRatio: 0.85, stiffness: 631, visibilityThreshold: 0.001)
/// Open / dismiss snap (response ≈ 0.35 s, ζ 0.9).
private let swipeSnapSpring = AnimationSpec.spring(dampingRatio: 0.9, stiffness: 321, visibilityThreshold: 0.001)
/// Destructive commit: the row slides off-screen (response ≈ 0.32 s, ζ 0.9).
private let swipeCommitSpring = AnimationSpec.spring(dampingRatio: 0.9, stiffness: 385, visibilityThreshold: 0.001)

/// UISwipeActionsConfiguration: ~74 pt per resting action; the full-swipe arm threshold is ~55 % of the row
/// width, disarming again below ~45 % (hysteresis).
private let swipeActionWidth: CGFloat = 74
private let swipeArmFraction: CGFloat = 0.55
private let swipeDisarmFraction: CGFloat = 0.45

/// UIKit's rubber band (c = 0.55): `over` points past a `dim`-sized edge land on the decelerating remainder.
private func swipeRubberBand(_ over: CGFloat, _ dim: CGFloat) -> CGFloat {
    guard dim > 0, over > 0 else { return 0 }
    return (1 - 1 / ((over * 0.55 / dim) + 1)) * dim
}

/// SwiftUI's `.swipeActions(edge:allowsFullSwipe:)` as a row wrapper (`SwipeAction`s from Extras):
/// dragging horizontally reveals the `.leading` / `.trailing` actions proportionally — each button grows
/// from 0 to its 74 pt resting width while the row content translates 1:1, both driven from the drag
/// `Animatable`s in the measure/layer phases, so a swipe recomposes nothing. Past the strip the drag
/// rubber-bands when `allowsFullSwipe` is off; when it is on (the default for the first / primary action),
/// crossing ~55 % of the row width ticks a rigid haptic and a decoupled spring stretches the primary pill
/// to meet the row edge while the secondary actions collapse; pulling back under ~45 % reverses it with a
/// light tick. Releasing armed commits the first action (destructive actions slide the row off-screen
/// first); releasing in the open zone snaps to the strip, otherwise back to rest.
public func SwipeActions(leading: [SwipeAction] = [], trailing: [SwipeAction] = [], allowsFullSwipe: Bool = true,
                         modifier: Modifier = .empty,
                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                         content: @escaping () -> Void) {
    let colors = LocalColorScheme.current
    let offset = remember(file: file, line: line, column: column) { Animatable(Float(0), converter: .float) }
    let primary = remember(file: file, line: line, column: column) { Animatable(Float(0), converter: .float) }
    let width = remember(file: file, line: line, column: column) { mutableStateOf(CGFloat(1)) }
    let armedSide = remember(file: file, line: line, column: column) { mutableStateOf(0) }   // −1 trailing, +1 leading
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    let trailingW = CGFloat(trailing.count) * swipeActionWidth
    let leadingW = CGFloat(leading.count) * swipeActionWidth

    func color(_ a: SwipeAction) -> Color { a.tint ?? (a.role == .destructive ? colors.red : colors.gray) }
    func snap(_ target: CGFloat) {
        _ = scope.launch { await offset.animateTo(Float(target), animationSpec: swipeSnapSpring) }
    }
    func setPrimary(_ target: Float) {
        _ = scope.launch { await primary.animateTo(target, animationSpec: swipeArmSpring) }
    }
    func disarm() {
        armedSide.value = 0
        setPrimary(0)
    }
    func run(_ a: SwipeAction, direction: CGFloat) {
        CupertinoHaptics.impact(.medium)
        armedSide.value = 0
        if a.role == .destructive {
            _ = scope.launch {
                await offset.animateTo(Float(direction * width.value), animationSpec: swipeCommitSpring)
                a.action()
                offset.snapTo(0)
                primary.snapTo(0)
            }
        } else {
            a.action()
            _ = scope.launch { await primary.animateTo(0, animationSpec: swipeSnapSpring) }
            snap(0)
        }
    }
    let latest = rememberUpdatedState((leading, trailing, allowsFullSwipe), file: file, line: line, column: column)     // for the gesture, which outlives a composition
    // `offset` counts towards the end of the line; on the screen that is to the left where text runs from the right.
    let towardsEnd: CGFloat = LocalLayoutDirection.current == .rtl ? -1 : 1
    Box(modifier.fillMaxWidth().layoutId(ListRowInfo(fullBleed: true)).clipToBounds()
            .onSizeChanged { width.value = $0.width }
            .semantics {
                $0.customActions = leading.map { a in CustomAccessibilityAction(label: a.title) { run(a, direction: 1); return true } }
                    + trailing.map { a in CustomAccessibilityAction(label: a.title) { run(a, direction: -1); return true } }
            }) {
        // The action strips: every button is measured at its share of the revealed width (proportional
        // reveal; once armed the primary stretches to the full reveal while the others collapse to 0).
        Box(Modifier.matchParentSize()) {
            if !leading.isEmpty {
                Row(Modifier.align(.centerStart).fillMaxHeight()) {
                    for (i, a) in leading.enumerated() {
                        swipeActionButton(a, side: 1, isPrimary: i == 0, offset: offset, primary: primary,
                                          count: leading.count, color: color(a)) { run(a, direction: 1) }
                    }
                }
            }
            if !trailing.isEmpty {
                Row(Modifier.align(.centerEnd).fillMaxHeight()) {
                    for (i, a) in trailing.reversed().enumerated() {
                        swipeActionButton(a, side: -1, isPrimary: trailing.count - 1 - i == 0, offset: offset,
                                          primary: primary, count: trailing.count, color: color(a)) { run(a, direction: -1) }
                    }
                }
            }
        }
        // The row itself: translates 1:1 with the drag in the layer phase (0 recompositions per frame).
        Box(Modifier.fillMaxWidth()
                .graphicsLayer { $0.translationX = towardsEnd * CGFloat(offset.asState.value) }
                .background(LocalListContext.current?.style.hasCard == true ? colors.secondaryGroupedBackground : colors.background)
                .pointerInput("swipe-actions", towardsEnd) { s in
                    // Where the finger has brought the row, before the rubber band.
                    var at: CGFloat = 0, lastT: Double = 0, velocity: CGFloat = 0
                    try await s.detectHorizontalDragGestures(onDragStart: { _ in
                        MainActor.assumeIsolated {
                            at = CGFloat(offset.value)
                            lastT = CACurrentMediaTime()
                            velocity = 0
                            if armedSide.value != 0 { disarm() }
                            primary.snapTo(0)
                        }
                    }, onDragEnd: {
                        MainActor.assumeIsolated {
                            let (leading, trailing, allowsFullSwipe) = latest.value, trailingW = CGFloat(trailing.count) * swipeActionWidth, leadingW = CGFloat(leading.count) * swipeActionWidth
                            let x = CGFloat(offset.value)
                            if armedSide.value == -1, let first = trailing.first { run(first, direction: -1); return }
                            if armedSide.value == 1, let first = leading.first { run(first, direction: 1); return }
                            if armedSide.value != 0 { disarm() }
                            // Open snap: past ~half the strip, or a >300 pt/s fling toward it.
                            if !trailing.isEmpty, x <= -trailingW / 2 || (velocity < -300 && x < -8) { snap(-trailingW) }
                            else if !leading.isEmpty, x >= leadingW / 2 || (velocity > 300 && x > 8) { snap(leadingW) }
                            else { snap(0) }
                        }
                    }, onDragCancel: {
                        MainActor.assumeIsolated {
                            if armedSide.value != 0 { disarm() }
                            snap(0)
                        }
                    }) { change, moved in
                        change.consume()
                        let now = CACurrentMediaTime(), dx = towardsEnd * moved
                        MainActor.assumeIsolated {
                            let (leading, trailing, allowsFullSwipe) = latest.value, trailingW = CGFloat(trailing.count) * swipeActionWidth, leadingW = CGFloat(leading.count) * swipeActionWidth
                            at += dx
                            var x = at
                            let w = width.value
                            let maxT = allowsFullSwipe && !trailing.isEmpty ? w : trailingW
                            let maxL = allowsFullSwipe && !leading.isEmpty ? w : leadingW
                            // Rubber-band past the reachable range (UIKit's c = 0.55 when full swipe is off,
                            // the strip itself is the reachable range then).
                            if x > maxL { x = maxL + swipeRubberBand(x - maxL, w) }
                            if x < -maxT { x = -(maxT + swipeRubberBand(-x - maxT, w)) }
                            if leading.isEmpty { x = min(x, 0) }
                            if trailing.isEmpty { x = max(x, 0) }
                            let dt = now - lastT
                            if dt > 0.0005 { velocity = velocity * 0.6 + (dx / CGFloat(dt)) * 0.4 }
                            lastT = now
                            // Phase 3: arm / disarm with hysteresis and the threshold ticks.
                            if allowsFullSwipe {
                                if x < -w * swipeArmFraction, !trailing.isEmpty, armedSide.value != -1 {
                                    armedSide.value = -1
                                    CupertinoHaptics.impact(.rigid)
                                    setPrimary(1)
                                } else if x > w * swipeArmFraction, !leading.isEmpty, armedSide.value != 1 {
                                    armedSide.value = 1
                                    CupertinoHaptics.impact(.rigid)
                                    setPrimary(1)
                                } else if armedSide.value == -1, x > -w * swipeDisarmFraction {
                                    CupertinoHaptics.impact(.light)
                                    disarm()
                                } else if armedSide.value == 1, x < w * swipeDisarmFraction {
                                    CupertinoHaptics.impact(.light)
                                    disarm()
                                }
                            }
                            offset.snapTo(Float(x))
                        }
                    }
                }
                .onTap { _ in
                    MainActor.assumeIsolated {
                        if offset.value != 0 {
                            disarm()
                            primary.snapTo(0)
                            snap(0)
                        }
                    }
                }) {
            content()
        }
    }
}

/// One action in a revealed strip: measured at its slot of the reveal (proportional until armed, then the
/// primary takes the full reveal) with its content fading in as the slot grows — reading only the drag and
/// primary `Animatable`s, so revealing never recomposes.
private func swipeActionButton(_ a: SwipeAction, side: CGFloat, isPrimary: Bool,
                               offset: Animatable<Float>, primary: Animatable<Float>, count: Int, color: Color,
                               onClick: @escaping () -> Void) {
    func slot() -> CGFloat {
        let reveal = max(0, side * CGFloat(offset.asState.value))
        let e = CGFloat(primary.asState.value)
        let prop = reveal / CGFloat(max(1, count))
        return (1 - e) * prop + e * (isPrimary ? reveal : 0)
    }
    let cb = onClick
    Column(Modifier.fillMaxHeight()
            .layout { m, c in
                let slot = slot()
                let p = m.measure(Constraints(minW: slot, maxW: slot, minH: c.minH, maxH: c.maxH))
                return layout(slot, p.height) { _ in p.placeRelative(x: 0, y: 0) }
            }
            .background(color)
            .clickable(role: .button) { cb() }
            .semantics(mergeDescendants: true) { $0.contentDescription = a.title },
           verticalArrangement: .center, horizontalAlignment: .center) {
        Column(Modifier.graphicsLayer { $0.alpha = max(0, min(1, slot() / 48)) }, horizontalAlignment: .center) {
            if let img = a.systemImage {
                Icon(systemName: img, contentDescription: nil, pointSize: 17, tint: Color(1, 1, 1))
            }
            Text(a.title, size: a.systemImage == nil ? 15 : 13, fontWeight: .medium, color: Color(1, 1, 1), maxLines: 1)
        }
    }
}

/// The arrow of a navigation or disclosure row. iOS 26: a small symbol in the row's text size, so it grows with
/// Dynamic Type (measured at XS, default and XXXL).
func RowChevron(tint: Color, modifier: Modifier = .empty, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let glass = CupertinoMetrics.isGlass
    Icon(systemName: LocalLayoutDirection.current == .rtl ? "chevron.left" : "chevron.right", contentDescription: nil, modifier: modifier,     // forward
         pointSize: glass ? LocalTypography.current.body.size : 14, weight: .semibold, scale: glass ? .small : .medium, tint: tint,
         file: file, line: line, column: column)
}

/// SwiftUI's `DisclosureGroup`: a row with a rotating chevron that expands its content.
public func DisclosureGroup(_ title: String, isExpanded: (some BindingConvertible<Bool>)? = Optional<Binding<Bool>>.none,
                            modifier: Modifier = .empty,
                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    let own = remember(file: file, line: line, column: column) { mutableStateOf(false) }
    let b = isExpanded?.binding ?? Binding(own)
    let expanded = b.wrappedValue
    let colors = LocalColorScheme.current
    let inList = LocalListContext.current?.inSection == true
    // Chevron turns 90° on a snappy spring (read in the layer phase: 0 recompositions per frame).
    let rot = animateValueAsState(Float(expanded ? 90 : 0), converter: .float, animationSpec: CupertinoMotion.snappy,
                                  file: file, line: line, column: column)
    let formRow = Mac.isOn && inList && LocalListContext.current?.style.hasCard == true
    // In right-to-left the arrow points left and turns the other way round to point down.
    let rtl = LocalLayoutDirection.current == .rtl, side: CGFloat = rtl ? -1 : 1
    Column(modifier.fillMaxWidth().layoutId(ListRowInfo(fullBleed: inList, separatorInset: formRow ? 10 : 16)).padding(vertical: formRow ? 10 : 0)) {
        let states = Modifier.semantics {
            $0.stateDescription = expanded ? "expanded" : "collapsed"
            if expanded { $0.collapse { b.wrappedValue = false; return true } } else { $0.expand { b.wrappedValue = true; return true } }
        }
        if Mac.isOn {
            // The arrow stands before the title, which stays in the text color.
            let style = LocalListContext.current?.style ?? .inset, form = inList && style.hasCard, outline = inList && !form
            Row(Modifier.fillMaxWidth().heightIn(min: outline ? ListMetrics.of(style).rowMin : 20).then(states)
                    .clickable(interactionSource: nil, indication: nil, role: .button) { b.wrappedValue = !b.value }
                    .padding(horizontal: form ? 10 : outline ? ListMetrics.of(style).pad - 2 : 0), spacing: 3, verticalAlignment: .center) {
                Box(.width(8), contentAlignment: .center) {
                    Icon(systemName: rtl ? "chevron.left" : "chevron.right", contentDescription: nil, modifier: Modifier.graphicsLayer { $0.rotationZ = side * CGFloat(rot.value) },
                         pointSize: 9, weight: .bold, tint: Mac.ink(colors.isDark, outline ? 0.5 : 0.27))
                }
                MacLabel { Text(title) }
            }
        } else
        // On its own (no list) it is a plain button: tinted title, chevron in the text color, content centered below.
        if !inList {
            let press = remember(file: file, line: line, column: column &+ 1) { MutableInteractionSource() }
            let isPressed = press.collectIsPressedAsState()
            Row(Modifier.fillMaxWidth().then(states)
                    .clickable(interactionSource: press, indication: nil, role: .button) { b.wrappedValue = !b.value }
                    .padding(vertical: 4)
                    .graphicsLayer { $0.alpha = isPressed.value ? 0.55 : 1 }, verticalAlignment: .center) {
                Text(title, modifier: Modifier.weight(1), color: currentTint)
                RowChevron(tint: colors.label, modifier: Modifier.graphicsLayer { $0.rotationZ = side * CGFloat(rot.value) })
            }
        } else { ListRow(title: title, modifier: states, file: file, line: line, column: column, onClick: { b.wrappedValue = !b.value }, trailing: {
            RowChevron(tint: currentTint, modifier: Modifier.graphicsLayer { $0.rotationZ = side * CGFloat(rot.value) })
        }) }
        // Height + alpha expand from the top edge so the rows below slide smoothly instead of jumping.
        AnimatedVisibility(expanded,
                           enter: fadeIn(animationSpec: CupertinoMotion.snappy) +
                                  expandVertically(animationSpec: CupertinoMotion.snappy, expandFrom: .top),
                           exit: shrinkVertically(animationSpec: CupertinoMotion.snappy, shrinkTowards: .top) +
                                 fadeOut(animationSpec: CupertinoMotion.snappy)) { _ in
            if Mac.isOn {
                let style = LocalListContext.current?.style ?? .inset, outline = inList && !style.hasCard
                if outline { MacOutlineRows(style, content: content) }
                else { Column(Modifier.fillMaxWidth().padding(horizontal: inList ? 10 : 0).padding(top: 4), spacing: 4, horizontalAlignment: .center) { MacLabel(content: content) } }
                return
            }
            Column(inList ? Modifier.fillMaxWidth().padding(start: CupertinoMetrics.listPadding + 16, end: CupertinoMetrics.listPadding)
                          : Modifier.fillMaxWidth(), horizontalAlignment: inList ? .start : .center) {
                content()
            }
        }
    }
}

/// A data-driven, lazily composed list (SwiftUI `List(items) { item in … }`): rows are inset grouped in one
/// section, with separators and rounded first/last rows.
public func LazyList<T>(_ items: [T], id: @escaping (T) -> AnyHashable, style: ListStyle = .automatic,
                        modifier: Modifier = .empty, header: String? = nil,
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                        row: @escaping (T) -> Void) {
    let colors = LocalColorScheme.current
    let typography = LocalTypography.current
    let style = style.resolved, mac = Mac.isOn, metrics = ListMetrics.of(style), tones = ListMetrics.colors(style, colors)
    let inset = metrics.margin, r = metrics.radius, pad = metrics.pad, rule = mac ? Mac.ink(colors.isDark, 0.09) : colors.separator
    let bg = mac && !style.hasCard ? Color(0, 0, 0, 0) : !mac && style == .plain ? colors.background : tones.card, sheet = LocalSheet.current
    let glass = CupertinoMetrics.isGlass, hairline = glass ? 1 : 1 / LocalDensity.current.density
    let state = rememberLazyListState(file: file, line: line, column: column)
    let keys = rememberMacListKeys(file: file, line: line, column: column)
    let rtl = LocalLayoutDirection.current == .rtl
    ScrollUnderBar(modifier.macListKeys(keys).sheetBackground(mac ? tones.ground : style == .plain ? colors.background : colors.groupedBackground, LocalSheet.current),
                   position: { state.firstVisibleItemIndex > 0 ? 1000 : state.firstVisibleItemScrollOffset }, by: { _ = state.dispatchRawDelta($0) }, file: file, line: line, column: column) { frame, insets in
    let space = isBelowBar(insets) && header == nil ? listTopSpace(style) : 0
    CompositionLocalProvider(LocalMacListKeys.provides(keys), LocalColorScheme.provides(colors.insideContainer)) {
    LazyColumn(frame, state: state, contentPadding: EdgeInsets(top: insets.top + space, bottom: insets.bottom), file: file, line: line, column: column) { scope in
        if let header {
            scope.item(key: "__header") {
                if mac { return Box(Modifier.padding(horizontal: inset)) { MacSectionHeader(header, style: style, inset: pad, expanded: nil, toggle: nil, modifier: .empty) } }
                Box(Modifier.fillMaxWidth().padding(start: inset + 16, top: 10, end: inset + 16, bottom: 10)) {
                    Text(header, style: typography.headline, fontWeight: .semiBold, color: colors.secondaryLabel)
                }
            }
        }
        let n = items.count
        scope.items(count: n, key: { id(items[$0]) }) { i in
            let first = i == 0, last = i == n - 1
            let shape: Shape = r == 0 ? .rectangle
                : .rounded(topStart: first ? r : 0, topEnd: first ? r : 0, bottomEnd: last ? r : 0, bottomStart: last ? r : 0)
            Box(Modifier.fillMaxWidth().padding(horizontal: inset).sheetCard(bg, shape: shape, dark: colors.isDark, sheet)
                    .drawWithContent { s in
                        s.drawContent()
                        if !last, !(mac && style == .sidebar) {
                            let w = s.size.width - (glass ? 2 * pad : 16)
                            s.drawRect(rule, topLeft: CGPoint(x: rtl ? s.size.width - pad - w : pad, y: s.size.height - hairline),
                                       size: CGSize(width: w, height: hairline))
                        }
                    }) {
                CompositionLocalProvider(LocalListContext.provides(ListContext(style: style, inSection: true)), LocalTextStyle.provides(mac ? Mac.text() : LocalTextStyle.current)) {
                    Box(Modifier.fillMaxWidth().heightIn(min: metrics.rowMin), contentAlignment: .centerStart) {
                        row(items[i])
                    }
                }
            }
        }
    }
    }
    }
}
#endif
