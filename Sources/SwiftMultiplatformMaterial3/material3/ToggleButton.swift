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
// Modified for SwiftMultiplatform: translated to Swift; the four kinds share one implementation, and paddings, sizes and shapes that only differ by size are in ToggleButtonDefaults.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// A button that stays on or off; its corners change with it, and while it is pressed.
public func ToggleButton(checked: Bool, onCheckedChange: @escaping (Bool) -> Void, modifier: Modifier = .empty, buttonSize: ToggleButtonSize = .Small, enabled: Bool = true, icon: (() -> Void)? = nil,
    shapes: ToggleButtonShapes? = nil, colors: ToggleButtonColors? = nil, elevation: ComponentElevation? = ButtonDefaults.buttonElevation(), border: BorderStroke? = nil, contentPadding: EdgeInsets? = nil,
    interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), modifier, buttonSize, enabled, SameClosure(f: icon), shapes as Any, colors as Any, elevation as Any, border as Any, contentPadding as Any, interactionSource as Any, SameClosure(f: content)]) {
        toggleButton(checked, onCheckedChange, modifier, buttonSize.height, enabled, icon, shapes, colors ?? ToggleButtonDefaults.colors(), elevation, border, contentPadding, interactionSource, file, line, column, content)
    }
}

/// A toggle button with a shadow.
public func ElevatedToggleButton(checked: Bool, onCheckedChange: @escaping (Bool) -> Void, modifier: Modifier = .empty, buttonSize: ToggleButtonSize = .Small, enabled: Bool = true, icon: (() -> Void)? = nil,
    shapes: ToggleButtonShapes? = nil, colors: ToggleButtonColors? = nil, elevation: ComponentElevation? = ButtonDefaults.elevatedButtonElevation(), border: BorderStroke? = nil, contentPadding: EdgeInsets? = nil,
    interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), modifier, buttonSize, enabled, SameClosure(f: icon), shapes as Any, colors as Any, elevation as Any, border as Any, contentPadding as Any, interactionSource as Any, SameClosure(f: content)]) {
        toggleButton(checked, onCheckedChange, modifier, buttonSize.height, enabled, icon, shapes, colors ?? ElevatedToggleButtonDefaults.colors(), elevation, border, contentPadding, interactionSource, file, line, column, content)
    }
}

/// A toggle button in a quieter colour.
public func FilledTonalToggleButton(checked: Bool, onCheckedChange: @escaping (Bool) -> Void, modifier: Modifier = .empty, buttonSize: ToggleButtonSize = .Small, enabled: Bool = true, icon: (() -> Void)? = nil,
    shapes: ToggleButtonShapes? = nil, colors: ToggleButtonColors? = nil, elevation: ComponentElevation? = ButtonDefaults.filledTonalButtonElevation(), border: BorderStroke? = nil, contentPadding: EdgeInsets? = nil,
    interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), modifier, buttonSize, enabled, SameClosure(f: icon), shapes as Any, colors as Any, elevation as Any, border as Any, contentPadding as Any, interactionSource as Any, SameClosure(f: content)]) {
        toggleButton(checked, onCheckedChange, modifier, buttonSize.height, enabled, icon, shapes, colors ?? FilledTonalToggleButtonDefaults.colors(), elevation, border, contentPadding, interactionSource, file, line, column, content)
    }
}

/// A toggle button with a line around it while it is off.
public func OutlinedToggleButton(checked: Bool, onCheckedChange: @escaping (Bool) -> Void, modifier: Modifier = .empty, buttonSize: ToggleButtonSize = .Small, enabled: Bool = true, icon: (() -> Void)? = nil,
    shapes: ToggleButtonShapes? = nil, colors: ToggleButtonColors? = nil, elevation: ComponentElevation? = nil, border: BorderStroke? = .unspecified, contentPadding: EdgeInsets? = nil,
    interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), modifier, buttonSize, enabled, SameClosure(f: icon), shapes as Any, colors as Any, elevation as Any, border as Any, contentPadding as Any, interactionSource as Any, SameClosure(f: content)]) {
        toggleButton(checked, onCheckedChange, modifier, buttonSize.height, enabled, icon, shapes, colors ?? OutlinedToggleButtonDefaults.colors(), elevation, border.orDefault(OutlinedToggleButtonDefaults.border(enabled: enabled, checked: checked)), contentPadding, interactionSource, file, line, column, content)
    }
}

