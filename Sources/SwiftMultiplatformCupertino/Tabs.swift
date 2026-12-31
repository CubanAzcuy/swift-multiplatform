#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

// TabView: SwiftUI's `TabView(selection:) { Tab("Home", systemImage: "house") { … } }`.
// iOS 26 draws a floating capsule platter (274×62 for three tabs, 94×54 selection lens, 10 pt labels);
// earlier systems a full-width 49 pt bar with a hairline. Visited tabs stay composed (their navigation
// stacks and scroll positions survive tab switches, as UITabBarController keeps its children).

/// SwiftUI's `TabRole`: a `.search` tab is a round button of its own, and its page's `Searchable` opens in the bar.
public enum TabRole { case search }

/// Collected during composition of the TabView content.
final class TabRegistry {
    struct Entry {
        let title: String, systemImage: String, badge: String?
        var role: TabRole?, section: String?, sectionID: String?
        var customizationID: String?, customizationBehavior = TabCustomizationBehavior.automatic
        /// The `Tab` call.
        var site = 0
        var defaultTabBarVisibility = Visibility.automatic, defaultSidebarVisibility = Visibility.automatic
        let content: () -> Void
        init(title: String, systemImage: String, badge: String?, role: TabRole? = nil, section: String? = nil, content: @escaping () -> Void) {
            self.section = section; self.title = title; self.systemImage = systemImage; self.badge = badge; self.role = role; self.content = content
        }
    }
    var entries: [Entry] = [], section: String?, sectionID: String?
    /// What each tab's page is kept by, so a tab that comes or goes doesn't move the others' state: its `customizationID`, else
    /// its `Tab` call, with the title where one call made several.
    var ids: [AnyHashable] = []
    func identify() {
        var calls: [Int: Int] = [:], seen = Set<AnyHashable>()
        for e in entries { calls[e.site, default: 0] += 1 }
        ids = entries.enumerated().map { i, e in
            let id = e.customizationID.map { AnyHashable($0) } ?? (calls[e.site] == 1 ? AnyHashable(e.site) : AnyHashable("\(e.site) \(e.title)"))
            return seen.insert(id).inserted ? id : AnyHashable("\(id) \(i)")
        }
    }
}
let LocalTabRegistry = staticCompositionLocalOf { Optional<TabRegistry>.none }
/// Space the tab bar covers at the bottom (lists pad their content by it).
public let LocalBottomBarInset = compositionLocalOf { CGFloat(0) }

/// SwiftUI's `Tab(_:systemImage:role:) { content }` inside `TabView`, with its `.customizationID`, `.customizationBehavior` and
/// `.defaultVisibility(_:for:)` as parameters: they count in a wide window of an iPad with `TabView(customization:)`.
public func Tab(_ title: String, systemImage: String, badge: String? = nil, role: TabRole? = nil, customizationID: String? = nil,
                customizationBehavior: TabCustomizationBehavior = .automatic, defaultTabBarVisibility: Visibility = .automatic,
                defaultSidebarVisibility: Visibility = .automatic,
                file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    guard let registry = LocalTabRegistry.current else { return }
    var entry = TabRegistry.Entry(title: title, systemImage: systemImage, badge: badge, role: role, section: registry.section, content: content)
    entry.sectionID = registry.sectionID; entry.customizationID = customizationID; entry.customizationBehavior = customizationBehavior
    entry.defaultTabBarVisibility = defaultTabBarVisibility; entry.defaultSidebarVisibility = defaultSidebarVisibility
    entry.site = siteKey(file, line, column) ^ Int(truncatingIfNeeded: Composer.current?.currentCompositeKeyHash ?? 0)
    registry.entries.append(entry)
}
/// SwiftUI's `Tab(role: .search) { content }`.
public func Tab(role: TabRole, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    Tab("Search", systemImage: "magnifyingglass", role: role, file: file, line: line, column: column, content: content)
}

/// SwiftUI's `.tabBarMinimizeBehavior(_:)`: whether the floating bar shrinks to the selected tab while scrolling.
public enum TabBarMinimizeBehavior { case automatic, never, onScrollDown, onScrollUp }

/// SwiftUI's `tabViewBottomAccessoryPlacement`: `.expanded` above the bar, `.inline` between its buttons once minimized.
public enum TabViewBottomAccessoryPlacement { case expanded, inline }
public let LocalTabViewBottomAccessoryPlacement = compositionLocalOf { Optional<TabViewBottomAccessoryPlacement>.none }

