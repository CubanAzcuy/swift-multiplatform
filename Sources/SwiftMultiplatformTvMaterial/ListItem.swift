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

/// A row of a list: a headline, and what stands before, after, above and below it.
public func ListItem(selected: Bool, onClick: @escaping () -> Void, headlineContent: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, onLongClick: (() -> Void)? = nil,
                     overlineContent: (() -> Void)? = nil, supportingContent: (() -> Void)? = nil, leadingContent: (() -> Void)? = nil, trailingContent: (() -> Void)? = nil,
                     tonalElevation: CGFloat = ListItemDefaults.TonalElevation, shape: ListItemShape? = nil, colors: ListItemColors? = nil, scale: ListItemScale? = nil, border: ListItemBorder? = nil,
                     glow: ListItemGlow? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    BaseListItem(selected, onClick, headlineContent, modifier, enabled, onLongClick, overlineContent, supportingContent, leadingContent, trailingContent, tonalElevation, shape, colors, scale, border, glow,
                 interactionSource, dense: false, file, line, column)
}

/// The same, lower and with smaller text.
public func DenseListItem(selected: Bool, onClick: @escaping () -> Void, headlineContent: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, onLongClick: (() -> Void)? = nil,
                          overlineContent: (() -> Void)? = nil, supportingContent: (() -> Void)? = nil, leadingContent: (() -> Void)? = nil, trailingContent: (() -> Void)? = nil,
                          tonalElevation: CGFloat = ListItemDefaults.TonalElevation, shape: ListItemShape? = nil, colors: ListItemColors? = nil, scale: ListItemScale? = nil, border: ListItemBorder? = nil,
                          glow: ListItemGlow? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    BaseListItem(selected, onClick, headlineContent, modifier, enabled, onLongClick, overlineContent, supportingContent, leadingContent, trailingContent, tonalElevation, shape, colors, scale, border, glow,
                 interactionSource, dense: true, file, line, column)
}

private func BaseListItem(_ selected: Bool, _ onClick: @escaping () -> Void, _ headlineContent: @escaping () -> Void, _ modifier: Modifier, _ enabled: Bool, _ onLongClick: (() -> Void)?,
                          _ overlineContent: (() -> Void)?, _ supportingContent: (() -> Void)?, _ leadingContent: (() -> Void)?, _ trailingContent: (() -> Void)?, _ tonalElevation: CGFloat, _ shape: ListItemShape?,
                          _ colors: ListItemColors?, _ scale: ListItemScale?, _ border: ListItemBorder?, _ glow: ListItemGlow?, _ interactionSource: MutableInteractionSource?, dense: Bool,
                          _ file: StaticString, _ line: UInt, _ column: UInt) {
    restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), SameClosure(f: headlineContent), modifier, enabled, SameClosure(f: onLongClick), SameClosure(f: overlineContent),
                                              SameClosure(f: supportingContent), SameClosure(f: leadingContent), SameClosure(f: trailingContent), tonalElevation, shape as Any, colors as Any, scale as Any,
                                              border as Any, glow as Any, interactionSource as Any, dense]) {
        let minHeight = listItemMinHeight(hasLeadingContent: leadingContent != nil, hasSupportingContent: supportingContent != nil, hasOverlineContent: overlineContent != nil, dense: dense)
        let shape = shape ?? ListItemDefaults.shape(), colors = colors ?? ListItemDefaults.colors(), scale = scale ?? ListItemDefaults.scale(), border = border ?? ListItemDefaults.border()
        Surface(selected: selected, onClick: onClick, modifier: Modifier.semantics(mergeDescendants: true, file: file, line: line, column: column) { $0.selected = selected }.then(modifier), enabled: enabled,
                onLongClick: onLongClick, tonalElevation: tonalElevation, shape: shape.toSelectableSurfaceShape(), colors: colors.toSelectableSurfaceColors(), scale: scale.toSelectableSurfaceScale(),
                border: border.toSelectableSurfaceBorder(), glow: (glow ?? ListItemDefaults.glow()).toSelectableSurfaceGlow(), interactionSource: interactionSource, file: file, line: line, column: column) {
            let type = MaterialThemeValues.typography, iconSize = dense ? ListItemDefaults.IconSizeDense : ListItemDefaults.IconSize
            Row(.defaultMinSize(minHeight: minHeight).padding(dense ? ListItemDefaults.ContentPaddingDense : ListItemDefaults.ContentPadding), verticalAlignment: .center) {
                if let leadingContent {
                    CompositionLocalProvider(LocalContentColor.provides(ListItemDefaults.LeadingContentColor)) {
                        Box(.defaultMinSize(minWidth: iconSize, minHeight: iconSize), contentAlignment: .center, content: leadingContent)
                    }
                    Spacer(.padding(end: ListItemDefaults.LeadingContentEndPadding))
                }
                Box(.weight(1)) {
                    Column {
                        if let overlineContent { Faded(ListItemDefaults.OverlineContentOpacity, type.labelSmall, overlineContent) }
                        ProvideTextStyle(dense ? type.titleSmall : type.titleMedium, content: headlineContent)
                        if let supportingContent { Faded(ListItemDefaults.SupportingContentOpacity, type.bodySmall, supportingContent) }
                    }
                }
                if let trailingContent {
                    Box(.padding(start: ListItemDefaults.TrailingContentStartPadding)) { ProvideTextStyle(dense ? type.labelSmall : type.labelLarge, content: trailingContent) }
                }
            }
        }
    }
}

