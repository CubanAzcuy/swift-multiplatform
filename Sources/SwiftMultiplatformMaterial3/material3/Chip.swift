/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; the four kinds' functions and defaults were written by script.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// Something the app can do for the user next, usually with an icon.
@_disfavoredOverload
public func AssistChip(onClick: @escaping () -> Void, label: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil, shape: Shape? = nil, colors: ChipColors? = nil,
        elevation: ComponentElevation? = AssistChipDefaults.assistChipElevation(), border: BorderStroke? = .unspecified, horizontalArrangement: ChipArrangement? = nil, contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil,
        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), SameClosure(f: label), modifier, enabled, SameClosure(f: leadingIcon), SameClosure(f: trailingIcon), shape as Any, colors as Any, elevation as Any, border as Any, horizontalArrangement as Any, contentPadding as Any, interactionSource as Any]) {
        chip(onClick, modifier, enabled, label, AssistChipTokens.labelTextFont(LocalMaterialTypography.current), leadingIcon, trailingIcon, shape ?? AssistChipDefaults.shape, colors ?? AssistChipDefaults.assistChipColors(), elevation, border.orDefault(AssistChipDefaults.assistChipBorder(enabled: enabled)),
             horizontalArrangement ?? ChipArrangement(8), contentPadding ?? AssistChipDefaults.ContentPadding, interactionSource, file, line, column)
    }
}

public func ElevatedAssistChip(onClick: @escaping () -> Void, label: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil, shape: Shape? = nil, colors: ChipColors? = nil,
        elevation: ComponentElevation? = AssistChipDefaults.elevatedAssistChipElevation(), border: BorderStroke? = nil, horizontalArrangement: ChipArrangement? = nil, contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil,
        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), SameClosure(f: label), modifier, enabled, SameClosure(f: leadingIcon), SameClosure(f: trailingIcon), shape as Any, colors as Any, elevation as Any, border as Any, horizontalArrangement as Any, contentPadding as Any, interactionSource as Any]) {
        chip(onClick, modifier, enabled, label, AssistChipTokens.labelTextFont(LocalMaterialTypography.current), leadingIcon, trailingIcon, shape ?? AssistChipDefaults.shape, colors ?? AssistChipDefaults.elevatedAssistChipColors(), elevation, border,
             horizontalArrangement ?? ChipArrangement(8), contentPadding ?? AssistChipDefaults.ContentPadding, interactionSource, file, line, column)
    }
}

/// Narrows down what is shown; stays chosen until tapped again.
@_disfavoredOverload
public func FilterChip(selected: Bool, onClick: @escaping () -> Void, label: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil, shape: Shape? = nil, colors: SelectableChipColors? = nil,
        elevation: ComponentElevation? = FilterChipDefaults.filterChipElevation(), border: BorderStroke? = .unspecified, horizontalArrangement: ChipArrangement? = nil, contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil,
        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), SameClosure(f: label), modifier, enabled, SameClosure(f: leadingIcon), SameClosure(f: trailingIcon), shape as Any, colors as Any, elevation as Any, border as Any, horizontalArrangement as Any, contentPadding as Any, interactionSource as Any]) {
        selectableChip(selected, onClick, modifier, enabled, label, FilterChipTokens.labelTextFont(LocalMaterialTypography.current), leadingIcon, nil, trailingIcon, shape ?? FilterChipDefaults.shape, nil, colors ?? FilterChipDefaults.filterChipColors(),
                       elevation, border.orDefault(FilterChipDefaults.filterChipBorder(enabled: enabled, selected: selected)), horizontalArrangement ?? ChipArrangement(8), contentPadding ?? FilterChipDefaults.ContentPadding, interactionSource, file, line, column)
    }
}
/// Its shape moves between `shapes` when it is pressed or chosen.
@_disfavoredOverload
public func FilterChip(selected: Bool, onClick: @escaping () -> Void, label: @escaping () -> Void, shapes: ChipShapes, modifier: Modifier = .empty, enabled: Bool = true, leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil, colors: SelectableChipColors? = nil,
        elevation: ComponentElevation? = FilterChipDefaults.filterChipElevation(), border: BorderStroke? = .unspecified, horizontalArrangement: ChipArrangement? = nil, contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil,
        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), SameClosure(f: label), shapes, modifier, enabled, SameClosure(f: leadingIcon), SameClosure(f: trailingIcon), colors as Any, elevation as Any, border as Any, horizontalArrangement as Any, contentPadding as Any, interactionSource as Any]) {
        selectableChip(selected, onClick, modifier, enabled, label, FilterChipTokens.labelTextFont(LocalMaterialTypography.current), leadingIcon, nil, trailingIcon, shapes.shape, shapes, colors ?? FilterChipDefaults.tonalFilterChipColors(),
                       elevation, border.orDefault(FilterChipDefaults.filterChipBorder(enabled: enabled, selected: selected)), horizontalArrangement ?? FilterChipDefaults.horizontalArrangement(hasLeadingIcon: leadingIcon != nil, hasTrailingIcon: trailingIcon != nil), contentPadding ?? FilterChipDefaults.ContentPadding, interactionSource, file, line, column)
    }
}

public func ElevatedFilterChip(selected: Bool, onClick: @escaping () -> Void, label: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil, shape: Shape? = nil, colors: SelectableChipColors? = nil,
        elevation: ComponentElevation? = FilterChipDefaults.elevatedFilterChipElevation(), border: BorderStroke? = nil, horizontalArrangement: ChipArrangement? = nil, contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil,
        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), SameClosure(f: label), modifier, enabled, SameClosure(f: leadingIcon), SameClosure(f: trailingIcon), shape as Any, colors as Any, elevation as Any, border as Any, horizontalArrangement as Any, contentPadding as Any, interactionSource as Any]) {
        selectableChip(selected, onClick, modifier, enabled, label, FilterChipTokens.labelTextFont(LocalMaterialTypography.current), leadingIcon, nil, trailingIcon, shape ?? FilterChipDefaults.shape, nil, colors ?? FilterChipDefaults.elevatedFilterChipColors(),
                       elevation, border, horizontalArrangement ?? ChipArrangement(8), contentPadding ?? FilterChipDefaults.ContentPadding, interactionSource, file, line, column)
    }
}
/// Its shape moves between `shapes` when it is pressed or chosen.
public func ElevatedFilterChip(selected: Bool, onClick: @escaping () -> Void, label: @escaping () -> Void, shapes: ChipShapes, modifier: Modifier = .empty, enabled: Bool = true, leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil, colors: SelectableChipColors? = nil,
        elevation: ComponentElevation? = FilterChipDefaults.elevatedFilterChipElevation(), border: BorderStroke? = nil, horizontalArrangement: ChipArrangement? = nil, contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil,
        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), SameClosure(f: label), shapes, modifier, enabled, SameClosure(f: leadingIcon), SameClosure(f: trailingIcon), colors as Any, elevation as Any, border as Any, horizontalArrangement as Any, contentPadding as Any, interactionSource as Any]) {
        selectableChip(selected, onClick, modifier, enabled, label, FilterChipTokens.labelTextFont(LocalMaterialTypography.current), leadingIcon, nil, trailingIcon, shapes.shape, shapes, colors ?? FilterChipDefaults.tonalElevatedFilterChipColors(),
                       elevation, border, horizontalArrangement ?? FilterChipDefaults.horizontalArrangement(hasLeadingIcon: leadingIcon != nil, hasTrailingIcon: trailingIcon != nil), contentPadding ?? FilterChipDefaults.ContentPadding, interactionSource, file, line, column)
    }
}

