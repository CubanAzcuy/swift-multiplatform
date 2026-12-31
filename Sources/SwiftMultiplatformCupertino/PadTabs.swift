#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

// `TabView` in a wide window of an iPad (measured on SwiftUI's, iPadOS 26.5): the tabs stand in the middle of the navigation
// bar's row, and with `.sidebarAdaptable` their glass flows into a sidebar and back.

enum Pad {
    /// Regular in both directions, as on an iPad and never on an iPhone. In a narrow window the views have their iPhone form.
    static var isWide: Bool {
        guard CupertinoMetrics.isGlass, !Mac.isOn, !TV.isOn else { return false }
        let c = LocalConfiguration.current
        return c.horizontalSizeClass == .regular && c.verticalSizeClass == .regular
    }
    /// A page of its full width there: titles and lists stand 20 pt from its edges, as on a sheet's card; in columns and an iPhone's sheet 16.
    static var isRoomy: Bool { LocalPadRole.current == nil && (LocalSheet.current == nil ? isWide : LocalSheet.current?.sizing != nil) }
    /// Columns, inspector, popover: critically damped, 0.35 s.
    static let spring = AnimationSpec.spring(dampingRatio: 1, stiffness: 322, visibilityThreshold: 0.001)
    /// A sidebar leaving settles with a touch of give and is gone sooner (filmed, upright and landscape: damping 0.9).
    static let hideSpring = AnimationSpec.spring(dampingRatio: 0.9, stiffness: 306, visibilityThreshold: 0.001)
    /// Bar buttons stand 10 pt from the edge, titles 20.
    static let barSide: CGFloat = 10, titleSide: CGFloat = 20
    /// What a panel lying over the page takes away from it.
    static func dim(_ dark: Bool) -> Float { dark ? 0.48 : 0.2 }
    static let gap: CGFloat = 10
    static let panelRadius: CGFloat = 22

    /// A panel over the page or beside it.
    static func panel(_ size: CGSize, radius: CGFloat, dark: Bool, amount: CGFloat = 1) -> GlassSpec {
        var g = GlassSpec(rect: CGRect(origin: .zero, size: size), radii: SIMD4(repeating: Float(radius)))
        g.blur = 6 + 6 * amount; g.refraction = 12; g.bezel = 18; g.saturation = 1.6; g.highlight = dark ? 0.2 : 0.11; g.rimWidth = dark ? 1 : 1.1
        g.tint = dark ? lerp(Color(0.131, 0.131, 0.133, 0.75), Color(0.075, 0.075, 0.075, 0.8), Float(amount)) : lerp(GlassSpec.lightBarVeil, Color(0.975, 0.975, 0.984, 0.76), Float(amount))
        if !dark { g.barShadow() }
        g.dispersion = 0.05; g.dark = dark; g.isBar = true
        return g
    }
}

/// SwiftUI's `tabViewStyle`: `.sidebarAdaptable` adds the button that turns the tabs of a wide window into a sidebar.
/// `.page` has no bar: swipe from tab to tab.
public enum TabViewStyle: Equatable {
    case automatic, sidebarAdaptable, tabBarOnly
    case page(indexDisplayMode: PageIndexDisplayMode = .automatic)
}
/// SwiftUI's `defaultAdaptableTabBarPlacement(_:)`.
public enum AdaptableTabBarPlacement: Equatable { case automatic, tabBar, sidebar }

/// SwiftUI's `TabSection(_:) { Tab(…) … }`: one tab in the bar of a wide window, a group in its sidebar, single tabs on an iPhone.
public func TabSection(_ title: String, customizationID: String? = nil, content: () -> Void) {
    guard let registry = LocalTabRegistry.current else { return }
    let before = (registry.section, registry.sectionID)
    registry.section = title; registry.sectionID = customizationID
    content()
    (registry.section, registry.sectionID) = before
}

