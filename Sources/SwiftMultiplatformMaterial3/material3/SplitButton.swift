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
// Modified for SwiftMultiplatform: translated to Swift. One function draws both halves in all four styles.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// Two buttons that belong together: one acts, a small one next to it shows more.
public func SplitButtonLayout(leadingButton: @escaping () -> Void, trailingButton: @escaping () -> Void, modifier: Modifier = .empty, spacing: CGFloat = SplitButtonDefaults.Spacing,
                              file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameClosure(f: leadingButton), SameClosure(f: trailingButton), modifier, spacing]) {
        Layout(modifier.minimumInteractiveComponentSize(file: file, line: line, column: column), file: file, line: line, column: column, content: {
            CompositionLocalProvider(LocalMinimumInteractiveComponentSize.provides(0)) {
                Box(contentAlignment: .center, propagateMinConstraints: true, content: leadingButton)
                Box(contentAlignment: .center, propagateMinConstraints: true, content: trailingButton)
            }
        }) { (scope: MeasureScope, m: [Measurable], c: Constraints) in
            let gap = PixelGrid.dimension(spacing), wanted = m[1].maxIntrinsicWidth(c.maxH), left = max(0, c.maxW - wanted - gap)
            let h = min(max(m[0].maxIntrinsicHeight(left), m[1].maxIntrinsicHeight(wanted), c.minH), c.maxH)
            let trailing = m[1].measure(Constraints(minW: 0, maxW: c.maxW, minH: h, maxH: h))
            let leading = m[0].measure(Constraints(minW: 0, maxW: max(0, c.maxW - trailing.width - gap), minH: h, maxH: h))
            let width = min(max(leading.width + trailing.width + gap, c.minW), c.maxW), height = min(max(leading.height, trailing.height, c.minH), c.maxH)
            return scope.layout(width, height) { _ in
                leading.placeRelative(x: 0, y: PixelGrid.halved(height - leading.height))
                trailing.placeRelative(x: leading.width + gap, y: PixelGrid.halved(height - trailing.height))
            }
        }
    }
}

public enum SplitButtonDefaults {
    public static let LeadingIconSize = ButtonSmallTokens.iconSize, TrailingIconSize = SplitButtonSmallTokens.trailingIconSize, Spacing = SplitButtonSmallTokens.betweenSpace
    public static let ExtraSmallContainerHeight = SplitButtonXSmallTokens.containerHeight, SmallContainerHeight = SplitButtonSmallTokens.containerHeight
    public static let MediumContainerHeight = SplitButtonMediumTokens.containerHeight, LargeContainerHeight = SplitButtonLargeTokens.containerHeight
    public static let ExtraLargeContainerHeight = SplitButtonXLargeTokens.containerHeight