/// SwiftUI's `TabView(selection:) { Tab(…) … }` with its `.tabViewStyle`, `.defaultAdaptableTabBarPlacement`, `.tabViewCustomization`,
/// `.tabBarMinimizeBehavior` and `.tabViewBottomAccessory` modifiers as parameters. In a wide window of an iPad the tabs stand at the top.
public func TabView(selection: (some BindingConvertible<Int>)? = Optional<Binding<Int>>.none, modifier: Modifier = .empty,
                    style: TabViewStyle = .automatic, defaultPlacement: AdaptableTabBarPlacement = .automatic,
                    customization: Binding<TabViewCustomization>? = nil,
                    tabBarMinimizeBehavior: TabBarMinimizeBehavior = .automatic, preloadsTabs: Bool = false, tabViewBottomAccessory: (() -> Void)? = nil,
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: () -> Void) {
    let registry = remember(file: file, line: line, column: column) { TabRegistry() }
    registry.entries.removeAll()
    CompositionLocalProvider(LocalTabRegistry.provides(registry), content: content)
    registry.identify()
    let own = remember(file: file, line: line, column: column) { mutableStateOf(0) }
    let b = selection?.binding ?? Binding(own)
    let entries = registry.entries
    let selected = max(0, min(entries.count - 1, b.wrappedValue))
    if case .page(let dots) = style, !Mac.isOn, !TV.isOn {
        return PageTabs(entries: entries, selection: Binding(get: { max(0, min(registry.entries.count - 1, b.value)) }, set: { b.wrappedValue = $0 }), dots: dots, modifier: modifier,
                        file: file, line: line, column: column)
    }
    let ids = registry.ids
    func id(_ i: Int) -> AnyHashable { i < ids.count ? ids[i] : AnyHashable(i) }
    let visited = remember(file: file, line: line, column: column) { Ref(Set<AnyHashable>()) }
    visited.value.insert(id(selected))
    let ahead = remember(file: file, line: line, column: column) { mutableStateOf(0) }
    if preloadsTabs, !Mac.isOn, !TV.isOn {
        _ = ahead.value
        // One at a time, a moment after the last one.
        LaunchedEffect(entries.count, file: file, line: line, column: column &+ 1) { _ in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            while !Task.isCancelled, let next = registry.ids.first(where: { !visited.value.contains($0) }) {
                visited.value.insert(next); ahead.value += 1
                try? await Task.sleep(nanoseconds: 300_000_000)
            }
        }
    }
    let glass = CupertinoMetrics.isGlass, wide = Pad.isWide
    let safeBottom = WindowInsets.navigationBars.bottom
    let sides = WindowInsets.safeDrawing.only(.horizontal)
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    let bar = remember(file: file, line: line, column: column) { TabBarState(scope: scope) }
    bar.behavior = glass ? tabBarMinimizeBehavior : .never
    let accessory = glass ? tabViewBottomAccessory : nil
    let barInset: CGFloat = glass ? 62 + max(8, safeBottom - 13) + 8 + (accessory == nil ? 0 : 56) : 49 + safeBottom
    let isSearch = entries.indices.contains(selected) && entries[selected].role == .search
    let search = remember(file: file, line: line, column: column) { TabBarSearch() }
    let colors = LocalColorScheme.current
    // One per tab, always the same: a provided value that changes with the selection would run the whole page again.
    let edges = remember(file: file, line: line, column: column) { Ref([AnyHashable: MutableState<Color?>]()) }
    func edge(_ i: Int) -> MutableState<Color?> {
        if let e = edges.value[id(i)] { return e }
        let e = mutableStateOf(Optional<Color>.none); edges.value[id(i)] = e; return e
    }
    let shownEdge = edge(selected)
    let homes = remember(file: file, line: line, column: column) { Ref([AnyHashable: TabHome]()) }
    func home(_ i: Int) -> TabHome {
        if let h = homes.value[id(i)] { return h }
        let h = TabHome(); homes.value[id(i)] = h; return h
    }
    func select(_ i: Int) { if i == selected { home(i).goHome() } else { b.wrappedValue = i } }
    SideEffect { bar.show(tab: selected, search: glass && isSearch) }
    func pages(inset: CGFloat) {
        CompositionLocalProvider(LocalBottomBarInset.provides(inset)) {
            for i in entries.indices where visited.value.contains(id(i)) {
                key(id(i)) {
                    let isSel = i == selected
                    Box(Modifier.fillMaxSize()
                            .layout { m, c in
                                let p = m.measure(c)
                                return layout(c.maxW, c.maxH) { _ in if isSel { p.placeRelative(x: 0, y: 0) } }
                            }
                            .nestedScroll(bar).then(NodeAnchor.Element(anchor: home(i).page))
                            .then(TV.isOn ? Modifier.empty.focusBlocked { !isSel } : .empty)
                            .semantics { if !isSel { $0.hideFromAccessibility() } }) {
                        CompositionLocalProvider(LocalInteropVisible.provides(isSel), LocalTabPageBackground.provides(edge(i)), LocalTabHome.provides(home(i)), LocalMacPageBar.provides(LocalMacTabs.current?.page(i)),
                                                 LocalTabBarSearch.provides(glass && !Mac.isOn && !wide && entries[i].role == .search ? search : nil)) { entries[i].content() }
                    }
                }
            }
        }
    }
    if Mac.isOn {
        // The pages stand in a box, the tabs on its top edge.
        MacTabFrame(titles: entries.map(\.title), selection: Binding(get: { selected }, set: { b.wrappedValue = $0 }), modifier: modifier, file: file, line: line, column: column) {
            pages(inset: 0)
        }
        return
    }
    if TV.isOn, style == .sidebarAdaptable {
        TVSidebarFrame(entries: entries, selection: Binding(get: { selected }, set: { b.wrappedValue = $0 }), ground: shownEdge.value ?? colors.background, modifier: modifier,
                       file: file, line: line, column: column) { pages(inset: 0) }
        return
    }
    if TV.isOn {
        TVTabFrame(entries: entries, selection: Binding(get: { selected }, set: { b.wrappedValue = $0 }), ground: shownEdge.value ?? colors.background, modifier: modifier,
                   file: file, line: line, column: column) { pages(inset: 0) }
        return
    }
    if Pad.isWide {
        PadTabFrame(entries: entries, selection: Binding(get: { selected }, set: { select($0) }), ground: shownEdge.value ?? colors.background, style: style,
                    placement: defaultPlacement, customization: customization, modifier: modifier, file: file, line: line, column: column) { pages(inset: 0) }
        return
    }
    Box(modifier.fillMaxSize()) {
        pages(inset: barInset)
        if glass {
            // Content fades out behind the bar, from 35 pt above it.
            let base = colors.background, hasAccessory = accessory != nil
            Box(Modifier.align(.bottomCenter).fillMaxWidth().height(barInset - 8 + 35).drawBehind { s in
                // The small bar is one row lower, and the fade shrinks with it.
                let drop = (hasAccessory ? TabBarLayout.gap + TabBarLayout.small : 0) + (TabBarLayout.height - TabBarLayout.small) / 2
                let y = min(s.size.height - 1, drop * max(0, CGFloat(bar.morph.asState.value))), h = s.size.height - y
                s.drawScrollEdge(shownEdge.value ?? base, rect: CGRect(x: 0, y: y, width: s.size.width, height: h), solid: max(0, h - 100), top: false,
                                 dark: colors.isDark, alpha: 1)
            }) {}
            GlassTabBar(entries: entries, selected: selected, onSelect: { select($0) }, bar: bar, search: search, accessory: accessory,
                        modifier: Modifier.align(.bottomCenter).then(isSearch ? .imePadding() : .empty)
                            .padding(start: sides.left, end: sides.right, bottom: max(8, safeBottom - 13)),
                        file: file, line: line, column: column)
        } else {
            ClassicTabBar(entries: entries, selected: selected, onSelect: { select($0) }, safeBottom: safeBottom,
                          modifier: Modifier.align(.bottomCenter))
        }
    }
}

