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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// A chip that starts something to do with what is shown.
public func AssistChip(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, onLongClick: (() -> Void)? = nil, leadingIcon: (() -> Void)? = nil,
                       trailingIcon: (() -> Void)? = nil, shape: ClickableChipShape? = nil, colors: ClickableChipColors? = nil, scale: ClickableChipScale? = nil,
                       border: ClickableChipBorder? = nil, glow: ClickableChipGlow? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID,
                       line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, enabled, SameClosure(f: onLongClick), SameClosure(f: leadingIcon), SameClosure(f: trailingIcon),
                                              shape as Any, colors as Any, scale as Any, border as Any, glow as Any, interactionSource as Any, SameClosure(f: content)]) {
        Surface(onClick: onClick, modifier: modifier.semantics(file: file, line: line, column: column) { $0.role = .button }, onLongClick: onLongClick, enabled: enabled,
                shape: (shape ?? AssistChipDefaults.shape()).toClickableSurfaceShape(), colors: (colors ?? AssistChipDefaults.colors()).toClickableSurfaceColors(),
                scale: (scale ?? AssistChipDefaults.scale()).toClickableSurfaceScale(), border: (border ?? AssistChipDefaults.border()).toClickableSurfaceBorder(),
                glow: (glow ?? AssistChipDefaults.glow()).toClickableSurfaceGlow(), interactionSource: interactionSource, file: file, line: line, column: column) {
            ChipContent(content, MaterialThemeValues.typography.labelLarge, leadingIcon: leadingIcon, avatar: nil, trailingIcon: trailingIcon, minHeight: AssistChipDefaults.ContainerHeight)
        }
    }
}

/// A chip that switches a filter on and off.
public func FilterChip(selected: Bool, onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, onLongClick: (() -> Void)? = nil,
                       leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil, shape: SelectableChipShape? = nil, colors: SelectableChipColors? = nil,
                       scale: SelectableChipScale? = nil, border: SelectableChipBorder? = nil, glow: SelectableChipGlow? = nil, interactionSource: MutableInteractionSource? = nil,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), modifier, enabled, SameClosure(f: onLongClick), SameClosure(f: leadingIcon),
                                              SameClosure(f: trailingIcon), shape as Any, colors as Any, scale as Any, border as Any, glow as Any, interactionSource as Any,
                                              SameClosure(f: content)]) {
        Surface(selected: selected, onClick: onClick, modifier: modifier.semantics(file: file, line: line, column: column) { $0.role = .checkbox }, enabled: enabled,
                onLongClick: onLongClick, shape: (shape ?? FilterChipDefaults.shape()).toSelectableSurfaceShape(),
                colors: (colors ?? FilterChipDefaults.colors()).toSelectableSurfaceColors(), scale: (scale ?? FilterChipDefaults.scale()).toSelectableSurfaceScale(),
                border: (border ?? FilterChipDefaults.border()).toSelectableSurfaceBorder(), glow: (glow ?? FilterChipDefaults.glow()).toSelectableSurfaceGlow(),
                interactionSource: interactionSource, file: file, line: line, column: column) {
            ChipContent(content, MaterialThemeValues.typography.labelLarge, leadingIcon: leadingIcon, avatar: nil, trailingIcon: trailingIcon, minHeight: FilterChipDefaults.ContainerHeight)
        }
    }
}

/// A chip for something that was entered, such as a person.
public func InputChip(selected: Bool, onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, onLongClick: (() -> Void)? = nil,
                      leadingIcon: (() -> Void)? = nil, avatar: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil, shape: SelectableChipShape? = nil,
                      colors: SelectableChipColors? = nil, scale: SelectableChipScale? = nil, border: SelectableChipBorder? = nil, glow: SelectableChipGlow? = nil,
                      interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), modifier, enabled, SameClosure(f: onLongClick), SameClosure(f: leadingIcon),
                                              SameClosure(f: avatar), SameClosure(f: trailingIcon), shape as Any, colors as Any, scale as Any, border as Any, glow as Any,
                                              interactionSource as Any, SameClosure(f: content)]) {
        Surface(selected: selected, onClick: onClick, modifier: modifier.semantics(file: file, line: line, column: column) { $0.role = .checkbox }, enabled: enabled,
                onLongClick: onLongClick, shape: (shape ?? InputChipDefaults.shape(hasAvatar: avatar != nil)).toSelectableSurfaceShape(),
                colors: (colors ?? InputChipDefaults.colors()).toSelectableSurfaceColors(), scale: (scale ?? InputChipDefaults.scale()).toSelectableSurfaceScale(),
                border: (border ?? InputChipDefaults.border(hasAvatar: avatar != nil)).toSelectableSurfaceBorder(),
                glow: (glow ?? InputChipDefaults.glow()).toSelectableSurfaceGlow(), interactionSource: interactionSource, file: file, line: line, column: column) {
            ChipContent(content, MaterialThemeValues.typography.labelLarge, leadingIcon: leadingIcon, avatar: avatar, trailingIcon: trailingIcon, minHeight: InputChipDefaults.ContainerHeight)
        }
    }
}

