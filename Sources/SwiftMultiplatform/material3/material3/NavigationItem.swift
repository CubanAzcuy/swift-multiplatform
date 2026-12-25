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
// Modified for SwiftMultiplatform: translated to Swift. Not here yet: focus rings. indicatorPadding takes DynamicPaddingValues only.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Where the icon of a navigation item sits: over the label or before it.
public enum NavigationItemIconPosition: Hashable { case top, start }

public struct NavigationItemColors: Equatable {
    public var selectedIconColor, selectedTextColorTopIconPosition, selectedTextColorStartIconPosition, selectedIndicatorColor: Color
    public var unselectedIconColor, unselectedTextColor, disabledIconColor, disabledTextColor: Color
    public init(selectedIconColor: Color, selectedTextColorTopIconPosition: Color, selectedTextColorStartIconPosition: Color, selectedIndicatorColor: Color,
                unselectedIconColor: Color, unselectedTextColor: Color, disabledIconColor: Color, disabledTextColor: Color) {
        self.selectedIconColor = selectedIconColor; self.selectedTextColorTopIconPosition = selectedTextColorTopIconPosition
        self.selectedTextColorStartIconPosition = selectedTextColorStartIconPosition; self.selectedIndicatorColor = selectedIndicatorColor
        self.unselectedIconColor = unselectedIconColor; self.unselectedTextColor = unselectedTextColor
        self.disabledIconColor = disabledIconColor; self.disabledTextColor = disabledTextColor
    }
    public func copy(selectedIconColor: Color? = nil, selectedTextColorTopIconPosition: Color? = nil, selectedTextColorStartIconPosition: Color? = nil, selectedIndicatorColor: Color? = nil, unselectedIconColor: Color? = nil, unselectedTextColor: Color? = nil, disabledIconColor: Color? = nil, disabledTextColor: Color? = nil) -> NavigationItemColors {
        var c = self
        if let selectedIconColor { c.selectedIconColor = selectedIconColor }
        if let selectedTextColorTopIconPosition { c.selectedTextColorTopIconPosition = selectedTextColorTopIconPosition }
        if let selectedTextColorStartIconPosition { c.selectedTextColorStartIconPosition = selectedTextColorStartIconPosition }
        if let selectedIndicatorColor { c.selectedIndicatorColor = selectedIndicatorColor }
        if let unselectedIconColor { c.unselectedIconColor = unselectedIconColor }
        if let unselectedTextColor { c.unselectedTextColor = unselectedTextColor }
        if let disabledIconColor { c.disabledIconColor = disabledIconColor }
        if let disabledTextColor { c.disabledTextColor = disabledTextColor }
        return c
    }
    public func iconColor(selected: Bool, enabled: Bool) -> Color { !enabled ? disabledIconColor : selected ? selectedIconColor : unselectedIconColor }
    public func textColor(selected: Bool, enabled: Bool, isIconPositionTop: Bool = true) -> Color {
        !enabled ? disabledTextColor : !selected ? unselectedTextColor : isIconPositionTop ? selectedTextColorTopIconPosition : selectedTextColorStartIconPosition
    }
}

/// The indicator's padding on the way from collapsed to expanded. The item's layout moves `progress` along.
public final class DynamicPaddingValues {
    let collapsed, expanded: EdgeInsets
    var progress: CGFloat { didSet { progress = min(max(progress, 0), 1) } }
    public init(_ collapsed: EdgeInsets, _ expanded: EdgeInsets, isExpanded: Bool) { self.collapsed = collapsed; self.expanded = expanded; progress = isExpanded ? 1 : 0 }
    private func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * progress }
    /// Left is the start side.
    var values: EdgeInsets { EdgeInsets(left: mix(collapsed.left, expanded.left), top: mix(collapsed.top, expanded.top), right: mix(collapsed.right, expanded.right), bottom: mix(collapsed.bottom, expanded.bottom)) }
}

private let IndicatorVerticalOffset: CGFloat = 12

private func minimumSize() -> CGFloat? { let m = LocalMinimumInteractiveComponentSize.current; return m.isFinite && m > 0 ? m : nil }