/// Tabs of different widths, one after another. A position is an index or anything between two.
struct TabStops: Equatable {
    var edges: [CGFloat]
    init(edges: [CGFloat]) { self.edges = edges }
    init(count: Int, width: CGFloat) { edges = (0...max(1, count)).map { CGFloat($0) * width } }
    var count: Int { edges.count - 1 }
    private func mid(_ i: Int) -> CGFloat { (edges[i] + edges[i + 1]) / 2 }
    private func between(_ p: CGFloat, _ f: (Int) -> CGFloat) -> CGFloat {
        let p = max(0, min(CGFloat(count - 1), p)), i = min(Int(p), count - 1), j = min(i + 1, count - 1)
        return f(i) + (f(j) - f(i)) * (p - CGFloat(i))
    }
    func center(_ p: CGFloat) -> CGFloat { between(p, mid) }
    func width(_ p: CGFloat) -> CGFloat { between(p) { edges[$0 + 1] - edges[$0] } }
    func index(at x: CGFloat) -> Int { max(0, min(count - 1, (edges.firstIndex { $0 > x } ?? edges.count) - 1)) }
    /// The position whose center is at `x`, held to the first and last tab's.
    func position(at x: CGFloat) -> CGFloat {
        guard count > 1, x > mid(0) else { return 0 }
        for i in 1..<count where x < mid(i) { return CGFloat(i - 1) + (x - mid(i - 1)) / (mid(i) - mid(i - 1)) }
        return CGFloat(count - 1)
    }
}

/// What the pages' navigation bars have to know: while the tabs stand in their row, there is no room for an inline title.
final class PadTabs {
    let isUp = mutableStateOf(true)
    let side: Animatable<Float>, tall: Animatable<Float>
    let barWidth = mutableStateOf(CGFloat(0))
    private let scope: TaskScope
    /// Opening, the glass goes to the edge first and then down; closing, up first and then to the middle.
    static let toEdge = AnimationSpec.spring(dampingRatio: 1, stiffness: 900, visibilityThreshold: 0.001)
    static let toMiddle = AnimationSpec.spring(dampingRatio: 1, stiffness: 196, visibilityThreshold: 0.001)
    static let up = AnimationSpec.spring(dampingRatio: 1, stiffness: 620, visibilityThreshold: 0.001)

    init(scope: TaskScope, sidebar: Bool) {
        self.scope = scope
        side = Animatable(sidebar ? 1 : 0, converter: .float); tall = Animatable(sidebar ? 1 : 0, converter: .float)
        isUp.value = !sidebar
    }

    func show(sidebar: Bool) {
        guard isUp.value == sidebar else { return }
        isUp.value = !sidebar
        let still = CupertinoMotion.reduceMotion
        run(side, sidebar ? 1 : 0, sidebar || still ? 0 : 140, sidebar ? Self.toEdge : Self.toMiddle)
        run(tall, sidebar ? 1 : 0, !sidebar || still ? 0 : 85, sidebar ? Pad.spring : Self.up)
    }

    private func run(_ a: Animatable<Float>, _ goal: Float, _ wait: Int64, _ spec: AnimationSpec) {
        _ = scope.launch { [weak self] in
            if wait > 0 {
                let start = await withFrameNanos()
                while await withFrameNanos() - start < wait * 1_000_000 { if Task.isCancelled { return } }
            }
            // Turned around while waiting: the later order counts.
            guard let self, self.isUp.value == (goal == 0) else { return }
            await a.animateTo(goal, animationSpec: spec)
        }
    }
}
let LocalPadTabs = staticCompositionLocalOf { Optional<PadTabs>.none }
/// How much of the top safe area is the tab bar.
let LocalTabsSafeArea = compositionLocalOf { CGFloat(0) }

enum PadTabLook {
    static let height: CGFloat = 44, edge: CGFloat = 4, item: CGFloat = 36
    static let sidebar: CGFloat = 270
    /// Top tabs add this to a page's top safe area (SwiftUI: 96 under a 32 pt status bar).
    static let safeArea: CGFloat = 64
    /// From this width on the sidebar stands beside the page; in a narrower window it lies over it.
    static let besides: CGFloat = 1000

    /// More tabs than fit: whole tabs a page at a time, with a chevron to the rest. Kept 150 from each side of the window (measured at 820,
    /// where four of nine are shown).
    static let chevron: CGFloat = 30, reserve: CGFloat = 150

    /// Which tabs of these widths stand in `room`: from `first` on (negative: the page that ends with tab `-first - 1`), moved so that
    /// `keep` is among them.
    static func page(_ widths: [CGFloat], room: CGFloat, first: Int, keep: Int?) -> ClosedRange<Int> {
        let n = widths.count
        if n == 0 || widths.reduce(0, +) <= room { return 0...max(0, n - 1) }
        func last(from f: Int) -> Int {
            var at = f, used = widths[f] + (f > 0 ? chevron : 0)
            while at + 1 < n, used + widths[at + 1] + (at + 2 < n ? chevron : 0) <= room { at += 1; used += widths[at] }
            return at
        }
        var f = max(0, min(first, n - 1))
        if first < 0 {
            f = min(-first - 1, n - 1)
            while f > 0, last(from: f - 1) >= -first - 1 { f -= 1 }
        }
        if let keep, keep < f { f = keep }
        if let keep { while f < keep, last(from: f) < keep { f += 1 } }
        // No empty room after the last tab.
        while f > 0, last(from: f - 1) == n - 1 { f -= 1 }
        return f...last(from: f)
    }

