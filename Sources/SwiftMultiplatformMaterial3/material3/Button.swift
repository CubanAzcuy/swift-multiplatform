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

/// The colours of a button's container and content, enabled and not.
public struct ButtonColors: Equatable {
    public var containerColor, contentColor, disabledContainerColor, disabledContentColor: Color
    public init(containerColor: Color, contentColor: Color, disabledContainerColor: Color, disabledContentColor: Color) {
        self.containerColor = containerColor; self.contentColor = contentColor; self.disabledContainerColor = disabledContainerColor; self.disabledContentColor = disabledContentColor
    }
    public func copy(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> ButtonColors {
        ButtonColors(containerColor: containerColor ?? self.containerColor, contentColor: contentColor ?? self.contentColor,
                     disabledContainerColor: disabledContainerColor ?? self.disabledContainerColor, disabledContentColor: disabledContentColor ?? self.disabledContentColor)
    }
}

/// A button's shape, and the one it takes while pressed.
public struct ButtonShapes: Equatable {
    public var shape, pressedShape: Shape
    public init(shape: Shape, pressedShape: Shape) { self.shape = shape; self.pressedShape = pressedShape }
    public func copy(shape: Shape? = nil, pressedShape: Shape? = nil) -> ButtonShapes { ButtonShapes(shape: shape ?? self.shape, pressedShape: pressedShape ?? self.pressedShape) }
}

/// A filled button, for the most important action.
@_disfavoredOverload
public func Button(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape? = nil, colors: ButtonColors? = nil,
                   elevation: ComponentElevation? = ButtonDefaults.buttonElevation(), border: BorderStroke? = nil, contentPadding: EdgeInsets = ButtonDefaults.ContentPadding,
                   interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, enabled, shape as Any, colors as Any, elevation as Any, border as Any, contentPadding, interactionSource as Any, SameClosure(f: content)]) {
        button(onClick, modifier, enabled, shape, nil, colors ?? ButtonDefaults.buttonColors(), elevation, border, contentPadding, interactionSource, file, line, column, content)
    }
}

/// A button with a shadow.
public func ElevatedButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape? = nil, colors: ButtonColors? = nil,
                           elevation: ComponentElevation? = ButtonDefaults.elevatedButtonElevation(), border: BorderStroke? = nil, contentPadding: EdgeInsets = ButtonDefaults.ContentPadding,
                           interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, enabled, shape as Any, colors as Any, elevation as Any, border as Any, contentPadding, interactionSource as Any, SameClosure(f: content)]) {
        button(onClick, modifier, enabled, shape, nil, colors ?? ButtonDefaults.elevatedButtonColors(), elevation, border, contentPadding, interactionSource, file, line, column, content)
    }
}

/// A filled button in a quieter colour.
public func FilledTonalButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape? = nil, colors: ButtonColors? = nil,
                              elevation: ComponentElevation? = ButtonDefaults.filledTonalButtonElevation(), border: BorderStroke? = nil, contentPadding: EdgeInsets = ButtonDefaults.ContentPadding,
                              interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, enabled, shape as Any, colors as Any, elevation as Any, border as Any, contentPadding, interactionSource as Any, SameClosure(f: content)]) {
        button(onClick, modifier, enabled, shape, nil, colors ?? ButtonDefaults.filledTonalButtonColors(), elevation, border, contentPadding, interactionSource, file, line, column, content)
    }
}

/// A button with a line around it.
@_disfavoredOverload
public func OutlinedButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape? = nil, colors: ButtonColors? = nil,
                           elevation: ComponentElevation? = nil, border: BorderStroke? = .unspecified, contentPadding: EdgeInsets = ButtonDefaults.ContentPadding,
                           interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, enabled, shape as Any, colors as Any, elevation as Any, border as Any, contentPadding, interactionSource as Any, SameClosure(f: content)]) {
        button(onClick, modifier, enabled, shape, nil, colors ?? ButtonDefaults.outlinedButtonColors(), elevation, border.orDefault(ButtonDefaults.outlinedButtonBorder(enabled: enabled)), contentPadding, interactionSource, file, line, column, content)
    }
}

/// A button that is only its text.
public func TextButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape? = nil, colors: ButtonColors? = nil,
                       elevation: ComponentElevation? = nil, border: BorderStroke? = nil, contentPadding: EdgeInsets = ButtonDefaults.TextButtonContentPadding,
                       interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, enabled, shape as Any, colors as Any, elevation as Any, border as Any, contentPadding, interactionSource as Any, SameClosure(f: content)]) {
        button(onClick, modifier, enabled, shape, nil, colors ?? ButtonDefaults.textButtonColors(), elevation, border, contentPadding, interactionSource, file, line, column, content)
    }
}

