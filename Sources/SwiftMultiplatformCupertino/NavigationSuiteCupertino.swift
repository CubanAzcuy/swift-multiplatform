// Apple's look of NavigationSuiteScaffold (the logic is in material3/material3-adaptive-navigation-suite): the floating tab
// bar for the bar types, the sidebar for the rail and drawer types. The calls are those of the Material look; colors of
// Material's types are left out. TV: its own bar and sidebar (as TVTabFrame and TVSidebarFrame) go in `suiteNavigation`, later.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// The type the suite shows, for its items.
private let LocalSuiteType = compositionLocalOf { Optional<NavigationSuiteType>.none }

/// The app's navigation as a tab bar or a sidebar, whichever suits the window, around its content.
public func NavigationSuiteScaffold(
    navigationItems: @escaping () -> Void,
    modifier: Modifier = .empty,
    navigationSuiteType: NavigationSuiteType? = nil,
    containerColor: Color? = nil,
    contentColor: Color? = nil,
    state: NavigationSuiteScaffoldState? = nil,
    primaryActionContent: @escaping () -> Void = {},
    primaryActionContentHorizontalAlignment: HAlign = NavigationSuiteScaffoldDefaults.primaryActionContentAlignment,
    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
    content: @escaping () -> Void
) {
    let type = navigationSuiteType ?? NavigationSuiteScaffoldDefaults.navigationSuiteType(currentWindowAdaptiveInfo())
    let colors = LocalColorScheme.current
    let own = rememberNavigationSuiteScaffoldState(file: file, line: line, column: column), state = state ?? own
    // Items keep their state when the window changes between bar and sidebar.
    let movable = remember(file: file, line: line, column: column) { movableContentOf { (items: () -> Void) in items() } }
    let items = { movable(navigationItems) }
    let bar = type.isNavigationBar, gone = type == .None || (state.currentValue == .Hidden && !state.isAnimating)
    // Pages scroll under the bar and pad their ends by it, as under a TabView's.
    let outer = LocalBottomBarInset.current
    let inset = bar && !gone ? suiteBarHeight(WindowInsets.navigationBars.bottom) : outer
    let start: WindowInsets.Sides = LocalLayoutDirection.current == .rtl ? .right : .left
    let consumed = bar || gone ? WindowInsets.zero : WindowInsets.safeDrawing.only(start)
    Box(modifier.background(containerColor ?? colors.background), file: file, line: line, column: column) {
        CompositionLocalProvider(LocalContentColor.provides(contentColor ?? colors.label), LocalSuiteType.provides(type)) {
            suiteLayout(
                navigationSuite: { suiteNavigation(type, header: primaryActionContent, items: items, file: file, line: line, column: column) },
                navigationSuiteType: type, state: state, barOverContent: true,
                // The sidebar has it at its top.
                primaryActionContent: { if bar { primaryActionContent() } },
                primaryActionContentHorizontalAlignment: primaryActionContentHorizontalAlignment,
                file: file, line: line, column: column) {
                    CompositionLocalProvider(LocalBottomBarInset.provides(inset)) {
                        Box(Modifier.empty.consumeWindowInsets(consumed)) { content() }
                    }
                }
        }
    }
}

/// One destination of `NavigationSuiteScaffold`. A `selected` one takes the tint; icon and label follow the content color.
public func NavigationSuiteItem(
    selected: Bool,
    onClick: @escaping () -> Void,
    icon: @escaping () -> Void,
    label: (() -> Void)?,
    modifier: Modifier = .empty,
    navigationSuiteType: NavigationSuiteType? = nil,
    enabled: Bool = true,
    badge: (() -> Void)? = nil,
    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column
) {
    let type = navigationSuiteType ?? LocalSuiteType.current ?? NavigationSuiteScaffoldDefaults.navigationSuiteType(currentWindowAdaptiveInfo())
    let colors = LocalColorScheme.current, dark = colors.isDark, glass = CupertinoMetrics.isGlass
    let press = rememberCallback(file: file, line: line, column: column, onClick)
    let sidebar = !type.isNavigationBar
    let plain = sidebar || glass ? GlassInk.label(dark, symbol: false) : colors.gray
    let chosen = selected ? currentTint : plain
    let ink = enabled ? chosen : chosen.copy(alpha: 0.3)
    var style = TextStyle(size: sidebar ? 17 : 10)
    if !sidebar { style.role.weight = .medium }
    // The bar of glass and the sidebar mark the selected item with a capsule.
    let marked = sidebar || glass
    let item = modifier
        .drawBehind { s in
            guard marked, selected || press.isPressed else { return }
            s.drawRoundRect(dark ? Color(1, 1, 1, 0.12) : Color(0, 0, 0, 0.072), topLeft: .zero, size: s.size, cornerRadius: min(s.size.height / 2, 27))
        }
        .clickable(press, enabled: enabled, role: .tab)
        .semantics(mergeDescendants: true) { $0.selected = selected }
    CompositionLocalProvider(LocalContentColor.provides(ink), LocalTextStyle.provides(style)) {
        if sidebar {
            Row(item.fillMaxWidth().height(44).padding(horizontal: 16), spacing: 12, verticalAlignment: .center, file: file, line: line, column: column) {
                suiteIcon(icon, badge)
                label?()
            }
        } else if type == .ShortNavigationBarMedium {
            Row(item, horizontalArrangement: .center, verticalAlignment: .center, file: file, line: line, column: column) {
                suiteIcon(icon, badge)
                if let label { Box(Modifier.padding(start: 6)) { label() } }
            }
        } else {
            Column(item, verticalArrangement: .center, horizontalAlignment: .center, file: file, line: line, column: column) {
                suiteIcon(icon, badge)
                label?()
            }
        }
    }
}