/// Material 3 Expressive's five button heights.
public struct ToggleButtonSize: Equatable {
    public let height: CGFloat
    public static let ExtraSmall = ToggleButtonSize(height: ButtonDefaults.ExtraSmallContainerHeight), Small = ToggleButtonSize(height: ButtonSmallTokens.containerHeight)
    public static let Medium = ToggleButtonSize(height: ButtonDefaults.MediumContainerHeight), Large = ToggleButtonSize(height: ButtonDefaults.LargeContainerHeight)
    public static let ExtraLarge = ToggleButtonSize(height: ButtonDefaults.ExtraLargeContainerHeight)
}

private func toggleButton(_ checked: Bool, _ change: @escaping (Bool) -> Void, _ modifier: Modifier, _ height: CGFloat, _ enabled: Bool, _ icon: (() -> Void)?, _ given: ToggleButtonShapes?,
                          _ colors: ToggleButtonColors, _ elevation: ComponentElevation?, _ border: BorderStroke?, _ padding: EdgeInsets?, _ source: MutableInteractionSource?,
                          _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping () -> Void) {
    let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = source ?? own
    let shapes = given ?? ToggleButtonDefaults.shapesFor(height), pressed = source.collectIsPressedAsState().value
    let ink = colors.contentColor(enabled, checked), shadow = elevation?.shadowElevation(enabled: enabled, source, file: file, line: line, column: column) ?? 0
    let wanted = pressed ? shapes.pressedShape : checked ? shapes.checkedShape : shapes.shape
    var shape = wanted
    // A morph knows corner radii only: other shapes are drawn as they are.
    if ![shapes.shape, shapes.pressedShape, shapes.checkedShape].contains(where: { $0.isFreeForm }) {
        key(EqualKey(shapes), file: file, line: line, column: column) {
            shape = rememberAnimatedShape(wanted, MotionSchemeKeyTokens.fastSpatial, file: file, line: line, column: column)
        }
    }
    let line_ = animateBorderStrokeAsState(border)
    interactiveSurface(focusRingUnderBorder(modifier.minimumInteractiveComponentSize(file: file, line: line, column: column), source, shape), shape, colors.containerColor(enabled, checked), ink, 0, shadow, line_, {
        $0.childSemantics(file: file, line: line, column: column).toggleable(value: checked, interactionSource: source, indication: ripple(color: LocalRippleConfiguration.current?.color ?? ink, focusRingShape: shape, enableFocusIndication: !isInsetFocusRingTheme), enabled: enabled, role: .checkbox, file: file, line: line, column: column, onValueChange: change)
    }, file, line, column) {
        ProvideTextStyle(ButtonDefaults.textStyleFor(height)) {
            Row(Modifier.empty.defaultMinSize(minHeight: height).paddingRelative(padding ?? ToggleButtonDefaults.contentPaddingFor(height, hasStartIcon: icon != nil)), horizontalArrangement: .center, verticalAlignment: .center) {
                if let icon {
                    let size = ButtonDefaults.iconSizeFor(height)
                    Box(Modifier.empty.size(size, size), contentAlignment: .center, propagateMinConstraints: true, content: icon)
                    Spacer(Modifier.empty.width(ButtonDefaults.iconSpacingFor(height)))
                }
                content()
            }
        }
    }
}

/// The border comes and goes by its width and colour.
private func animateBorderStrokeAsState(_ border: BorderStroke?) -> BorderStroke? {
    let solid = border.flatMap { $0.brush.kind == .solid ? $0.brush.start : nil }
    let width = animateDpAsState(border?.width ?? 0, animationSpec: MotionSchemeKeyTokens.fastSpatial)
    let color = animateColorAsState(solid ?? .clear, animationSpec: MotionSchemeKeyTokens.defaultEffects)
    if width <= 0 { return nil }
    if let border, solid == nil { return BorderStroke(width, border.brush) }
    return BorderStroke(width, color)
}