    static func rect(window: CGSize, top: CGFloat, bar: CGFloat, side: CGFloat, tall: CGFloat) -> CGRect {
        func mix(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }
        return CGRect(x: mix((window.width - bar) / 2, Pad.gap, side), y: top, width: mix(bar, sidebar, side),
                      height: mix(height, max(height, window.height - top - Pad.gap), tall))
    }
}

/// A tab of the bar: a single one, or a section with all of its tabs.
struct PadTab: Equatable {
    var title: String, systemImage: String, badge: String?, isSearch: Bool, isSection: Bool, tabs: [Int]
    var id: String?, behavior = TabCustomizationBehavior.automatic, isHiddenInBar = false
    var key: String { (isSection ? "section " : "") + (id ?? title) }
    /// Only what has an ID and isn't disabled can be moved.
    var movableID: String? { behavior == .disabled ? nil : id }

    /// The tabs of the bar in the user's order, without what is hidden. The search tab comes last.
    static func bar(_ entries: [TabRegistry.Entry], _ c: TabViewCustomization = TabViewCustomization()) -> [PadTab] {
        var all = groups(entries, c, hidden: false)
        // A section's tab the user pulled into the bar stands there by itself too.
        for section in all.filter(\.isSection) { for i in section.tabs.reversed() {
            let e = entries[i]
            guard let id = e.customizationID, c.bar[id] == true, let at = all.firstIndex(where: { $0.isSection && $0.title == section.title }) else { continue }
            all.insert(PadTab(title: e.title, systemImage: e.systemImage, badge: e.badge, isSearch: false, isSection: false, tabs: [i], id: id, behavior: e.customizationBehavior), at: at + 1)
        } }
        let order = TabViewCustomization.sorted(all.map(\.movableID), by: c.barOrder)
        let out = order.map { all[$0] }.filter { t in !t.tabs.isEmpty && (t.id.flatMap { c.bar[$0] } ?? !t.isHiddenInBar) }
        return out.filter { !$0.isSearch } + out.filter(\.isSearch)
    }

    /// The rows of the sidebar: single tabs, then the sections, in the user's order. `hidden`: with the tabs the user hid, to edit them.
    static func sidebar(_ entries: [TabRegistry.Entry], _ c: TabViewCustomization = TabViewCustomization(), hidden: Bool = false) -> [PadTab] {
        let all = groups(entries, c, hidden: hidden).filter { !$0.tabs.isEmpty }, sections = all.filter(\.isSection), single = all.filter { !$0.isSection }
        return single.filter { !$0.isSearch } + single.filter(\.isSearch) + TabViewCustomization.sorted(sections.map(\.id), by: c.sectionOrder).map { sections[$0] }
    }

    private static func groups(_ entries: [TabRegistry.Entry], _ c: TabViewCustomization, hidden: Bool) -> [PadTab] {
        func shows(_ i: Int) -> Bool { hidden || (entries[i].customizationID.flatMap { c.sidebar[$0] } ?? (entries[i].defaultSidebarVisibility != .hidden)) }
        return declared(entries).map { t in
            var t = t
            if t.isSection, let id = t.id, let order = c.tabOrder[id] { t.tabs = TabViewCustomization.sorted(t.tabs.map { entries[$0].customizationID }, by: order).map { t.tabs[$0] } }
            t.tabs = t.tabs.filter(shows)
            return t
        }
    }

    private static func declared(_ entries: [TabRegistry.Entry]) -> [PadTab] {
        var out: [PadTab] = []
        for (i, e) in entries.enumerated() {
            if let s = e.section, let k = out.firstIndex(where: { $0.isSection && $0.title == s }) { out[k].tabs.append(i); continue }
            out.append(PadTab(title: e.section ?? e.title, systemImage: e.systemImage, badge: e.section == nil ? e.badge : nil, isSearch: e.role == .search,
                              isSection: e.section != nil, tabs: [i], id: e.section == nil ? e.customizationID : e.sectionID,
                              behavior: e.section == nil ? e.customizationBehavior : .automatic, isHiddenInBar: e.section == nil && e.defaultTabBarVisibility == .hidden))
        }
        return out
    }
}