/// Something the user typed or picked, such as a person in a message.
@_disfavoredOverload
public func InputChip(selected: Bool, onClick: @escaping () -> Void, label: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, leadingIcon: (() -> Void)? = nil, avatar: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil, shape: Shape? = nil, colors: SelectableChipColors? = nil,
        elevation: ComponentElevation? = InputChipDefaults.inputChipElevation(), border: BorderStroke? = .unspecified, horizontalArrangement: ChipArrangement? = nil, contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil,
        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), SameClosure(f: label), modifier, enabled, SameClosure(f: leadingIcon), SameClosure(f: avatar), SameClosure(f: trailingIcon), shape as Any, colors as Any, elevation as Any, border as Any, horizontalArrangement as Any, contentPadding as Any, interactionSource as Any]) {
        selectableChip(selected, onClick, modifier, enabled, label, InputChipTokens.labelTextFont(LocalMaterialTypography.current), leadingIcon, shaped(avatar, enabled), trailingIcon, shape ?? InputChipDefaults.shape, nil, colors ?? InputChipDefaults.inputChipColors(),
                       elevation, border.orDefault(InputChipDefaults.inputChipBorder(enabled: enabled, selected: selected)), horizontalArrangement ?? ChipArrangement(8), contentPadding ?? InputChipDefaults.contentPadding(hasAvatar: avatar != nil, hasLeadingIcon: leadingIcon != nil, hasTrailingIcon: trailingIcon != nil), interactionSource, file, line, column)
    }
}
/// Its shape moves between `shapes` when it is pressed or chosen.
@_disfavoredOverload
public func InputChip(selected: Bool, onClick: @escaping () -> Void, label: @escaping () -> Void, shapes: ChipShapes, modifier: Modifier = .empty, enabled: Bool = true, leadingIcon: (() -> Void)? = nil, avatar: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil, colors: SelectableChipColors? = nil,
        elevation: ComponentElevation? = InputChipDefaults.inputChipElevation(), border: BorderStroke? = .unspecified, horizontalArrangement: ChipArrangement? = nil, contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil,
        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), SameClosure(f: label), shapes, modifier, enabled, SameClosure(f: leadingIcon), SameClosure(f: avatar), SameClosure(f: trailingIcon), colors as Any, elevation as Any, border as Any, horizontalArrangement as Any, contentPadding as Any, interactionSource as Any]) {
        selectableChip(selected, onClick, modifier, enabled, label, InputChipTokens.labelTextFont(LocalMaterialTypography.current), leadingIcon, shaped(avatar, enabled), trailingIcon, shapes.shape, shapes, colors ?? InputChipDefaults.tonalInputChipColors(),
                       elevation, border.orDefault(InputChipDefaults.inputChipBorder(enabled: enabled, selected: selected)), horizontalArrangement ?? InputChipDefaults.horizontalArrangement(hasAvatar: avatar != nil, hasLeadingIcon: leadingIcon != nil, hasTrailingIcon: trailingIcon != nil), contentPadding ?? InputChipDefaults.contentPadding(hasAvatar: avatar != nil, hasLeadingIcon: leadingIcon != nil, hasTrailingIcon: trailingIcon != nil), interactionSource, file, line, column)
    }
}

/// A suggested answer or search.
@_disfavoredOverload
public func SuggestionChip(onClick: @escaping () -> Void, label: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, icon: (() -> Void)? = nil, shape: Shape? = nil, colors: ChipColors? = nil,
        elevation: ComponentElevation? = SuggestionChipDefaults.suggestionChipElevation(), border: BorderStroke? = .unspecified, horizontalArrangement: ChipArrangement? = nil, contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil,
        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), SameClosure(f: label), modifier, enabled, SameClosure(f: icon), shape as Any, colors as Any, elevation as Any, border as Any, horizontalArrangement as Any, contentPadding as Any, interactionSource as Any]) {
        chip(onClick, modifier, enabled, label, SuggestionChipTokens.labelTextFont(LocalMaterialTypography.current), icon, nil, shape ?? SuggestionChipDefaults.shape, colors ?? SuggestionChipDefaults.suggestionChipColors(), elevation, border.orDefault(SuggestionChipDefaults.suggestionChipBorder(enabled: enabled)),
             horizontalArrangement ?? ChipArrangement(8), contentPadding ?? SuggestionChipDefaults.ContentPadding, interactionSource, file, line, column)
    }
}

public func ElevatedSuggestionChip(onClick: @escaping () -> Void, label: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, icon: (() -> Void)? = nil, shape: Shape? = nil, colors: ChipColors? = nil,
        elevation: ComponentElevation? = SuggestionChipDefaults.elevatedSuggestionChipElevation(), border: BorderStroke? = nil, horizontalArrangement: ChipArrangement? = nil, contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil,
        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), SameClosure(f: label), modifier, enabled, SameClosure(f: icon), shape as Any, colors as Any, elevation as Any, border as Any, horizontalArrangement as Any, contentPadding as Any, interactionSource as Any]) {
        chip(onClick, modifier, enabled, label, SuggestionChipTokens.labelTextFont(LocalMaterialTypography.current), icon, nil, shape ?? SuggestionChipDefaults.shape, colors ?? SuggestionChipDefaults.elevatedSuggestionChipColors(), elevation, border,
             horizontalArrangement ?? ChipArrangement(8), contentPadding ?? SuggestionChipDefaults.ContentPadding, interactionSource, file, line, column)
    }
}

/// The spaces before and after the label.
public struct ChipArrangement: Equatable {
    public var leadingSpacing, trailingSpacing: CGFloat
    public init(leadingSpacing: CGFloat, trailingSpacing: CGFloat) { self.leadingSpacing = leadingSpacing; self.trailingSpacing = trailingSpacing }
    public init(_ spacing: CGFloat) { self.init(leadingSpacing: spacing, trailingSpacing: spacing) }
}

public struct ChipShapes: Equatable {
    public var shape, selectedShape, pressedShape: Shape
    public init(shape: Shape, selectedShape: Shape, pressedShape: Shape? = nil) { self.shape = shape; self.selectedShape = selectedShape; self.pressedShape = pressedShape ?? selectedShape }
}

public struct ChipColors: Equatable {
    public var containerColor, labelColor, leadingIconContentColor, trailingIconContentColor, disabledContainerColor, disabledLabelColor, disabledLeadingIconContentColor, disabledTrailingIconContentColor: Color
    public init(containerColor: Color, labelColor: Color, leadingIconContentColor: Color, trailingIconContentColor: Color, disabledContainerColor: Color, disabledLabelColor: Color, disabledLeadingIconContentColor: Color, disabledTrailingIconContentColor: Color) {
        self.containerColor = containerColor; self.labelColor = labelColor; self.leadingIconContentColor = leadingIconContentColor; self.trailingIconContentColor = trailingIconContentColor; self.disabledContainerColor = disabledContainerColor; self.disabledLabelColor = disabledLabelColor; self.disabledLeadingIconContentColor = disabledLeadingIconContentColor; self.disabledTrailingIconContentColor = disabledTrailingIconContentColor
    }
    public func copy(containerColor: Color? = nil, labelColor: Color? = nil, leadingIconContentColor: Color? = nil, trailingIconContentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledLabelColor: Color? = nil, disabledLeadingIconContentColor: Color? = nil, disabledTrailingIconContentColor: Color? = nil) -> ChipColors {
        ChipColors(containerColor: containerColor ?? self.containerColor, labelColor: labelColor ?? self.labelColor, leadingIconContentColor: leadingIconContentColor ?? self.leadingIconContentColor, trailingIconContentColor: trailingIconContentColor ?? self.trailingIconContentColor, disabledContainerColor: disabledContainerColor ?? self.disabledContainerColor, disabledLabelColor: disabledLabelColor ?? self.disabledLabelColor, disabledLeadingIconContentColor: disabledLeadingIconContentColor ?? self.disabledLeadingIconContentColor, disabledTrailingIconContentColor: disabledTrailingIconContentColor ?? self.disabledTrailingIconContentColor)
    }
}