/// The item of the short navigation bar.
func NavigationItem(selected: Bool, onClick: @escaping () -> Void, icon: @escaping () -> Void, labelTextStyle: TextStyle, indicatorShape: Shape, indicatorWidth: CGFloat,
                    indicatorHorizontalPadding: CGFloat, indicatorVerticalPadding: CGFloat, indicatorToLabelVerticalPadding: CGFloat, startIconToLabelHorizontalPadding: CGFloat,
                    topIconItemVerticalPadding: CGFloat, colors: NavigationItemColors, modifier: Modifier, enabled: Bool, label: (() -> Void)?, iconPosition: NavigationItemIconPosition,
                    interactionSource: MutableInteractionSource?, file: StaticString, line: UInt, column: UInt) {
    let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = interactionSource ?? own
    let width = remember(file: file, line: line, column: column &+ 1) { Ref(CGFloat(0)) }
    let bounds = remember(file: file, line: line, column: column &+ 2) { BadgeBounds() }
    let isTop = iconPosition == .top, minimum = minimumSize()
    let iconColor = colors.iconColor(selected: selected, enabled: enabled), textColor = colors.textColor(selected: selected, enabled: enabled, isIconPositionTop: isTop)
    Box(modifier.selectable(selected: selected, interactionSource: source, indication: nil, enabled: enabled, role: .tab, file: file, line: line, column: column, onClick: onClick)
            .defaultMinSize(minWidth: minimum, minHeight: minimum).onSizeChanged(file: file, line: line, column: column) { width.value = $0.width },
        contentAlignment: .center, propagateMinConstraints: true, file: file, line: line, column: column) {
        let progress = animateFloatState(selected ? 1 : 0, animationSpec: MotionSchemeKeyTokens.defaultSpatial)
        // The ripple is the size of the indicator, so the press moves into it.
        var ripples: MutableInteractionSource = source
        if isTop { ripples = rememberMappedInteractionSource(source) { CGPoint(x: (width.value - indicatorWidth) / 2, y: IndicatorVerticalOffset) } }
        let ripplesSource = ripples, ink = ripple(focusRingShape: indicatorShape), indicatorProgress: () -> CGFloat = { max(CGFloat(progress.value), 0) }
        let policy: MeasurePolicy = label == nil || isTop
            ? TopIconOrIconOnlyMeasurePolicy(bounds: bounds, hasLabel: label != nil, indicatorAnimationProgress: indicatorProgress, indicatorHorizontalPadding: indicatorHorizontalPadding,
                                             indicatorVerticalPadding: indicatorVerticalPadding, indicatorToLabelVerticalPadding: indicatorToLabelVerticalPadding,
                                             topIconItemVerticalPadding: topIconItemVerticalPadding, itemHorizontalPadding: 0)
            : StartIconMeasurePolicy(bounds: bounds, indicatorAnimationProgress: indicatorProgress, indicatorHorizontalPadding: indicatorHorizontalPadding,
                                     indicatorVerticalPadding: indicatorVerticalPadding, startIconToLabelHorizontalPadding: startIconToLabelHorizontalPadding)
        Layout(measurePolicy: policy) {
            IndicatorRipple(ripplesSource, indicatorShape, ink)
            Indicator(colors.selectedIndicatorColor, indicatorShape, indicatorProgress)
            Box(Modifier.empty.layoutId("icon")) { CompositionLocalProvider(LocalContentColor.provides(iconColor), LocalBadgeBounds.provides(bounds), content: icon) }
            if let label { Box(Modifier.empty.layoutId("label")) { ProvideContentColorTextStyle(textColor, labelTextStyle, content: label) } }
        }
    }
}