/// What a filled toggle button looks like, and the sizes and shapes of all four kinds.
public enum ToggleButtonDefaults {
    public static func colors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil,
                              checkedContainerColor: Color? = nil, checkedContentColor: Color? = nil) -> ToggleButtonColors {
        let c = LocalMaterialColorScheme.current
        return ToggleButtonColors(containerColor: containerColor ?? FilledButtonTokens.unselectedContainerColor(c), contentColor: contentColor ?? FilledButtonTokens.unselectedPressedLabelTextColor(c),
                                  disabledContainerColor: disabledContainerColor ?? FilledButtonTokens.disabledContainerColor(c).copy(alpha: FilledButtonTokens.disabledContainerOpacity),
                                  disabledContentColor: disabledContentColor ?? FilledButtonTokens.disabledLabelTextColor(c).copy(alpha: FilledButtonTokens.disabledLabelTextOpacity),
                                  checkedContainerColor: checkedContainerColor ?? FilledButtonTokens.selectedContainerColor(c), checkedContentColor: checkedContentColor ?? FilledButtonTokens.selectedPressedLabelTextColor(c))
    }
    public static func elevation(defaultElevation: CGFloat? = nil, pressedElevation: CGFloat? = nil, focusedElevation: CGFloat? = nil,
                                 hoveredElevation: CGFloat? = nil, disabledElevation: CGFloat? = nil) -> ComponentElevation {
        ButtonDefaults.buttonElevation(defaultElevation: defaultElevation, pressedElevation: pressedElevation, focusedElevation: focusedElevation,
                              hoveredElevation: hoveredElevation, disabledElevation: disabledElevation)
    }
    public static let size = ToggleButtonSize.Small, MinHeight = ButtonSmallTokens.containerHeight, IconSpacing = ButtonDefaults.IconSpacing, IconSize = ButtonSmallTokens.iconSize
    /// The same numbers as other buttons'.
    public static func contentPaddingFor(_ height: CGFloat, hasStartIcon: Bool = false, hasEndIcon: Bool = false) -> EdgeInsets {
        height < ButtonSmallTokens.containerHeight ? ButtonDefaults.ExtraSmallContentPadding : ButtonDefaults.contentPaddingFor(max(height, ButtonDefaults.MinHeight), hasStartIcon: hasStartIcon, hasEndIcon: hasEndIcon)
    }
    public static func contentPaddingFor(_ size: ToggleButtonSize, hasStartIcon: Bool = false, hasEndIcon: Bool = false) -> EdgeInsets {
        contentPaddingFor(size.height, hasStartIcon: hasStartIcon, hasEndIcon: hasEndIcon)
    }
    public static var shape: Shape { ButtonSmallTokens.containerShapeRound(LocalMaterialShapes.current) }
    public static var pressedShape: Shape { ButtonSmallTokens.pressedContainerShape(LocalMaterialShapes.current) }
    public static var checkedShape: Shape { ButtonSmallTokens.selectedContainerShapeSquare(LocalMaterialShapes.current) }
    public static func shapes(shape: Shape? = nil, pressedShape: Shape? = nil, checkedShape: Shape? = nil) -> ToggleButtonShapes {
        ToggleButtonShapes(shape: shape ?? self.shape, pressedShape: pressedShape ?? self.pressedShape, checkedShape: checkedShape ?? self.checkedShape)
    }
    public static func shapesFor(_ size: ToggleButtonSize) -> ToggleButtonShapes { shapesFor(size.height) }
    public static func shapesFor(_ height: CGFloat) -> ToggleButtonShapes {
        typealias B = ButtonDefaults
        let s = LocalMaterialShapes.current
        if height <= (B.ExtraSmallContainerHeight + B.MinHeight) / 2 { return shapes(pressedShape: B.extraSmallPressedShape, checkedShape: ButtonXSmallTokens.containerShapeSquare(s)) }
        if height <= (B.MinHeight + B.MediumContainerHeight) / 2 { return shapes() }
        if height <= (B.MediumContainerHeight + B.LargeContainerHeight) / 2 { return shapes(pressedShape: B.mediumPressedShape, checkedShape: ButtonMediumTokens.containerShapeSquare(s)) }
        if height <= (B.LargeContainerHeight + B.ExtraLargeContainerHeight) / 2 { return shapes(pressedShape: B.largePressedShape, checkedShape: ButtonLargeTokens.containerShapeSquare(s)) }
        return shapes(pressedShape: B.extraLargePressedShape, checkedShape: ButtonXLargeTokens.containerShapeSquare(s))
    }
}