/// Size and place of the floating bar's parts, measured on SwiftUI's TabView (iOS 26.5, 402 pt wide). `k`: 0 = the full
/// bar, 1 = the round 48 pt button that stays while minimized or searching.
struct TabBarLayout {
    var width: CGFloat, tabs: Int, hasSearch: Bool, hasAccessory: Bool
    static let height: CGFloat = 62, small: CGFloat = 48, gap: CGFloat = 8

    /// The selection reaches this far past its tab on both sides (100 pt wide, the tabs 91 apart).
    static let overhang: CGFloat = 4.5
    /// From the bar's edge to its first tab.
    static let edge: CGFloat = 4 + overhang
    var itemWidth: CGFloat { min(91, (width - 42 - (hasSearch ? Self.height + Self.gap : 0) - 2 * Self.edge) / CGFloat(max(1, tabs))) }
    func tabCenter(_ i: Int) -> CGFloat { Self.edge + (CGFloat(i) + 0.5) * itemWidth }
    var totalHeight: CGFloat { Self.height + (hasAccessory ? Self.gap + Self.small : 0) }
    /// The y all parts of the bar are centred on.
    var center: CGFloat { totalHeight - Self.height / 2 }
    private func mix(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }
    private func margin(_ k: CGFloat) -> CGFloat { mix(21, 28, k) }

