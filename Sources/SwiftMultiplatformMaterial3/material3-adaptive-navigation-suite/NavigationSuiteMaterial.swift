/*
 * Copyright 2023 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift. The Material look of NavigationSuiteScaffold.swift, for Android and Linux.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

extension NavigationSuiteScaffoldDefaults {
    public static var containerColor: Color { LocalMaterialColorScheme.current.background }
    public static var contentColor: Color { LocalMaterialColorScheme.current.onBackground }
}

/// The app's navigation as a bar, a rail or a drawer, whichever suits the window, around its content.
public func NavigationSuiteScaffold(
    navigationItems: @escaping () -> Void,
    modifier: Modifier = .empty,
    navigationSuiteType: NavigationSuiteType? = nil,
    navigationSuiteColors: NavigationSuiteColors? = nil,
    containerColor: Color? = nil,
    contentColor: Color? = nil,
    state: NavigationSuiteScaffoldState? = nil,
    navigationItemVerticalArrangement: Arrangement = NavigationSuiteDefaults.verticalArrangement,
    primaryActionContent: @escaping () -> Void = {},
    primaryActionContentHorizontalAlignment: HAlign = NavigationSuiteScaffoldDefaults.primaryActionContentAlignment,
    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
    content: @escaping () -> Void
) {
    let type = navigationSuiteType ?? NavigationSuiteScaffoldDefaults.navigationSuiteType(currentWindowAdaptiveInfo())
    let colors = navigationSuiteColors ?? NavigationSuiteDefaults.colors()
    let own = rememberNavigationSuiteScaffoldState(file: file, line: line, column: column), state = state ?? own
    Surface(modifier, color: containerColor ?? NavigationSuiteScaffoldDefaults.containerColor,
            contentColor: contentColor ?? NavigationSuiteScaffoldDefaults.contentColor, file: file, line: line, column: column) {
        NavigationSuiteScaffoldLayout(
            navigationSuite: {
                NavigationSuite(navigationSuiteType: type, colors: colors, verticalArrangement: navigationItemVerticalArrangement,
                                primaryActionContent: primaryActionContent, content: navigationItems)
            },
            navigationSuiteType: type, state: state, primaryActionContent: primaryActionContent,
            primaryActionContentHorizontalAlignment: primaryActionContentHorizontalAlignment,
            content: {
                Box(Modifier.empty.consumeWindowInsets(suiteConsumedInsets(type, state))) { content() }
            })
    }
}

/// The older form, with items added one by one.
public func NavigationSuiteScaffold(
    navigationSuiteItems: @escaping (NavigationSuiteScope) -> Void,
    modifier: Modifier = .empty,
    layoutType: NavigationSuiteType? = nil,
    navigationSuiteColors: NavigationSuiteColors? = nil,
    containerColor: Color? = nil,
    contentColor: Color? = nil,
    state: NavigationSuiteScaffoldState? = nil,
    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
    content: @escaping () -> Void = {}
) {
    let type = layoutType ?? NavigationSuiteScaffoldDefaults.calculateFromAdaptiveInfo(currentWindowAdaptiveInfo())
    let colors = navigationSuiteColors ?? NavigationSuiteDefaults.colors()
    let own = rememberNavigationSuiteScaffoldState(file: file, line: line, column: column), state = state ?? own
    Surface(modifier, color: containerColor ?? NavigationSuiteScaffoldDefaults.containerColor,
            contentColor: contentColor ?? NavigationSuiteScaffoldDefaults.contentColor, file: file, line: line, column: column) {
        NavigationSuiteScaffoldLayout(
            navigationSuite: { NavigationSuite(layoutType: type, colors: colors, content: navigationSuiteItems) },
            layoutType: type, state: state,
            content: {
                Box(Modifier.empty.consumeWindowInsets(suiteConsumedInsets(type, state, legacy: true))) { content() }
            })
    }
}


/// The navigation component of a type, with `NavigationSuiteItem`s as its content.
public func NavigationSuite(
    navigationSuiteType: NavigationSuiteType,
    modifier: Modifier = .empty,
    colors: NavigationSuiteColors? = nil,
    verticalArrangement: Arrangement = NavigationSuiteDefaults.verticalArrangement,
    primaryActionContent: @escaping () -> Void = {},
    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
    content: @escaping () -> Void
) {
    let colors = colors ?? NavigationSuiteDefaults.colors()
    // Items keep their state when the window changes the type.
    let movable = remember(file: file, line: line, column: column) { movableContentOf { (items: () -> Void) in items() } }
    let items = { movable(content) }
    let expandedState = rememberWideNavigationRailState(initialValue: .expanded, file: file, line: line, column: column)
    let spaced = {
        if verticalArrangement == .center || verticalArrangement == .bottom { Spacer(Modifier.empty.weight(1)) }
        items()
        if verticalArrangement == .center { Spacer(Modifier.empty.weight(1)) }
    }
    switch navigationSuiteType {
    case .ShortNavigationBarCompact, .ShortNavigationBarMedium:
        ShortNavigationBar(modifier: modifier, containerColor: colors.shortNavigationBarContainerColor,
                           contentColor: colors.shortNavigationBarContentColor, content: items)
    case .WideNavigationRailCollapsed:
        WideNavigationRail(modifier: modifier, colors: colors.wideNavigationRailColors, header: primaryActionContent,
                           arrangement: verticalArrangement, content: items)
    case .WideNavigationRailExpanded:
        WideNavigationRail(modifier: modifier, state: expandedState, colors: colors.wideNavigationRailColors,
                           header: primaryActionContent, arrangement: verticalArrangement, content: items)
    case .NavigationBar:
        // A taller ShortNavigationBar: NavigationBarItem only works in a Row.
        ShortNavigationBar(modifier: modifier.heightIn(min: 80), containerColor: colors.navigationBarContainerColor,
                           contentColor: colors.navigationBarContentColor, content: items)
    case .NavigationRail:
        NavigationRail(modifier: modifier, containerColor: colors.navigationRailContainerColor,
                       contentColor: colors.navigationRailContentColor, header: { primaryActionContent() }, content: spaced)
    case .NavigationDrawer:
        PermanentDrawerSheet(modifier: modifier, drawerContainerColor: colors.navigationDrawerContainerColor,
                             drawerContentColor: colors.navigationDrawerContentColor) {
            primaryActionContent()
            spaced()
        }
    default: break
    }
}

public func NavigationSuite(
    modifier: Modifier = .empty,
    layoutType: NavigationSuiteType? = nil,
    colors: NavigationSuiteColors? = nil,
    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
    content: (NavigationSuiteScope) -> Void
) {
    let layoutType = layoutType ?? NavigationSuiteScaffoldDefaults.calculateFromAdaptiveInfo(currentWindowAdaptiveInfo())
    let colors = colors ?? NavigationSuiteDefaults.colors()
    let scope = NavigationSuiteScope()
    content(scope)
    let items = scope.itemList
    let defaultItemColors = NavigationSuiteDefaults.itemColors()

    switch layoutType {
    case .NavigationBar:
        NavigationBar(modifier: modifier, containerColor: colors.navigationBarContainerColor,
                      contentColor: colors.navigationBarContentColor) {
            for (i, item) in items.enumerated() {
                key(i) {
                    NavigationBarItem(selected: item.selected, onClick: item.onClick,
                                      icon: { NavigationItemIcon(item.icon, item.badge) }, modifier: item.modifier, enabled: item.enabled,
                                      label: item.label, alwaysShowLabel: item.alwaysShowLabel,
                                      colors: item.colors?.navigationBarItemColors ?? defaultItemColors.navigationBarItemColors,
                                      interactionSource: item.interactionSource)
                }
            }
        }
    case .NavigationRail:
        NavigationRail(modifier: modifier, containerColor: colors.navigationRailContainerColor,
                       contentColor: colors.navigationRailContentColor) {
            for (i, item) in items.enumerated() {
                key(i) {
                    NavigationRailItem(selected: item.selected, onClick: item.onClick,
                                       icon: { NavigationItemIcon(item.icon, item.badge) }, modifier: item.modifier, enabled: item.enabled,
                                       label: item.label, alwaysShowLabel: item.alwaysShowLabel,
                                       colors: item.colors?.navigationRailItemColors ?? defaultItemColors.navigationRailItemColors,
                                       interactionSource: item.interactionSource)
                }
            }
        }
    case .NavigationDrawer:
        PermanentDrawerSheet(modifier: modifier, drawerContainerColor: colors.navigationDrawerContainerColor,
                             drawerContentColor: colors.navigationDrawerContentColor) {
            for (i, item) in items.enumerated() {
                key(i) {
                    NavigationDrawerItem(label: { if let label = item.label { label() } else { Text("") } }, selected: item.selected,
                                         onClick: item.onClick, modifier: item.modifier, icon: item.icon, badge: item.badge,
                                         colors: item.colors?.navigationDrawerItemColors ?? defaultItemColors.navigationDrawerItemColors,
                                         interactionSource: item.interactionSource)
                }
            }
        }
    case .None: break
    default:
        NavigationSuite(navigationSuiteType: layoutType, modifier: modifier, colors: colors, file: file, line: line, column: column) {
            for (i, item) in items.enumerated() {
                key(i) {
                    suiteItem(isNavigationSuite: true, type: layoutType, selected: item.selected, onClick: item.onClick, icon: item.icon,
                              label: item.label, modifier: item.modifier, enabled: item.enabled, badge: item.badge, itemColors: nil,
                              suiteColors: item.colors ?? defaultItemColors, interactionSource: item.interactionSource)
                }
            }
        }
    }
}

/// One destination for `NavigationSuiteScaffold(navigationItems:)`.
public func NavigationSuiteItem(
    selected: Bool,
    onClick: @escaping () -> Void,
    icon: @escaping () -> Void,
    label: (() -> Void)?,
    modifier: Modifier = .empty,
    navigationSuiteType: NavigationSuiteType? = nil,
    enabled: Bool = true,
    badge: (() -> Void)? = nil,
    colors: NavigationItemColors? = nil,
    interactionSource: MutableInteractionSource? = nil
) {
    suiteItem(isNavigationSuite: false,
              type: navigationSuiteType ?? NavigationSuiteScaffoldDefaults.navigationSuiteType(currentWindowAdaptiveInfo()),
              selected: selected, onClick: onClick, icon: icon, label: label, modifier: modifier, enabled: enabled, badge: badge,
              itemColors: colors, suiteColors: nil, interactionSource: interactionSource)
}

private func suiteItem(isNavigationSuite: Bool, type: NavigationSuiteType, selected: Bool, onClick: @escaping () -> Void,
                       icon: @escaping () -> Void, label: (() -> Void)?, modifier: Modifier, enabled: Bool, badge: (() -> Void)?,
                       itemColors: NavigationItemColors?, suiteColors: NavigationSuiteItemColors?,
                       interactionSource: MutableInteractionSource?) {
    let badged = { NavigationItemIcon(icon, badge) }
    switch type {
    case .ShortNavigationBarCompact, .ShortNavigationBarMedium:
        ShortNavigationBarItem(selected: selected, onClick: onClick, icon: badged, label: label, modifier: modifier, enabled: enabled,
                               iconPosition: type == .ShortNavigationBarCompact ? .top : .start,
                               colors: itemColors ?? ShortNavigationBarItemDefaults.colors(), interactionSource: interactionSource)
    case .WideNavigationRailCollapsed, .WideNavigationRailExpanded:
        WideNavigationRailItem(selected: selected, onClick: onClick, icon: badged, label: label,
                               railExpanded: type == .WideNavigationRailExpanded, modifier: modifier, enabled: enabled,
                               colors: itemColors ?? WideNavigationRailItemDefaults.colors(), interactionSource: interactionSource)
    case .NavigationBar:
        // A ShortNavigationBarItem with a top padding: NavigationBarItem only works in a Row.
        let actual: NavigationItemColors
        if !isNavigationSuite, let itemColors {
            actual = itemColors
        } else {
            let d = suiteColors?.navigationBarItemColors ?? NavigationBarItemDefaults.colors()
            actual = ShortNavigationBarItemDefaults.colors(
                selectedIconColor: d.selectedIconColor, selectedTextColorTopIconPosition: d.selectedTextColor,
                selectedTextColorStartIconPosition: d.selectedTextColor, selectedIndicatorColor: d.selectedIndicatorColor,
                unselectedIconColor: d.unselectedIconColor, unselectedTextColor: d.unselectedTextColor,
                disabledIconColor: d.disabledIconColor, disabledTextColor: d.disabledTextColor)
        }
        ShortNavigationBarItem(selected: selected, onClick: onClick, icon: badged, label: label, modifier: modifier.padding(top: 8),
                               enabled: enabled, colors: actual, interactionSource: interactionSource)
    case .NavigationRail:
        var actual = suiteColors?.navigationRailItemColors ?? NavigationSuiteDefaults.itemColors().navigationRailItemColors
        if !isNavigationSuite, let c = itemColors {
            actual = NavigationRailItemDefaults.colors(
                selectedIconColor: c.selectedIconColor, selectedTextColor: c.selectedTextColorTopIconPosition,
                indicatorColor: c.selectedIndicatorColor, unselectedIconColor: c.unselectedIconColor,
                unselectedTextColor: c.unselectedTextColor, disabledIconColor: c.disabledIconColor, disabledTextColor: c.disabledTextColor)
        }
        NavigationRailItem(selected: selected, onClick: onClick, icon: badged, modifier: modifier, enabled: enabled, label: label,
                           colors: actual, interactionSource: interactionSource)
    case .NavigationDrawer:
        var actual = suiteColors?.navigationDrawerItemColors ?? NavigationDrawerItemDefaults.colors()
        if !isNavigationSuite, let c = itemColors {
            actual.selectedIconColor = c.selectedIconColor
            actual.selectedTextColor = c.selectedTextColorStartIconPosition
            actual.unselectedIconColor = c.unselectedIconColor
            actual.unselectedTextColor = c.unselectedTextColor
            actual.selectedContainerColor = c.selectedIndicatorColor
        }
        NavigationDrawerItem(label: { if let label { label() } else { Text("") } }, selected: selected, onClick: onClick,
                             modifier: modifier, icon: icon, badge: badge, colors: actual, interactionSource: interactionSource)
    default: break
    }
}

public final class NavigationSuiteScope {
    fileprivate var itemList: [NavigationSuiteEntry] = []
    public func item(selected: Bool, onClick: @escaping () -> Void, icon: @escaping () -> Void, modifier: Modifier = .empty,
                     enabled: Bool = true, label: (() -> Void)? = nil, alwaysShowLabel: Bool = true, badge: (() -> Void)? = nil,
                     colors: NavigationSuiteItemColors? = nil, interactionSource: MutableInteractionSource? = nil) {
        itemList.append(NavigationSuiteEntry(selected: selected, onClick: onClick, icon: icon, modifier: modifier, enabled: enabled,
                                             label: label, alwaysShowLabel: alwaysShowLabel, badge: badge, colors: colors,
                                             interactionSource: interactionSource))
    }
}

private struct NavigationSuiteEntry {
    let selected: Bool
    let onClick: () -> Void
    let icon: () -> Void
    let modifier: Modifier
    let enabled: Bool
    let label: (() -> Void)?
    let alwaysShowLabel: Bool
    let badge: (() -> Void)?
    let colors: NavigationSuiteItemColors?
    let interactionSource: MutableInteractionSource?
}

private func NavigationItemIcon(_ icon: @escaping () -> Void, _ badge: (() -> Void)?) {
    if let badge { BadgedBox(badge: badge, content: icon) } else { icon() }
}

public enum NavigationSuiteDefaults {
    public static var verticalArrangement: Arrangement { .top }

    public static func colors(shortNavigationBarContentColor: Color? = nil, shortNavigationBarContainerColor: Color? = nil,
                              wideNavigationRailColors: WideNavigationRailColors? = nil, navigationBarContainerColor: Color? = nil,
                              navigationBarContentColor: Color? = nil, navigationRailContainerColor: Color? = nil,
                              navigationRailContentColor: Color? = nil, navigationDrawerContainerColor: Color? = nil,
                              navigationDrawerContentColor: Color? = nil) -> NavigationSuiteColors {
        let bar = navigationBarContainerColor ?? NavigationBarDefaults.containerColor
        let rail = navigationRailContainerColor ?? NavigationRailDefaults.ContainerColor
        let drawer = navigationDrawerContainerColor ?? DrawerDefaults.standardContainerColor
        return NavigationSuiteColors(
            shortNavigationBarContainerColor: shortNavigationBarContainerColor ?? ShortNavigationBarDefaults.containerColor,
            shortNavigationBarContentColor: shortNavigationBarContentColor ?? ShortNavigationBarDefaults.contentColor,
            wideNavigationRailColors: wideNavigationRailColors ?? WideNavigationRailDefaults.colors(),
            navigationBarContainerColor: bar, navigationBarContentColor: navigationBarContentColor ?? contentColorFor(bar),
            navigationRailContainerColor: rail, navigationRailContentColor: navigationRailContentColor ?? contentColorFor(rail),
            navigationDrawerContainerColor: drawer, navigationDrawerContentColor: navigationDrawerContentColor ?? contentColorFor(drawer))
    }

    public static func itemColors(navigationBarItemColors: NavigationBarItemColors? = nil,
                                  navigationRailItemColors: NavigationRailItemColors? = nil,
                                  navigationDrawerItemColors: NavigationDrawerItemColors? = nil) -> NavigationSuiteItemColors {
        NavigationSuiteItemColors(navigationBarItemColors: navigationBarItemColors ?? NavigationBarItemDefaults.colors(),
                                  navigationRailItemColors: navigationRailItemColors ?? NavigationRailItemDefaults.colors(),
                                  navigationDrawerItemColors: navigationDrawerItemColors ?? NavigationDrawerItemDefaults.colors())
    }
}

public struct NavigationSuiteColors {
    public let shortNavigationBarContainerColor, shortNavigationBarContentColor: Color
    public let wideNavigationRailColors: WideNavigationRailColors
    public let navigationBarContainerColor, navigationBarContentColor: Color
    public let navigationRailContainerColor, navigationRailContentColor: Color
    public let navigationDrawerContainerColor, navigationDrawerContentColor: Color
}

public struct NavigationSuiteItemColors {
    public let navigationBarItemColors: NavigationBarItemColors
    public let navigationRailItemColors: NavigationRailItemColors
    public let navigationDrawerItemColors: NavigationDrawerItemColors
    public init(navigationBarItemColors: NavigationBarItemColors, navigationRailItemColors: NavigationRailItemColors,
                navigationDrawerItemColors: NavigationDrawerItemColors) {
        self.navigationBarItemColors = navigationBarItemColors
        self.navigationRailItemColors = navigationRailItemColors
        self.navigationDrawerItemColors = navigationDrawerItemColors
    }
}

private func suiteConsumedInsets(_ type: NavigationSuiteType, _ state: NavigationSuiteScaffoldState, legacy: Bool = false) -> WindowInsets {
    let start: WindowInsets.Sides = LocalLayoutDirection.current == .rtl ? .right : .left
    if state.currentValue == .Hidden && !state.isAnimating { return .zero }
    switch type {
    case .ShortNavigationBarCompact, .ShortNavigationBarMedium:
        // The bar's height too: the layout takes it off the content's height.
        return legacy ? .zero : ShortNavigationBarDefaults.windowInsets.only(.bottom).add(WindowInsets(bottom: 64))
    case .WideNavigationRailCollapsed, .WideNavigationRailExpanded:
        return legacy ? .zero : WideNavigationRailDefaults.windowInsets.only(start)
    case .NavigationBar:
        let insets = NavigationBarDefaults.windowInsets.only(.bottom)
        return legacy ? insets : insets.add(WindowInsets(bottom: 80))
    case .NavigationRail: return NavigationRailDefaults.windowInsets.only(start)
    case .NavigationDrawer: return DrawerDefaults.windowInsets.only(start)
    default: return .zero
    }
}
#endif