/// An item that moves its parts when `iconPosition` changes, as in the wide navigation rail.
func AnimatedNavigationItem(selected: Bool, onClick: @escaping () -> Void, icon: @escaping () -> Void, indicatorShape: Shape, topIconIndicatorWidth: CGFloat,
                            topIconLabelTextStyle: TextStyle, startIconLabelTextStyle: TextStyle, indicatorPadding: DynamicPaddingValues, topIconIndicatorToLabelVerticalPadding: CGFloat,
                            noLabelIndicatorPadding: CGFloat, startIconToLabelHorizontalPadding: CGFloat, itemHorizontalPadding: CGFloat, colors: NavigationItemColors,
                            modifier: Modifier, enabled: Bool, label: (() -> Void)?, iconPosition: NavigationItemIconPosition, interactionSource: MutableInteractionSource?,
                            file: StaticString, line: UInt, column: UInt) {
    let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = interactionSource ?? own
    let width = remember(file: file, line: line, column: column &+ 1) { Ref(CGFloat(0)) }
    let bounds = remember(file: file, line: line, column: column &+ 2) { BadgeBounds() }
    let isTop = iconPosition == .top, minimum = minimumSize()
    let iconColor = colors.iconColor(selected: selected, enabled: enabled)
    Box(modifier.selectable(selected: selected, interactionSource: source, indication: nil, enabled: enabled, role: .tab, file: file, line: line, column: column, onClick: onClick)
            .defaultMinSize(minWidth: minimum, minHeight: minimum).onSizeChanged(file: file, line: line, column: column) { width.value = $0.width },
        contentAlignment: .center, propagateMinConstraints: true, file: file, line: line, column: column) {
        let progress = animateFloatState(selected ? 1 : 0, animationSpec: MotionSchemeKeyTokens.defaultSpatial)
        let position = animateFloatState(isTop ? 0 : 1, animationSpec: MotionSchemeKeyTokens.defaultSpatial)
        // As the original, the label's style looks at the position the item was first shown with.
        let firstTop = remember { Ref(isTop) }
        let usesTopStyle = remember { derivedStateOf { firstTop.value && position.value < 0.5 } }
        var ripples: MutableInteractionSource = source
        if isTop { ripples = rememberMappedInteractionSource(source) { CGPoint(x: (width.value - topIconIndicatorWidth) / 2, y: IndicatorVerticalOffset) } }
        let ripplesSource = ripples, ink = ripple(focusRingShape: indicatorShape), indicatorProgress: () -> CGFloat = { max(CGFloat(progress.value), 0) }
        let positionProgress: () -> CGFloat = { max(CGFloat(position.value), 0) }
        let policy: MeasurePolicy = label != nil
            ? AnimatedMeasurePolicy(bounds: bounds, iconPosition: iconPosition, iconPositionProgress: positionProgress, indicatorAnimationProgress: indicatorProgress, indicatorPadding: indicatorPadding,
                                    topIconIndicatorToLabelVerticalPadding: topIconIndicatorToLabelVerticalPadding, startIconToLabelHorizontalPadding: startIconToLabelHorizontalPadding,
                                    itemHorizontalPadding: itemHorizontalPadding)
            : TopIconOrIconOnlyMeasurePolicy(bounds: bounds, hasLabel: false, indicatorAnimationProgress: indicatorProgress, indicatorHorizontalPadding: noLabelIndicatorPadding,
                                             indicatorVerticalPadding: noLabelIndicatorPadding, indicatorToLabelVerticalPadding: 0, topIconItemVerticalPadding: 0,
                                             itemHorizontalPadding: itemHorizontalPadding)
        Layout(measurePolicy: policy) {
            IndicatorRipple(ripplesSource, indicatorShape, ink)
            Indicator(colors.selectedIndicatorColor, indicatorShape, indicatorProgress)
            Box(Modifier.empty.layoutId("icon")) { CompositionLocalProvider(LocalContentColor.provides(iconColor), LocalBadgeBounds.provides(bounds), content: icon) }
            if let label {
                Box(Modifier.empty.layoutId("label")) {
                    let color = animateColorAsState(colors.textColor(selected: selected, enabled: enabled, isIconPositionTop: isTop), animationSpec: MotionSchemeKeyTokens.defaultEffects)
                    ProvideContentColorTextStyle(color, usesTopStyle.value ? topIconLabelTextStyle : startIconLabelTextStyle, content: label)
                }
            }
        }
    }
}

private func IndicatorRipple(_ source: InteractionSource, _ shape: Shape, _ ink: any Indication) {
    Box(Modifier.empty.layoutId("indicatorRipple").clip(shape).indication(source, ink))
}

private func Indicator(_ color: Color, _ shape: Shape, _ progress: @escaping () -> CGFloat) {
    Box(Modifier.empty.layoutId("indicator").graphicsLayer { $0.compositingStrategy = .modulateAlpha; $0.alpha = min(progress(), 1) }.background(color, shape: shape))
}

private func px(_ v: CGFloat) -> CGFloat { PixelGrid.round(v) }
private func half(_ v: CGFloat) -> CGFloat { PixelGrid.halved(v) }
private func part(_ parts: [Measurable], _ id: String) -> Measurable { parts.first { $0.layoutId == AnyHashable(id) }! }
private func lerp(_ a: CGFloat, _ b: CGFloat, _ f: CGFloat) -> CGFloat { a + px((b - a) * f) }

private struct TopIconOrIconOnlyMeasurePolicy: MeasurePolicy {
    let bounds: BadgeBounds
    let hasLabel: Bool, indicatorAnimationProgress: () -> CGFloat
    let indicatorHorizontalPadding, indicatorVerticalPadding, indicatorToLabelVerticalPadding, topIconItemVerticalPadding, itemHorizontalPadding: CGFloat