func PadTabFrame(entries: [TabRegistry.Entry], selection: Binding<Int>, ground: Color, style: TabViewStyle, placement: AdaptableTabBarPlacement,
                 customization: Binding<TabViewCustomization>? = nil, modifier: Modifier, file: StaticString, line: UInt, column: UInt, content: @escaping () -> Void) {
    let scope = rememberCoroutineScope(file: file, line: line, column: column), adaptable = style == .sidebarAdaptable
    let state = remember(file: file, line: line, column: column) { PadTabs(scope: scope, sidebar: adaptable && placement == .sidebar) }
    let dark = LocalColorScheme.current.isDark, top = WindowInsets.systemBars.top
    // The tabs are safe area to the page under them (SwiftUI: 64 pt below the status bar). A navigation bar shares their row.
    let window_ = LocalWindowInsetsHolder.current
    let inner = remember(file: file, line: line, column: column) { WindowInsetsHolder(sharing: window_) }
    let under: CGFloat = state.isUp.value ? PadTabLook.safeArea : 0
    var safe = window_.safeArea.value; safe.top += under
    let status = window_.statusBar.value
    if inner.safeArea.value != safe { inner.safeArea.value = safe }
    if inner.statusBar.value != status { inner.statusBar.value = status }
    let beside = LocalConfiguration.current.screenWidthDp >= PadTabLook.besides, up = state.isUp.value
    let opened = remember(file: file, line: line, column: column) { derivedStateOf { !state.isUp.value || state.tall.asState.value > 0 } }
    let still = remember(file: file, line: line, column: column) { derivedStateOf { state.side.asState.value <= 0 } }
    let window = remember(file: file, line: line, column: column) { mutableStateOf(CGSize.zero) }
    let editor = remember(file: file, line: line, column: column) { TabEditor() }
    let editing = editor.isOn.value, custom = customization?.wrappedValue ?? TabViewCustomization()
    LaunchedEffect(editing, file: file, line: line, column: column) { _ in
        await editor.amount.animateTo(editing ? 1 : 0, animationSpec: CupertinoMotion.reduceMotion ? snap() : Pad.spring)
    }
    let edits = remember(file: file, line: line, column: column) { derivedStateOf { editor.isOn.value || editor.amount.asState.value > 0.01 } }
    func edit(_ on: Bool) {
        if on { return editor.start(customization?.wrappedValue ?? custom) }
        customization?.wrappedValue = editor.draft.value
        editor.isOn.value = false
        // The page of a tab that is gone gives way to the first one there is.
        let left = PadTab.sidebar(entries, editor.draft.value).flatMap(\.tabs)
        if !left.contains(selection.wrappedValue), let first = left.first { selection.wrappedValue = first }
    }
    func rect() -> CGRect {
        PadTabLook.rect(window: window.value, top: top + PadTabEditLook.down * CGFloat(editor.amount.asState.value), bar: state.barWidth.value, side: CGFloat(state.side.asState.value), tall: CGFloat(state.tall.asState.value))
    }
    Box(modifier.fillMaxSize().background(ground).onSizeChanged(file: file, line: line, column: column) { window.value = $0 }
            .onGloballyPositioned(file: file, line: line, column: column) { editor.origin = $0.layoutRect.origin }
            .then(editing ? Modifier.empty.editTabs(editor) : .empty)) {
        // The page takes its new place at once; only the glass moves.
        Box(Modifier.fillMaxSize().padding(start: !up && beside ? PadTabLook.sidebar + Pad.gap : 0)) {
            CompositionLocalProvider(LocalPadTabs.provides(state), LocalWindowInsetsHolder.provides(inner), LocalTabsSafeArea.provides(under), content: content)
        }
        if opened.value, !beside {
            Box(Modifier.fillMaxSize().drawBehind { s in s.drawRect(Color(0, 0, 0, Pad.dim(dark) * max(0, min(1, state.tall.asState.value)))) }
                    .then(up || editing ? .empty : Modifier.empty.onTap { _ in state.show(sidebar: false) })
                    .semantics { $0.contentDescription = "Dismiss Sidebar"; if up { $0.hideFromAccessibility() } }) {}
        }
        Box(Modifier.layout { m, c in
                let r = rect(), p = m.measure(.fixed(width: r.width, height: r.height))
                return SwiftMultiplatform.layout(c.maxW, c.maxH) { _ in p.placeRelative(x: r.minX, y: r.minY) }
            }
            .drawBehind { s in
                let t = max(0, min(1, CGFloat(state.tall.asState.value)))
                s.drawGlass(Pad.panel(s.size, radius: PadTabLook.height / 2 + (Pad.panelRadius - PadTabLook.height / 2) * t, dark: dark, amount: t))
            }
            // Cut while it changes its form. At rest the badges reach out of the bar.
            .graphicsLayer { $0.clip = state.side.asState.value > 0; $0.shape = .continuous(PadTabLook.height / 2) }) {
            Box(Modifier.layout { m, c in
                    let p = m.measure(Constraints(minW: 0, maxW: max(0, window.value.width - 2 * Pad.gap), minH: PadTabLook.height, maxH: PadTabLook.height))
                    if state.barWidth.value != p.width { state.barWidth.value = p.width }
                    return SwiftMultiplatform.layout(c.maxW, c.maxH) { _ in p.placeRelative(x: 0, y: 0) }
                }
                .graphicsLayer {
                    let s = max(0, min(1, CGFloat(state.side.asState.value)))
                    $0.alpha = 1 - s
                    guard s > 0 else { return }
                    $0.scaleX = 1 - s * (1 - PadTabLook.sidebar / max(1, state.barWidth.value)); $0.scaleY = $0.scaleX
                    $0.transformOrigin = TransformOrigin(0, 0)
                    $0.renderEffect = .blur(radiusX: 6 * s, radiusY: 6 * s, edgeTreatment: .decal)
                }
                .semantics { if !up { $0.hideFromAccessibility() } }) {
                PadTopTabs(entries: entries, customization: custom, selected: selection.wrappedValue, onSelect: { selection.wrappedValue = $0 },
                           toggle: adaptable ? { state.show(sidebar: true) } : nil, enabled: up && still.value, file: file, line: line, column: column)
            }
            if opened.value {
                Box(Modifier.layout { m, c in
                        let h = max(PadTabLook.height, window.value.height - top - PadTabEditLook.down * CGFloat(editor.amount.asState.value) - Pad.gap)
                        let p = m.measure(.fixed(width: PadTabLook.sidebar, height: h))
                        return SwiftMultiplatform.layout(c.maxW, c.maxH) { _ in p.placeRelative(x: 0, y: 0) }
                    }
                    .graphicsLayer {
                        let t = max(0, min(1, CGFloat(state.tall.asState.value)))
                        $0.alpha = t
                        if t < 0.99 { $0.renderEffect = .blur(radiusX: 6 * (1 - t), radiusY: 6 * (1 - t), edgeTreatment: .decal) }
                    }
                    // Nothing beneath it is to be hit through it.
                    .onTap { _ in }) {
                    PadSidebar(entries: entries, customization: custom, editor: editor, edit: customization == nil ? nil : { on in edit(on) }, selected: selection.wrappedValue,
                               onSelect: { selection.wrappedValue = $0 }) { state.show(sidebar: false) }
                }
            }
        }
        if edits.value { PadTabEditBar(editor, entries: entries, top: top, file: file, line: line, column: column) }
    }
}

