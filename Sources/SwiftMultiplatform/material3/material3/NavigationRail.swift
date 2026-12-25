/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Not here yet: focus rings.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// The rail at the side with three to seven places to go; put `NavigationRailItem`s in it. `header` is for a button or a logo.
public func NavigationRail(modifier: Modifier = .empty, containerColor: Color? = nil, contentColor: Color? = nil, header: (() -> Void)? = nil, windowInsets: WindowInsets? = nil,
                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [modifier, containerColor as Any, contentColor as Any, SameClosure(f: header), windowInsets as Any, SameClosure(f: content)]) {
        let color = containerColor ?? NavigationRailDefaults.ContainerColor, insets = windowInsets ?? NavigationRailDefaults.windowInsets
        Surface(modifier, color: color, contentColor: contentColor ?? contentColorFor(color), file: file, line: line, column: column) {
            Column(Modifier.empty.fillMaxHeight().windowInsetsPadding(insets).widthIn(min: NavigationRailCollapsedTokens.narrowContainerWidth)
                       .padding(vertical: NavigationRailVerticalPadding).selectableGroup().semantics { $0.isTraversalGroup = true },
                   verticalArrangement: .spacedBy(NavigationRailVerticalPadding), horizontalAlignment: .center) {
                if let header {
                    header()
                    Spacer(Modifier.empty.height(NavigationRailHeaderPadding))
                }
                content()
            }
        }
    }
}

public func NavigationRailItem(selected: Bool, onClick: @escaping () -> Void, icon: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, label: (() -> Void)? = nil,
                               alwaysShowLabel: Bool = true, colors: NavigationRailItemColors? = nil, interactionSource: MutableInteractionSource? = nil,
                               file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), SameClosure(f: icon), modifier, enabled, SameClosure(f: label), alwaysShowLabel, colors as Any, interactionSource as Any]) {
        let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = interactionSource ?? own, c = colors ?? NavigationRailItemDefaults.colors()
        let spec = MotionSchemeKeyTokens.defaultEffects
        let bounds = remember(file: file, line: line, column: column &+ 1) { BadgeBounds() }
        Box(modifier.selectable(selected: selected, interactionSource: source, indication: nil, enabled: enabled, role: .tab, file: file, line: line, column: column, onClick: onClick)
                .defaultMinSize(minHeight: NavigationRailItemHeight).widthIn(min: NavigationRailItemWidth),
            contentAlignment: .center, propagateMinConstraints: true, file: file, line: line, column: column) {
            let alpha = animateFloatState(selected ? 1 : 0, animationSpec: MotionSchemeKeyTokens.defaultEffects), size = animateFloatState(selected ? 1 : 0, animationSpec: MotionSchemeKeyTokens.fastSpatial)
            // The ripple is the size of the indicator, so the press moves into it.
            let mapped = rememberMappedInteractionSource(source) { CGPoint(x: (NavigationRailItemWidth - NavigationRailVerticalItemTokens.activeIndicatorWidth) / 2, y: 0) }
            let shape = label != nil ? NavigationRailBaselineItemTokens.activeIndicatorShape(LocalMaterialShapes.current) : Shape.circle, ink = ripple(focusRingShape: shape)
            Layout(content: {
                Box(Modifier.empty.layoutId("indicatorRipple").clip(shape).indication(mapped, ink))
                Box(Modifier.empty.layoutId("indicator").graphicsLayer { $0.alpha = min(max(CGFloat(alpha.value), 0), 1) }.background(c.selectedIndicatorColor, shape: shape))
                Box(Modifier.empty.layoutId("icon")) {
                    let color = animateColorAsState(c.iconColor(selected, enabled), animationSpec: spec)
                    // With a label, a screen reader doesn't say the icon's description too.
                    Box(label != nil && (alwaysShowLabel || selected) ? Modifier.empty.clearAndSetSemantics { _ in } : .empty) { CompositionLocalProvider(LocalContentColor.provides(color), LocalBadgeBounds.provides(bounds), content: icon) }
                }
                if let label {
                    Box(Modifier.empty.layoutId("label").graphicsLayer { $0.alpha = alwaysShowLabel ? 1 : min(max(CGFloat(alpha.value), 0), 1) }) {
                        let color = animateColorAsState(c.textColor(selected, enabled), animationSpec: spec)
                        ProvideContentColorTextStyle(color, NavigationRailVerticalItemTokens.labelTextFont(LocalMaterialTypography.current), content: label)
                    }
                }
            }) { (scope: MeasureScope, parts: [Measurable], constraints: Constraints) -> MeasureResult in
                navigationRailItem(parts, constraints, alwaysShowLabel, max(CGFloat(size.value), 0), bounds)
            }
        }
    }
}