    func measure(_ scope: MeasureScope, _ parts: [Measurable], _ c: Constraints) -> MeasureResult {
        let progress = indicatorAnimationProgress(), loose = c.loosened
        let icon = part(parts, "icon").measure(loose.offset(horizontal: -px(indicatorHorizontalPadding * 2), vertical: -px(indicatorVerticalPadding * 2)))
        let full = icon.width + px(indicatorHorizontalPadding * 2), high = icon.height + px(indicatorVerticalPadding * 2)
        let ripple = part(parts, "indicatorRipple").measure(loose.constrain(Constraints.fixed(width: full, height: high)))
        let indicator = part(parts, "indicator").measure(loose.constrain(Constraints.fixed(width: px(full * progress), height: high)))
        guard hasLabel else {
            let width = c.constrainWidth(ripple.width + px(itemHorizontalPadding * 2)), height = c.constrainHeight(ripple.height)
            return layout(width, height) { s in
                bounds.node = s.parent
                indicator.placeRelative(x: half(width - indicator.width), y: half(height - indicator.height))
                icon.placeRelative(x: half(width - icon.width), y: half(height - icon.height))
                ripple.placeRelative(x: half(width - ripple.width), y: half(height - ripple.height))
            }
        }
        let label = part(parts, "label").measure(loose.offset(vertical: -(indicator.height + px(indicatorToLabelVerticalPadding))))
        let width = c.constrainWidth(max(label.width, ripple.width))
        let content = ripple.height + indicatorToLabelVerticalPadding + label.height
        let height = c.constrainHeight(px(content + topIconItemVerticalPadding * 2))
        let iconY = px(topIconItemVerticalPadding + indicatorVerticalPadding), indicatorY = iconY - px(indicatorVerticalPadding)
        let labelY = iconY + icon.height + px(indicatorVerticalPadding + indicatorToLabelVerticalPadding)
        return layout(width, height) { s in
            bounds.node = s.parent
            indicator.placeRelative(x: half(width - indicator.width), y: indicatorY)
            label.placeRelative(x: half(width - label.width), y: labelY)
            icon.placeRelative(x: half(width - icon.width), y: iconY)
            ripple.placeRelative(x: half(width - ripple.width), y: indicatorY)
        }
    }

    func maxIntrinsicHeight(_ parts: [Measurable], _ width: CGFloat) -> CGFloat? {
        let label = parts.first { $0.layoutId == AnyHashable("label") }?.maxIntrinsicHeight(width) ?? 0
        return part(parts, "icon").maxIntrinsicHeight(width) + label + px(topIconItemVerticalPadding * 2 + indicatorVerticalPadding * 2 + indicatorToLabelVerticalPadding)
    }
}

private struct StartIconMeasurePolicy: MeasurePolicy {
    let bounds: BadgeBounds
    let indicatorAnimationProgress: () -> CGFloat
    let indicatorHorizontalPadding, indicatorVerticalPadding, startIconToLabelHorizontalPadding: CGFloat

    func measure(_ scope: MeasureScope, _ parts: [Measurable], _ c: Constraints) -> MeasureResult {
        let progress = indicatorAnimationProgress(), loose = c.loosened, space = px(startIconToLabelHorizontalPadding)
        let icon = part(parts, "icon").measure(loose)
        let label = part(parts, "label").measure(loose.offset(horizontal: -(icon.width + space)))
        let full = icon.width + label.width + px(startIconToLabelHorizontalPadding + indicatorHorizontalPadding * 2)
        let high = max(icon.height, label.height) + px(indicatorVerticalPadding * 2)
        let ripple = part(parts, "indicatorRipple").measure(loose.constrain(Constraints.fixed(width: full, height: high)))
        let indicator = part(parts, "indicator").measure(loose.constrain(Constraints.fixed(width: px(full * progress), height: high)))
        let width = c.constrainWidth(ripple.width), height = c.constrainHeight(ripple.height)
        let iconX = half(width - (icon.width + space + label.width))
        return layout(width, height) { s in
            bounds.node = s.parent
            indicator.placeRelative(x: half(width - indicator.width), y: half(height - indicator.height))
            label.placeRelative(x: iconX + icon.width + space, y: half(height - label.height))
            icon.placeRelative(x: iconX, y: half(height - icon.height))
            ripple.placeRelative(x: half(width - ripple.width), y: half(height - ripple.height))
        }
    }