/// The tabs in the bar: titles only, the search tab as a symbol. The selection is the lens of the iPhone's bar.
func PadTopTabs(entries: [TabRegistry.Entry], customization: TabViewCustomization = TabViewCustomization(), selected: Int, onSelect: @escaping (Int) -> Void, toggle: (() -> Void)?, enabled: Bool,
                file: StaticString, line: UInt, column: UInt) {
    let colors = LocalColorScheme.current, dark = colors.isDark, tabs = PadTab.bar(entries, customization)
    let current = max(0, tabs.firstIndex { !$0.isSection && $0.tabs.contains(selected) } ?? tabs.firstIndex { $0.tabs.contains(selected) } ?? 0), leading: CGFloat = toggle == nil ? 0 : 56
    // A section comes back to the tab last used.
    let last = remember(file: file, line: line, column: column) { Ref([String: Int]()) }
    if tabs.indices.contains(current), tabs[current].isSection { last.value[tabs[current].title] = selected }
    func choose(_ i: Int) { let t = tabs[i]; onSelect(t.isSection ? last.value[t.title].flatMap { t.tabs.contains($0) ? $0 : nil } ?? t.tabs[0] : t.tabs[0]) }
    let stops = remember(file: file, line: line, column: column) { Ref(TabStops(count: 1, width: 0)) }
    let pos = remember(file: file, line: line, column: column) { mutableStateOf(Float(current)) }
    let lens = rememberLiquidLens(.padPill, file: file, line: line, column: column)
    // `stops` counts from the side where the text begins.
    let rtl = LocalLayoutDirection.current == .rtl, onward: CGFloat = rtl ? -1 : 1
    @MainActor func moveLens(to p: Float, pastEnd: CGFloat = 0, flight: Bool = false) {
        lens.moveTarget(by: onward * (stops.value.center(CGFloat(p)) - stops.value.center(CGFloat(pos.value))), pastEnd: onward * pastEnd, flight: flight)
        pos.value = p
    }
    LaunchedEffect(current, file: file, line: line, column: column) { _ in 
        if pos.value != Float(current) { moveLens(to: Float(current), flight: true); lens.flash() }
    }
    let latest = rememberUpdatedState((selected: current, onSelect: { (i: Int) in choose(i) }), file: file, line: line, column: column)
    let ink = GlassInk.label(dark, symbol: true), lit = litTabTint(dark)
    // The page of tabs that shows; layout works it out, `wanted` is where a chevron asked to go.
    let shown = remember(file: file, line: line, column: column) { mutableStateOf(0...max(0, tabs.count - 1)) }
    let wanted = remember(file: file, line: line, column: column) { mutableStateOf(0) }
    let kept = remember(file: file, line: line, column: column) { Ref(-1) }
    let page = shown.value, start = wanted.value
    func chevron(_ forward: Bool) {
        let there = forward ? page.upperBound < tabs.count - 1 : page.lowerBound > 0
        Box(Modifier.size(PadTabLook.chevron, PadTabLook.item)
                .then(enabled && there ? .clickable(interactionSource: nil, indication: nil, role: .button) {
                    wanted.value = forward ? page.upperBound + 1 : -page.lowerBound } : .empty)
                .semantics { if there { $0.contentDescription = forward ? "More Tabs" : "Previous Tabs" } else { $0.hideFromAccessibility() } }, contentAlignment: .center) {
            if there { Icon(systemName: forward ? "chevron.forward" : "chevron.backward", contentDescription: nil, pointSize: 14, weight: .semibold, tint: ink) }
        }
    }
    Layout(Modifier.empty.height(PadTabLook.height)
            .drawWithContent { s in
                let p = CGFloat(pos.value)
                let along = PadTabLook.edge + leading + stops.value.center(p)
                let center = CGPoint(x: rtl ? s.size.width - along : along, y: PadTabLook.height / 2), rest = CGSize(width: stops.value.width(p), height: PadTabLook.item)
                // Paged away from the chosen tab there is no lens.
                let there = page.contains(Int(p.rounded()))
                if there { s.drawLiquidLens(state: lens, center: center, restSize: rest, solidColor: dark ? Color(1, 1, 1, 0.14) : Color(0, 0, 0, 0.072), dark: dark, glass: false) }
                s.drawContent()
                if there { s.drawLiquidLensGlass(state: lens, rect: lens.rect(center: center, restSize: rest), part: .edge, tint: dark ? Color(1, 1, 1, 0.1) : Color(1, 1, 1, 0.22), dark: dark) }
            }
            .padding(PadTabLook.edge)
            .then(enabled ? Modifier.empty.tabLensDrag(lens, inset: leading, rtl: rtl, stops: { stops.value }, latest: { latest.value }, move: moveLens) : .empty)
            .semantics { $0.collectionInfo = CollectionInfo(rowCount: 1, columnCount: tabs.count) }, content: {
        if let toggle {
            Box(Modifier.size(leading, PadTabLook.item).then(enabled ? .clickable(interactionSource: nil, indication: nil, role: .button, onClick: toggle) : .empty)
                    .semantics { $0.contentDescription = "Show Sidebar" }, contentAlignment: .center) {
                Icon(systemName: "sidebar.leading", contentDescription: nil, modifier: Modifier.empty.offset(y: 0.5), pointSize: 17, weight: .medium, tint: GlassInk.label(dark, symbol: true))
            }
        }
        chevron(false)
        for (i, tab) in tabs.enumerated() {
            key(tab.key) {
                let on = i == current, visible = page.contains(i)
                Box(Modifier.empty.height(PadTabLook.item)
                        .then(enabled && visible ? .clickable(interactionSource: nil, indication: nil, role: .tab) { choose(i) } : .empty)
                        .graphicsLayer { $0.alpha = visible ? 1 : 0 }
                        .semantics(mergeDescendants: true) { $0.selected = on; if visible { $0.contentDescription = tab.title } else { $0.hideFromAccessibility() } },
                    contentAlignment: .center) {
                    if tab.isSearch {
                        Icon(systemName: tab.systemImage, contentDescription: nil, modifier: .padding(horizontal: 14), pointSize: 17, weight: .medium, tint: on ? lit : ink)
                    } else {
                        Text(tab.title, modifier: .padding(horizontal: 16), size: 17, fontWeight: .medium, color: on ? lit : ink, maxLines: 1)
                    }
                    if let badge = tab.badge { Badge(badge, modifier: Modifier.align(.topEnd).offset(x: 2.5, y: -1.5)) }
                }
            }
        }
        chevron(true)
    }) { m, c in
        let free = Constraints(minW: 0, maxW: c.maxW, minH: 0, maxH: c.maxH), p = m.map { $0.measure(free) }
        let head = leading > 0 ? 1 : 0, items = Array(p[(head + 1)..<(p.count - 1)]), widths = items.map(\.width)
        let room = c.maxW - 2 * (PadTabLook.reserve - Pad.gap) - 2 * PadTabLook.edge - leading
        // A newly chosen tab comes into view; a chevron may leave it behind.
        let now = PadTabLook.page(widths, room: room, first: start, keep: kept.value == current ? nil : current)
        kept.value = current
        if wanted.value != now.lowerBound { wanted.value = now.lowerBound }
        if shown.value != now { shown.value = now }
        let before = now.lowerBound > 0 ? PadTabLook.chevron : 0, after = now.upperBound < items.count - 1 ? PadTabLook.chevron : 0
        var x = before - widths.prefix(now.lowerBound).reduce(0, +), edges: [CGFloat] = [x]
        for w in widths { x += w; edges.append(x) }
        stops.value = TabStops(edges: edges.count > 1 ? edges : [0, 0])
        let inside = widths.isEmpty ? 0 : widths[now].reduce(0, +), total = leading + before + inside + after
        return SwiftMultiplatform.layout(total, c.maxH) { _ in
            if head > 0 { p[0].placeRelative(x: 0, y: 0) }
            // What isn't shown is placed out of reach.
            p[head].placeRelative(x: leading, y: before > 0 ? 0 : -10000)
            var at = leading + before
            for (i, q) in items.enumerated() {
                q.placeRelative(x: at, y: now.contains(i) ? 0 : -10000)
                if now.contains(i) { at += q.width }
            }
            p[p.count - 1].placeRelative(x: at, y: after > 0 ? 0 : -10000)
        }
    }
}