private func navigationRailItem(_ parts: [Measurable], _ c: Constraints, _ alwaysShowLabel: Bool, _ progress: CGFloat, _ bounds: BadgeBounds) -> MeasureResult {
    func part(_ id: String) -> Measurable? { parts.first { $0.layoutId == AnyHashable(id) } }
    func px(_ v: CGFloat) -> CGFloat { PixelGrid.round(v) }
    func half(_ v: CGFloat) -> CGFloat { PixelGrid.halved(v) }
    let loose = c.loosened, icon = part("icon")!.measure(loose), hasLabel = part("label") != nil
    let full = icon.width + px(IndicatorHorizontalPadding * 2)
    let high = icon.height + px((hasLabel ? IndicatorVerticalPaddingWithLabel : IndicatorVerticalPaddingNoLabel) * 2)
    let ripple = part("indicatorRipple")!.measure(Constraints.fixed(width: full, height: high))
    let indicator = part("indicator")!.measure(Constraints.fixed(width: px(full * progress), height: high))
    guard let label = part("label")?.measure(loose) else {
        let width = c.constrainWidth(max(icon.width, ripple.width, indicator.width)), height = c.constrainHeight(NavigationRailItemHeight)
        return layout(width, height) { s in
            bounds.node = s.parent
            indicator.placeRelative(x: half(width - indicator.width), y: half(height - indicator.height))
            icon.placeRelative(x: half(width - icon.width), y: half(height - icon.height))
            ripple.placeRelative(x: half(width - ripple.width), y: half(height - ripple.height))
        }
    }
    let content = icon.height + IndicatorVerticalPaddingWithLabel + NavigationRailItemVerticalPadding + label.height
    let pad = max((c.minH - content) / 2, IndicatorVerticalPaddingWithLabel), height = content + pad * 2
    let unselectedIconY = alwaysShowLabel ? pad : (height - icon.height) / 2, offset = (unselectedIconY - pad) * (1 - progress)
    let labelY = pad + icon.height + IndicatorVerticalPaddingWithLabel + NavigationRailItemVerticalPadding
    let width = c.constrainWidth(max(icon.width, label.width, indicator.width)), rippleY = pad - IndicatorVerticalPaddingWithLabel
    return layout(width, px(height)) { s in
        bounds.node = s.parent
        indicator.placeRelative(x: half(width - indicator.width), y: px(rippleY + offset))
        if alwaysShowLabel || progress != 0 { label.placeRelative(x: half(width - label.width), y: px(labelY + offset)) }
        icon.placeRelative(x: half(width - icon.width), y: px(pad + offset))
        ripple.placeRelative(x: half(width - ripple.width), y: px(rippleY + offset))
    }
}

public enum NavigationRailDefaults {
    public static var ContainerColor: Color { NavigationRailCollapsedTokens.containerColor(LocalMaterialColorScheme.current) }
    public static var windowInsets: WindowInsets {
        WindowInsets.systemBarsForVisualComponents.only(LocalLayoutDirection.current == .rtl ? [.top, .bottom, .right] : [.top, .bottom, .left])
    }
}

