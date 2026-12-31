/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// The items share the width equally, or keep to the middle (for wider screens).
public enum ShortNavigationBarArrangement: Hashable { case equalWeight, centered }

/// The lower, expressive bar at the bottom; put `ShortNavigationBarItem`s in it.
public func ShortNavigationBar(modifier: Modifier = .empty, containerColor: Color? = nil, contentColor: Color? = nil, windowInsets: WindowInsets? = nil,
                               arrangement: ShortNavigationBarArrangement = ShortNavigationBarDefaults.arrangement,
                               file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [modifier, containerColor as Any, contentColor as Any, windowInsets as Any, arrangement, SameClosure(f: content)]) {
        let color = containerColor ?? ShortNavigationBarDefaults.containerColor, insets = windowInsets ?? ShortNavigationBarDefaults.windowInsets
        let policy: MeasurePolicy = arrangement == .equalWeight ? EqualWeightContentMeasurePolicy() : CenteredContentMeasurePolicy()
        Surface(modifier, color: color, contentColor: contentColor ?? ShortNavigationBarDefaults.contentColor, file: file, line: line, column: column) {
            Layout(Modifier.empty.windowInsetsPadding(insets).defaultMinSize(minHeight: NavigationBarTokens.containerHeight).selectableGroup(), measurePolicy: policy, content: content)
        }
    }
}

public func ShortNavigationBarItem(selected: Bool, onClick: @escaping () -> Void, icon: @escaping () -> Void, label: (() -> Void)?, modifier: Modifier = .empty, enabled: Bool = true,
                                   iconPosition: NavigationItemIconPosition = .top, colors: NavigationItemColors? = nil, interactionSource: MutableInteractionSource? = nil,
                                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), SameClosure(f: icon), SameClosure(f: label), modifier, enabled, iconPosition, colors as Any, interactionSource as Any]) {
        let isTop = iconPosition == .top
        typealias V = NavigationBarVerticalItemTokens
        typealias H = NavigationBarHorizontalItemTokens
        NavigationItem(selected: selected, onClick: onClick, icon: icon,
                       labelTextStyle: NavigationBarTokens.labelTextFont(LocalMaterialTypography.current), indicatorShape: NavigationBarTokens.itemActiveIndicatorShape(LocalMaterialShapes.current),
                       indicatorWidth: V.activeIndicatorWidth,
                       indicatorHorizontalPadding: isTop ? (V.activeIndicatorWidth - V.iconSize) / 2 : H.activeIndicatorLeadingSpace,
                       indicatorVerticalPadding: isTop ? (V.activeIndicatorHeight - V.iconSize) / 2 : (H.activeIndicatorHeight - H.iconSize) / 2,
                       indicatorToLabelVerticalPadding: 4, startIconToLabelHorizontalPadding: NavigationBarTokens.itemActiveIndicatorIconLabelSpace,
                       topIconItemVerticalPadding: V.containerBetweenSpace, colors: colors ?? ShortNavigationBarItemDefaults.colors(), modifier: modifier, enabled: enabled,
                       label: label, iconPosition: iconPosition, interactionSource: interactionSource, file: file, line: line, column: column)
    }
}

public enum ShortNavigationBarDefaults {
    public static var containerColor: Color { NavigationBarTokens.containerColor(LocalMaterialColorScheme.current) }
    public static var contentColor: Color { contentColorFor(containerColor) }
    public static var arrangement: ShortNavigationBarArrangement { .equalWeight }
    public static var windowInsets: WindowInsets { WindowInsets.systemBarsForVisualComponents.only([.left, .right, .bottom]) }
}