public struct SelectableChipColors: Equatable {
    public var containerColor, labelColor, leadingIconColor, trailingIconColor, disabledContainerColor, disabledLabelColor, disabledLeadingIconColor, disabledTrailingIconColor, selectedContainerColor,
        disabledSelectedContainerColor, selectedLabelColor, selectedLeadingIconColor, selectedTrailingIconColor: Color
    public init(containerColor: Color, labelColor: Color, leadingIconColor: Color, trailingIconColor: Color, disabledContainerColor: Color, disabledLabelColor: Color, disabledLeadingIconColor: Color, disabledTrailingIconColor: Color, selectedContainerColor: Color, disabledSelectedContainerColor: Color, selectedLabelColor: Color, selectedLeadingIconColor: Color, selectedTrailingIconColor: Color) {
        self.containerColor = containerColor; self.labelColor = labelColor; self.leadingIconColor = leadingIconColor; self.trailingIconColor = trailingIconColor; self.disabledContainerColor = disabledContainerColor; self.disabledLabelColor = disabledLabelColor; self.disabledLeadingIconColor = disabledLeadingIconColor; self.disabledTrailingIconColor = disabledTrailingIconColor; self.selectedContainerColor = selectedContainerColor; self.disabledSelectedContainerColor = disabledSelectedContainerColor; self.selectedLabelColor = selectedLabelColor; self.selectedLeadingIconColor = selectedLeadingIconColor; self.selectedTrailingIconColor = selectedTrailingIconColor
    }
    public func copy(containerColor: Color? = nil, labelColor: Color? = nil, leadingIconColor: Color? = nil, trailingIconColor: Color? = nil, disabledContainerColor: Color? = nil, disabledLabelColor: Color? = nil, disabledLeadingIconColor: Color? = nil, disabledTrailingIconColor: Color? = nil, selectedContainerColor: Color? = nil, disabledSelectedContainerColor: Color? = nil, selectedLabelColor: Color? = nil, selectedLeadingIconColor: Color? = nil, selectedTrailingIconColor: Color? = nil) -> SelectableChipColors {
        SelectableChipColors(containerColor: containerColor ?? self.containerColor, labelColor: labelColor ?? self.labelColor, leadingIconColor: leadingIconColor ?? self.leadingIconColor, trailingIconColor: trailingIconColor ?? self.trailingIconColor, disabledContainerColor: disabledContainerColor ?? self.disabledContainerColor, disabledLabelColor: disabledLabelColor ?? self.disabledLabelColor, disabledLeadingIconColor: disabledLeadingIconColor ?? self.disabledLeadingIconColor, disabledTrailingIconColor: disabledTrailingIconColor ?? self.disabledTrailingIconColor, selectedContainerColor: selectedContainerColor ?? self.selectedContainerColor, disabledSelectedContainerColor: disabledSelectedContainerColor ?? self.disabledSelectedContainerColor, selectedLabelColor: selectedLabelColor ?? self.selectedLabelColor, selectedLeadingIconColor: selectedLeadingIconColor ?? self.selectedLeadingIconColor, selectedTrailingIconColor: selectedTrailingIconColor ?? self.selectedTrailingIconColor)
    }
    func container(_ enabled: Bool, _ selected: Bool) -> Color { enabled ? (selected ? selectedContainerColor : containerColor) : selected ? disabledSelectedContainerColor : disabledContainerColor }
    func label(_ enabled: Bool, _ selected: Bool) -> Color { !enabled ? disabledLabelColor : selected ? selectedLabelColor : labelColor }
    func leading(_ enabled: Bool, _ selected: Bool) -> Color { !enabled ? disabledLeadingIconColor : selected ? selectedLeadingIconColor : leadingIconColor }
    func trailing(_ enabled: Bool, _ selected: Bool) -> Color { !enabled ? disabledTrailingIconColor : selected ? selectedTrailingIconColor : trailingIconColor }
}

private func shaped(_ avatar: (() -> Void)?, _ enabled: Bool) -> (() -> Void)? {
    guard let avatar else { return nil }
    let shape = InputChipTokens.avatarShape(LocalMaterialShapes.current)
    return { Box(Modifier.empty.graphicsLayer { $0.alpha = enabled ? 1 : CGFloat(InputChipTokens.disabledAvatarOpacity); $0.shape = shape; $0.clip = true }, contentAlignment: .center, content: avatar) }
}

private func chip(_ onClick: @escaping () -> Void, _ modifier: Modifier, _ enabled: Bool, _ label: @escaping () -> Void, _ style: TextStyle, _ leading: (() -> Void)?, _ trailing: (() -> Void)?, _ shape: Shape,
                  _ c: ChipColors, _ elevation: ComponentElevation?, _ border: BorderStroke?, _ gaps: ChipArrangement, _ padding: EdgeInsets, _ given: MutableInteractionSource?,
                  _ file: StaticString, _ line: UInt, _ column: UInt) {
    let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = given ?? own
    clickableSurface(onClick, modifier, enabled, .button, shape, enabled ? c.containerColor : c.disabledContainerColor, nil, 0, elevation?.shadowElevation(enabled: enabled, source, file: file, line: line, column: column) ?? 0, border, source, file, line, column) {
        chipRow(style, enabled ? c.labelColor : c.disabledLabelColor, gaps, padding, nil, {
            if let leading { CompositionLocalProvider(LocalContentColor.provides(enabled ? c.leadingIconContentColor : c.disabledLeadingIconContentColor), content: leading) }
        }, label, {
            if let trailing { CompositionLocalProvider(LocalContentColor.provides(enabled ? c.trailingIconContentColor : c.disabledTrailingIconContentColor), content: trailing) }
        })
    }
}