/// A chip that offers something to choose.
public func SuggestionChip(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, onLongClick: (() -> Void)? = nil, shape: ClickableChipShape? = nil,
                           colors: ClickableChipColors? = nil, scale: ClickableChipScale? = nil, border: ClickableChipBorder? = nil, glow: ClickableChipGlow? = nil,
                           interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                           content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, enabled, SameClosure(f: onLongClick), shape as Any, colors as Any, scale as Any, border as Any,
                                              glow as Any, interactionSource as Any, SameClosure(f: content)]) {
        Surface(onClick: onClick, modifier: modifier.semantics(file: file, line: line, column: column) { $0.role = .button }, onLongClick: onLongClick, enabled: enabled,
                shape: (shape ?? SuggestionChipDefaults.shape()).toClickableSurfaceShape(), colors: (colors ?? SuggestionChipDefaults.colors()).toClickableSurfaceColors(),
                scale: (scale ?? SuggestionChipDefaults.scale()).toClickableSurfaceScale(), border: (border ?? SuggestionChipDefaults.border()).toClickableSurfaceBorder(),
                glow: (glow ?? SuggestionChipDefaults.glow()).toClickableSurfaceGlow(), interactionSource: interactionSource, file: file, line: line, column: column) {
            ChipContent(content, MaterialThemeValues.typography.labelLarge, leadingIcon: nil, avatar: nil, trailingIcon: nil, minHeight: SuggestionChipDefaults.ContainerHeight)
        }
    }
}

private func ChipContent(_ label: () -> Void, _ labelTextStyle: TextStyle, leadingIcon: (() -> Void)?, avatar: (() -> Void)?, trailingIcon: (() -> Void)?, minHeight: CGFloat) {
    Row(.defaultMinSize(minHeight: minHeight).padding(chipPadding(hasAvatar: avatar != nil, hasLeadingIcon: leadingIcon != nil, hasTrailingIcon: trailingIcon != nil)), verticalAlignment: .center) {
        AnimatedVisibility(avatar != nil, enter: fadeIn() + expandIn(), exit: shrinkOut() + fadeOut()) { _ in
            Row { avatar?(); Spacer(.width(HorizontalElementsPadding)) }
        }
        AnimatedVisibility(leadingIcon != nil, enter: fadeIn() + expandIn(), exit: shrinkOut() + fadeOut()) { _ in
            Row { leadingIcon?(); Spacer(.width(HorizontalElementsPadding)) }
        }
        CompositionLocalProvider(LocalTextStyle.provides(labelTextStyle), content: label)
        if let trailingIcon {
            Spacer(.width(HorizontalElementsPadding))
            trailingIcon()
        }
    }
}

private func chipPadding(hasAvatar: Bool, hasLeadingIcon: Bool, hasTrailingIcon: Bool) -> EdgeInsets {
    let vertical: CGFloat = hasAvatar ? 4 : 8
    return EdgeInsets(start: hasAvatar ? 4 : hasLeadingIcon ? 12 : 16, top: vertical, end: hasTrailingIcon ? 12 : 16, bottom: vertical)
}