    func platter(_ k: CGFloat) -> CGRect {
        let full = itemWidth * CGFloat(tabs) + 2 * Self.edge, h = mix(Self.height, Self.small, k), w = max(Self.small * 0.8, mix(full, Self.small, k))
        // Without a search button or an accessory the bar is centred.
        let start = hasSearch || hasAccessory ? 21 : (width - full) / 2
        return CGRect(x: mix(start, 28, k), y: center - h / 2, width: w, height: h)
    }
    /// The search button; `field`: how far it has opened into the search field.
    func search(_ k: CGFloat, field: CGFloat) -> CGRect {
        let h = mix(Self.height, Self.small, k), open = width - 28 - Self.small - 12 - 28
        let w = mix(h, open, field)
        return CGRect(x: width - margin(k) - w, y: center - h / 2, width: w, height: h)
    }
    /// The accessory; `inline`: how far it has moved down between the buttons.
    func accessory(_ k: CGFloat, inline: CGFloat) -> CGRect {
        let a = margin(k), h = mix(Self.height, Self.small, k), inset = 28 + Self.small + Self.gap
        let x = mix(a, inset, inline), end = mix(width - a, hasSearch ? width - inset : width - 28, inline)
        let y = mix(center - h / 2 - Self.gap - Self.small / 2, center, inline)
        return CGRect(x: x, y: y - Self.small / 2, width: max(1, end - x), height: Self.small)
    }
}

/// What the floating bar does while its pages scroll: it gives a little over the first points, then springs into its small
/// form, and comes back at the top of the page or when tapped (as UIKit's; scrolling back up isn't enough).
final class TabBarState: NestedScrollConnection {
    static let travel: CGFloat = 90
    static let spring = AnimationSpec.spring(dampingRatio: 0.82, stiffness: 320, visibilityThreshold: 0.001)
    var behavior = TabBarMinimizeBehavior.automatic
    let minimized = mutableStateOf(false)
    /// Drawn values: minimized, searching (0...1), and how far the bar has given.
    let morph = Animatable(Float(0), converter: .float), field = Animatable(Float(0), converter: .float)
    let give = Animatable(Float(0), converter: .float)
    /// The tab to go back to from search.
    private(set) var lastTab = 0
    private var tab = -1, depth: [Int: CGFloat] = [:], run: CGFloat = 0, searching = false, tapped = false
    private let scope: TaskScope

    init(scope: TaskScope) { self.scope = scope }

    func show(tab t: Int, search: Bool) {
        guard t != tab else { return }
        let first = tab < 0
        tab = t; run = 0
        if !search { lastTab = t }
        setMinimized(false)
        guard search != searching else { return }
        searching = search
        MainActor.assumeIsolated {
            if first { field.snapTo(search ? 1 : 0) }
            else { _ = scope.launch { await self.field.animateTo(search ? 1 : 0, animationSpec: Self.spring) } }
        }
    }

    func expand() { tapped = true; setMinimized(false) }

    func setMinimized(_ on: Bool) {
        guard on != minimized.value else { return }
        minimized.value = on; run = 0
        _ = scope.launch { await self.morph.animateTo(on ? 1 : 0, animationSpec: Self.spring) }
        _ = scope.launch { await self.give.animateTo(0, animationSpec: Self.spring) }
    }

    func onPostScroll(consumed: CGPoint, available: CGPoint, source: NestedScrollSource) -> CGPoint {
        guard behavior == .onScrollDown || behavior == .onScrollUp, !searching else { return .zero }
        if source == .userInput { tapped = false }
        let down = -consumed.y                                   // > 0: further into the page
        depth[tab] = max(0, (depth[tab] ?? 0) + down)
        let atTop = available.y > 0.01 || (depth[tab] ?? 0) <= 1
        let onward = behavior == .onScrollDown ? down : -down
        if minimized.value {
            if atTop || (behavior == .onScrollUp && onward < 0) { setMinimized(false) }
        } else if tapped {
            // The page still gliding after a tap brought the bar back doesn't shrink it again.
        } else if behavior == .onScrollUp || !atTop {
            run = max(0, run + onward)
            if run >= Self.travel { setMinimized(true) }
            else { MainActor.assumeIsolated { give.snapTo(Float(run / Self.travel)) } }
        } else if run > 0 {
            run = 0
            MainActor.assumeIsolated { give.snapTo(0) }
        }
        return .zero
    }
}