private func selectableChip(_ selected: Bool, _ onClick: @escaping () -> Void, _ modifier: Modifier, _ enabled: Bool, _ label: @escaping () -> Void, _ style: TextStyle, _ leading: (() -> Void)?, _ avatar: (() -> Void)?,
                            _ trailing: (() -> Void)?, _ plain: Shape, _ shapes: ChipShapes?, _ c: SelectableChipColors, _ elevation: ComponentElevation?, _ border: BorderStroke?, _ gaps: ChipArrangement,
                            _ padding: EdgeInsets, _ given: MutableInteractionSource?, _ file: StaticString, _ line: UInt, _ column: UInt) {
    let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = given ?? own, color = c.container(enabled, selected), ink = contentColorFor(color)
    var shape = plain
    if let shapes {
        let now = source.collectIsPressedAsState().value ? shapes.pressedShape : selected ? shapes.selectedShape : shapes.shape
        key(EqualKey(shapes), file: file, line: line, column: column) {
            shape = rememberAnimatedShape(now, MotionSchemeKeyTokens.fastSpatial, file: file, line: line, column: column)
        }
    }
    // With shapes that move, the icons come and go at one pace; otherwise they come slowly and go fast.
    let fadeInSpec = shapes == nil ? MotionSchemeKeyTokens.slowEffects : MotionSchemeKeyTokens.defaultEffects, fadeOutSpec = shapes == nil ? MotionSchemeKeyTokens.fastEffects : MotionSchemeKeyTokens.defaultEffects
    let expand = MotionSchemeKeyTokens.fastSpatial, shrink = shapes == nil ? MotionSchemeKeyTokens.defaultEffects : MotionSchemeKeyTokens.fastSpatial
    interactiveSurface(modifier.minimumInteractiveComponentSize(file: file, line: line, column: column), shape, color, ink, 0, elevation?.shadowElevation(enabled: enabled, source, file: file, line: line, column: column) ?? 0, border, {
        $0.selectable(selected: selected, interactionSource: source, indication: ripple(color: ink, focusRingShape: shape), enabled: enabled, role: .checkbox, file: file, line: line, column: column, onClick: onClick)
    }, file, line, column) {
        chipRow(style, c.label(enabled, selected), gaps, padding, 1000, {
            let tint = c.leading(enabled, selected)
            appearing(avatar ?? leading.map { i in { CompositionLocalProvider(LocalContentColor.provides(tint), content: i) } }, fadeIn(animationSpec: fadeInSpec) + expandHorizontally(animationSpec: expand, expandFrom: .start),
                      shrinkHorizontally(animationSpec: shrink, shrinkTowards: .start) + fadeOut(animationSpec: fadeOutSpec))
        }, label, {
            let tint = c.trailing(enabled, selected)
            appearing(trailing.map { i in { CompositionLocalProvider(LocalContentColor.provides(tint), content: i) } }, fadeIn(animationSpec: fadeInSpec) + expandHorizontally(animationSpec: expand, expandFrom: .end),
                      shrinkHorizontally(animationSpec: shrink, shrinkTowards: .end) + fadeOut(animationSpec: fadeOutSpec))
        })
    }
}

/// An icon that comes and goes; the last one is kept while it leaves.
private func appearing(_ content: (() -> Void)?, _ enter: EnterTransition, _ exit: ExitTransition) {
    let kept = remember { ChipIcon() }
    if let content { kept.content = content }
    AnimatedVisibility(content != nil, enter: enter, exit: exit) { _ in Box(contentAlignment: .center) { kept.content?() } }
}
private final class ChipIcon { var content: (() -> Void)? }

/// The label with something before and after it, as the original's Row with a ChipArrangement.
private func chipRow(_ style: TextStyle, _ ink: Color, _ gaps: ChipArrangement, _ padding: EdgeInsets, _ widest: CGFloat?, _ leading: @escaping () -> Void, _ label: @escaping () -> Void, _ trailing: @escaping () -> Void) {
    CompositionLocalProvider(LocalContentColor.provides(ink), LocalTextStyle.provides(style)) {
        Layout((widest.map { Modifier.empty.widthIn(max: $0) } ?? Modifier.empty.width(IntrinsicSize.max)).defaultMinSize(minHeight: 32).paddingRelative(padding), content: {
            Box(contentAlignment: .center, content: leading)
            Row(verticalAlignment: .center, content: label)
            Box(contentAlignment: .center, content: trailing)
        }) { (scope: MeasureScope, parts: [Measurable], c: Constraints) -> MeasureResult in
            let gap = PixelGrid.round((gaps.leadingSpacing + gaps.trailingSpacing) / 2)
            let a = parts[0].measure(Constraints(maxW: c.maxW, maxH: c.maxH)), b = parts[2].measure(Constraints(maxW: max(0, c.maxW - a.width - gap), maxH: c.maxH))
            let text = parts[1].measure(Constraints(maxW: max(0, c.maxW - a.width - b.width - gap * 2), maxH: c.maxH))
            let width = c.constrainWidth(a.width + b.width + text.width + gap * 2), height = c.constrainHeight(max(a.height, max(b.height, text.height)))
            return scope.layout(width, height) { _ in
                func middle(_ p: Placeable) -> CGFloat { PixelGrid.round((height - p.height) / 2) }
                a.placeRelative(x: 0, y: middle(a))
                text.placeRelative(x: a.width + PixelGrid.round(a.width > 0 ? gaps.leadingSpacing : gaps.trailingSpacing), y: middle(text))
                b.placeRelative(x: width - b.width, y: middle(b))
            }
        }
    }
}

