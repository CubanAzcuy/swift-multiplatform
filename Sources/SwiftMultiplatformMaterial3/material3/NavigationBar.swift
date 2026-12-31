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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// The bar at the bottom with three to five places to go; put `NavigationBarItem`s in it.
public func NavigationBar(modifier: Modifier = .empty, containerColor: Color? = nil, contentColor: Color? = nil, tonalElevation: CGFloat = NavigationBarDefaults.Elevation, windowInsets: WindowInsets? = nil,
                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [modifier, containerColor as Any, contentColor as Any, tonalElevation, windowInsets as Any, SameClosure(f: content)]) {
        let color = containerColor ?? NavigationBarDefaults.containerColor, insets = windowInsets ?? NavigationBarDefaults.windowInsets
        Surface(modifier, color: color, contentColor: contentColor ?? contentColorFor(color), tonalElevation: tonalElevation, file: file, line: line, column: column) {
            Row(Modifier.empty.fillMaxWidth().windowInsetsPadding(insets).defaultMinSize(minHeight: NavigationBarTokens.tallContainerHeight).selectableGroup(),
                horizontalArrangement: .spacedBy(8), verticalAlignment: .center, content: content)
        }
    }
}

public func NavigationBarItem(selected: Bool, onClick: @escaping () -> Void, icon: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, label: (() -> Void)? = nil, alwaysShowLabel: Bool = true,
                              colors: NavigationBarItemColors? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), SameClosure(f: icon), modifier, enabled, SameClosure(f: label), alwaysShowLabel, colors as Any, interactionSource as Any]) {
        let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = interactionSource ?? own, c = colors ?? NavigationBarItemDefaults.colors(), spec = MotionSchemeKeyTokens.defaultEffects
        let width = remember(file: file, line: line, column: column &+ 1) { Ref(CGFloat(0)) }
        let bounds = remember(file: file, line: line, column: column &+ 2) { BadgeBounds() }
        Box(modifier.selectable(selected: selected, interactionSource: source, indication: nil, enabled: enabled, role: .tab, file: file, line: line, column: column, onClick: onClick)
                .defaultMinSize(minHeight: NavigationBarTokens.tallContainerHeight).weight(1).onSizeChanged(file: file, line: line, column: column) { width.value = $0.width },
            contentAlignment: .center, propagateMinConstraints: true, file: file, line: line, column: column) {
            let alpha = animateFloatState(selected ? 1 : 0, animationSpec: MotionSchemeKeyTokens.defaultEffects), size = animateFloatState(selected ? 1 : 0, animationSpec: MotionSchemeKeyTokens.fastSpatial)
            // The ripple is the size of the indicator, so the press moves into it.
            let mapped = rememberMappedInteractionSource(source) { CGPoint(x: (width.value - NavigationBarVerticalItemTokens.activeIndicatorWidth) / 2, y: 12) }
            let shape = NavigationBarTokens.itemActiveIndicatorShape(LocalMaterialShapes.current), rippleInk = ripple(focusRingShape: shape)
            Layout(content: {
                Box(Modifier.empty.layoutId("ripple").clip(shape).indication(mapped, rippleInk)) {}
                Box(Modifier.empty.layoutId("indicator").graphicsLayer { $0.alpha = CGFloat(alpha.value) }.background(c.selectedIndicatorColor, shape: shape)) {}
                Box(Modifier.empty.layoutId("icon")) {
                    let ink = animateColorAsState(c.icon(selected, enabled), animationSpec: spec)
                    Box(label != nil && (alwaysShowLabel || selected) ? Modifier.empty.clearAndSetSemantics { _ in } : .empty) { CompositionLocalProvider(LocalContentColor.provides(ink), LocalBadgeBounds.provides(bounds), content: icon) }
                }
                if let label {
                    Box(Modifier.empty.layoutId("label").graphicsLayer { $0.alpha = alwaysShowLabel ? 1 : CGFloat(alpha.value) }) {
                        let ink = animateColorAsState(c.text(selected, enabled), animationSpec: spec)
                        ProvideContentColorTextStyle(ink, NavigationBarTokens.labelTextFont(LocalMaterialTypography.current), content: label)
                    }
                }
            }) { (scope: MeasureScope, parts: [Measurable], constraints: Constraints) -> MeasureResult in
                navigationItem(scope, parts, constraints, alwaysShowLabel, max(CGFloat(size.value), 0), bounds)
            }
        }
    }
}