/// The floating iOS 26 bar: the tabs' platter, the search button and the accessory, each placed from `TabBarLayout` in the
/// layout phase, so the change of form recomposes nothing.
func GlassTabBar(entries: [TabRegistry.Entry], selected: Int, onSelect: @escaping (Int) -> Void, bar: TabBarState, search: TabBarSearch,
                 accessory: (() -> Void)?, modifier: Modifier, file: StaticString, line: UInt, column: UInt) {
    let colors = LocalColorScheme.current
    let searchIndex = entries.firstIndex { $0.role == .search }
    let order = entries.indices.filter { $0 != searchIndex }, tabs = order.map { entries[$0] }
    let searching = searchIndex != nil && selected == searchIndex
    let shownTab = searching ? bar.lastTab : selected
    let position = max(0, order.firstIndex(of: shownTab) ?? 0)
    let width = remember(file: file, line: line, column: column) { mutableStateOf(CGFloat(0)) }
    let small = bar.minimized.value || searching, onward: CGFloat = LocalLayoutDirection.current == .rtl ? -1 : 1
    func geometry() -> TabBarLayout {
        TabBarLayout(width: width.value, tabs: tabs.count, hasSearch: searchIndex != nil, hasAccessory: accessory != nil)
    }
    func k() -> CGFloat { CGFloat(max(bar.morph.asState.value, bar.field.asState.value)) }
    func placed(_ rect: @escaping () -> CGRect) -> Modifier {
        Modifier.layout { m, c in
            let r = rect(), p = m.measure(.fixed(width: r.width, height: r.height))
            return layout(c.maxW, c.maxH) { _ in p.placeRelative(x: r.minX, y: r.minY) }
        }
    }
    let dark = colors.isDark
    let platter = (dark ? Modifier.shadow(18, shape: .capsule, color: Color(0, 0, 0, 0.3)) : .empty).drawBehind { s in
        var g = GlassSpec(rect: .zero, radii: SIMD4(repeating: Float(s.size.height / 2)))
        g.blur = 6; g.refraction = 12; g.bezel = 18; g.saturation = 1.6; g.highlight = dark ? 0.2 : 0.11; g.rimWidth = dark ? 1 : 1.1
        g.tint = dark ? Color(0.131, 0.131, 0.133, 0.75) : GlassSpec.lightBarVeil
        if !dark { g.barShadow() }
        g.dispersion = 0.05; g.dark = dark; g.isBar = true
        s.drawGlass(g)
    }
    let geo = geometry()
    // The bar swells by 3.5 % while the lens is up (filmed on SwiftUI, iOS 26.5).
    let lens = rememberLiquidLens(.tabPill, file: file, line: line, column: column)
    let swell = Modifier.empty.graphicsLayer { g in
        let k = 1 + 0.035 * CGFloat(lens.lift.asState.value)
        g.scaleX = k; g.scaleY = k
    }
    Box(modifier.fillMaxWidth().height(geo.totalHeight).onSizeChanged(file: file, line: line, column: column) { width.value = $0.width }
            .graphicsLayer { g in
                let s = 1 - 0.045 * CGFloat(bar.give.asState.value)
                g.scaleX = s; g.scaleY = s
                g.transformOrigin = TransformOrigin(0.5, 1)
            }) {
        guard geo.width > 0 else { return }
        if let accessory {
            Box(placed { geometry().accessory(k(), inline: CGFloat(bar.morph.asState.value)) }.then(platter).clip(.capsule), contentAlignment: .center) {
                CompositionLocalProvider(LocalTabViewBottomAccessoryPlacement.provides(bar.minimized.value ? .inline : .expanded), content: accessory)
            }
        }
        // The tabs; the platter closes around the selected one.
        Box(placed { geometry().platter(k()) }.then(swell).then(platter).graphicsLayer { $0.clip = k() > 0.001; $0.shape = .capsule }) {
            Box(Modifier.layout { m, c in
                    let g = geometry(), p = m.measure(.fixed(width: g.itemWidth * CGFloat(g.tabs) + 2 * TabBarLayout.edge, height: TabBarLayout.height))
                    let t = k(), center = g.tabCenter(position)
                    // The selected tab slides to the middle of the button.
                    return layout(c.maxW, c.maxH) { _ in p.placeRelative(x: (c.maxW / 2 - center) * t, y: (c.maxH - TabBarLayout.height) / 2) }
                }
                .graphicsLayer { $0.alpha = max(0, 1 - 2 * k()) }
                .semantics { if small { $0.hideFromAccessibility() } }) {
                FloatingTabBar(entries: tabs, selected: position, onSelect: { onSelect(order[$0]) }, modifier: .empty, itemWidth: geo.itemWidth,
                               platter: false, lens: lens, file: file, line: line, column: column)
            }
            // Always there, so it can fade: over the selected tab's icon in the full bar, centered in the round button.
            if tabs.indices.contains(position) {
                let e = tabs[position]
                Box(Modifier.fillMaxSize().graphicsLayer {
                            let t = k(), g = geometry()
                            $0.alpha = max(0, min(1, 2 * t - 0.6))
                            $0.translationX = onward * (g.tabCenter(position) - g.platter(t).width / 2) * (1 - t)
                            $0.translationY = -7 * (1 - t)
                        }
                        // Only in the small bar: even a disabled clickable would take the touches meant for the tabs beneath.
                        .then(small ? .clickable(interactionSource: nil, indication: nil, role: .tab) { if searching { onSelect(shownTab) } else { bar.expand() } } : .empty)
                        .semantics {
                            $0.contentDescription = e.title; $0.selected = !searching
                            if !small { $0.hideFromAccessibility() }
                        }, contentAlignment: .center) {
                    Icon(systemName: filledSymbol(e.systemImage), contentDescription: nil, pointSize: 22, tint: searching ? colors.label : currentTint)
                }
            }
        }
        if let searchIndex {
            Box(placed { geometry().search(k(), field: CGFloat(bar.field.asState.value)) }.then(platter).clip(.capsule), contentAlignment: .centerStart) {
                if searching {
                    CompositionLocalProvider(LocalSearchOnGlass.provides(true)) {
                        PageSlot(search.content, [colors]) { field in field() }
                    }
                } else {
                    Box(Modifier.fillMaxSize().clickable(interactionSource: nil, indication: nil, role: .tab) { onSelect(searchIndex) }
                            .semantics { $0.contentDescription = entries[searchIndex].title }, contentAlignment: .center) {
                        Icon(systemName: entries[searchIndex].systemImage, contentDescription: nil, pointSize: 18, weight: .medium, scale: .large, tint: GlassInk.label(dark, symbol: true))
                    }
                }
            }
        }
    }
}