public enum AssistChipDefaults {
    public static func horizontalArrangement(_ spacing: CGFloat = 8) -> ChipArrangement { ChipArrangement(spacing) }
    public static let Height = AssistChipTokens.containerHeight
    public static let IconSize = AssistChipTokens.iconSize
    public static let HorizontalSpacing: CGFloat = 8
    public static let ContentPadding = EdgeInsets(horizontal: 8)
    public static var shape: Shape { AssistChipTokens.containerShape(LocalMaterialShapes.current) }
    public static func assistChipColors(containerColor: Color? = nil, labelColor: Color? = nil, leadingIconContentColor: Color? = nil, trailingIconContentColor: Color? = nil,
                                        disabledContainerColor: Color? = nil, disabledLabelColor: Color? = nil, disabledLeadingIconContentColor: Color? = nil, disabledTrailingIconContentColor: Color? = nil) -> ChipColors {
        let c = LocalMaterialColorScheme.current
        return ChipColors(containerColor: containerColor ?? .clear, labelColor: labelColor ?? AssistChipTokens.labelTextColor(c), leadingIconContentColor: leadingIconContentColor ?? AssistChipTokens.iconColor(c),
            trailingIconContentColor: trailingIconContentColor ?? AssistChipTokens.iconColor(c), disabledContainerColor: disabledContainerColor ?? .clear,
            disabledLabelColor: disabledLabelColor ?? AssistChipTokens.disabledLabelTextColor(c).copy(alpha: AssistChipTokens.disabledLabelTextOpacity),
            disabledLeadingIconContentColor: disabledLeadingIconContentColor ?? AssistChipTokens.disabledIconColor(c).copy(alpha: AssistChipTokens.disabledIconOpacity), disabledTrailingIconContentColor: disabledTrailingIconContentColor ?? AssistChipTokens.disabledIconColor(c).copy(alpha: AssistChipTokens.disabledIconOpacity))
    }
    public static func elevatedAssistChipColors(containerColor: Color? = nil, labelColor: Color? = nil, leadingIconContentColor: Color? = nil, trailingIconContentColor: Color? = nil,
                                        disabledContainerColor: Color? = nil, disabledLabelColor: Color? = nil, disabledLeadingIconContentColor: Color? = nil, disabledTrailingIconContentColor: Color? = nil) -> ChipColors {
        // With any colour given, Compose fills the others from the elevated suggestion chip's.
        let given: [Color?] = [containerColor, labelColor, leadingIconContentColor, trailingIconContentColor, disabledContainerColor, disabledLabelColor, disabledLeadingIconContentColor, disabledTrailingIconContentColor]
        if given.contains(where: { $0 != nil }) {
            let s = SuggestionChipDefaults.elevatedSuggestionChipColors()
            return ChipColors(containerColor: containerColor ?? s.containerColor, labelColor: labelColor ?? s.labelColor, leadingIconContentColor: leadingIconContentColor ?? s.leadingIconContentColor,
                trailingIconContentColor: trailingIconContentColor ?? LocalContentColor.current, disabledContainerColor: disabledContainerColor ?? s.disabledContainerColor,
                disabledLabelColor: disabledLabelColor ?? s.disabledLabelColor, disabledLeadingIconContentColor: disabledLeadingIconContentColor ?? s.disabledLeadingIconContentColor,
                disabledTrailingIconContentColor: disabledTrailingIconContentColor ?? LocalContentColor.current)
        }
        let c = LocalMaterialColorScheme.current
        return ChipColors(containerColor: containerColor ?? AssistChipTokens.elevatedContainerColor(c), labelColor: labelColor ?? AssistChipTokens.labelTextColor(c), leadingIconContentColor: leadingIconContentColor ?? AssistChipTokens.iconColor(c),
            trailingIconContentColor: trailingIconContentColor ?? AssistChipTokens.iconColor(c), disabledContainerColor: disabledContainerColor ?? AssistChipTokens.elevatedDisabledContainerColor(c).copy(alpha: AssistChipTokens.elevatedDisabledContainerOpacity),
            disabledLabelColor: disabledLabelColor ?? AssistChipTokens.disabledLabelTextColor(c).copy(alpha: AssistChipTokens.disabledLabelTextOpacity),
            disabledLeadingIconContentColor: disabledLeadingIconContentColor ?? AssistChipTokens.disabledIconColor(c).copy(alpha: AssistChipTokens.disabledIconOpacity), disabledTrailingIconContentColor: disabledTrailingIconContentColor ?? AssistChipTokens.disabledIconColor(c).copy(alpha: AssistChipTokens.disabledIconOpacity))
    }
    public static func assistChipBorder(enabled: Bool, borderColor: Color? = nil, disabledBorderColor: Color? = nil, borderWidth: CGFloat = 1) -> BorderStroke {
        let c = LocalMaterialColorScheme.current
        return BorderStroke(borderWidth, enabled ? borderColor ?? AssistChipTokens.flatOutlineColor(c) : disabledBorderColor ?? AssistChipTokens.flatDisabledOutlineColor(c).copy(alpha: AssistChipTokens.flatDisabledOutlineOpacity))
    }
    public static func assistChipElevation() -> ComponentElevation {
        ComponentElevation(defaultElevation: AssistChipTokens.flatContainerElevation, pressedElevation: AssistChipTokens.flatContainerElevation, focusedElevation: AssistChipTokens.flatContainerElevation, hoveredElevation: AssistChipTokens.flatContainerElevation, draggedElevation: AssistChipTokens.draggedContainerElevation, disabledElevation: AssistChipTokens.flatContainerElevation)
    }
    public static func elevatedAssistChipElevation() -> ComponentElevation {
        ComponentElevation(defaultElevation: AssistChipTokens.elevatedContainerElevation, pressedElevation: AssistChipTokens.elevatedPressedContainerElevation, focusedElevation: AssistChipTokens.elevatedFocusContainerElevation, hoveredElevation: AssistChipTokens.elevatedHoverContainerElevation, draggedElevation: AssistChipTokens.draggedContainerElevation, disabledElevation: AssistChipTokens.elevatedDisabledContainerElevation)
    }
}