    /// The corners where the halves meet, for a button this high; the outer ones are fully round.
    public static func leadingButtonShapesFor(_ height: CGFloat) -> SplitButtonShapes {
        let r = inner(height)
        return SplitButtonShapes(shape: leading(r.0), pressedShape: leading(r.1), checkedShape: nil)
    }
    public static func trailingButtonShapesFor(_ height: CGFloat) -> SplitButtonShapes {
        let r = inner(height)
        return SplitButtonShapes(shape: trailing(r.0), pressedShape: trailing(r.1), checkedShape: .circle)
    }
    /// The outer corners: fully round.
    public static let OuterCornerSize: CGFloat = 10000
    private static let full = OuterCornerSize
    private static func leading(_ inner: CGFloat) -> Shape { .rounded(topStart: full, topEnd: inner, bottomEnd: inner, bottomStart: full) }
    private static func trailing(_ inner: CGFloat) -> Shape { .rounded(topStart: inner, topEnd: full, bottomEnd: full, bottomStart: inner) }
    private static func inner(_ height: CGFloat) -> (CGFloat, CGFloat) {
        typealias B = ButtonDefaults
        if height <= (B.ExtraSmallContainerHeight + B.MinHeight) / 2 { return (SplitButtonXSmallTokens.innerCornerCornerSize, SplitButtonXSmallTokens.innerPressedCornerCornerSize) }
        if height <= (B.MinHeight + B.MediumContainerHeight) / 2 { return (SplitButtonSmallTokens.innerCornerCornerSize, SplitButtonSmallTokens.innerPressedCornerCornerSize) }
        if height <= (B.MediumContainerHeight + B.LargeContainerHeight) / 2 { return (SplitButtonMediumTokens.innerCornerCornerSize, SplitButtonMediumTokens.innerPressedCornerCornerSize) }
        if height <= (B.LargeContainerHeight + B.ExtraLargeContainerHeight) / 2 { return (SplitButtonLargeTokens.innerCornerCornerSize, SplitButtonLargeTokens.innerPressedCornerCornerSize) }
        return (SplitButtonXLargeTokens.innerCornerCornerSize, SplitButtonXLargeTokens.innerPressedCornerCornerSize)
    }
    private static func sized<T>(_ height: CGFloat, _ xs: T, _ s: T, _ m: T, _ l: T, _ xl: T) -> T {
        height < SmallContainerHeight ? xs : height < MediumContainerHeight ? s : height < LargeContainerHeight ? m : height < ExtraLargeContainerHeight ? l : xl
    }
    public static let ExtraSmallInnerCornerSize = SplitButtonXSmallTokens.innerCornerCornerSize, ExtraSmallInnerCornerSizePressed = SplitButtonXSmallTokens.innerPressedCornerCornerSize
    public static let ExtraSmallLeadingButtonContentPadding = EdgeInsets(left: SplitButtonXSmallTokens.leadingButtonLeadingSpace, right: SplitButtonXSmallTokens.leadingButtonTrailingSpace)
    public static let ExtraSmallTrailingButtonContentPadding = EdgeInsets(left: SplitButtonXSmallTokens.trailingButtonLeadingSpace, right: SplitButtonXSmallTokens.trailingButtonTrailingSpace)
    public static let ExtraSmallTrailingButtonIconSize = SplitButtonXSmallTokens.trailingIconSize
    public static let SmallInnerCornerSize = SplitButtonSmallTokens.innerCornerCornerSize, SmallInnerCornerSizePressed = SplitButtonSmallTokens.innerPressedCornerCornerSize
    public static let SmallLeadingButtonContentPadding = EdgeInsets(left: SplitButtonSmallTokens.leadingButtonLeadingSpace, right: SplitButtonSmallTokens.leadingButtonTrailingSpace)
    public static let SmallTrailingButtonContentPadding = EdgeInsets(left: SplitButtonSmallTokens.trailingButtonLeadingSpace, right: SplitButtonSmallTokens.trailingButtonTrailingSpace)
    public static let SmallTrailingButtonIconSize = SplitButtonSmallTokens.trailingIconSize
    public static let MediumInnerCornerSize = SplitButtonMediumTokens.innerCornerCornerSize, MediumInnerCornerSizePressed = SplitButtonMediumTokens.innerPressedCornerCornerSize
    public static let MediumLeadingButtonContentPadding = EdgeInsets(left: SplitButtonMediumTokens.leadingButtonLeadingSpace, right: SplitButtonMediumTokens.leadingButtonTrailingSpace)
    public static let MediumTrailingButtonContentPadding = EdgeInsets(left: SplitButtonMediumTokens.trailingButtonLeadingSpace, right: SplitButtonMediumTokens.trailingButtonTrailingSpace)
    public static let MediumTrailingButtonIconSize = SplitButtonMediumTokens.trailingIconSize
    public static let LargeInnerCornerSize = SplitButtonLargeTokens.innerCornerCornerSize, LargeInnerCornerSizePressed = SplitButtonLargeTokens.innerPressedCornerCornerSize
    public static let LargeLeadingButtonContentPadding = EdgeInsets(left: SplitButtonLargeTokens.leadingButtonLeadingSpace, right: SplitButtonLargeTokens.leadingButtonTrailingSpace)
    public static let LargeTrailingButtonContentPadding = EdgeInsets(left: SplitButtonLargeTokens.trailingButtonLeadingSpace, right: SplitButtonLargeTokens.trailingButtonTrailingSpace)
    public static let LargeTrailingButtonIconSize = SplitButtonLargeTokens.trailingIconSize
    public static let ExtraLargeInnerCornerSize = SplitButtonXLargeTokens.innerCornerCornerSize, ExtraLargeInnerCornerSizePressed = SplitButtonXLargeTokens.innerPressedCornerCornerSize
    public static let ExtraLargeLeadingButtonContentPadding = EdgeInsets(left: SplitButtonXLargeTokens.leadingButtonLeadingSpace, right: SplitButtonXLargeTokens.leadingButtonTrailingSpace)
    public static let ExtraLargeTrailingButtonContentPadding = EdgeInsets(left: SplitButtonXLargeTokens.trailingButtonLeadingSpace, right: SplitButtonXLargeTokens.trailingButtonTrailingSpace)
    public static let ExtraLargeTrailingButtonIconSize = SplitButtonXLargeTokens.trailingIconSize
    public static func leadingButtonContentPaddingFor(_ height: CGFloat) -> EdgeInsets {
        func p(_ a: CGFloat, _ b: CGFloat) -> EdgeInsets { EdgeInsets(left: a, right: b) }
        return sized(height, p(SplitButtonXSmallTokens.leadingButtonLeadingSpace, SplitButtonXSmallTokens.leadingButtonTrailingSpace), p(SplitButtonSmallTokens.leadingButtonLeadingSpace, SplitButtonSmallTokens.leadingButtonTrailingSpace),
                     p(SplitButtonMediumTokens.leadingButtonLeadingSpace, SplitButtonMediumTokens.leadingButtonTrailingSpace), p(SplitButtonLargeTokens.leadingButtonLeadingSpace, SplitButtonLargeTokens.leadingButtonTrailingSpace),
                     p(SplitButtonXLargeTokens.leadingButtonLeadingSpace, SplitButtonXLargeTokens.leadingButtonTrailingSpace))
    }
    public static func trailingButtonContentPaddingFor(_ height: CGFloat) -> EdgeInsets {
        func p(_ a: CGFloat, _ b: CGFloat) -> EdgeInsets { EdgeInsets(left: a, right: b) }
        return sized(height, p(SplitButtonXSmallTokens.trailingButtonLeadingSpace, SplitButtonXSmallTokens.trailingButtonTrailingSpace), p(SplitButtonSmallTokens.trailingButtonLeadingSpace, SplitButtonSmallTokens.trailingButtonTrailingSpace),
                     p(SplitButtonMediumTokens.trailingButtonLeadingSpace, SplitButtonMediumTokens.trailingButtonTrailingSpace), p(SplitButtonLargeTokens.trailingButtonLeadingSpace, SplitButtonLargeTokens.trailingButtonTrailingSpace),
                     p(SplitButtonXLargeTokens.trailingButtonLeadingSpace, SplitButtonXLargeTokens.trailingButtonTrailingSpace))
    }
    public static func leadingButtonIconSizeFor(_ height: CGFloat) -> CGFloat { ButtonDefaults.iconSizeFor(height) }
    public static func trailingButtonIconSizeFor(_ height: CGFloat) -> CGFloat {
        sized(height, SplitButtonXSmallTokens.trailingIconSize, SplitButtonSmallTokens.trailingIconSize, SplitButtonMediumTokens.trailingIconSize, SplitButtonLargeTokens.trailingIconSize, SplitButtonXLargeTokens.trailingIconSize)
    }