/// In whole pixels, as the original.
private func navigationItem(_ scope: MeasureScope, _ parts: [Measurable], _ c: Constraints, _ alwaysShowLabel: Bool, _ progress: CGFloat, _ bounds: BadgeBounds) -> MeasureResult {
    let d = scope.density, loose = Constraints(minW: 0, maxW: c.maxW, minH: 0, maxH: c.maxH)
    func px(_ v: CGFloat) -> CGFloat { (v * d).rounded() }
    func half(_ v: CGFloat) -> CGFloat { (v / 2).rounded(.towardZero) }
    func part(_ id: String) -> Measurable? { parts.first { $0.layoutId == AnyHashable(id) } }
    typealias T = NavigationBarVerticalItemTokens
    let padX = (T.activeIndicatorWidth - T.iconSize) / 2, padY = (T.activeIndicatorHeight - T.iconSize) / 2
    let icon = part("icon")!.measure(loose), iw = px(icon.width), ih = px(icon.height), full = iw + px(padX * 2), high = ih + px(padY * 2)
    func fixed(_ w: CGFloat) -> Constraints { Constraints(minW: w / d, maxW: w / d, minH: high / d, maxH: high / d) }
    let ripple = part("ripple")!.measure(fixed(full)), wide = (full * progress).rounded(), indicator = part("indicator")!.measure(fixed(wide))
    let width = c.maxW.isInfinite ? iw + px(44) * 2 : px(c.maxW)
    guard let label = part("label")?.measure(loose) else {
        let height = px(c.constrainHeight(NavigationBarTokens.tallContainerHeight))
        return scope.layout(width / d, height / d) { s in
            bounds.node = s.parent
            indicator.placeRelative(x: half(width - wide) / d, y: half(height - high) / d)
            icon.placeRelative(x: half(width - iw) / d, y: half(height - ih) / d)
            ripple.placeRelative(x: half(width - full) / d, y: half(height - high) / d)
        }
    }
    let content = ih + padY * d + 4 * d + px(label.height), pad = max((px(c.minH) - content) / 2, padY * d), height = content + pad * 2
    let offset = ((alwaysShowLabel ? pad : (height - ih) / 2) - pad) * (1 - progress)
    return scope.layout(width / d, height.rounded() / d) { s in
        bounds.node = s.parent
        indicator.placeRelative(x: half(width - wide) / d, y: (pad - px(padY) + offset).rounded() / d)
        if alwaysShowLabel || progress != 0 { label.placeRelative(x: half(width - px(label.width)) / d, y: (pad + ih + padY * d + 4 * d + offset).rounded() / d) }
        icon.placeRelative(x: half(width - iw) / d, y: (pad + offset).rounded() / d)
        ripple.placeRelative(x: half(width - full) / d, y: (pad - padY * d + offset).rounded() / d)
    }
}

public enum NavigationBarDefaults {
    public static let Elevation = ElevationTokens.level0
    public static var containerColor: Color { NavigationBarTokens.containerColor(LocalMaterialColorScheme.current) }
    public static var windowInsets: WindowInsets { WindowInsets.systemBarsForVisualComponents.only([.left, .right, .bottom]) }
}

public struct NavigationBarItemColors: Equatable {
    public var selectedIconColor, selectedTextColor, selectedIndicatorColor, unselectedIconColor, unselectedTextColor, disabledIconColor, disabledTextColor: Color
    public init(selectedIconColor: Color, selectedTextColor: Color, selectedIndicatorColor: Color, unselectedIconColor: Color, unselectedTextColor: Color, disabledIconColor: Color, disabledTextColor: Color) {
        self.selectedIconColor = selectedIconColor
        self.selectedTextColor = selectedTextColor
        self.selectedIndicatorColor = selectedIndicatorColor
        self.unselectedIconColor = unselectedIconColor
        self.unselectedTextColor = unselectedTextColor
        self.disabledIconColor = disabledIconColor
        self.disabledTextColor = disabledTextColor
    }
    public func copy(selectedIconColor: Color? = nil, selectedTextColor: Color? = nil, selectedIndicatorColor: Color? = nil, unselectedIconColor: Color? = nil, unselectedTextColor: Color? = nil, disabledIconColor: Color? = nil, disabledTextColor: Color? = nil) -> NavigationBarItemColors {
        var c = self
        if let selectedIconColor { c.selectedIconColor = selectedIconColor }
        if let selectedTextColor { c.selectedTextColor = selectedTextColor }
        if let selectedIndicatorColor { c.selectedIndicatorColor = selectedIndicatorColor }
        if let unselectedIconColor { c.unselectedIconColor = unselectedIconColor }
        if let unselectedTextColor { c.unselectedTextColor = unselectedTextColor }
        if let disabledIconColor { c.disabledIconColor = disabledIconColor }
        if let disabledTextColor { c.disabledTextColor = disabledTextColor }
        return c
    }
    func icon(_ selected: Bool, _ enabled: Bool) -> Color { !enabled ? disabledIconColor : selected ? selectedIconColor : unselectedIconColor }
    func text(_ selected: Bool, _ enabled: Bool) -> Color { !enabled ? disabledTextColor : selected ? selectedTextColor : unselectedTextColor }
}

public enum NavigationBarItemDefaults {
    public static func colors(selectedIconColor: Color? = nil, selectedTextColor: Color? = nil, indicatorColor: Color? = nil, unselectedIconColor: Color? = nil, unselectedTextColor: Color? = nil,
                              disabledIconColor: Color? = nil, disabledTextColor: Color? = nil) -> NavigationBarItemColors {
        let c = LocalMaterialColorScheme.current
        typealias T = NavigationBarTokens
        return NavigationBarItemColors(selectedIconColor: selectedIconColor ?? T.itemActiveIconColor(c), selectedTextColor: selectedTextColor ?? T.itemActiveLabelTextColor(c),
            selectedIndicatorColor: indicatorColor ?? T.itemActiveIndicatorColor(c), unselectedIconColor: unselectedIconColor ?? T.itemInactiveIconColor(c),
            unselectedTextColor: unselectedTextColor ?? T.itemInactiveLabelTextColor(c), disabledIconColor: disabledIconColor ?? T.itemInactiveIconColor(c).copy(alpha: 0.38),
            disabledTextColor: disabledTextColor ?? T.itemInactiveLabelTextColor(c).copy(alpha: 0.38))
    }
}
#endif