public enum FilterChipDefaults {
    public static func horizontalArrangement(_ spacing: CGFloat = 8) -> ChipArrangement { ChipArrangement(spacing) }
    public static let Height = FilterChipTokens.containerHeight
    public static let IconSize = FilterChipTokens.iconSize
    public static let HorizontalSpacing: CGFloat = 8
    public static let ContentPadding = EdgeInsets(horizontal: 8)
    public static let CompactHorizontalSpacing: CGFloat = 4
    public static func horizontalArrangement(hasLeadingIcon: Bool, hasTrailingIcon: Bool) -> ChipArrangement { ChipArrangement(leadingSpacing: hasLeadingIcon ? 4 : 8, trailingSpacing: hasTrailingIcon ? 4 : 8) }
    public static var shape: Shape { FilterChipTokens.containerShape(LocalMaterialShapes.current) }
    public static func shapes(shape: Shape? = nil, selectedShape: Shape? = nil, pressedShape: Shape? = nil) -> ChipShapes {
        let s = LocalMaterialShapes.current
        return ChipShapes(shape: shape ?? ChipsTokens.unselectedShape(s), selectedShape: selectedShape ?? ChipsTokens.selectedShape(s), pressedShape: pressedShape ?? ChipsTokens.pressedShape(s))
    }
    public static func filterChipColors(containerColor: Color? = nil, labelColor: Color? = nil, iconColor: Color? = nil, disabledContainerColor: Color? = nil, disabledLabelColor: Color? = nil,
                                        disabledLeadingIconColor: Color? = nil, disabledTrailingIconColor: Color? = nil, selectedContainerColor: Color? = nil, disabledSelectedContainerColor: Color? = nil,
                                        selectedLabelColor: Color? = nil, selectedLeadingIconColor: Color? = nil, selectedTrailingIconColor: Color? = nil) -> SelectableChipColors {
        let c = LocalMaterialColorScheme.current
        return SelectableChipColors(containerColor: containerColor ?? .clear, labelColor: labelColor ?? FilterChipTokens.unselectedLabelTextColor(c),
            leadingIconColor: iconColor ?? FilterChipTokens.unselectedLeadingIconColor(c), trailingIconColor: iconColor ?? FilterChipTokens.unselectedTrailingIconColor(c),
            disabledContainerColor: disabledContainerColor ?? .clear,
            disabledLabelColor: disabledLabelColor ?? FilterChipTokens.disabledLabelTextColor(c).copy(alpha: FilterChipTokens.disabledLabelTextOpacity),
            disabledLeadingIconColor: disabledLeadingIconColor ?? FilterChipTokens.disabledLeadingIconColor(c).copy(alpha: FilterChipTokens.disabledLeadingIconOpacity),
            disabledTrailingIconColor: disabledTrailingIconColor ?? FilterChipTokens.disabledTrailingIconColor(c).copy(alpha: FilterChipTokens.disabledTrailingIconOpacity),
            selectedContainerColor: selectedContainerColor ?? FilterChipTokens.flatSelectedContainerColor(c), disabledSelectedContainerColor: disabledSelectedContainerColor ?? FilterChipTokens.flatDisabledSelectedContainerColor(c).copy(alpha: FilterChipTokens.flatDisabledSelectedContainerOpacity),
            selectedLabelColor: selectedLabelColor ?? FilterChipTokens.selectedLabelTextColor(c), selectedLeadingIconColor: selectedLeadingIconColor ?? FilterChipTokens.selectedLeadingIconColor(c),
            selectedTrailingIconColor: selectedTrailingIconColor ?? FilterChipTokens.selectedTrailingIconColor(c))
    }
    public static func tonalFilterChipColors(containerColor: Color? = nil, labelColor: Color? = nil, iconColor: Color? = nil, disabledContainerColor: Color? = nil, disabledLabelColor: Color? = nil,
                                        disabledLeadingIconColor: Color? = nil, disabledTrailingIconColor: Color? = nil, selectedContainerColor: Color? = nil, disabledSelectedContainerColor: Color? = nil,
                                        selectedLabelColor: Color? = nil, selectedLeadingIconColor: Color? = nil, selectedTrailingIconColor: Color? = nil) -> SelectableChipColors {
        let c = LocalMaterialColorScheme.current
        return SelectableChipColors(containerColor: containerColor ?? .clear, labelColor: labelColor ?? FilterChipTokens.unselectedLabelTextColor(c),
            leadingIconColor: iconColor ?? ChipsTokens.unselectedLeadingIconColor(c), trailingIconColor: iconColor ?? FilterChipTokens.unselectedTrailingIconColor(c),
            disabledContainerColor: disabledContainerColor ?? .clear,
            disabledLabelColor: disabledLabelColor ?? FilterChipTokens.disabledLabelTextColor(c).copy(alpha: FilterChipTokens.disabledLabelTextOpacity),
            disabledLeadingIconColor: disabledLeadingIconColor ?? FilterChipTokens.disabledLeadingIconColor(c).copy(alpha: FilterChipTokens.disabledLeadingIconOpacity),
            disabledTrailingIconColor: disabledTrailingIconColor ?? FilterChipTokens.disabledTrailingIconColor(c).copy(alpha: FilterChipTokens.disabledTrailingIconOpacity),
            selectedContainerColor: selectedContainerColor ?? FilterChipTokens.flatSelectedContainerColor(c), disabledSelectedContainerColor: disabledSelectedContainerColor ?? FilterChipTokens.flatDisabledSelectedContainerColor(c).copy(alpha: FilterChipTokens.flatDisabledSelectedContainerOpacity),
            selectedLabelColor: selectedLabelColor ?? FilterChipTokens.selectedLabelTextColor(c), selectedLeadingIconColor: selectedLeadingIconColor ?? FilterChipTokens.selectedLeadingIconColor(c),
            selectedTrailingIconColor: selectedTrailingIconColor ?? FilterChipTokens.selectedTrailingIconColor(c))
    }
    public static func elevatedFilterChipColors(containerColor: Color? = nil, labelColor: Color? = nil, iconColor: Color? = nil, disabledContainerColor: Color? = nil, disabledLabelColor: Color? = nil,
                                        disabledLeadingIconColor: Color? = nil, disabledTrailingIconColor: Color? = nil, selectedContainerColor: Color? = nil, disabledSelectedContainerColor: Color? = nil,
                                        selectedLabelColor: Color? = nil, selectedLeadingIconColor: Color? = nil, selectedTrailingIconColor: Color? = nil) -> SelectableChipColors {
        let c = LocalMaterialColorScheme.current
        return SelectableChipColors(containerColor: containerColor ?? FilterChipTokens.elevatedUnselectedContainerColor(c), labelColor: labelColor ?? FilterChipTokens.unselectedLabelTextColor(c),
            leadingIconColor: iconColor ?? FilterChipTokens.unselectedLeadingIconColor(c), trailingIconColor: iconColor ?? FilterChipTokens.unselectedTrailingIconColor(c),
            disabledContainerColor: disabledContainerColor ?? FilterChipTokens.elevatedDisabledContainerColor(c).copy(alpha: FilterChipTokens.elevatedDisabledContainerOpacity),
            disabledLabelColor: disabledLabelColor ?? FilterChipTokens.disabledLabelTextColor(c).copy(alpha: FilterChipTokens.disabledLabelTextOpacity),
            disabledLeadingIconColor: disabledLeadingIconColor ?? FilterChipTokens.disabledLeadingIconColor(c).copy(alpha: FilterChipTokens.disabledLeadingIconOpacity),
            disabledTrailingIconColor: disabledTrailingIconColor ?? FilterChipTokens.disabledTrailingIconColor(c).copy(alpha: FilterChipTokens.disabledTrailingIconOpacity),
            selectedContainerColor: selectedContainerColor ?? FilterChipTokens.elevatedSelectedContainerColor(c), disabledSelectedContainerColor: disabledSelectedContainerColor ?? FilterChipTokens.elevatedDisabledContainerColor(c).copy(alpha: FilterChipTokens.elevatedDisabledContainerOpacity),
            selectedLabelColor: selectedLabelColor ?? FilterChipTokens.selectedLabelTextColor(c), selectedLeadingIconColor: selectedLeadingIconColor ?? FilterChipTokens.selectedLeadingIconColor(c),
            selectedTrailingIconColor: selectedTrailingIconColor ?? FilterChipTokens.selectedTrailingIconColor(c))
    }
    public static func tonalElevatedFilterChipColors(containerColor: Color? = nil, labelColor: Color? = nil, iconColor: Color? = nil, disabledContainerColor: Color? = nil, disabledLabelColor: Color? = nil,
                                        disabledLeadingIconColor: Color? = nil, disabledTrailingIconColor: Color? = nil, selectedContainerColor: Color? = nil, disabledSelectedContainerColor: Color? = nil,
                                        selectedLabelColor: Color? = nil, selectedLeadingIconColor: Color? = nil, selectedTrailingIconColor: Color? = nil) -> SelectableChipColors {
        let c = LocalMaterialColorScheme.current
        return SelectableChipColors(containerColor: containerColor ?? FilterChipTokens.elevatedUnselectedContainerColor(c), labelColor: labelColor ?? FilterChipTokens.unselectedLabelTextColor(c),
            leadingIconColor: iconColor ?? ChipsTokens.unselectedLeadingIconColor(c), trailingIconColor: iconColor ?? FilterChipTokens.unselectedTrailingIconColor(c),
            disabledContainerColor: disabledContainerColor ?? FilterChipTokens.elevatedDisabledContainerColor(c).copy(alpha: FilterChipTokens.elevatedDisabledContainerOpacity),
            disabledLabelColor: disabledLabelColor ?? FilterChipTokens.disabledLabelTextColor(c).copy(alpha: FilterChipTokens.disabledLabelTextOpacity),
            disabledLeadingIconColor: disabledLeadingIconColor ?? FilterChipTokens.disabledLeadingIconColor(c).copy(alpha: FilterChipTokens.disabledLeadingIconOpacity),
            disabledTrailingIconColor: disabledTrailingIconColor ?? FilterChipTokens.disabledTrailingIconColor(c).copy(alpha: FilterChipTokens.disabledTrailingIconOpacity),
            selectedContainerColor: selectedContainerColor ?? FilterChipTokens.elevatedSelectedContainerColor(c), disabledSelectedContainerColor: disabledSelectedContainerColor ?? FilterChipTokens.elevatedDisabledContainerColor(c).copy(alpha: FilterChipTokens.elevatedDisabledContainerOpacity),
            selectedLabelColor: selectedLabelColor ?? FilterChipTokens.selectedLabelTextColor(c), selectedLeadingIconColor: selectedLeadingIconColor ?? FilterChipTokens.selectedLeadingIconColor(c),
            selectedTrailingIconColor: selectedTrailingIconColor ?? FilterChipTokens.selectedTrailingIconColor(c))
    }
    public static func filterChipBorder(enabled: Bool, selected: Bool, borderColor: Color? = nil, selectedBorderColor: Color = .clear, disabledBorderColor: Color? = nil, disabledSelectedBorderColor: Color = .clear,
                                        borderWidth: CGFloat = 1, selectedBorderWidth: CGFloat = 0) -> BorderStroke {
        let c = LocalMaterialColorScheme.current
        let color = enabled ? (selected ? selectedBorderColor : borderColor ?? FilterChipTokens.flatUnselectedOutlineColor(c))
            : selected ? disabledSelectedBorderColor : disabledBorderColor ?? FilterChipTokens.flatDisabledUnselectedOutlineColor(c).copy(alpha: FilterChipTokens.flatDisabledUnselectedOutlineOpacity)
        return BorderStroke(selected ? selectedBorderWidth : borderWidth, color)
    }
    public static func filterChipElevation() -> ComponentElevation {
        ComponentElevation(defaultElevation: FilterChipTokens.flatContainerElevation, pressedElevation: FilterChipTokens.flatSelectedPressedContainerElevation, focusedElevation: FilterChipTokens.flatSelectedFocusContainerElevation, hoveredElevation: FilterChipTokens.flatSelectedHoverContainerElevation, draggedElevation: FilterChipTokens.draggedContainerElevation, disabledElevation: FilterChipTokens.flatContainerElevation)
    }
    public static func elevatedFilterChipElevation() -> ComponentElevation {
        ComponentElevation(defaultElevation: FilterChipTokens.elevatedContainerElevation, pressedElevation: FilterChipTokens.elevatedPressedContainerElevation, focusedElevation: FilterChipTokens.elevatedFocusContainerElevation, hoveredElevation: FilterChipTokens.elevatedHoverContainerElevation, draggedElevation: FilterChipTokens.draggedContainerElevation, disabledElevation: FilterChipTokens.elevatedDisabledContainerElevation)
    }
}

