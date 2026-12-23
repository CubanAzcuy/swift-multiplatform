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
// Modified for MetalCompose: translated to Swift. Not here yet: the expressive sizes, and shapes that change while pressed.
#if os(Android)
import ComposeFoundation
import MetalComposeRuntime

/// The colours of a button's container and content, enabled and not.
public struct ButtonColors: Equatable {
    public var containerColor, contentColor, disabledContainerColor, disabledContentColor: Color
    public init(containerColor: Color, contentColor: Color, disabledContainerColor: Color, disabledContentColor: Color) {
        self.containerColor = containerColor; self.contentColor = contentColor; self.disabledContainerColor = disabledContainerColor; self.disabledContentColor = disabledContentColor
    }
}

/// A filled button, for the most important action.
public func Button(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape? = nil, colors: ButtonColors? = nil,
                   elevation: ComponentElevation? = ButtonDefaults.buttonElevation(), border: BorderStroke? = nil, contentPadding: EdgeInsets = ButtonDefaults.ContentPadding,
                   interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    button(onClick, modifier, enabled, shape, colors ?? ButtonDefaults.buttonColors(), elevation, border, contentPadding, interactionSource, file, line, column, content)
}

/// A button with a shadow.
public func ElevatedButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape? = nil, colors: ButtonColors? = nil,
                           elevation: ComponentElevation? = ButtonDefaults.elevatedButtonElevation(), border: BorderStroke? = nil, contentPadding: EdgeInsets = ButtonDefaults.ContentPadding,
                           interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    button(onClick, modifier, enabled, shape, colors ?? ButtonDefaults.elevatedButtonColors(), elevation, border, contentPadding, interactionSource, file, line, column, content)
}

/// A filled button in a quieter colour.
public func FilledTonalButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape? = nil, colors: ButtonColors? = nil,
                              elevation: ComponentElevation? = ButtonDefaults.filledTonalButtonElevation(), border: BorderStroke? = nil, contentPadding: EdgeInsets = ButtonDefaults.ContentPadding,
                              interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    button(onClick, modifier, enabled, shape, colors ?? ButtonDefaults.filledTonalButtonColors(), elevation, border, contentPadding, interactionSource, file, line, column, content)
}

/// A button with a line around it.
public func OutlinedButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape? = nil, colors: ButtonColors? = nil,
                           elevation: ComponentElevation? = nil, border: BorderStroke? = nil, contentPadding: EdgeInsets = ButtonDefaults.ContentPadding,
                           interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    button(onClick, modifier, enabled, shape, colors ?? ButtonDefaults.outlinedButtonColors(), elevation, border ?? ButtonDefaults.outlinedButtonBorder(enabled: enabled), contentPadding, interactionSource, file, line, column, content)
}

/// A button that is only its text.
public func TextButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape? = nil, colors: ButtonColors? = nil,
                       elevation: ComponentElevation? = nil, border: BorderStroke? = nil, contentPadding: EdgeInsets = ButtonDefaults.TextButtonContentPadding,
                       interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    button(onClick, modifier, enabled, shape, colors ?? ButtonDefaults.textButtonColors(), elevation, border, contentPadding, interactionSource, file, line, column, content)
}

private func button(_ onClick: @escaping () -> Void, _ modifier: Modifier, _ enabled: Bool, _ shape: Shape?, _ colors: ButtonColors, _ elevation: ComponentElevation?, _ border: BorderStroke?,
                    _ padding: EdgeInsets, _ given: MutableInteractionSource?, _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping () -> Void) {
    let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = given ?? own
    let ink = enabled ? colors.contentColor : colors.disabledContentColor
    let height = elevation?.shadowElevation(enabled: enabled, source, file: file, line: line, column: column) ?? 0
    clickableSurface(onClick, modifier, enabled, .button, shape ?? ButtonDefaults.shape, enabled ? colors.containerColor : colors.disabledContainerColor, ink, 0, height, border, source, file, line, column) {
        ProvideTextStyle(LocalMaterialTypography.current.labelLarge) {
            Row(Modifier.empty.defaultMinSize(minWidth: ButtonDefaults.MinWidth, minHeight: ButtonDefaults.MinHeight).padding(padding),
                horizontalArrangement: .center, verticalAlignment: .center, content: content)
        }
    }
}

public enum ButtonDefaults {
    public static let ContentPadding = EdgeInsets(horizontal: 24, vertical: 8)
    public static let ButtonWithIconContentPadding = EdgeInsets(left: 16, top: 8, right: 24, bottom: 8)
    public static let TextButtonContentPadding = EdgeInsets(horizontal: 12, vertical: 8)
    public static let TextButtonWithIconContentPadding = EdgeInsets(left: 12, top: 8, right: 16, bottom: 8)
    public static let MinWidth: CGFloat = 58, MinHeight = ButtonSmallTokens.containerHeight, IconSize: CGFloat = 18, IconSpacing = ButtonSmallTokens.iconLabelSpace
    public static var shape: Shape { ButtonSmallTokens.containerShapeRound(LocalMaterialShapes.current) }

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
    public static func buttonElevation() -> ComponentElevation {
        ComponentElevation(defaultElevation: FilledButtonTokens.containerElevation, pressedElevation: FilledButtonTokens.pressedContainerElevation, focusedElevation: FilledButtonTokens.focusedContainerElevation,
                           hoveredElevation: FilledButtonTokens.hoveredContainerElevation, disabledElevation: FilledButtonTokens.disabledContainerElevation)
    }
    public static func elevatedButtonElevation() -> ComponentElevation {
        ComponentElevation(defaultElevation: ElevatedButtonTokens.containerElevation, pressedElevation: ElevatedButtonTokens.pressedContainerElevation, focusedElevation: ElevatedButtonTokens.focusedContainerElevation,
                           hoveredElevation: ElevatedButtonTokens.hoveredContainerElevation, disabledElevation: ElevatedButtonTokens.disabledContainerElevation)
    }
    public static func filledTonalButtonElevation() -> ComponentElevation {
        ComponentElevation(defaultElevation: FilledTonalButtonTokens.containerElevation, pressedElevation: FilledTonalButtonTokens.pressedContainerElevation, focusedElevation: FilledTonalButtonTokens.focusContainerElevation,
                           hoveredElevation: FilledTonalButtonTokens.hoverContainerElevation, disabledElevation: 0)
    }
    public static func outlinedButtonBorder(enabled: Bool = true) -> BorderStroke {
        let c = OutlinedButtonTokens.outlineColor(LocalMaterialColorScheme.current)
        return BorderStroke(ButtonSmallTokens.outlinedOutlineWidth, enabled ? c : c.copy(alpha: OutlinedButtonTokens.disabledContainerOpacity))
    }
}
#endif