/// A filled button, for the most important action, whose corners change while it is pressed.
@_disfavoredOverload
public func Button(onClick: @escaping () -> Void, shapes: ButtonShapes, modifier: Modifier = .empty, enabled: Bool = true, colors: ButtonColors? = nil,
                   elevation: ComponentElevation? = ButtonDefaults.buttonElevation(), border: BorderStroke? = nil, contentPadding: EdgeInsets = ButtonDefaults.contentPaddingFor(ButtonDefaults.MinHeight),
                   interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), shapes, modifier, enabled, colors as Any, elevation as Any, border as Any, contentPadding, interactionSource as Any, SameClosure(f: content)]) {
        button(onClick, modifier, enabled, nil, shapes, colors ?? ButtonDefaults.buttonColors(), elevation, border, contentPadding, interactionSource, file, line, column, content)
    }
}

/// A button with a shadow, whose corners change while it is pressed.
public func ElevatedButton(onClick: @escaping () -> Void, shapes: ButtonShapes, modifier: Modifier = .empty, enabled: Bool = true, colors: ButtonColors? = nil,
                           elevation: ComponentElevation? = ButtonDefaults.elevatedButtonElevation(), border: BorderStroke? = nil, contentPadding: EdgeInsets = ButtonDefaults.contentPaddingFor(ButtonDefaults.MinHeight),
                           interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), shapes, modifier, enabled, colors as Any, elevation as Any, border as Any, contentPadding, interactionSource as Any, SameClosure(f: content)]) {
        button(onClick, modifier, enabled, nil, shapes, colors ?? ButtonDefaults.elevatedButtonColors(), elevation, border, contentPadding, interactionSource, file, line, column, content)
    }
}

/// A filled button in a quieter colour, whose corners change while it is pressed.
public func FilledTonalButton(onClick: @escaping () -> Void, shapes: ButtonShapes, modifier: Modifier = .empty, enabled: Bool = true, colors: ButtonColors? = nil,
                              elevation: ComponentElevation? = ButtonDefaults.filledTonalButtonElevation(), border: BorderStroke? = nil, contentPadding: EdgeInsets = ButtonDefaults.contentPaddingFor(ButtonDefaults.MinHeight),
                              interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), shapes, modifier, enabled, colors as Any, elevation as Any, border as Any, contentPadding, interactionSource as Any, SameClosure(f: content)]) {
        button(onClick, modifier, enabled, nil, shapes, colors ?? ButtonDefaults.filledTonalButtonColors(), elevation, border, contentPadding, interactionSource, file, line, column, content)
    }
}

/// A button with a line around it, whose corners change while it is pressed.
@_disfavoredOverload
public func OutlinedButton(onClick: @escaping () -> Void, shapes: ButtonShapes, modifier: Modifier = .empty, enabled: Bool = true, colors: ButtonColors? = nil,
                           elevation: ComponentElevation? = nil, border: BorderStroke? = .unspecified, contentPadding: EdgeInsets = ButtonDefaults.contentPaddingFor(ButtonDefaults.MinHeight),
                           interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), shapes, modifier, enabled, colors as Any, elevation as Any, border as Any, contentPadding, interactionSource as Any, SameClosure(f: content)]) {
        button(onClick, modifier, enabled, nil, shapes, colors ?? ButtonDefaults.outlinedButtonColors(), elevation, border.orDefault(ButtonDefaults.outlinedButtonBorder(enabled: enabled)), contentPadding, interactionSource, file, line, column, content)
    }
}

/// A button that is only its text, whose corners change while it is pressed.
public func TextButton(onClick: @escaping () -> Void, shapes: ButtonShapes, modifier: Modifier = .empty, enabled: Bool = true, colors: ButtonColors? = nil,
                       elevation: ComponentElevation? = nil, border: BorderStroke? = nil, contentPadding: EdgeInsets = ButtonDefaults.contentPaddingFor(ButtonDefaults.MinHeight),
                       interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), shapes, modifier, enabled, colors as Any, elevation as Any, border as Any, contentPadding, interactionSource as Any, SameClosure(f: content)]) {
        button(onClick, modifier, enabled, nil, shapes, colors ?? ButtonDefaults.textButtonColors(), elevation, border, contentPadding, interactionSource, file, line, column, content)
    }
}