public enum AssistChipDefaults {
    public static let ContainerHeight: CGFloat = 36
    public static let IconSize: CGFloat = 18
    public static let ContainerShape = RoundedCornerShape(8)
    static let DisabledBackgroundColorOpacity: Float = 0.2
    static let DisabledContentColorOpacity: Float = 0.8
    public static func shape(shape: Shape? = nil, focusedShape: Shape? = nil, pressedShape: Shape? = nil, disabledShape: Shape? = nil,
            focusedDisabledShape: Shape? = nil) -> ClickableChipShape {
        let shape = shape ?? ContainerShape
        let focusedShape = focusedShape ?? shape
        let pressedShape = pressedShape ?? shape
        let disabledShape = disabledShape ?? shape
        let focusedDisabledShape = focusedDisabledShape ?? disabledShape
        return ClickableChipShape(shape: shape, focusedShape: focusedShape, pressedShape: pressedShape, disabledShape: disabledShape, focusedDisabledShape: focusedDisabledShape)
    }
    public static func colors(containerColor: Color = Color.clear, contentColor: Color? = nil, focusedContainerColor: Color? = nil, focusedContentColor: Color? = nil,
            pressedContainerColor: Color? = nil, pressedContentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> ClickableChipColors {
        let contentColor = contentColor ?? MaterialThemeValues.colorScheme.onSurfaceVariant
        let focusedContainerColor = focusedContainerColor ?? MaterialThemeValues.colorScheme.onSurface
        let focusedContentColor = focusedContentColor ?? MaterialThemeValues.colorScheme.inverseOnSurface
        let pressedContainerColor = pressedContainerColor ?? MaterialThemeValues.colorScheme.onSurfaceVariant
        let pressedContentColor = pressedContentColor ?? MaterialThemeValues.colorScheme.surface
        let disabledContainerColor = disabledContainerColor ?? MaterialThemeValues.colorScheme.surfaceVariant.copy(alpha: DisabledBackgroundColorOpacity)
        let disabledContentColor = disabledContentColor ?? MaterialThemeValues.colorScheme.border.copy(alpha: DisabledContentColorOpacity)
        return ClickableChipColors(containerColor: containerColor, contentColor: contentColor, focusedContainerColor: focusedContainerColor, focusedContentColor: focusedContentColor,
                pressedContainerColor: pressedContainerColor, pressedContentColor: pressedContentColor, disabledContainerColor: disabledContainerColor,
                disabledContentColor: disabledContentColor)
    }
    public static func scale(scale: CGFloat = 1, focusedScale: CGFloat = 1.1, pressedScale: CGFloat? = nil, disabledScale: CGFloat? = nil,
            focusedDisabledScale: CGFloat? = nil) -> ClickableChipScale {
        let pressedScale = pressedScale ?? scale
        let disabledScale = disabledScale ?? scale
        let focusedDisabledScale = focusedDisabledScale ?? disabledScale
        return ClickableChipScale(scale: scale, focusedScale: focusedScale, pressedScale: pressedScale, disabledScale: disabledScale, focusedDisabledScale: focusedDisabledScale)
    }
    public static func border(border: Border? = nil, focusedBorder: Border = Border.None, pressedBorder: Border? = nil, disabledBorder: Border? = nil,
            focusedDisabledBorder: Border? = nil) -> ClickableChipBorder {
        let border = border ?? Border(border: BorderStroke(1, MaterialThemeValues.colorScheme.border), shape: ContainerShape)
        let pressedBorder = pressedBorder ?? focusedBorder
        let disabledBorder = disabledBorder ?? Border(border: BorderStroke(1, MaterialThemeValues.colorScheme.surfaceVariant), shape: ContainerShape)
        let focusedDisabledBorder = focusedDisabledBorder ?? border
        return ClickableChipBorder(border: border, focusedBorder: focusedBorder, pressedBorder: pressedBorder, disabledBorder: disabledBorder,
                focusedDisabledBorder: focusedDisabledBorder)
    }
    public static func glow(glow: Glow = Glow.None, focusedGlow: Glow? = nil, pressedGlow: Glow? = nil) -> ClickableChipGlow {
        let focusedGlow = focusedGlow ?? glow
        let pressedGlow = pressedGlow ?? glow
        return ClickableChipGlow(glow: glow, focusedGlow: focusedGlow, pressedGlow: pressedGlow)
    }
}

public enum FilterChipDefaults {
    public static let ContainerHeight: CGFloat = 36
    public static let IconSize: CGFloat = 18
    public static let ContainerShape = RoundedCornerShape(8)
    static let SelectedBackgroundColorOpacity: Float = 0.4
    static let DisabledBackgroundColorOpacity: Float = 0.2
    static let DisabledContentColorOpacity: Float = 0.8
    public static func shape(shape: Shape? = nil, focusedShape: Shape? = nil, pressedShape: Shape? = nil, selectedShape: Shape? = nil, disabledShape: Shape? = nil,
            focusedSelectedShape: Shape? = nil, focusedDisabledShape: Shape? = nil, pressedSelectedShape: Shape? = nil, selectedDisabledShape: Shape? = nil,
            focusedSelectedDisabledShape: Shape? = nil) -> SelectableChipShape {
        let shape = shape ?? ContainerShape
        let focusedShape = focusedShape ?? shape
        let pressedShape = pressedShape ?? shape
        let selectedShape = selectedShape ?? shape
        let disabledShape = disabledShape ?? shape
        let focusedSelectedShape = focusedSelectedShape ?? shape
        let focusedDisabledShape = focusedDisabledShape ?? disabledShape
        let pressedSelectedShape = pressedSelectedShape ?? shape
        let selectedDisabledShape = selectedDisabledShape ?? disabledShape
        let focusedSelectedDisabledShape = focusedSelectedDisabledShape ?? disabledShape
        return SelectableChipShape(shape: shape, focusedShape: focusedShape, pressedShape: pressedShape, selectedShape: selectedShape, disabledShape: disabledShape,
                focusedSelectedShape: focusedSelectedShape, focusedDisabledShape: focusedDisabledShape, pressedSelectedShape: pressedSelectedShape,
                selectedDisabledShape: selectedDisabledShape, focusedSelectedDisabledShape: focusedSelectedDisabledShape)
    }
    public static func colors(containerColor: Color = Color.clear, contentColor: Color? = nil, focusedContainerColor: Color? = nil, focusedContentColor: Color? = nil,
            pressedContainerColor: Color? = nil, pressedContentColor: Color? = nil, selectedContainerColor: Color? = nil, selectedContentColor: Color? = nil,
            disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil, focusedSelectedContainerColor: Color? = nil, focusedSelectedContentColor: Color? = nil,
            pressedSelectedContainerColor: Color? = nil, pressedSelectedContentColor: Color? = nil) -> SelectableChipColors {
        let contentColor = contentColor ?? MaterialThemeValues.colorScheme.onSurfaceVariant
        let focusedContainerColor = focusedContainerColor ?? MaterialThemeValues.colorScheme.onSurface
        let focusedContentColor = focusedContentColor ?? MaterialThemeValues.colorScheme.inverseOnSurface
        let pressedContainerColor = pressedContainerColor ?? MaterialThemeValues.colorScheme.onSurfaceVariant
        let pressedContentColor = pressedContentColor ?? MaterialThemeValues.colorScheme.surface
        let selectedContainerColor = selectedContainerColor ?? MaterialThemeValues.colorScheme.secondaryContainer.copy(alpha: SelectedBackgroundColorOpacity)
        let selectedContentColor = selectedContentColor ?? MaterialThemeValues.colorScheme.onSecondaryContainer
        let disabledContainerColor = disabledContainerColor ?? MaterialThemeValues.colorScheme.surfaceVariant.copy(alpha: DisabledBackgroundColorOpacity)
        let disabledContentColor = disabledContentColor ?? MaterialThemeValues.colorScheme.border.copy(alpha: DisabledContentColorOpacity)
        let focusedSelectedContainerColor = focusedSelectedContainerColor ?? MaterialThemeValues.colorScheme.onPrimaryContainer
        let focusedSelectedContentColor = focusedSelectedContentColor ?? MaterialThemeValues.colorScheme.onPrimary
        let pressedSelectedContainerColor = pressedSelectedContainerColor ?? MaterialThemeValues.colorScheme.secondary
        let pressedSelectedContentColor = pressedSelectedContentColor ?? MaterialThemeValues.colorScheme.onSecondary
        return SelectableChipColors(containerColor: containerColor, contentColor: contentColor, focusedContainerColor: focusedContainerColor, focusedContentColor: focusedContentColor,
                pressedContainerColor: pressedContainerColor, pressedContentColor: pressedContentColor, selectedContainerColor: selectedContainerColor,
                selectedContentColor: selectedContentColor, disabledContainerColor: disabledContainerColor, disabledContentColor: disabledContentColor,
                focusedSelectedContainerColor: focusedSelectedContainerColor, focusedSelectedContentColor: focusedSelectedContentColor,
                pressedSelectedContainerColor: pressedSelectedContainerColor, pressedSelectedContentColor: pressedSelectedContentColor)
    }
    public static func scale(scale: CGFloat = 1, focusedScale: CGFloat = 1.1, pressedScale: CGFloat? = nil, selectedScale: CGFloat? = nil, disabledScale: CGFloat? = nil,
            focusedSelectedScale: CGFloat? = nil, focusedDisabledScale: CGFloat? = nil, pressedSelectedScale: CGFloat? = nil, selectedDisabledScale: CGFloat? = nil,
            focusedSelectedDisabledScale: CGFloat? = nil) -> SelectableChipScale {
        let pressedScale = pressedScale ?? scale
        let selectedScale = selectedScale ?? scale
        let disabledScale = disabledScale ?? scale
        let focusedSelectedScale = focusedSelectedScale ?? focusedScale
        let focusedDisabledScale = focusedDisabledScale ?? disabledScale
        let pressedSelectedScale = pressedSelectedScale ?? scale
        let selectedDisabledScale = selectedDisabledScale ?? disabledScale
        let focusedSelectedDisabledScale = focusedSelectedDisabledScale ?? disabledScale
        return SelectableChipScale(scale: scale, focusedScale: focusedScale, pressedScale: pressedScale, selectedScale: selectedScale, disabledScale: disabledScale,
                focusedSelectedScale: focusedSelectedScale, focusedDisabledScale: focusedDisabledScale, pressedSelectedScale: pressedSelectedScale,
                selectedDisabledScale: selectedDisabledScale, focusedSelectedDisabledScale: focusedSelectedDisabledScale)
    }
    public static func border(border: Border? = nil, focusedBorder: Border = Border.None, pressedBorder: Border? = nil, selectedBorder: Border? = nil, disabledBorder: Border? = nil,
            focusedSelectedBorder: Border? = nil, focusedDisabledBorder: Border? = nil, pressedSelectedBorder: Border = Border.None, selectedDisabledBorder: Border = Border.None,
            focusedSelectedDisabledBorder: Border? = nil) -> SelectableChipBorder {
        let border = border ?? Border(border: BorderStroke(1, MaterialThemeValues.colorScheme.border), shape: ContainerShape)
        let pressedBorder = pressedBorder ?? focusedBorder
        let selectedBorder = selectedBorder ?? Border(border: BorderStroke(1, MaterialThemeValues.colorScheme.secondary), shape: ContainerShape)
        let disabledBorder = disabledBorder ?? Border(border: BorderStroke(1, MaterialThemeValues.colorScheme.surfaceVariant), shape: ContainerShape)
        let focusedSelectedBorder = focusedSelectedBorder ?? Border(border: BorderStroke(1.1, MaterialThemeValues.colorScheme.onPrimaryContainer), shape: ContainerShape)
        let focusedDisabledBorder = focusedDisabledBorder ?? border
        let focusedSelectedDisabledBorder = focusedSelectedDisabledBorder ?? border
        return SelectableChipBorder(border: border, focusedBorder: focusedBorder, pressedBorder: pressedBorder, selectedBorder: selectedBorder, disabledBorder: disabledBorder,
                focusedSelectedBorder: focusedSelectedBorder, focusedDisabledBorder: focusedDisabledBorder, pressedSelectedBorder: pressedSelectedBorder,
                selectedDisabledBorder: selectedDisabledBorder, focusedSelectedDisabledBorder: focusedSelectedDisabledBorder)
    }
    public static func glow(glow: Glow = Glow.None, focusedGlow: Glow? = nil, pressedGlow: Glow? = nil, selectedGlow: Glow? = nil, focusedSelectedGlow: Glow? = nil,
            pressedSelectedGlow: Glow? = nil) -> SelectableChipGlow {
        let focusedGlow = focusedGlow ?? glow
        let pressedGlow = pressedGlow ?? glow
        let selectedGlow = selectedGlow ?? glow
        let focusedSelectedGlow = focusedSelectedGlow ?? focusedGlow
        let pressedSelectedGlow = pressedSelectedGlow ?? glow
        return SelectableChipGlow(glow: glow, focusedGlow: focusedGlow, pressedGlow: pressedGlow, selectedGlow: selectedGlow, focusedSelectedGlow: focusedSelectedGlow,
                pressedSelectedGlow: pressedSelectedGlow)
    }
}

public enum InputChipDefaults {
    public static let ContainerHeight: CGFloat = 36
    public static let IconSize: CGFloat = 18
    public static let AvatarSize: CGFloat = 28
    public static let ContainerShape = RoundedCornerShape(8)
    public static let ContainerShapeWithAvatar = RoundedCornerShape(36)
    static let SelectedBackgroundColorOpacity: Float = 0.4
    static let DisabledBackgroundColorOpacity: Float = 0.2
    static let DisabledContentColorOpacity: Float = 0.8
    public static func shape(hasAvatar: Bool, shape: Shape? = nil, focusedShape: Shape? = nil, pressedShape: Shape? = nil, selectedShape: Shape? = nil, disabledShape: Shape? = nil,
            focusedSelectedShape: Shape? = nil, focusedDisabledShape: Shape? = nil, pressedSelectedShape: Shape? = nil, selectedDisabledShape: Shape? = nil,
            focusedSelectedDisabledShape: Shape? = nil) -> SelectableChipShape {
        let shape = shape ?? (hasAvatar ? ContainerShapeWithAvatar : ContainerShape)
        let focusedShape = focusedShape ?? shape
        let pressedShape = pressedShape ?? shape
        let selectedShape = selectedShape ?? shape
        let disabledShape = disabledShape ?? shape
        let focusedSelectedShape = focusedSelectedShape ?? shape
        let focusedDisabledShape = focusedDisabledShape ?? disabledShape
        let pressedSelectedShape = pressedSelectedShape ?? shape
        let selectedDisabledShape = selectedDisabledShape ?? disabledShape
        let focusedSelectedDisabledShape = focusedSelectedDisabledShape ?? disabledShape
        return SelectableChipShape(shape: shape, focusedShape: focusedShape, pressedShape: pressedShape, selectedShape: selectedShape, disabledShape: disabledShape,
                focusedSelectedShape: focusedSelectedShape, focusedDisabledShape: focusedDisabledShape, pressedSelectedShape: pressedSelectedShape,
                selectedDisabledShape: selectedDisabledShape, focusedSelectedDisabledShape: focusedSelectedDisabledShape)
    }
    public static func colors(containerColor: Color = Color.clear, contentColor: Color? = nil, focusedContainerColor: Color? = nil, focusedContentColor: Color? = nil,
            pressedContainerColor: Color? = nil, pressedContentColor: Color? = nil, selectedContainerColor: Color? = nil, selectedContentColor: Color? = nil,
            disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil, focusedSelectedContainerColor: Color? = nil, focusedSelectedContentColor: Color? = nil,
            pressedSelectedContainerColor: Color? = nil, pressedSelectedContentColor: Color? = nil) -> SelectableChipColors {
        let contentColor = contentColor ?? MaterialThemeValues.colorScheme.onSurfaceVariant
        let focusedContainerColor = focusedContainerColor ?? MaterialThemeValues.colorScheme.onSurface
        let focusedContentColor = focusedContentColor ?? MaterialThemeValues.colorScheme.inverseOnSurface
        let pressedContainerColor = pressedContainerColor ?? MaterialThemeValues.colorScheme.onSurfaceVariant
        let pressedContentColor = pressedContentColor ?? MaterialThemeValues.colorScheme.surface
        let selectedContainerColor = selectedContainerColor ?? MaterialThemeValues.colorScheme.secondaryContainer.copy(alpha: SelectedBackgroundColorOpacity)
        let selectedContentColor = selectedContentColor ?? MaterialThemeValues.colorScheme.onSecondaryContainer
        let disabledContainerColor = disabledContainerColor ?? MaterialThemeValues.colorScheme.surfaceVariant.copy(alpha: DisabledBackgroundColorOpacity)
        let disabledContentColor = disabledContentColor ?? MaterialThemeValues.colorScheme.border.copy(alpha: DisabledContentColorOpacity)
        let focusedSelectedContainerColor = focusedSelectedContainerColor ?? MaterialThemeValues.colorScheme.onPrimaryContainer
        let focusedSelectedContentColor = focusedSelectedContentColor ?? MaterialThemeValues.colorScheme.onPrimary
        let pressedSelectedContainerColor = pressedSelectedContainerColor ?? MaterialThemeValues.colorScheme.secondary
        let pressedSelectedContentColor = pressedSelectedContentColor ?? MaterialThemeValues.colorScheme.onSecondary
        return SelectableChipColors(containerColor: containerColor, contentColor: contentColor, focusedContainerColor: focusedContainerColor, focusedContentColor: focusedContentColor,
                pressedContainerColor: pressedContainerColor, pressedContentColor: pressedContentColor, selectedContainerColor: selectedContainerColor,
                selectedContentColor: selectedContentColor, disabledContainerColor: disabledContainerColor, disabledContentColor: disabledContentColor,
                focusedSelectedContainerColor: focusedSelectedContainerColor, focusedSelectedContentColor: focusedSelectedContentColor,
                pressedSelectedContainerColor: pressedSelectedContainerColor, pressedSelectedContentColor: pressedSelectedContentColor)
    }
    public static func scale(scale: CGFloat = 1, focusedScale: CGFloat = 1.1, pressedScale: CGFloat? = nil, selectedScale: CGFloat? = nil, disabledScale: CGFloat? = nil,
            focusedSelectedScale: CGFloat? = nil, focusedDisabledScale: CGFloat? = nil, pressedSelectedScale: CGFloat? = nil, selectedDisabledScale: CGFloat? = nil,
            focusedSelectedDisabledScale: CGFloat? = nil) -> SelectableChipScale {
        let pressedScale = pressedScale ?? scale
        let selectedScale = selectedScale ?? scale
        let disabledScale = disabledScale ?? scale
        let focusedSelectedScale = focusedSelectedScale ?? focusedScale
        let focusedDisabledScale = focusedDisabledScale ?? disabledScale
        let pressedSelectedScale = pressedSelectedScale ?? scale
        let selectedDisabledScale = selectedDisabledScale ?? disabledScale
        let focusedSelectedDisabledScale = focusedSelectedDisabledScale ?? disabledScale
        return SelectableChipScale(scale: scale, focusedScale: focusedScale, pressedScale: pressedScale, selectedScale: selectedScale, disabledScale: disabledScale,
                focusedSelectedScale: focusedSelectedScale, focusedDisabledScale: focusedDisabledScale, pressedSelectedScale: pressedSelectedScale,
                selectedDisabledScale: selectedDisabledScale, focusedSelectedDisabledScale: focusedSelectedDisabledScale)
    }
    public static func border(hasAvatar: Bool, border: Border? = nil, focusedBorder: Border = Border.None, pressedBorder: Border? = nil, selectedBorder: Border? = nil,
            disabledBorder: Border? = nil, focusedSelectedBorder: Border? = nil, focusedDisabledBorder: Border? = nil, pressedSelectedBorder: Border = Border.None,
            selectedDisabledBorder: Border = Border.None, focusedSelectedDisabledBorder: Border? = nil) -> SelectableChipBorder {
        let border = border ?? Border(border: BorderStroke(1, MaterialThemeValues.colorScheme.border), shape: (hasAvatar ? ContainerShapeWithAvatar : ContainerShape))
        let pressedBorder = pressedBorder ?? focusedBorder
        let selectedBorder = selectedBorder ?? Border(border: BorderStroke(1, MaterialThemeValues.colorScheme.secondary), shape: (hasAvatar ? ContainerShapeWithAvatar : ContainerShape))
        let disabledBorder = disabledBorder ?? Border(border: BorderStroke(1, MaterialThemeValues.colorScheme.surfaceVariant), shape: (hasAvatar ? ContainerShapeWithAvatar : ContainerShape))
        let focusedSelectedBorder = focusedSelectedBorder ?? Border(border: BorderStroke(1.1, MaterialThemeValues.colorScheme.onPrimaryContainer), shape: (hasAvatar ? ContainerShapeWithAvatar : ContainerShape))
        let focusedDisabledBorder = focusedDisabledBorder ?? border
        let focusedSelectedDisabledBorder = focusedSelectedDisabledBorder ?? border
        return SelectableChipBorder(border: border, focusedBorder: focusedBorder, pressedBorder: pressedBorder, selectedBorder: selectedBorder, disabledBorder: disabledBorder,
                focusedSelectedBorder: focusedSelectedBorder, focusedDisabledBorder: focusedDisabledBorder, pressedSelectedBorder: pressedSelectedBorder,
                selectedDisabledBorder: selectedDisabledBorder, focusedSelectedDisabledBorder: focusedSelectedDisabledBorder)
    }
    public static func glow(glow: Glow = Glow.None, focusedGlow: Glow? = nil, pressedGlow: Glow? = nil, selectedGlow: Glow? = nil, focusedSelectedGlow: Glow? = nil,
            pressedSelectedGlow: Glow? = nil) -> SelectableChipGlow {
        let focusedGlow = focusedGlow ?? glow
        let pressedGlow = pressedGlow ?? glow
        let selectedGlow = selectedGlow ?? glow
        let focusedSelectedGlow = focusedSelectedGlow ?? focusedGlow
        let pressedSelectedGlow = pressedSelectedGlow ?? glow
        return SelectableChipGlow(glow: glow, focusedGlow: focusedGlow, pressedGlow: pressedGlow, selectedGlow: selectedGlow, focusedSelectedGlow: focusedSelectedGlow,
                pressedSelectedGlow: pressedSelectedGlow)
    }
}

public enum SuggestionChipDefaults {
    public static let ContainerHeight: CGFloat = 36
    public static let ContainerShape = RoundedCornerShape(8)
    static let DisabledBackgroundColorOpacity: Float = 0.2
    static let DisabledContentColorOpacity: Float = 0.8
    public static func shape(shape: Shape? = nil, focusedShape: Shape? = nil, pressedShape: Shape? = nil, disabledShape: Shape? = nil,
            focusedDisabledShape: Shape? = nil) -> ClickableChipShape {
        let shape = shape ?? ContainerShape
        let focusedShape = focusedShape ?? shape
        let pressedShape = pressedShape ?? shape
        let disabledShape = disabledShape ?? shape
        let focusedDisabledShape = focusedDisabledShape ?? disabledShape
        return ClickableChipShape(shape: shape, focusedShape: focusedShape, pressedShape: pressedShape, disabledShape: disabledShape, focusedDisabledShape: focusedDisabledShape)
    }
    public static func colors(containerColor: Color = Color.clear, contentColor: Color? = nil, focusedContainerColor: Color? = nil, focusedContentColor: Color? = nil,
            pressedContainerColor: Color? = nil, pressedContentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> ClickableChipColors {
        let contentColor = contentColor ?? MaterialThemeValues.colorScheme.onSurfaceVariant
        let focusedContainerColor = focusedContainerColor ?? MaterialThemeValues.colorScheme.onSurface
        let focusedContentColor = focusedContentColor ?? MaterialThemeValues.colorScheme.inverseOnSurface
        let pressedContainerColor = pressedContainerColor ?? MaterialThemeValues.colorScheme.onSurfaceVariant
        let pressedContentColor = pressedContentColor ?? MaterialThemeValues.colorScheme.surface
        let disabledContainerColor = disabledContainerColor ?? MaterialThemeValues.colorScheme.surfaceVariant.copy(alpha: DisabledBackgroundColorOpacity)
        let disabledContentColor = disabledContentColor ?? MaterialThemeValues.colorScheme.border.copy(alpha: DisabledContentColorOpacity)
        return ClickableChipColors(containerColor: containerColor, contentColor: contentColor, focusedContainerColor: focusedContainerColor, focusedContentColor: focusedContentColor,
                pressedContainerColor: pressedContainerColor, pressedContentColor: pressedContentColor, disabledContainerColor: disabledContainerColor,
                disabledContentColor: disabledContentColor)
    }
    public static func scale(scale: CGFloat = 1, focusedScale: CGFloat = 1.1, pressedScale: CGFloat? = nil, disabledScale: CGFloat? = nil,
            focusedDisabledScale: CGFloat? = nil) -> ClickableChipScale {
        let pressedScale = pressedScale ?? scale
        let disabledScale = disabledScale ?? scale
        let focusedDisabledScale = focusedDisabledScale ?? disabledScale
        return ClickableChipScale(scale: scale, focusedScale: focusedScale, pressedScale: pressedScale, disabledScale: disabledScale, focusedDisabledScale: focusedDisabledScale)
    }
    public static func border(border: Border? = nil, focusedBorder: Border = Border.None, pressedBorder: Border? = nil, disabledBorder: Border? = nil,
            focusedDisabledBorder: Border? = nil) -> ClickableChipBorder {
        let border = border ?? Border(border: BorderStroke(1, MaterialThemeValues.colorScheme.border), shape: ContainerShape)
        let pressedBorder = pressedBorder ?? focusedBorder
        let disabledBorder = disabledBorder ?? Border(border: BorderStroke(1, MaterialThemeValues.colorScheme.surfaceVariant), shape: ContainerShape)
        let focusedDisabledBorder = focusedDisabledBorder ?? border
        return ClickableChipBorder(border: border, focusedBorder: focusedBorder, pressedBorder: pressedBorder, disabledBorder: disabledBorder,
                focusedDisabledBorder: focusedDisabledBorder)
    }
    public static func glow(glow: Glow = Glow.None, focusedGlow: Glow? = nil, pressedGlow: Glow? = nil) -> ClickableChipGlow {
        let focusedGlow = focusedGlow ?? glow
        let pressedGlow = pressedGlow ?? glow
        return ClickableChipGlow(glow: glow, focusedGlow: focusedGlow, pressedGlow: pressedGlow)
    }
}

let HorizontalElementsPadding: CGFloat = 8
#endif