/// Tab icons are 18 pt, medium, in the large scale, on one baseline (SwiftUI, iOS 26.5).
private let tabSymbol = UIImage.SymbolConfiguration(pointSize: 18, weight: .medium, scale: .large)

/// The selected tab's color. Dark: the selection lies over its tab and adds its light to it (0,145,255 becomes 31,176,255).
/// Light: it takes some away (0,136,255 becomes 0,124,245).
func litTabTint(_ dark: Bool) -> Color {
    let add: Float = dark ? 0.12 : -0.044, tint = currentTint
    return Color(max(0, min(1, tint.r + add)), max(0, min(1, tint.g + add)), max(0, min(1, tint.b + add)), tint.alpha)
}

func FloatingTabBar(entries: [TabRegistry.Entry], selected: Int, onSelect: @escaping (Int) -> Void, modifier: Modifier,
                    itemWidth itemW: CGFloat = 94, platter: Bool = true, lens shared: LiquidLensState? = nil, file: StaticString, line: UInt, column: UInt) {
    let colors = LocalColorScheme.current
    let tint = currentTint
    let itemH: CGFloat = 54, overhang = platter ? 0 : TabBarLayout.overhang
    let lit = platter ? tint : litTabTint(colors.isDark)
    let ink = platter ? colors.label : GlassInk.label(colors.isDark, symbol: true)
    // The lens' resting place in tab-index units: at the selected tab, or under the finger during a drag.
    let pos = remember(file: file, line: line, column: column) { mutableStateOf(Float(selected)) }
    let latest = rememberUpdatedState((selected: selected, count: entries.count, onSelect: onSelect),
                                      file: file, line: line, column: column)
    // Pressing or dragging across the bar lifts the selection capsule into a stretching, wobbling Liquid
    // Glass lens; the frame is read in the draw phase only (0 recompositions per frame).
    let lens = shared ?? rememberLiquidLens(.tabPill, file: file, line: line, column: column)
    // The tabs count from the right where text runs from there.
    let rtl = LocalLayoutDirection.current == .rtl, onward: CGFloat = rtl ? -1 : 1
    @MainActor func moveLens(to p: Float, pastEnd: CGFloat = 0, flight: Bool = false) {
        lens.moveTarget(by: onward * CGFloat(p - pos.value) * itemW, pastEnd: onward * pastEnd, flight: flight)
        pos.value = p
    }
    let lifts = !Mac.isOn && !TV.isOn && !CupertinoMotion.reduceMotion
    LaunchedEffect(selected, file: file, line: line, column: column) { _ in
        // A tapped tab: the lens lifts for its flight, as under a finger. (Here and not in the click: the drag watcher's release
        // would put it straight down again.)
        if pos.value != Float(selected) {
            if lifts { lens.flash() }
            moveLens(to: Float(selected), flight: true)
        }
    }
    // Liquid Glass platter: the content scrolling beneath shows through, refracted at the rim.
    Row(modifier.height(62)
            .then(!platter ? .empty : Modifier.shadow(18, shape: .rounded(percent: 50), color: Color(0, 0, 0, colors.isDark ? 0.3 : 0.14)).drawBehind { s in
                var g = GlassSpec(rect: .zero, radii: SIMD4(repeating: Float(s.size.height / 2)))
                g.blur = 6; g.refraction = 12; g.bezel = 18; g.saturation = 1.6; g.highlight = colors.isDark ? 0.5 : 0.4
                g.tint = colors.isDark ? Color(0.08, 0.08, 0.09, 0.32) : Color(1, 1, 1, 0.42)
                g.dispersion = 0.05; g.dark = colors.isDark; g.isBar = true
                s.drawGlass(g)
            })
            .drawWithContent { s in
                let along = 4 + overhang + CGFloat(pos.value) * itemW + itemW / 2
                let center = CGPoint(x: rtl ? s.size.width - along : along, y: 4 + itemH / 2)
                let rest = CGSize(width: itemW + 2 * overhang, height: itemH)
                s.drawLiquidLens(state: lens, center: center, restSize: rest,
                                 solidColor: colors.isDark ? Color(1, 1, 1, 0.12) : Color(0, 0, 0, 0.072),
                                 dark: colors.isDark, glass: false)
                // The glass lies over the icons and titles, which bend at its rim.
                s.drawContent()
                s.drawLiquidLensGlass(state: lens, rect: lens.rect(center: center, restSize: rest), part: .edge,
                                      tint: colors.isDark ? Color(1, 1, 1, 0.1) : Color(1, 1, 1, 0.22), dark: colors.isDark)
            }
            .padding(horizontal: 4 + overhang, vertical: 4)
            .tabLensDrag(lens, width: itemW, rtl: rtl, stops: { TabStops(count: latest.value.count, width: itemW) }, latest: { (latest.value.selected, latest.value.onSelect) }, move: moveLens)
            .semantics { $0.collectionInfo = CollectionInfo(rowCount: 1, columnCount: entries.count) }) {
        for (i, e) in entries.enumerated() {
            let isSel = i == selected
            Column(Modifier.size(itemW, itemH)
                    .clickable(interactionSource: nil, indication: nil, role: .tab) { onSelect(i) }
                    .semantics(mergeDescendants: true) { $0.selected = isSel; $0.contentDescription = e.title },
                   verticalArrangement: .center, horizontalAlignment: .center) {
                Box(Modifier.size(32, 28), contentAlignment: .center) {
                    Icon(systemName: platter && !isSel ? e.systemImage : filledSymbol(e.systemImage), contentDescription: nil,
                         modifier: platter ? .empty : Modifier.wrapContentSize(.center, unbounded: true).offset(y: remember(e.systemImage) { ToolbarGroupMetrics.capCentering(filledSymbol(e.systemImage), tabSymbol) } - 0.75),
                         pointSize: platter ? 22 : 18, weight: platter ? .regular : .medium, scale: platter ? .medium : .large, tint: isSel ? lit : ink)
                    if let badge = e.badge { Badge(badge, modifier: Modifier.align(.topEnd).offset(x: 8, y: -4)) }
                }
                Text(e.title, size: 10, fontWeight: isSel ? .semiBold : .medium, color: isSel ? lit : ink, maxLines: 1)
            }
        }
    }
}