private func suiteIcon(_ icon: () -> Void, _ badge: (() -> Void)?) {
    Box(Modifier.size(32, 28), contentAlignment: .center) {
        icon()
        if let badge { Box(Modifier.align(.topEnd).offset(x: 8, y: -4)) { badge() } }
    }
}

/// What the bar covers at the bottom of the window, as TabView's.
private func suiteBarHeight(_ safeBottom: CGFloat) -> CGFloat {
    CupertinoMetrics.isGlass ? 8 + TabBarLayout.height + max(8, safeBottom - 13) : 49 + safeBottom
}

private func suiteNavigation(_ type: NavigationSuiteType, header: @escaping () -> Void, items: @escaping () -> Void,
                             file: StaticString, line: UInt, column: UInt) {
    if type.isNavigationBar {
        suiteBar(items: items, file: file, line: line, column: column)
    } else if type != .None {
        suiteSidebar(header: header, items: items, file: file, line: line, column: column)
    }
}

private func suiteBar(items: @escaping () -> Void, file: StaticString, line: UInt, column: UInt) {
    let colors = LocalColorScheme.current, dark = colors.isDark
    let safeBottom = WindowInsets.navigationBars.bottom, sides = WindowInsets.safeDrawing.only(.horizontal)
    if CupertinoMetrics.isGlass {
        let platter = Modifier.empty.height(TabBarLayout.height)
            .shadow(18, shape: .rounded(percent: 50), color: Color(0, 0, 0, dark ? 0.3 : 0.14))
            .drawBehind { s in
                var g = GlassSpec(rect: .zero, radii: SIMD4(repeating: Float(s.size.height / 2)))
                g.blur = 6; g.refraction = 12; g.bezel = 18; g.saturation = 1.6; g.highlight = dark ? 0.2 : 0.11; g.rimWidth = dark ? 1 : 1.1
                g.tint = dark ? Color(0.131, 0.131, 0.133, 0.75) : GlassSpec.lightBarVeil
                if !dark { g.barShadow() }
                g.dispersion = 0.05; g.dark = dark; g.isBar = true
                s.drawGlass(g)
            }
            .padding(horizontal: 4, vertical: 4)
        Box(Modifier.fillMaxWidth().padding(start: sides.left + 21, top: 8, end: sides.right + 21, bottom: max(8, safeBottom - 13)),
            contentAlignment: .center, file: file, line: line, column: column) {
            suiteBarRow(widest: 91, modifier: platter, file: file, line: line, column: column, content: items)
        }
    } else {
        Column(Modifier.fillMaxWidth().background(dark ? Color(0.07, 0.07, 0.07, 0.94) : Color(0.98, 0.98, 0.98, 0.94)),
               file: file, line: line, column: column) {
            Divider()
            suiteBarRow(widest: .infinity, modifier: Modifier.fillMaxWidth().height(49), file: file, line: line, column: column, content: items)
            Box(Modifier.height(safeBottom)) {}
        }
    }
}

/// The bar's items side by side, all of one width: `widest`, or less where they would not fit.
private func suiteBarRow(widest: CGFloat, modifier: Modifier, file: StaticString, line: UInt, column: UInt, content: @escaping () -> Void) {
    Layout(modifier, file: file, line: line, column: column, content: content) { (scope: MeasureScope, measurables: [Measurable], c: Constraints) -> MeasureResult in
        let count = CGFloat(measurables.count), width = min(widest, c.maxWidth / max(1, count))
        let placed = measurables.map { $0.measure(Constraints(minW: width, maxW: width, minH: c.maxHeight, maxH: c.maxHeight)) }
        return scope.layout(widest.isFinite ? width * count : c.maxWidth, c.maxHeight) { p in
            for (i, item) in placed.enumerated() { item.placeRelative(x: CGFloat(i) * width, y: 0) }
        }
    }
}

private func suiteSidebar(header: @escaping () -> Void, items: @escaping () -> Void, file: StaticString, line: UInt, column: UInt) {
    let colors = LocalColorScheme.current, dark = colors.isDark, glass = CupertinoMetrics.isGlass
    let safe = WindowInsets.safeDrawing
    let start = LocalLayoutDirection.current == .rtl ? safe.right : safe.left
    let top = max(Pad.gap, WindowInsets.systemBars.top), bottom = max(Pad.gap, WindowInsets.navigationBars.bottom)
    let panel = Modifier.empty.fillMaxSize().drawBehind { s in
        if glass { s.drawGlass(Pad.panel(s.size, radius: Pad.panelRadius, dark: dark)) }
        else { s.drawRoundRect(colors.secondaryBackground, topLeft: .zero, size: s.size, cornerRadius: Pad.panelRadius) }
    }
    Box(Modifier.width(start + Pad.gap + PadTabLook.sidebar).fillMaxHeight().padding(start: start + Pad.gap, top: top, bottom: bottom),
        file: file, line: line, column: column) {
        Column(panel.verticalScroll(rememberScrollState()).padding(horizontal: 16, vertical: 16), file: file, line: line, column: column) {
            header()
            items()
        }
    }
}
#endif