private func Faded(_ opacity: Float, _ style: TextStyle, _ content: () -> Void, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    CompositionLocalProvider(LocalContentColor.provides(LocalContentColor.current.copy(alpha: opacity)), LocalTextStyle.provides(LocalTextStyle.current.merge(style)),
                             file: file, line: line, column: column, content: content)
}

func listItemMinHeight(hasLeadingContent: Bool, hasSupportingContent: Bool, hasOverlineContent: Bool, dense: Bool = false) -> CGFloat {
    if hasSupportingContent && hasOverlineContent { return dense ? ListItemDefaults.MinDenseContainerHeightThreeLine : ListItemDefaults.MinContainerHeightThreeLine }
    if hasSupportingContent || hasOverlineContent { return dense ? ListItemDefaults.MinDenseContainerHeightTwoLine : ListItemDefaults.MinContainerHeightTwoLine }
    if hasLeadingContent { return dense ? ListItemDefaults.MinDenseContainerHeightLeadingContent : ListItemDefaults.MinContainerHeightLeadingContent }
    return dense ? ListItemDefaults.MinDenseContainerHeight : ListItemDefaults.MinContainerHeight
}

extension ListItemShape {
    func toSelectableSurfaceShape() -> SelectableSurfaceShape {
        return SelectableSurfaceShape(shape: shape, focusedShape: focusedShape, pressedShape: pressedShape, selectedShape: selectedShape, disabledShape: disabledShape,
                focusedSelectedShape: focusedSelectedShape, focusedDisabledShape: focusedDisabledShape, pressedSelectedShape: pressedSelectedShape,
                selectedDisabledShape: disabledShape, focusedSelectedDisabledShape: focusedDisabledShape)
    }
}

extension ListItemColors {
    func toSelectableSurfaceColors() -> SelectableSurfaceColors {
        return SelectableSurfaceColors(containerColor: containerColor, contentColor: contentColor, focusedContainerColor: focusedContainerColor,
                focusedContentColor: focusedContentColor, pressedContainerColor: pressedContainerColor, pressedContentColor: pressedContentColor,
                selectedContainerColor: selectedContainerColor, selectedContentColor: selectedContentColor, disabledContainerColor: disabledContainerColor,
                disabledContentColor: disabledContentColor, focusedSelectedContainerColor: focusedSelectedContainerColor, focusedSelectedContentColor: focusedSelectedContentColor,
                pressedSelectedContainerColor: pressedSelectedContainerColor, pressedSelectedContentColor: pressedSelectedContentColor)
    }
}

extension ListItemScale {
    func toSelectableSurfaceScale() -> SelectableSurfaceScale {
        return SelectableSurfaceScale(scale: scale, focusedScale: focusedScale, pressedScale: pressedScale, selectedScale: selectedScale, disabledScale: disabledScale,
                focusedSelectedScale: focusedSelectedScale, focusedDisabledScale: focusedDisabledScale, pressedSelectedScale: pressedSelectedScale,
                selectedDisabledScale: disabledScale, focusedSelectedDisabledScale: focusedDisabledScale)
    }
}

extension ListItemBorder {
    func toSelectableSurfaceBorder() -> SelectableSurfaceBorder {
        return SelectableSurfaceBorder(border: border, focusedBorder: focusedBorder, pressedBorder: pressedBorder, selectedBorder: selectedBorder, disabledBorder: disabledBorder,
                focusedSelectedBorder: focusedSelectedBorder, focusedDisabledBorder: focusedDisabledBorder, pressedSelectedBorder: pressedSelectedBorder,
                selectedDisabledBorder: disabledBorder, focusedSelectedDisabledBorder: focusedDisabledBorder)
    }
}

extension ListItemGlow {
    func toSelectableSurfaceGlow() -> SelectableSurfaceGlow {
        return SelectableSurfaceGlow(glow: glow, focusedGlow: focusedGlow, pressedGlow: pressedGlow, selectedGlow: selectedGlow, focusedSelectedGlow: focusedSelectedGlow,
                pressedSelectedGlow: pressedSelectedGlow)
    }
}
#endif