extension Modifier {
    /// Pressing or dragging along tabs: a tap is left to their `.clickable`; once the finger moves, the lens follows it and the
    /// tab under it is chosen when the finger lifts, also off the bar. `inset`: where the first tab begins; `width`: of a tab, where they
    /// are all alike. With `rtl` the tabs are counted from the right.
    __consuming func tabLensDrag(_ lens: LiquidLensState, inset: CGFloat = 0, width: CGFloat = 0, rtl: Bool = false, stops: @escaping () -> TabStops, latest: @escaping () -> (selected: Int, onSelect: (Int) -> Void),
                     move: @escaping @MainActor (_ to: Float, _ pastEnd: CGFloat, _ flight: Bool) -> Void) -> Modifier {
        pointerInput("tab-lens", inset, width, rtl) { p in
            // Ahead of the tabs (Initial pass).
            p.claimGestures(.horizontal)
            try await p.awaitEachGesture { g in
                let down = try await g.awaitFirstDown(requireUnconsumed: false, pass: .Initial)
                let from = rtl ? p.size.width : 0, way: CGFloat = rtl ? -1 : 1
                guard (down.position.x - from) * way >= inset else { return }
                let hold = ControlHold(p, claims: .horizontal, down: down)
                defer { hold.end() }
                var moved = false, lifted = false
                var over = 0
                assumeMainActor { over = latest().selected; lens.press() }
                while true {
                    let e = try await hold.next(g, pass: .Initial, dragging: moved)
                    guard let ch = e.changes.first(where: { $0.id == down.id }) else { break }
                    if !ch.pressed {
                        lifted = !ch.isConsumed                            // consumed: the touch was cancelled
                        if moved { ch.consume() }                          // not also a tap on the tab under it
                        break
                    }
                    let d = CGPoint(x: ch.position.x - down.position.x, y: ch.position.y - down.position.y)
                    let starts = !moved && hold.decide(d, touchSlop: p.viewConfiguration.touchSlop) == .drag
                    guard moved || starts else { continue }
                    moved = true
                    ch.consume()
                    assumeMainActor {
                        let s = stops(), at = (ch.position.x - from) * way - inset, to = s.position(at: at)
                        move(Float(to), at - s.center(to), false)
                        let i = s.index(at: at)
                        if i != over { over = i; CupertinoHaptics.selection() }
                    }
                }
                assumeMainActor {
                    lens.release()
                    guard moved else { return }
                    let target = lifted ? over : latest().selected
                    if target != latest().selected { latest().onSelect(target) }
                    move(Float(target), 0, true)
                }
            }
        }
    }
}