/// A raised toggle button's colours.
public enum ElevatedToggleButtonDefaults {
    public static func colors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil,
                              checkedContainerColor: Color? = nil, checkedContentColor: Color? = nil) -> ToggleButtonColors {
        let c = LocalMaterialColorScheme.current
        return ToggleButtonColors(containerColor: containerColor ?? ElevatedButtonTokens.unselectedContainerColor(c), contentColor: contentColor ?? ElevatedButtonTokens.unselectedPressedLabelTextColor(c),
                                  disabledContainerColor: disabledContainerColor ?? ElevatedButtonTokens.disabledContainerColor(c).copy(alpha: ElevatedButtonTokens.disabledContainerOpacity),
                                  disabledContentColor: disabledContentColor ?? ElevatedButtonTokens.disabledLabelTextColor(c).copy(alpha: ElevatedButtonTokens.disabledLabelTextOpacity),
                                  checkedContainerColor: checkedContainerColor ?? ElevatedButtonTokens.selectedContainerColor(c), checkedContentColor: checkedContentColor ?? ElevatedButtonTokens.selectedPressedLabelTextColor(c))
    }
    public static func elevation(defaultElevation: CGFloat? = nil, pressedElevation: CGFloat? = nil, focusedElevation: CGFloat? = nil,
                                 hoveredElevation: CGFloat? = nil, disabledElevation: CGFloat? = nil) -> ComponentElevation {
        ButtonDefaults.elevatedButtonElevation(defaultElevation: defaultElevation, pressedElevation: pressedElevation, focusedElevation: focusedElevation,
                              hoveredElevation: hoveredElevation, disabledElevation: disabledElevation)
    }
}

/// A tonal toggle button's colours.
public enum FilledTonalToggleButtonDefaults {
    public static func colors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil,
                              checkedContainerColor: Color? = nil, checkedContentColor: Color? = nil) -> ToggleButtonColors {
        let c = LocalMaterialColorScheme.current
        return ToggleButtonColors(containerColor: containerColor ?? TonalButtonTokens.unselectedContainerColor(c), contentColor: contentColor ?? TonalButtonTokens.unselectedLabelTextColor(c),
                                  disabledContainerColor: disabledContainerColor ?? TonalButtonTokens.disabledContainerColor(c).copy(alpha: TonalButtonTokens.disabledContainerOpacity),
                                  disabledContentColor: disabledContentColor ?? TonalButtonTokens.disabledLabelTextColor(c).copy(alpha: TonalButtonTokens.disabledLabelTextOpacity),
                                  checkedContainerColor: checkedContainerColor ?? TonalButtonTokens.selectedContainerColor(c), checkedContentColor: checkedContentColor ?? TonalButtonTokens.selectedLabelTextColor(c))
    }
    public static func elevation(defaultElevation: CGFloat? = nil, pressedElevation: CGFloat? = nil, focusedElevation: CGFloat? = nil,
                                 hoveredElevation: CGFloat? = nil, disabledElevation: CGFloat? = nil) -> ComponentElevation {
        ButtonDefaults.filledTonalButtonElevation(defaultElevation: defaultElevation, pressedElevation: pressedElevation, focusedElevation: focusedElevation,
                              hoveredElevation: hoveredElevation, disabledElevation: disabledElevation)
    }
}