    /// Filled: the button that acts.
    public static func LeadingButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shapes: SplitButtonShapes? = nil, colors: ButtonColors? = nil, elevation: ComponentElevation? = ButtonDefaults.buttonElevation(), border: BorderStroke? = nil,
        contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
        restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, enabled, shapes as Any, colors as Any, elevation as Any, border as Any, contentPadding as Any, interactionSource as Any, SameClosure(f: content)]) {
            half(modifier, enabled, shapes ?? leadingButtonShapesFor(SmallContainerHeight), false, colors ?? ButtonDefaults.buttonColors(), elevation, border, contentPadding ?? leadingButtonContentPaddingFor(SmallContainerHeight), interactionSource, .click(onClick), file, line, column, content)
        }
    }
    /// Filled: the button that opens the rest, round while `checked`.
    public static func TrailingButton(checked: Bool, onCheckedChange: @escaping (Bool) -> Void, modifier: Modifier = .empty, enabled: Bool = true, shapes: SplitButtonShapes? = nil, colors: ButtonColors? = nil, elevation: ComponentElevation? = ButtonDefaults.buttonElevation(), border: BorderStroke? = nil,
        contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
        restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), modifier, enabled, shapes as Any, colors as Any, elevation as Any, border as Any, contentPadding as Any, interactionSource as Any, SameClosure(f: content)]) {
            half(modifier, enabled, shapes ?? trailingButtonShapesFor(SmallContainerHeight), checked, colors ?? ButtonDefaults.buttonColors(), elevation, border, contentPadding ?? trailingButtonContentPaddingFor(SmallContainerHeight), interactionSource, .toggle(onCheckedChange), file, line, column, content)
        }
    }
    /// Tonal: the button that acts.
    public static func TonalLeadingButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shapes: SplitButtonShapes? = nil, colors: ButtonColors? = nil, elevation: ComponentElevation? = ButtonDefaults.filledTonalButtonElevation(), border: BorderStroke? = nil,
        contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
        restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, enabled, shapes as Any, colors as Any, elevation as Any, border as Any, contentPadding as Any, interactionSource as Any, SameClosure(f: content)]) {
            half(modifier, enabled, shapes ?? leadingButtonShapesFor(SmallContainerHeight), false, colors ?? ButtonDefaults.filledTonalButtonColors(), elevation, border, contentPadding ?? leadingButtonContentPaddingFor(SmallContainerHeight), interactionSource, .click(onClick), file, line, column, content)
        }
    }
    /// Tonal: the button that opens the rest, round while `checked`.
    public static func TonalTrailingButton(checked: Bool, onCheckedChange: @escaping (Bool) -> Void, modifier: Modifier = .empty, enabled: Bool = true, shapes: SplitButtonShapes? = nil, colors: ButtonColors? = nil, elevation: ComponentElevation? = ButtonDefaults.filledTonalButtonElevation(), border: BorderStroke? = nil,
        contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
        restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), modifier, enabled, shapes as Any, colors as Any, elevation as Any, border as Any, contentPadding as Any, interactionSource as Any, SameClosure(f: content)]) {
            half(modifier, enabled, shapes ?? trailingButtonShapesFor(SmallContainerHeight), checked, colors ?? ButtonDefaults.filledTonalButtonColors(), elevation, border, contentPadding ?? trailingButtonContentPaddingFor(SmallContainerHeight), interactionSource, .toggle(onCheckedChange), file, line, column, content)
        }
    }
    /// Outlined: the button that acts.
    public static func OutlinedLeadingButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shapes: SplitButtonShapes? = nil, colors: ButtonColors? = nil, elevation: ComponentElevation? = nil, border: BorderStroke? = .unspecified,
        contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
        restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, enabled, shapes as Any, colors as Any, elevation as Any, border as Any, contentPadding as Any, interactionSource as Any, SameClosure(f: content)]) {
            half(modifier, enabled, shapes ?? leadingButtonShapesFor(SmallContainerHeight), false, colors ?? ButtonDefaults.outlinedButtonColors(), elevation, border.orDefault(ButtonDefaults.outlinedButtonBorder(enabled: enabled)), contentPadding ?? leadingButtonContentPaddingFor(SmallContainerHeight), interactionSource, .click(onClick), file, line, column, content)
        }
    }
    /// Outlined: the button that opens the rest, round while `checked`.
    public static func OutlinedTrailingButton(checked: Bool, onCheckedChange: @escaping (Bool) -> Void, modifier: Modifier = .empty, enabled: Bool = true, shapes: SplitButtonShapes? = nil, colors: ButtonColors? = nil, elevation: ComponentElevation? = nil, border: BorderStroke? = .unspecified,
        contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
        restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), modifier, enabled, shapes as Any, colors as Any, elevation as Any, border as Any, contentPadding as Any, interactionSource as Any, SameClosure(f: content)]) {
            half(modifier, enabled, shapes ?? trailingButtonShapesFor(SmallContainerHeight), checked, colors ?? ButtonDefaults.outlinedButtonColors(), elevation, border.orDefault(ButtonDefaults.outlinedButtonBorder(enabled: enabled)), contentPadding ?? trailingButtonContentPaddingFor(SmallContainerHeight), interactionSource, .toggle(onCheckedChange), file, line, column, content)
        }
    }
    /// Raised: the button that acts.
    public static func ElevatedLeadingButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shapes: SplitButtonShapes? = nil, colors: ButtonColors? = nil, elevation: ComponentElevation? = ButtonDefaults.elevatedButtonElevation(), border: BorderStroke? = nil,
        contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
        restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, enabled, shapes as Any, colors as Any, elevation as Any, border as Any, contentPadding as Any, interactionSource as Any, SameClosure(f: content)]) {
            half(modifier, enabled, shapes ?? leadingButtonShapesFor(SmallContainerHeight), false, colors ?? ButtonDefaults.elevatedButtonColors(), elevation, border, contentPadding ?? leadingButtonContentPaddingFor(SmallContainerHeight), interactionSource, .click(onClick), file, line, column, content)
        }
    }
    /// Raised: the button that opens the rest, round while `checked`.
    public static func ElevatedTrailingButton(checked: Bool, onCheckedChange: @escaping (Bool) -> Void, modifier: Modifier = .empty, enabled: Bool = true, shapes: SplitButtonShapes? = nil, colors: ButtonColors? = nil, elevation: ComponentElevation? = ButtonDefaults.elevatedButtonElevation(), border: BorderStroke? = nil,
        contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
        restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), modifier, enabled, shapes as Any, colors as Any, elevation as Any, border as Any, contentPadding as Any, interactionSource as Any, SameClosure(f: content)]) {
            half(modifier, enabled, shapes ?? trailingButtonShapesFor(SmallContainerHeight), checked, colors ?? ButtonDefaults.elevatedButtonColors(), elevation, border, contentPadding ?? trailingButtonContentPaddingFor(SmallContainerHeight), interactionSource, .toggle(onCheckedChange), file, line, column, content)
        }
    }
    /// The trailing button as a plain one.
    public static func TrailingButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shapes: SplitButtonShapes? = nil, colors: ButtonColors? = nil,
        elevation: ComponentElevation? = ButtonDefaults.buttonElevation(), border: BorderStroke? = nil, contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil,
        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
        restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, enabled, shapes as Any, colors as Any, elevation as Any, border as Any, contentPadding as Any, interactionSource as Any, SameClosure(f: content)]) {
            half(modifier, enabled, shapes ?? trailingButtonShapesFor(SmallContainerHeight), false, colors ?? ButtonDefaults.buttonColors(), elevation, border, contentPadding ?? trailingButtonContentPaddingFor(SmallContainerHeight), interactionSource, .trailingClick(onClick),
                 file, line, column, content)
        }
    }

    private enum Action { case click(() -> Void), trailingClick(() -> Void), toggle((Bool) -> Void) }
    private static func half(_ modifier: Modifier, _ enabled: Bool, _ shapes: SplitButtonShapes, _ checked: Bool, _ colors: ButtonColors, _ elevation: ComponentElevation?, _ border: BorderStroke?, _ padding: EdgeInsets,
                             _ source: MutableInteractionSource?, _ action: Action, _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping () -> Void) {
        let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = source ?? own, pressed = source.collectIsPressedAsState().value
        let wanted = pressed ? shapes.pressedShape ?? shapes.shape : checked ? shapes.checkedShape ?? shapes.shape : shapes.shape
        var shape = wanted
        // A morph knows corner radii only: other shapes are drawn as they are.
        if ![shapes.shape, shapes.pressedShape, shapes.checkedShape].contains(where: { $0?.isFreeForm == true }) {
            key(EqualKey(shapes), file: file, line: line, column: column) {
                shape = rememberAnimatedShape(wanted, MotionSchemeKeyTokens.defaultEffects, file: file, line: line, column: column)
            }
        }
        let ink = enabled ? colors.contentColor : colors.disabledContentColor, shadow = elevation?.shadowElevation(enabled: enabled, source, file: file, line: line, column: column) ?? 0
        let state = shape, direction = LocalLayoutDirection.current
        var m = modifier.minimumInteractiveComponentSize(file: file, line: line, column: column), centred = Modifier.empty
        if checked {
            m = modifier.drawWithContent { d in
                d.drawContent()
                d.drawPath(state.createOutline(size: d.size, layoutDirection: direction).path, color: ink, alpha: CGFloat(StateTokens.pressedStateLayerOpacity))
            }.then(Modifier.empty.minimumInteractiveComponentSize(file: file, line: line, column: column))
        }
        if case .click = action {} else { centred = Modifier.empty.horizontalCenterOptically(shape, maxStart: padding.left, maxEnd: padding.right) }
        interactiveSurface(m, shape, enabled ? colors.containerColor : colors.disabledContainerColor, ink, 0, shadow, border, {
            switch action {
            case .click(let f), .trailingClick(let f):
                return $0.childSemantics(file: file, line: line, column: column).clickable(interactionSource: source, indication: ripple(color: LocalRippleConfiguration.current?.color ?? ink, focusRingShape: shape), enabled: enabled, role: .button, file: file, line: line, column: column, onClick: f)
            case .toggle(let f):
                return $0.childSemantics(file: file, line: line, column: column).toggleable(value: checked, interactionSource: source, indication: ripple(color: LocalRippleConfiguration.current?.color ?? ink, focusRingShape: shape), enabled: enabled, role: .button, file: file, line: line, column: column, onValueChange: f)
            }
        }, file, line, column) {
            ProvideTextStyle(MaterialThemeValues.typography.labelLarge) {
                Row(Modifier.empty.defaultMinSize(minWidth: 48, minHeight: SmallContainerHeight).then(centred).paddingRelative(padding), horizontalArrangement: .center, verticalAlignment: .center, content: content)
            }
        }
    }
}