/// A tap on the tab that is already open: back to its first page, or to the top when that page is shown (SwiftUI and UIKit).
final class TabHome {
    weak var stack: NavigationController?
    let page = NodeAnchor()
    func goHome() {
        assumeMainActor {
            if let stack, stack.depth > 0 { stack.popToRoot() } else { page.layoutNode?.primaryVerticalScrollable()?.animateToTop() }
        }
    }
}
let LocalTabHome = staticCompositionLocalOf { Optional<TabHome>.none }

func ClassicTabBar(entries: [TabRegistry.Entry], selected: Int, onSelect: @escaping (Int) -> Void, safeBottom: CGFloat,
                   modifier: Modifier) {
    let colors = LocalColorScheme.current
    let tint = currentTint
    Column(modifier.fillMaxWidth().background(colors.isDark ? Color(0.07, 0.07, 0.07, 0.94) : Color(0.98, 0.98, 0.98, 0.94))) {
        Divider()
        Row(Modifier.fillMaxWidth().height(49)) {
            for (i, e) in entries.enumerated() {
                let isSel = i == selected
                Column(Modifier.weight(1).fillMaxHeight().clickable(interactionSource: nil, indication: nil, role: .tab) { onSelect(i) }
                        .semantics(mergeDescendants: true) { $0.selected = isSel; $0.contentDescription = e.title },
                       verticalArrangement: .center, horizontalAlignment: .center) {
                    Box(Modifier.size(34, 30), contentAlignment: .center) {
                        Icon(systemName: isSel ? filledSymbol(e.systemImage) : e.systemImage, contentDescription: nil,
                             pointSize: 24, tint: isSel ? tint : colors.gray)
                        if let badge = e.badge { Badge(badge, modifier: Modifier.align(.topEnd).offset(x: 8, y: -4)) }
                    }
                    Text(e.title, size: 10, fontWeight: .medium, color: isSel ? tint : colors.gray, maxLines: 1)
                }
            }
        }
        Box(Modifier.height(safeBottom)) {}
    }
}

/// The `.fill` variant of a symbol: iOS 26's bar shows it for every tab, earlier ones for the selected tab.
func filledSymbol(_ name: String) -> String {
    if name.hasSuffix(".fill") { return name }
    let candidate = name + ".fill"
    return UIImage(systemName: candidate) != nil ? candidate : name
}

/// The red badge (tab bar items, app icons).
public func Badge(_ text: String, modifier: Modifier = .empty) {
    Box(modifier.heightIn(min: 18).widthIn(min: 18).background(LocalColorScheme.current.red, shape: .rounded(percent: 50))
            .padding(horizontal: 5), contentAlignment: .center) {
        Text(text, size: 13, fontWeight: .regular, color: Color(1, 1, 1), maxLines: 1)
    }
}
#endif