    func maxIntrinsicWidth(_ parts: [Measurable], _ height: CGFloat) -> CGFloat? {
        part(parts, "icon").maxIntrinsicWidth(height) + part(parts, "label").maxIntrinsicWidth(height) + px(indicatorHorizontalPadding * 2 + startIconToLabelHorizontalPadding)
    }

    func maxIntrinsicHeight(_ parts: [Measurable], _ width: CGFloat) -> CGFloat? {
        max(part(parts, "icon").maxIntrinsicHeight(width), part(parts, "label").maxIntrinsicHeight(width)) + px(indicatorVerticalPadding * 2)
    }
}

private struct AnimatedMeasurePolicy: MeasurePolicy {
    let bounds: BadgeBounds
    let iconPosition: NavigationItemIconPosition
    let iconPositionProgress, indicatorAnimationProgress: () -> CGFloat
    let indicatorPadding: DynamicPaddingValues
    let topIconIndicatorToLabelVerticalPadding, startIconToLabelHorizontalPadding, itemHorizontalPadding: CGFloat

    func measure(_ scope: MeasureScope, _ parts: [Measurable], _ c: Constraints) -> MeasureResult {
        let progress = indicatorAnimationProgress(), position = iconPositionProgress(), loose = c.loosened
        let icon = part(parts, "icon").measure(loose), label = part(parts, "label").measure(loose)
        indicatorPadding.progress = position
        let pad = indicatorPadding.values, padH = pad.left + pad.right, padV = pad.top + pad.bottom
        let space = px(startIconToLabelHorizontalPadding), side = px(itemHorizontalPadding)
        let startWidth = icon.width + label.width + space, startHeight = max(icon.height, label.height)
        let fullWidth = lerp(icon.width, startWidth, position) + px(padH)
        let high = lerp(icon.height, startHeight, position) + px(padV)
        let ripple = part(parts, "indicatorRipple").measure(loose.constrain(Constraints.fixed(width: fullWidth, height: high)))
        let indicator = part(parts, "indicator").measure(loose.constrain(Constraints.fixed(width: px(fullWidth * progress), height: high)))

        let widthTop = loose.constrainWidth(max(label.width, icon.width + px(itemHorizontalPadding * 2) + px(padH)))
        let widthStart = loose.constrainWidth(ripple.width + side)
        let width = widthTop + (widthStart - widthTop) * position
        let heightTop = loose.constrainHeight(px(ripple.height + topIconIndicatorToLabelVerticalPadding + label.height))
        let height = lerp(heightTop, loose.constrainHeight(ripple.height), position)

        let rippleX = lerp(side, px((side + width - ripple.width) / 2), position)
        let iconX = side + px(pad.left), iconTop = px(pad.top)
        let iconY = lerp(0, half(height - icon.height) - iconTop, position) + iconTop
        let labelXTop = half(icon.width + px(padH + itemHorizontalPadding * 2) - label.width)
        let labelYTop = iconY + icon.height + px(pad.bottom + topIconIndicatorToLabelVerticalPadding)
        let offset = iconPosition == .top && position > 0 ? 0 : side * (1 - position)
        let labelXStart = iconX + icon.width + space - offset
        let x = position < 0.5 ? labelXTop : labelXStart * position, y = position < 0.5 ? labelYTop : half(height - label.height)
        let labelX = (x * PixelGrid.scale).rounded(.towardZero) / PixelGrid.scale
        return layout(px(width), height) { s in
            bounds.node = s.parent
            indicator.placeRelativeWithLayer(x: side, y: 0) { _ in }
            icon.placeRelativeWithLayer(x: iconX, y: iconY) { _ in }
            label.placeRelativeWithLayer(x: labelX, y: y) { $0.alpha = min(4 * (position - 0.5) * (position - 0.5), 1) }
            ripple.placeRelativeWithLayer(x: rippleX, y: 0) { _ in }
        }
    }

    func maxIntrinsicWidth(_ parts: [Measurable], _ height: CGFloat) -> CGFloat? {
        let icon = part(parts, "icon").maxIntrinsicWidth(height), label = part(parts, "label").maxIntrinsicWidth(height)
        let pad = indicatorPadding.values, padH = px(pad.left + pad.right)
        if iconPosition == .top { return max(label, icon + padH + px(itemHorizontalPadding * 2)) }
        return icon + label + padH + px(startIconToLabelHorizontalPadding + itemHorizontalPadding)
    }
}
#endif