public enum InputChipDefaults {
    public static func horizontalArrangement(_ spacing: CGFloat = 8) -> ChipArrangement { ChipArrangement(spacing) }
    public static let Height = InputChipTokens.containerHeight
    public static let IconSize = InputChipTokens.leadingIconSize
    public static let HorizontalSpacing: CGFloat = 8
    public static let AvatarSize = InputChipTokens.avatarSize
    public static let CompactHorizontalSpacing: CGFloat = 4
    public static func horizontalArrangement(hasAvatar: Bool, hasLeadingIcon: Bool, hasTrailingIcon: Bool) -> ChipArrangement { ChipArrangement(leadingSpacing: hasAvatar || hasLeadingIcon ? 4 : 8, trailingSpacing: hasTrailingIcon ? 4 : 8) }
    public static func contentPadding(hasAvatar: Bool, hasLeadingIcon: Bool, hasTrailingIcon: Bool) -> EdgeInsets { EdgeInsets(left: hasAvatar || !hasLeadingIcon ? 4 : 8, right: hasTrailingIcon ? 8 : 4) }
    public static var shape: Shape { InputChipTokens.containerShape(LocalMaterialShapes.current) }
    public static func shapes(shape: Shape? = nil, selectedShape: Shape? = nil, pressedShape: Shape? = nil) -> ChipShapes {
        let s = LocalMaterialShapes.current
        return ChipShapes(shape: shape ?? ChipsTokens.unselectedShape(s), selectedShape: selectedShape ?? ChipsTokens.selectedShape(s), pressedShape: pressedShape ?? ChipsTokens.pressedShape(s))
    }
    public static func inputChipColors(containerColor: Color? = nil, labelColor: Color? = nil, iconColor: Color? = nil, disabledContainerColor: Color? = nil, disabledLabelColor: Color? = nil,
                                        disabledLeadingIconColor: Color? = nil, disabledTrailingIconColor: Color? = nil, selectedContainerColor: Color? = nil, disabledSelectedContainerColor: Color? = nil,
                                        selectedLabelColor: Color? = nil, selectedLeadingIconColor: Color? = nil, selectedTrailingIconColor: Color? = nil,
                                        leadingIconColor: Color? = nil, trailingIconColor: Color? = nil) -> SelectableChipColors {
        let c = LocalMaterialColorScheme.current
        return SelectableChipColors(containerColor: containerColor ?? .clear, labelColor: labelColor ?? InputChipTokens.unselectedLabelTextColor(c),
            leadingIconColor: leadingIconColor ?? iconColor ?? InputChipTokens.unselectedLeadingIconColor(c), trailingIconColor: trailingIconColor ?? iconColor ?? InputChipTokens.unselectedTrailingIconColor(c),
            disabledContainerColor: disabledContainerColor ?? .clear,
            disabledLabelColor: disabledLabelColor ?? InputChipTokens.disabledLabelTextColor(c).copy(alpha: InputChipTokens.disabledLabelTextOpacity),
            disabledLeadingIconColor: disabledLeadingIconColor ?? InputChipTokens.disabledLeadingIconColor(c).copy(alpha: InputChipTokens.disabledLeadingIconOpacity),
            disabledTrailingIconColor: disabledTrailingIconColor ?? InputChipTokens.disabledTrailingIconColor(c).copy(alpha: InputChipTokens.disabledTrailingIconOpacity),
            selectedContainerColor: selectedContainerColor ?? InputChipTokens.selectedContainerColor(c), disabledSelectedContainerColor: disabledSelectedContainerColor ?? InputChipTokens.disabledSelectedContainerColor(c).copy(alpha: InputChipTokens.disabledSelectedContainerOpacity),
            selectedLabelColor: selectedLabelColor ?? InputChipTokens.selectedLabelTextColor(c), selectedLeadingIconColor: selectedLeadingIconColor ?? InputChipTokens.selectedLeadingIconColor(c),
            selectedTrailingIconColor: selectedTrailingIconColor ?? InputChipTokens.selectedTrailingIconColor(c))
    }
    public static func tonalInputChipColors(containerColor: Color? = nil, labelColor: Color? = nil, iconColor: Color? = nil, disabledContainerColor: Color? = nil, disabledLabelColor: Color? = nil,
                                        disabledLeadingIconColor: Color? = nil, disabledTrailingIconColor: Color? = nil, selectedContainerColor: Color? = nil, disabledSelectedContainerColor: Color? = nil,
                                        selectedLabelColor: Color? = nil, selectedLeadingIconColor: Color? = nil, selectedTrailingIconColor: Color? = nil,
                                        leadingIconColor: Color? = nil, trailingIconColor: Color? = nil) -> SelectableChipColors {
        let c = LocalMaterialColorScheme.current
        return SelectableChipColors(containerColor: containerColor ?? .clear, labelColor: labelColor ?? InputChipTokens.unselectedLabelTextColor(c),
            leadingIconColor: leadingIconColor ?? iconColor ?? ChipsTokens.unselectedLeadingIconColor(c), trailingIconColor: trailingIconColor ?? iconColor ?? InputChipTokens.unselectedTrailingIconColor(c),
            disabledContainerColor: disabledContainerColor ?? .clear,
            disabledLabelColor: disabledLabelColor ?? InputChipTokens.disabledLabelTextColor(c).copy(alpha: InputChipTokens.disabledLabelTextOpacity),
            disabledLeadingIconColor: disabledLeadingIconColor ?? InputChipTokens.disabledLeadingIconColor(c).copy(alpha: InputChipTokens.disabledLeadingIconOpacity),
            disabledTrailingIconColor: disabledTrailingIconColor ?? InputChipTokens.disabledTrailingIconColor(c).copy(alpha: InputChipTokens.disabledTrailingIconOpacity),
            selectedContainerColor: selectedContainerColor ?? InputChipTokens.selectedContainerColor(c), disabledSelectedContainerColor: disabledSelectedContainerColor ?? InputChipTokens.disabledSelectedContainerColor(c).copy(alpha: InputChipTokens.disabledSelectedContainerOpacity),
            selectedLabelColor: selectedLabelColor ?? InputChipTokens.selectedLabelTextColor(c), selectedLeadingIconColor: selectedLeadingIconColor ?? InputChipTokens.selectedLeadingIconColor(c),
            selectedTrailingIconColor: selectedTrailingIconColor ?? InputChipTokens.selectedTrailingIconColor(c))
    }
    public static func inputChipBorder(enabled: Bool, selected: Bool, borderColor: Color? = nil, selectedBorderColor: Color = .clear, disabledBorderColor: Color? = nil, disabledSelectedBorderColor: Color = .clear,
                                        borderWidth: CGFloat = 1, selectedBorderWidth: CGFloat = 0) -> BorderStroke {
        let c = LocalMaterialColorScheme.current
        let color = enabled ? (selected ? selectedBorderColor : borderColor ?? InputChipTokens.unselectedOutlineColor(c))
            : selected ? disabledSelectedBorderColor : disabledBorderColor ?? InputChipTokens.disabledUnselectedOutlineColor(c).copy(alpha: InputChipTokens.disabledUnselectedOutlineOpacity)
        return BorderStroke(selected ? selectedBorderWidth : borderWidth, color)
    }
    public static func inputChipElevation() -> ComponentElevation {
        ComponentElevation(defaultElevation: InputChipTokens.containerElevation, pressedElevation: InputChipTokens.containerElevation, focusedElevation: InputChipTokens.containerElevation, hoveredElevation: InputChipTokens.containerElevation, draggedElevation: InputChipTokens.draggedContainerElevation, disabledElevation: InputChipTokens.containerElevation)
    }
}