public struct NavigationRailItemColors: Equatable {
    public var selectedIconColor, selectedTextColor, selectedIndicatorColor, unselectedIconColor, unselectedTextColor, disabledIconColor, disabledTextColor: Color
    public init(selectedIconColor: Color, selectedTextColor: Color, selectedIndicatorColor: Color, unselectedIconColor: Color, unselectedTextColor: Color,
                disabledIconColor: Color, disabledTextColor: Color) {
        self.selectedIconColor = selectedIconColor; self.selectedTextColor = selectedTextColor; self.selectedIndicatorColor = selectedIndicatorColor
        self.unselectedIconColor = unselectedIconColor; self.unselectedTextColor = unselectedTextColor
        self.disabledIconColor = disabledIconColor; self.disabledTextColor = disabledTextColor
    }
    func iconColor(_ selected: Bool, _ enabled: Bool) -> Color { !enabled ? disabledIconColor : selected ? selectedIconColor : unselectedIconColor }
    func textColor(_ selected: Bool, _ enabled: Bool) -> Color { !enabled ? disabledTextColor : selected ? selectedTextColor : unselectedTextColor }
    public func copy(selectedIconColor: Color? = nil, selectedTextColor: Color? = nil, selectedIndicatorColor: Color? = nil, unselectedIconColor: Color? = nil, unselectedTextColor: Color? = nil, disabledIconColor: Color? = nil, disabledTextColor: Color? = nil) -> NavigationRailItemColors {
        NavigationRailItemColors(selectedIconColor: selectedIconColor ?? self.selectedIconColor, selectedTextColor: selectedTextColor ?? self.selectedTextColor, selectedIndicatorColor: selectedIndicatorColor ?? self.selectedIndicatorColor, unselectedIconColor: unselectedIconColor ?? self.unselectedIconColor, unselectedTextColor: unselectedTextColor ?? self.unselectedTextColor, disabledIconColor: disabledIconColor ?? self.disabledIconColor, disabledTextColor: disabledTextColor ?? self.disabledTextColor)
    }
}

public enum NavigationRailItemDefaults {
    public static func colors(selectedIconColor: Color? = nil, selectedTextColor: Color? = nil, indicatorColor: Color? = nil, unselectedIconColor: Color? = nil, unselectedTextColor: Color? = nil,
                              disabledIconColor: Color? = nil, disabledTextColor: Color? = nil) -> NavigationRailItemColors {
        // An unspecified colour means the default one.
        let selectedIconColor = selectedIconColor.flatMap { $0.isSpecified ? $0 : nil }
        let selectedTextColor = selectedTextColor.flatMap { $0.isSpecified ? $0 : nil }
        let indicatorColor = indicatorColor.flatMap { $0.isSpecified ? $0 : nil }
        let unselectedIconColor = unselectedIconColor.flatMap { $0.isSpecified ? $0 : nil }
        let unselectedTextColor = unselectedTextColor.flatMap { $0.isSpecified ? $0 : nil }
        let disabledIconColor = disabledIconColor.flatMap { $0.isSpecified ? $0 : nil }
        let disabledTextColor = disabledTextColor.flatMap { $0.isSpecified ? $0 : nil }
        let c = LocalMaterialColorScheme.current
        typealias T = NavigationRailColorTokens
        let icon = unselectedIconColor ?? T.itemInactiveIcon(c), text = unselectedTextColor ?? T.itemInactiveLabelText(c)
        return NavigationRailItemColors(selectedIconColor: selectedIconColor ?? T.itemActiveIcon(c), selectedTextColor: selectedTextColor ?? T.itemActiveLabelText(c),
            selectedIndicatorColor: indicatorColor ?? T.itemActiveIndicator(c), unselectedIconColor: icon, unselectedTextColor: text,
            disabledIconColor: disabledIconColor ?? icon.copy(alpha: 0.38), disabledTextColor: disabledTextColor ?? text.copy(alpha: 0.38))
    }
}

private let NavigationRailVerticalPadding: CGFloat = 4
private let NavigationRailHeaderPadding: CGFloat = 8
private let NavigationRailItemVerticalPadding: CGFloat = 4
private var NavigationRailItemWidth: CGFloat { NavigationRailCollapsedTokens.narrowContainerWidth }
private var NavigationRailItemHeight: CGFloat { NavigationRailVerticalItemTokens.activeIndicatorWidth }
private var IndicatorHorizontalPadding: CGFloat { (NavigationRailVerticalItemTokens.activeIndicatorWidth - NavigationRailBaselineItemTokens.iconSize) / 2 }
private var IndicatorVerticalPaddingWithLabel: CGFloat { (NavigationRailVerticalItemTokens.activeIndicatorHeight - NavigationRailBaselineItemTokens.iconSize) / 2 }
private var IndicatorVerticalPaddingNoLabel: CGFloat { (NavigationRailVerticalItemTokens.activeIndicatorWidth - NavigationRailBaselineItemTokens.iconSize) / 2 }
#endif