/// The same tabs as a list: single ones first, then the sections, which fold.
func PadSidebar(entries: [TabRegistry.Entry], customization: TabViewCustomization = TabViewCustomization(), editor: TabEditor? = nil, edit: ((Bool) -> Void)? = nil,
                selected: Int, onSelect: @escaping (Int) -> Void, close: @escaping () -> Void) {
    let dark = LocalColorScheme.current.isDark, editing = editor?.isOn.value ?? false
    let tabs = PadTab.sidebar(entries, editing ? editor!.draft.value : customization, hidden: editing)
    func button(_ title: String, _ alignment: Alignment, start: CGFloat, action: @escaping () -> Void, content: (Color) -> Void) {
        let press = rememberCallback(action)
        Box(Modifier.align(alignment).padding(start: start, top: 4, end: 8).height(36).clickable(press, role: .button).semantics(mergeDescendants: true) { $0.contentDescription = title }
                .padding(horizontal: 12), contentAlignment: .center) { content(GlassInk.label(dark, symbol: true).copy(alpha: press.isPressed ? 0.3 : nil)) }
    }
    Column(Modifier.fillMaxSize()) {
        Box(Modifier.fillMaxWidth().height(54)) {
            if let edit {
                if editing {
                    button("Done", .topStart, start: 8, action: { edit(false) }) { Icon(systemName: "checkmark", contentDescription: nil, pointSize: 21.5, weight: .medium, tint: $0) }
                    button("Reset", .topEnd, start: 0, action: { editor?.draft.value = TabViewCustomization() }) { Text("Reset", size: 17, fontWeight: .medium, color: $0) }
                } else {
                    button("Edit", .topStart, start: 8, action: { edit(true) }) { Text("Edit", size: 17, fontWeight: .medium, color: $0) }
                }
            }
            let press = rememberCallback(close)
            if !editing { Box(Modifier.align(.topEnd).padding(top: 4, end: 8).size(54.5, 36).clickable(press, role: .button).semantics { $0.contentDescription = "Hide Sidebar" }
                    .drawBehind { s in
                        // The tab bar's own symbol: a screen with a short line at its top.
                        let ink = GlassInk.label(dark, symbol: true).copy(alpha: press.isPressed ? 0.3 : nil), box = CGSize(width: 25, height: 19.5), x = (s.size.width - box.width) / 2, y = (s.size.height - box.height) / 2
                        s.drawInnerStroke(ink, topLeft: CGPoint(x: x, y: y), size: box, cornerRadius: 3.2, width: 1.8)
                        s.drawRoundRect(ink, topLeft: CGPoint(x: s.size.width / 2 - 5.5, y: y + 3.5), size: CGSize(width: 11, height: 1.5), cornerRadius: 0.75)
                    }) {} }
        }
        Column(Modifier.empty.weight(1).fillMaxWidth().verticalScroll(rememberScrollState()).padding(start: 16, top: 9, end: 16, bottom: 16)
                .semantics { $0.collectionInfo = CollectionInfo(rowCount: entries.count, columnCount: 1) }) {
            if editing {
                Box(Modifier.fillMaxWidth().height(56).padding(start: 16, end: 24), contentAlignment: .centerStart) {
                    Text("Drag to customize items in the sidebar or tab bar.", style: LocalTypography.current.footnote, color: dark ? LocalColorScheme.current.secondaryLabel : Color(0, 0, 0, 0.56), lineHeight: 18.sp)
                }
            }
            let gap: CGFloat = editing ? 2 : 0
            for tab in tabs where !tab.isSection {
                key(tab.key) {
                    if editing, let editor { Box(Modifier.padding(bottom: gap)) { PadSidebarEditRow(editor, entry: entries[tab.tabs[0]], section: nil) } }
                    else { PadSidebarRow(entry: entries[tab.tabs[0]], selected: tab.tabs[0] == selected) { onSelect(tab.tabs[0]) } }
                }
            }
            for tab in tabs where tab.isSection {
                key(tab.key) {
                    let open = remember { mutableStateOf(true) }
                    let turn = animateValueAsState(Float(open.value ? 90 : 0), converter: .float, animationSpec: Pad.spring)
                    Row(Modifier.padding(top: 10 - gap, bottom: gap).fillMaxWidth().height(44).clickable(interactionSource: nil, indication: nil, role: .button) { open.value.toggle() }
                            .semantics(mergeDescendants: true) { $0.heading(); $0.stateDescription = open.value ? "Expanded" : "Collapsed" }
                            .padding(start: 16.5, end: 17.5), verticalAlignment: .center) {
                        Text(tab.title, modifier: Modifier.empty.weight(1), size: 17, fontWeight: .medium, color: editing && !dark ? Color(0, 0, 0, 0.56) : LocalColorScheme.current.secondaryLabel, maxLines: 1)
                        Icon(systemName: "chevron.forward", contentDescription: nil, modifier: Modifier.graphicsLayer { $0.rotationZ = CGFloat(turn.value) }, pointSize: 13.5, weight: .bold,
                             tint: editing ? currentTint : GlassInk.label(dark, symbol: true))
                    }
                    AnimatedVisibility(open.value) { _ in
                        Column {
                            for i in tab.tabs {
                                key(i) {
                                    if editing, let editor { Box(Modifier.padding(bottom: gap)) { PadSidebarEditRow(editor, entry: entries[i], section: tab.id) } }
                                    else { PadSidebarRow(entry: entries[i], selected: i == selected) { onSelect(i) } }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

private func PadSidebarRow(entry: TabRegistry.Entry, selected: Bool, action: @escaping () -> Void) {
    let colors = LocalColorScheme.current, dark = colors.isDark, press = rememberCallback(action)
    let ink = selected ? currentTint : GlassInk.label(dark, symbol: false)
    Row(Modifier.fillMaxWidth().height(44)
            .drawBehind { s in
                guard selected || press.isPressed else { return }
                s.drawRoundRect(dark ? Color(1, 1, 1, 0.11) : Color(0, 0, 0, 0.12), topLeft: .zero, size: s.size, cornerRadius: 22)
            }
            .clickable(press, role: .tab).semantics(mergeDescendants: true) { $0.selected = selected }, verticalAlignment: .center) {
        Box(Modifier.width(54.5).padding(start: 5.5), contentAlignment: .center) {
            Icon(systemName: entry.systemImage, contentDescription: nil, pointSize: 17, scale: .large, tint: ink)
        }
        Text(entry.title, modifier: Modifier.empty.weight(1), size: 17, color: ink, maxLines: 1)
        if let badge = entry.badge { Text(badge, modifier: .padding(end: 16.5), size: 17, color: colors.secondaryLabel, maxLines: 1) }
    }
}
#endif