public enum SuggestionChipDefaults {
    public static func horizontalArrangement(_ spacing: CGFloat = 8) -> ChipArrangement { ChipArrangement(spacing) }
    public static let Height = SuggestionChipTokens.containerHeight
    public static let IconSize = SuggestionChipTokens.leadingIconSize
    public static let HorizontalSpacing: CGFloat = 8
    public static let ContentPadding = EdgeInsets(horizontal: 8)
    public static var shape: Shape { SuggestionChipTokens.containerShape(LocalMaterialShapes.current) }
    public static func suggestionChipColors(containerColor: Color? = nil, labelColor: Color? = nil, leadingIconContentColor: Color? = nil, trailingIconContentColor: Color? = nil,
                                        disabledContainerColor: Color? = nil, disabledLabelColor: Color? = nil, disabledLeadingIconContentColor: Color? = nil, disabledTrailingIconContentColor: Color? = nil, iconContentColor: Color? = nil, disabledIconContentColor: Color? = nil) -> ChipColors {
        let c = LocalMaterialColorScheme.current
        return ChipColors(containerColor: containerColor ?? .clear, labelColor: labelColor ?? SuggestionChipTokens.labelTextColor(c), leadingIconContentColor: leadingIconContentColor ?? iconContentColor ?? SuggestionChipTokens.leadingIconColor(c),
            trailingIconContentColor: trailingIconContentColor ?? LocalContentColor.current, disabledContainerColor: disabledContainerColor ?? .clear,
            disabledLabelColor: disabledLabelColor ?? SuggestionChipTokens.disabledLabelTextColor(c).copy(alpha: SuggestionChipTokens.disabledLabelTextOpacity),
            disabledLeadingIconContentColor: disabledLeadingIconContentColor ?? disabledIconContentColor ?? AssistChipTokens.disabledIconColor(c).copy(alpha: AssistChipTokens.disabledIconOpacity), disabledTrailingIconContentColor: disabledTrailingIconContentColor ?? AssistChipTokens.disabledIconColor(c).copy(alpha: AssistChipTokens.disabledIconOpacity))
    }
    public static func elevatedSuggestionChipColors(containerColor: Color? = nil, labelColor: Color? = nil, leadingIconContentColor: Color? = nil, trailingIconContentColor: Color? = nil,
                                        disabledContainerColor: Color? = nil, disabledLabelColor: Color? = nil, disabledLeadingIconContentColor: Color? = nil, disabledTrailingIconContentColor: Color? = nil, iconContentColor: Color? = nil, disabledIconContentColor: Color? = nil) -> ChipColors {
        let c = LocalMaterialColorScheme.current
        return ChipColors(containerColor: containerColor ?? SuggestionChipTokens.elevatedContainerColor(c), labelColor: labelColor ?? SuggestionChipTokens.labelTextColor(c), leadingIconContentColor: leadingIconContentColor ?? iconContentColor ?? SuggestionChipTokens.leadingIconColor(c),
            trailingIconContentColor: trailingIconContentColor ?? LocalContentColor.current, disabledContainerColor: disabledContainerColor ?? SuggestionChipTokens.elevatedDisabledContainerColor(c).copy(alpha: SuggestionChipTokens.elevatedDisabledContainerOpacity),
            disabledLabelColor: disabledLabelColor ?? SuggestionChipTokens.disabledLabelTextColor(c).copy(alpha: SuggestionChipTokens.disabledLabelTextOpacity),
            disabledLeadingIconContentColor: disabledLeadingIconContentColor ?? disabledIconContentColor ?? AssistChipTokens.disabledIconColor(c).copy(alpha: AssistChipTokens.disabledIconOpacity), disabledTrailingIconContentColor: disabledTrailingIconContentColor ?? AssistChipTokens.disabledIconColor(c).copy(alpha: AssistChipTokens.disabledIconOpacity))
    }
    public static func suggestionChipBorder(enabled: Bool, borderColor: Color? = nil, disabledBorderColor: Color? = nil, borderWidth: CGFloat = 1) -> BorderStroke {
        let c = LocalMaterialColorScheme.current
        return BorderStroke(borderWidth, enabled ? borderColor ?? SuggestionChipTokens.flatOutlineColor(c) : disabledBorderColor ?? SuggestionChipTokens.flatDisabledOutlineColor(c).copy(alpha: SuggestionChipTokens.flatDisabledOutlineOpacity))
    }
    public static func suggestionChipElevation() -> ComponentElevation {
        ComponentElevation(defaultElevation: SuggestionChipTokens.flatContainerElevation, pressedElevation: SuggestionChipTokens.flatContainerElevation, focusedElevation: SuggestionChipTokens.flatContainerElevation, hoveredElevation: SuggestionChipTokens.flatContainerElevation, draggedElevation: SuggestionChipTokens.draggedContainerElevation, disabledElevation: SuggestionChipTokens.flatContainerElevation)
    }
    public static func elevatedSuggestionChipElevation() -> ComponentElevation {
        ComponentElevation(defaultElevation: SuggestionChipTokens.elevatedContainerElevation, pressedElevation: SuggestionChipTokens.elevatedPressedContainerElevation, focusedElevation: SuggestionChipTokens.elevatedFocusContainerElevation, hoveredElevation: SuggestionChipTokens.elevatedHoverContainerElevation, draggedElevation: SuggestionChipTokens.draggedContainerElevation, disabledElevation: SuggestionChipTokens.elevatedDisabledContainerElevation)
    }
}
#endif