private func button(_ onClick: @escaping () -> Void, _ modifier: Modifier, _ enabled: Bool, _ shape: Shape?, _ shapes: ButtonShapes?, _ colors: ButtonColors, _ elevation: ComponentElevation?, _ border: BorderStroke?,
                    _ padding: EdgeInsets, _ given: MutableInteractionSource?, _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping () -> Void) {
    let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = given ?? own
    let ink = enabled ? colors.contentColor : colors.disabledContentColor
    let height = elevation?.shadowElevation(enabled: enabled, source, file: file, line: line, column: column) ?? 0
    var outline = shape ?? ButtonDefaults.shape
    if let shapes {
        // The default effects spring on purpose: this doesn't bounce.
        let pressed = source.collectIsPressedAsState().value
        let wanted = pressed ? shapes.pressedShape : shapes.shape
        // Compose moves between corner shapes only; others change at once.
        if shapes.shape.corners != nil || shapes.shape.cornerStyle == 1, shapes.pressedShape.corners != nil || shapes.pressedShape.cornerStyle == 1 {
            key(EqualKey(shapes), file: file, line: line, column: column) {
                outline = rememberAnimatedShape(wanted, MotionSchemeKeyTokens.defaultEffects, file: file, line: line, column: column)
            }
        } else {
            outline = wanted
        }
    }
    clickableSurface(onClick, modifier, enabled, .button, outline, enabled ? colors.containerColor : colors.disabledContainerColor, ink, 0, height, border, source, file, line, column) {
        ProvideTextStyle(LocalMaterialTypography.current.labelLarge) {
            Row(Modifier.empty.defaultMinSize(minWidth: ButtonDefaults.MinWidth, minHeight: ButtonDefaults.MinHeight).paddingRelative(padding),
                horizontalArrangement: .center, verticalAlignment: .center, content: content)
        }
    }
}

public enum ButtonDefaults {
    public static let ContentPadding = EdgeInsets(horizontal: 24, vertical: 8)
    private static var smallVerticalPadding: CGFloat { shouldUsePrecisionPointerComponentSizing ? 8 : 10 }
    public static let ButtonWithIconContentPadding = EdgeInsets(left: 16, top: 8, right: 24, bottom: 8)
    public static let TextButtonContentPadding = EdgeInsets(horizontal: 12, vertical: 8)
    public static let TextButtonWithIconContentPadding = EdgeInsets(left: 12, top: 8, right: 16, bottom: 8)
    public static let MinWidth: CGFloat = 58, IconSize: CGFloat = 18, IconSpacing = ButtonSmallTokens.iconLabelSpace
    public static var MinHeight: CGFloat { shouldUsePrecisionPointerComponentSizing ? 36 : ButtonSmallTokens.containerHeight }
    public static var shape: Shape { ButtonSmallTokens.containerShapeRound(LocalMaterialShapes.current) }

    public static var elevatedShape: Shape { shape }
    public static var filledTonalShape: Shape { shape }
    public static var outlinedShape: Shape { shape }
    public static var textShape: Shape { shape }

    // Material 3 Expressive's five sizes: give a button the height, and ask here for what goes with it.
    public static var SmallContentPadding: EdgeInsets { EdgeInsets(horizontal: ButtonSmallTokens.leadingSpace, vertical: smallVerticalPadding) }
    public static let ExtraSmallContentPadding = EdgeInsets(horizontal: 12, vertical: 6)
    public static let MediumContentPadding = EdgeInsets(horizontal: ButtonMediumTokens.leadingSpace, vertical: 16), LargeContentPadding = EdgeInsets(horizontal: ButtonLargeTokens.leadingSpace, vertical: 32)
    public static let ExtraLargeContentPadding = EdgeInsets(horizontal: ButtonXLargeTokens.leadingSpace, vertical: 48)
    public static let ExtraSmallContainerHeight = ButtonXSmallTokens.containerHeight, MediumContainerHeight = ButtonMediumTokens.containerHeight
    public static let LargeContainerHeight = ButtonLargeTokens.containerHeight, ExtraLargeContainerHeight = ButtonXLargeTokens.containerHeight
    public static let ExtraSmallIconSize = ButtonXSmallTokens.iconSize, SmallIconSize = ButtonSmallTokens.iconSize, MediumIconSize = ButtonMediumTokens.iconSize
    public static let LargeIconSize = ButtonLargeTokens.iconSize, ExtraLargeIconSize = ButtonXLargeTokens.iconSize
    public static let ExtraSmallIconSpacing: CGFloat = 4, MediumIconSpacing = ButtonMediumTokens.iconLabelSpace, LargeIconSpacing = ButtonLargeTokens.iconLabelSpace, ExtraLargeIconSpacing = ButtonXLargeTokens.iconLabelSpace
    public static var squareShape: Shape { ButtonSmallTokens.containerShapeSquare(LocalMaterialShapes.current) }
    public static var pressedShape: Shape { ButtonSmallTokens.pressedContainerShape(LocalMaterialShapes.current) }
    public static var extraSmallPressedShape: Shape { ButtonXSmallTokens.pressedContainerShape(LocalMaterialShapes.current) }
    public static var mediumPressedShape: Shape { ButtonMediumTokens.pressedContainerShape(LocalMaterialShapes.current) }
    public static var largePressedShape: Shape { ButtonLargeTokens.pressedContainerShape(LocalMaterialShapes.current) }
    public static var extraLargePressedShape: Shape { ButtonXLargeTokens.pressedContainerShape(LocalMaterialShapes.current) }
    public static func shapes(shape: Shape? = nil, pressedShape: Shape? = nil) -> ButtonShapes { ButtonShapes(shape: shape ?? self.shape, pressedShape: pressedShape ?? self.pressedShape) }