/// An outlined toggle button's colours and line.
public enum OutlinedToggleButtonDefaults {
    public static func colors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil,
                              checkedContainerColor: Color? = nil, checkedContentColor: Color? = nil) -> ToggleButtonColors {
        let c = LocalMaterialColorScheme.current
        return ToggleButtonColors(containerColor: containerColor ?? .clear, contentColor: contentColor ?? OutlinedButtonTokens.unselectedLabelTextColor(c),
                                  disabledContainerColor: disabledContainerColor ?? OutlinedButtonTokens.disabledOutlineColor(c).copy(alpha: OutlinedButtonTokens.disabledContainerOpacity),
                                  disabledContentColor: disabledContentColor ?? OutlinedButtonTokens.disabledLabelTextColor(c).copy(alpha: OutlinedButtonTokens.disabledLabelTextOpacity),
                                  checkedContainerColor: checkedContainerColor ?? OutlinedButtonTokens.selectedContainerColor(c), checkedContentColor: checkedContentColor ?? OutlinedButtonTokens.selectedLabelTextColor(c))
    }
    public static func border(enabled: Bool, checked: Bool) -> BorderStroke? { checked ? nil : ButtonDefaults.outlinedButtonBorder(enabled: enabled) }
}

public extension ElevatedToggleButtonDefaults {
    static var size: ToggleButtonSize { ToggleButtonDefaults.size }
    static var MinHeight: CGFloat { ToggleButtonDefaults.MinHeight }
    static var IconSpacing: CGFloat { ToggleButtonDefaults.IconSpacing }
    static var IconSize: CGFloat { ToggleButtonDefaults.IconSize }
    static var shape: Shape { ToggleButtonDefaults.shape }
    static var pressedShape: Shape { ToggleButtonDefaults.pressedShape }
    static var checkedShape: Shape { ToggleButtonDefaults.checkedShape }
    static func shapesFor(_ size: ToggleButtonSize) -> ToggleButtonShapes { ToggleButtonDefaults.shapesFor(size) }
    static func shapesFor(_ height: CGFloat) -> ToggleButtonShapes { ToggleButtonDefaults.shapesFor(height) }
    static func contentPaddingFor(_ height: CGFloat, hasStartIcon: Bool = false, hasEndIcon: Bool = false) -> EdgeInsets { ToggleButtonDefaults.contentPaddingFor(height, hasStartIcon: hasStartIcon, hasEndIcon: hasEndIcon) }
    static func contentPaddingFor(_ size: ToggleButtonSize, hasStartIcon: Bool = false, hasEndIcon: Bool = false) -> EdgeInsets { ToggleButtonDefaults.contentPaddingFor(size, hasStartIcon: hasStartIcon, hasEndIcon: hasEndIcon) }
}
public extension FilledTonalToggleButtonDefaults {
    static var size: ToggleButtonSize { ToggleButtonDefaults.size }
    static var MinHeight: CGFloat { ToggleButtonDefaults.MinHeight }
    static var IconSpacing: CGFloat { ToggleButtonDefaults.IconSpacing }
    static var IconSize: CGFloat { ToggleButtonDefaults.IconSize }
    static var shape: Shape { ToggleButtonDefaults.shape }
    static var pressedShape: Shape { ToggleButtonDefaults.pressedShape }
    static var checkedShape: Shape { ToggleButtonDefaults.checkedShape }
    static func shapesFor(_ size: ToggleButtonSize) -> ToggleButtonShapes { ToggleButtonDefaults.shapesFor(size) }
    static func shapesFor(_ height: CGFloat) -> ToggleButtonShapes { ToggleButtonDefaults.shapesFor(height) }
    static func contentPaddingFor(_ height: CGFloat, hasStartIcon: Bool = false, hasEndIcon: Bool = false) -> EdgeInsets { ToggleButtonDefaults.contentPaddingFor(height, hasStartIcon: hasStartIcon, hasEndIcon: hasEndIcon) }
    static func contentPaddingFor(_ size: ToggleButtonSize, hasStartIcon: Bool = false, hasEndIcon: Bool = false) -> EdgeInsets { ToggleButtonDefaults.contentPaddingFor(size, hasStartIcon: hasStartIcon, hasEndIcon: hasEndIcon) }
}
public extension OutlinedToggleButtonDefaults {
    static var size: ToggleButtonSize { ToggleButtonDefaults.size }
    static var MinHeight: CGFloat { ToggleButtonDefaults.MinHeight }
    static var IconSpacing: CGFloat { ToggleButtonDefaults.IconSpacing }
    static var IconSize: CGFloat { ToggleButtonDefaults.IconSize }
    static var shape: Shape { ToggleButtonDefaults.shape }
    static var pressedShape: Shape { ToggleButtonDefaults.pressedShape }
    static var checkedShape: Shape { ToggleButtonDefaults.checkedShape }
    static func shapesFor(_ size: ToggleButtonSize) -> ToggleButtonShapes { ToggleButtonDefaults.shapesFor(size) }
    static func shapesFor(_ height: CGFloat) -> ToggleButtonShapes { ToggleButtonDefaults.shapesFor(height) }
    static func contentPaddingFor(_ height: CGFloat, hasStartIcon: Bool = false, hasEndIcon: Bool = false) -> EdgeInsets { ToggleButtonDefaults.contentPaddingFor(height, hasStartIcon: hasStartIcon, hasEndIcon: hasEndIcon) }
    static func contentPaddingFor(_ size: ToggleButtonSize, hasStartIcon: Bool = false, hasEndIcon: Bool = false) -> EdgeInsets { ToggleButtonDefaults.contentPaddingFor(size, hasStartIcon: hasStartIcon, hasEndIcon: hasEndIcon) }
}