public enum ShortNavigationBarItemDefaults {
    public static func colors(selectedIconColor: Color? = nil, selectedTextColorTopIconPosition: Color? = nil, selectedTextColorStartIconPosition: Color? = nil,
                              selectedIndicatorColor: Color? = nil, unselectedIconColor: Color? = nil, unselectedTextColor: Color? = nil,
                              disabledIconColor: Color? = nil, disabledTextColor: Color? = nil) -> NavigationItemColors {
        // Compose's takeOrElse: an unspecified colour means the default.
        let selectedIconColor = selectedIconColor.specified
        let selectedTextColorTopIconPosition = selectedTextColorTopIconPosition.specified
        let selectedTextColorStartIconPosition = selectedTextColorStartIconPosition.specified
        let selectedIndicatorColor = selectedIndicatorColor.specified
        let unselectedIconColor = unselectedIconColor.specified
        let unselectedTextColor = unselectedTextColor.specified
        let disabledIconColor = disabledIconColor.specified
        let disabledTextColor = disabledTextColor.specified
        let c = LocalMaterialColorScheme.current
        typealias T = NavigationBarTokens
        let icon = unselectedIconColor ?? T.itemInactiveIconColor(c), text = unselectedTextColor ?? T.itemInactiveLabelTextColor(c)
        return NavigationItemColors(selectedIconColor: selectedIconColor ?? T.itemActiveIconColor(c),
            selectedTextColorTopIconPosition: selectedTextColorTopIconPosition ?? T.itemActiveLabelTextColor(c),
            selectedTextColorStartIconPosition: selectedTextColorStartIconPosition ?? T.itemActiveIconColor(c),
            selectedIndicatorColor: selectedIndicatorColor ?? T.itemActiveIndicatorColor(c), unselectedIconColor: icon, unselectedTextColor: text,
            disabledIconColor: disabledIconColor ?? icon.copy(alpha: 0.38), disabledTextColor: disabledTextColor ?? text.copy(alpha: 0.38))
    }
}

/// An item's share of `width` in whole pixels, as Kotlin divides integers.
private func share(_ width: CGFloat, _ count: Int) -> CGFloat { PixelGrid.floor(width / CGFloat(count)) }

private struct EqualWeightContentMeasurePolicy: MeasurePolicy {
    func measure(_ scope: MeasureScope, _ items: [Measurable], _ c: Constraints) -> MeasureResult {
        let width = c.maxW
        var height = c.minH
        if items.isEmpty { return layout(width.isFinite ? width : c.minW, height) }
        let placeables: [Placeable]
        if !c.hasBoundedWidth {
            placeables = items.map { $0.measure(c.constrain(Constraints.fixedHeight(height))) }
        } else {
            let itemWidth = share(width, items.count)
            for item in items {
                let own = item.maxIntrinsicHeight(itemWidth)
                if height < own { height = min(own, c.maxH) }
            }
            placeables = items.map { $0.measure(c.constrain(Constraints.fixed(width: itemWidth, height: height))) }
        }
        let total = c.hasBoundedWidth ? width : placeables.reduce(0) { $0 + $1.width }, high = height
        return layout(total, high) { _ in
            var x: CGFloat = 0
            for p in placeables { p.placeRelative(x: x, y: 0); x += p.width }
        }
    }
}

private struct CenteredContentMeasurePolicy: MeasurePolicy {
    func measure(_ scope: MeasureScope, _ items: [Measurable], _ c: Constraints) -> MeasureResult {
        let width = c.maxW, count = items.count
        var height = c.minH, padding: CGFloat = 0
        if items.isEmpty { return layout(width.isFinite ? width : c.minW, height) }
        let placeables: [Placeable]
        if !c.hasBoundedWidth {
            placeables = items.map { $0.measure(c.constrain(Constraints.fixedHeight(height))) }
        } else {
            let most = share(width, count)
            padding = centeredContentHorizontalPadding(count, width)
            let least = share(width - padding * 2, count)
            for item in items {
                let own = item.maxIntrinsicHeight(least)
                if height < own { height = min(own, c.maxH) }
            }
            placeables = items.map {
                var itemWidth = least
                let own = $0.maxIntrinsicWidth(c.minH)
                if itemWidth < own {
                    // Wider if it needs to be, and the items stay in the middle.
                    itemWidth = min(own, most)
                    padding -= PixelGrid.halved(itemWidth - least)
                }
                return $0.measure(c.constrain(Constraints.fixed(width: itemWidth, height: height)))
            }
        }
        let total = c.hasBoundedWidth ? width : placeables.reduce(0) { $0 + $1.width }, high = height, start = padding
        return layout(total, high) { _ in
            var x = start
            for p in placeables { p.placeRelative(x: x, y: 0); x += p.width }
        }
    }
}

private func centeredContentHorizontalPadding(_ count: Int, _ width: CGFloat) -> CGFloat {
    if count > 6 { return 0 }
    return PixelGrid.round(CGFloat(100 - 10 * (count + 3)) / 2 / 100 * width)
}
#endif