    public static func shapesFor(_ height: CGFloat) -> ButtonShapes {
        if height <= (ExtraSmallContainerHeight + MinHeight) / 2 { return shapes(pressedShape: extraSmallPressedShape) }
        if height <= (MinHeight + MediumContainerHeight) / 2 { return shapes() }
        if height <= (MediumContainerHeight + LargeContainerHeight) / 2 { return shapes(pressedShape: mediumPressedShape) }
        return shapes(pressedShape: height <= (LargeContainerHeight + ExtraLargeContainerHeight) / 2 ? largePressedShape : extraLargePressedShape)
    }
    private static func sized<T>(_ height: CGFloat, _ xs: T, _ s: T, _ m: T, _ l: T, _ xl: T) -> T {
        height < MinHeight ? xs : height < MediumContainerHeight ? s : height < LargeContainerHeight ? m : height < ExtraLargeContainerHeight ? l : xl
    }
    /// The icons only change the padding of a small button for a mouse.
    public static func contentPaddingFor(_ height: CGFloat, hasStartIcon: Bool = false, hasEndIcon: Bool = false) -> EdgeInsets {
        var small = SmallContentPadding
        if shouldUsePrecisionPointerComponentSizing {
            if hasStartIcon { small.left = 12 }
            if hasEndIcon { small.right = 12 }
        }
        return sized(height, ExtraSmallContentPadding, small, MediumContentPadding, LargeContentPadding, ExtraLargeContentPadding)
    }
    public static func iconSizeFor(_ height: CGFloat) -> CGFloat { sized(height, ExtraSmallIconSize, SmallIconSize, MediumIconSize, LargeIconSize, ExtraLargeIconSize) }
    public static func iconSpacingFor(_ height: CGFloat) -> CGFloat { sized(height, ExtraSmallIconSpacing, IconSpacing, MediumIconSpacing, LargeIconSpacing, ExtraLargeIconSpacing) }
    public static func textStyleFor(_ height: CGFloat) -> TextStyle {
        let t = LocalMaterialTypography.current
        return height < MediumContainerHeight ? t.labelLarge : height < LargeContainerHeight ? t.titleMedium : height < ExtraLargeContainerHeight ? t.headlineSmall : t.headlineLarge
    }