/// A split button half's shape normally, pressed and checked.
public struct SplitButtonShapes: Equatable {
    public var shape: Shape, pressedShape, checkedShape: Shape?
    public init(shape: Shape, pressedShape: Shape?, checkedShape: Shape?) { self.shape = shape; self.pressedShape = pressedShape; self.checkedShape = checkedShape }
}

extension Modifier {
    /// HorizontalCenterOptically.kt: moves the content a little away from the rounder side, where it would look off centre.
    /// The shape of a split button half is the animated one, Google's `ShapeWithHorizontalCenterOptically`: each corner counts
    /// for at most half the height, and for nothing when a spring takes it below 0.
    __consuming func horizontalCenterOptically(_ shape: Shape, maxStart: CGFloat, maxEnd: CGFloat) -> Modifier {
        layout { measurable, c in
            let p = measurable.measure(c)
            return SwiftMultiplatform.layout(p.width, p.height) { _ in
                let by = shape.horizontalCenterOpticalOffset(CGSize(width: p.width, height: p.height))
                p.placeRelative(x: PixelGrid.round(min(max(by, -maxStart), maxEnd)), y: 0)
            }
        }
    }
}

extension Shape {
    /// `ShapeWithHorizontalCenterOptically.offset` (CenterOpticallyCoefficient 0.11).
    func horizontalCenterOpticalOffset(_ size: CGSize) -> CGFloat {
        let r = simd_clamp(radii(for: size), .zero, SIMD4(repeating: Float(size.height / 2)))      // tl, tr, br, bl
        return 0.11 * CGFloat((r.x + r.w) / 2 - (r.y + r.z) / 2)
    }
}
#endif