public struct ToggleButtonColors: Equatable {
    public var containerColor, contentColor, disabledContainerColor, disabledContentColor, checkedContainerColor, checkedContentColor: Color
    public init(containerColor: Color, contentColor: Color, disabledContainerColor: Color, disabledContentColor: Color, checkedContainerColor: Color, checkedContentColor: Color) {
        self.containerColor = containerColor; self.contentColor = contentColor; self.disabledContainerColor = disabledContainerColor
        self.disabledContentColor = disabledContentColor; self.checkedContainerColor = checkedContainerColor; self.checkedContentColor = checkedContentColor
    }
    public func copy(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil, checkedContainerColor: Color? = nil, checkedContentColor: Color? = nil) -> ToggleButtonColors {
        ToggleButtonColors(containerColor: containerColor.specified ?? self.containerColor, contentColor: contentColor.specified ?? self.contentColor, disabledContainerColor: disabledContainerColor.specified ?? self.disabledContainerColor, disabledContentColor: disabledContentColor.specified ?? self.disabledContentColor, checkedContainerColor: checkedContainerColor.specified ?? self.checkedContainerColor, checkedContentColor: checkedContentColor.specified ?? self.checkedContentColor)
    }
    func containerColor(_ enabled: Bool, _ checked: Bool) -> Color { !enabled ? disabledContainerColor : checked ? checkedContainerColor : containerColor }
    func contentColor(_ enabled: Bool, _ checked: Bool) -> Color { !enabled ? disabledContentColor : checked ? checkedContentColor : contentColor }
}

/// A toggle button's shape when off, pressed and on.
public struct ToggleButtonShapes: Equatable {
    public var shape, pressedShape, checkedShape: Shape
    public init(shape: Shape, pressedShape: Shape, checkedShape: Shape) { self.shape = shape; self.pressedShape = pressedShape; self.checkedShape = checkedShape }
    public func copy(shape: Shape? = nil, pressedShape: Shape? = nil, checkedShape: Shape? = nil) -> ToggleButtonShapes {
        ToggleButtonShapes(shape: shape ?? self.shape, pressedShape: pressedShape ?? self.pressedShape, checkedShape: checkedShape ?? self.checkedShape)
    }
}
#endif