    public static func buttonColors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> ButtonColors {
        let c = LocalMaterialColorScheme.current
        return ButtonColors(containerColor: containerColor ?? FilledButtonTokens.containerColor(c), 
                            contentColor: contentColor ?? FilledButtonTokens.labelTextColor(c), 
                            disabledContainerColor: disabledContainerColor ?? FilledButtonTokens.disabledContainerColor(c).copy(alpha: FilledButtonTokens.disabledContainerOpacity), 
                            disabledContentColor: disabledContentColor ?? FilledButtonTokens.disabledLabelTextColor(c).copy(alpha: FilledButtonTokens.disabledLabelTextOpacity))
    }
    public static func elevatedButtonColors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> ButtonColors {
        let c = LocalMaterialColorScheme.current
        return ButtonColors(containerColor: containerColor ?? ElevatedButtonTokens.containerColor(c), 
                            contentColor: contentColor ?? ElevatedButtonTokens.labelTextColor(c), 
                            disabledContainerColor: disabledContainerColor ?? ElevatedButtonTokens.disabledContainerColor(c).copy(alpha: ElevatedButtonTokens.disabledContainerOpacity), 
                            disabledContentColor: disabledContentColor ?? ElevatedButtonTokens.disabledLabelTextColor(c).copy(alpha: ElevatedButtonTokens.disabledLabelTextOpacity))
    }
    public static func filledTonalButtonColors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> ButtonColors {
        let c = LocalMaterialColorScheme.current
        return ButtonColors(containerColor: containerColor ?? FilledTonalButtonTokens.containerColor(c), 
                            contentColor: contentColor ?? FilledTonalButtonTokens.labelTextColor(c), 
                            disabledContainerColor: disabledContainerColor ?? FilledTonalButtonTokens.disabledContainerColor(c).copy(alpha: FilledTonalButtonTokens.disabledContainerOpacity), 
                            disabledContentColor: disabledContentColor ?? FilledTonalButtonTokens.disabledLabelTextColor(c).copy(alpha: FilledTonalButtonTokens.disabledLabelTextOpacity))
    }
    public static func outlinedButtonColors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> ButtonColors {
        let c = LocalMaterialColorScheme.current
        return ButtonColors(containerColor: containerColor ?? .clear, 
                            contentColor: contentColor ?? OutlinedButtonTokens.labelTextColor(c), 
                            disabledContainerColor: disabledContainerColor ?? .clear, 
                            disabledContentColor: disabledContentColor ?? OutlinedButtonTokens.disabledLabelTextColor(c).copy(alpha: OutlinedButtonTokens.disabledLabelTextOpacity))
    }
    public static func textButtonColors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> ButtonColors {
        let c = LocalMaterialColorScheme.current
        return ButtonColors(containerColor: containerColor ?? .clear, 
                            contentColor: contentColor ?? c.primary, 
                            disabledContainerColor: disabledContainerColor ?? .clear, 
                            disabledContentColor: disabledContentColor ?? TextButtonTokens.disabledLabelColor(c).copy(alpha: TextButtonTokens.disabledLabelOpacity))
    }
    public static func buttonElevation(defaultElevation: CGFloat? = nil, pressedElevation: CGFloat? = nil,
                                      focusedElevation: CGFloat? = nil, hoveredElevation: CGFloat? = nil,
                                      disabledElevation: CGFloat? = nil) -> ComponentElevation {
        ComponentElevation(defaultElevation: defaultElevation ?? FilledButtonTokens.containerElevation, pressedElevation: pressedElevation ?? FilledButtonTokens.pressedContainerElevation, focusedElevation: focusedElevation ?? FilledButtonTokens.focusedContainerElevation, hoveredElevation: hoveredElevation ?? FilledButtonTokens.hoveredContainerElevation, disabledElevation: disabledElevation ?? FilledButtonTokens.disabledContainerElevation).ignoringDrags()
    }
    public static func elevatedButtonElevation(defaultElevation: CGFloat? = nil, pressedElevation: CGFloat? = nil,
                                      focusedElevation: CGFloat? = nil, hoveredElevation: CGFloat? = nil,
                                      disabledElevation: CGFloat? = nil) -> ComponentElevation {
        ComponentElevation(defaultElevation: defaultElevation ?? ElevatedButtonTokens.containerElevation, pressedElevation: pressedElevation ?? ElevatedButtonTokens.pressedContainerElevation, focusedElevation: focusedElevation ?? ElevatedButtonTokens.focusedContainerElevation, hoveredElevation: hoveredElevation ?? ElevatedButtonTokens.hoveredContainerElevation, disabledElevation: disabledElevation ?? ElevatedButtonTokens.disabledContainerElevation).ignoringDrags()
    }
    public static func filledTonalButtonElevation(defaultElevation: CGFloat? = nil, pressedElevation: CGFloat? = nil,
                                      focusedElevation: CGFloat? = nil, hoveredElevation: CGFloat? = nil,
                                      disabledElevation: CGFloat? = nil) -> ComponentElevation {
        ComponentElevation(defaultElevation: defaultElevation ?? FilledTonalButtonTokens.containerElevation, pressedElevation: pressedElevation ?? FilledTonalButtonTokens.pressedContainerElevation, focusedElevation: focusedElevation ?? FilledTonalButtonTokens.focusContainerElevation, hoveredElevation: hoveredElevation ?? FilledTonalButtonTokens.hoverContainerElevation, disabledElevation: disabledElevation ?? 0).ignoringDrags()
    }
    public static func outlinedButtonBorder(enabled: Bool = true) -> BorderStroke {
        let c = OutlinedButtonTokens.outlineColor(LocalMaterialColorScheme.current)
        return BorderStroke(ButtonSmallTokens.outlinedOutlineWidth, enabled ? c : c.copy(alpha: OutlinedButtonTokens.disabledContainerOpacity))
    }
}
#endif
