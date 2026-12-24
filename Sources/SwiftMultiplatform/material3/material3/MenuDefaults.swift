/*
 * Copyright 2025 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Not here yet: the smaller sizes for a mouse.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

public enum MenuDefaults {
    public static let DefaultMenuProperties = PopupProperties(focusable: true)
    public static let TonalElevation: CGFloat = 0, ShadowElevation: CGFloat = 3
    public static let DropdownMenuItemContentPadding = EdgeInsets(horizontal: 12, vertical: 0)
    public static var shape: Shape { MenuTokens.containerShape(LocalMaterialShapes.current) }
    public static var containerColor: Color { MenuTokens.containerColor(LocalMaterialColorScheme.current) }
    public static func itemColors(textColor: Color? = nil, leadingIconColor: Color? = nil, trailingIconColor: Color? = nil,
                                  disabledTextColor: Color? = nil, disabledLeadingIconColor: Color? = nil, disabledTrailingIconColor: Color? = nil) -> MenuItemColors {
        let c = LocalMaterialColorScheme.current, T = ListTokens.self
        return MenuItemColors(textColor: textColor ?? T.itemLabelTextColor(c), leadingIconColor: leadingIconColor ?? T.itemLeadingIconColor(c), trailingIconColor: trailingIconColor ?? T.itemTrailingIconColor(c),
                              disabledTextColor: disabledTextColor ?? T.itemDisabledLabelTextColor(c).copy(alpha: T.itemDisabledLabelTextOpacity),
                              disabledLeadingIconColor: disabledLeadingIconColor ?? T.itemDisabledLeadingIconColor(c).copy(alpha: T.itemDisabledLeadingIconOpacity),
                              disabledTrailingIconColor: disabledTrailingIconColor ?? T.itemDisabledTrailingIconColor(c).copy(alpha: T.itemDisabledTrailingIconOpacity))
    }
    /// For items of a vibrant group.
    public static func itemVibrantColors(textColor: Color? = nil, leadingIconColor: Color? = nil, trailingIconColor: Color? = nil,
                                         disabledTextColor: Color? = nil, disabledLeadingIconColor: Color? = nil, disabledTrailingIconColor: Color? = nil) -> MenuItemColors {
        let c = LocalMaterialColorScheme.current, T = VibrantMenuTokens.self
        return MenuItemColors(textColor: textColor ?? T.itemLabelTextColor(c), leadingIconColor: leadingIconColor ?? T.itemLeadingIconColor(c), trailingIconColor: trailingIconColor ?? T.itemTrailingIconColor(c),
                              disabledTextColor: disabledTextColor ?? T.itemDisabledLabelTextColor(c).copy(alpha: T.itemDisabledLabelTextOpacity),
                              disabledLeadingIconColor: disabledLeadingIconColor ?? T.itemDisabledLeadingIconColor(c).copy(alpha: T.itemDisabledLeadingIconOpacity),
                              disabledTrailingIconColor: disabledTrailingIconColor ?? T.itemDisabledTrailingIconColor(c).copy(alpha: T.itemDisabledTrailingIconOpacity),
                              containerColor: T.containerColor(c), disabledContainerColor: T.containerColor(c))
    }
    public static func selectableItemColors(textColor: Color? = nil, containerColor: Color? = nil, leadingIconColor: Color? = nil, trailingContentColor: Color? = nil,
                                            disabledTextColor: Color? = nil, disabledContainerColor: Color? = nil, disabledLeadingIconColor: Color? = nil, disabledTrailingContentColor: Color? = nil,
                                            selectedTextColor: Color? = nil, selectedContainerColor: Color? = nil, selectedLeadingIconColor: Color? = nil, selectedTrailingContentColor: Color? = nil) -> SelectableMenuItemColors {
        let c = LocalMaterialColorScheme.current, T = StandardMenuTokens.self
        return SelectableMenuItemColors(
            textColor: textColor ?? T.itemLabelTextColor(c), containerColor: containerColor ?? T.containerColor(c),
            leadingIconColor: leadingIconColor ?? T.itemLeadingIconColor(c), trailingContentColor: trailingContentColor ?? T.itemTrailingIconColor(c),
            disabledTextColor: disabledTextColor ?? T.itemDisabledLabelTextColor(c).copy(alpha: T.itemDisabledLabelTextOpacity), disabledContainerColor: disabledContainerColor ?? T.containerColor(c),
            disabledLeadingIconColor: disabledLeadingIconColor ?? T.itemDisabledLeadingIconColor(c).copy(alpha: T.itemDisabledLeadingIconOpacity),
            disabledTrailingContentColor: disabledTrailingContentColor ?? T.itemDisabledTrailingIconColor(c).copy(alpha: T.itemDisabledTrailingIconOpacity),
            selectedTextColor: selectedTextColor ?? T.itemSelectedLabelTextColor(c), selectedContainerColor: selectedContainerColor ?? T.itemSelectedContainerColor(c),
            selectedLeadingIconColor: selectedLeadingIconColor ?? T.itemSelectedLeadingIconColor(c), selectedTrailingContentColor: selectedTrailingContentColor ?? T.itemSelectedTrailingIconColor(c))
    }
    public static func selectableItemVibrantColors(textColor: Color? = nil, containerColor: Color? = nil, leadingIconColor: Color? = nil, trailingContentColor: Color? = nil,
                                            disabledTextColor: Color? = nil, disabledContainerColor: Color? = nil, disabledLeadingIconColor: Color? = nil, disabledTrailingContentColor: Color? = nil,
                                            selectedTextColor: Color? = nil, selectedContainerColor: Color? = nil, selectedLeadingIconColor: Color? = nil, selectedTrailingContentColor: Color? = nil) -> SelectableMenuItemColors {
        let c = LocalMaterialColorScheme.current, T = VibrantMenuTokens.self
        return SelectableMenuItemColors(
            textColor: textColor ?? T.itemLabelTextColor(c), containerColor: containerColor ?? T.containerColor(c),
            leadingIconColor: leadingIconColor ?? T.itemLeadingIconColor(c), trailingContentColor: trailingContentColor ?? T.itemTrailingIconColor(c),
            disabledTextColor: disabledTextColor ?? T.itemDisabledLabelTextColor(c).copy(alpha: T.itemDisabledLabelTextOpacity), disabledContainerColor: disabledContainerColor ?? T.containerColor(c),
            disabledLeadingIconColor: disabledLeadingIconColor ?? T.itemDisabledLeadingIconColor(c).copy(alpha: T.itemDisabledLeadingIconOpacity),
            disabledTrailingContentColor: disabledTrailingContentColor ?? T.itemDisabledTrailingIconColor(c).copy(alpha: T.itemDisabledTrailingIconOpacity),
            selectedTextColor: selectedTextColor ?? T.itemSelectedLabelTextColor(c), selectedContainerColor: selectedContainerColor ?? T.itemSelectedContainerColor(c),
            selectedLeadingIconColor: selectedLeadingIconColor ?? T.itemSelectedLeadingIconColor(c), selectedTrailingContentColor: selectedTrailingContentColor ?? T.itemSelectedTrailingIconColor(c))
    }

    public static var TrailingIconSize: CGFloat { shouldUsePrecisionPointerComponentSizing ? 24 : SegmentedMenuTokens.itemTrailingIconSize }
    public static let LeadingIconSize = SegmentedMenuTokens.itemLeadingIconSize, GroupSpacing = SegmentedMenuTokens.segmentedGap
    public static let HorizontalDividerPadding = EdgeInsets(horizontal: 12, vertical: 2), DropdownMenuGroupLabelHorizontalPadding = EdgeInsets(left: 12, top: 0, right: 4, bottom: 0)
    public static var DropdownMenuSelectableItemContentPadding: EdgeInsets { shouldUsePrecisionPointerComponentSizing ? EdgeInsets(left: 16, top: 12, right: 10, bottom: 12) : EdgeInsets(horizontal: 12, vertical: 12) }
    public static let DropdownMenuGroupContentPadding = EdgeInsets(horizontal: 0, vertical: 2)
    public static var DropdownMenuItemTrailingLabelHorizontalPadding: EdgeInsets { EdgeInsets(left: 0, top: 0, right: shouldUsePrecisionPointerComponentSizing ? 6 : 0, bottom: 0) }
    public static let DropdownMenuItemHorizontalArrangement = Arrangement.spacedBy(8, alignment: HAlign.start)
    public static var groupStandardContainerColor: Color { StandardMenuTokens.containerColor(LocalMaterialColorScheme.current) }
    public static var groupVibrantContainerColor: Color { VibrantMenuTokens.containerColor(LocalMaterialColorScheme.current) }

    private static func ends(_ top: CGFloat, _ bottom: CGFloat) -> Shape { .rounded(topStart: top, topEnd: top, bottomEnd: bottom, bottomStart: bottom) }
    public static var leadingGroupShape: Shape { ends(16, 8) }
    public static var middleGroupShape: Shape { SegmentedMenuTokens.groupShape(LocalMaterialShapes.current) }
    public static var trailingGroupShape: Shape { ends(8, 16) }
    public static var standaloneGroupShape: Shape { SegmentedMenuTokens.containerShape(LocalMaterialShapes.current) }
    public static var inactiveGroupShape: Shape { SegmentedMenuTokens.inactiveContainerShape(LocalMaterialShapes.current) }
    public static var leadingItemShape: Shape { ends(12, 4) }
    public static var middleItemShape: Shape { SegmentedMenuTokens.itemShape(LocalMaterialShapes.current) }
    public static var trailingItemShape: Shape { ends(4, 12) }
    public static var standaloneItemShape: Shape { middleItemShape }
    public static var selectedItemShape: Shape { SegmentedMenuTokens.itemSelectedShape(LocalMaterialShapes.current) }
    /// The shapes of group or item `index` of `count`: the outer corners are rounder.
    public static func groupShape(index: Int, count: Int) -> MenuGroupShapes {
        groupShapes(shape: count == 1 ? nil : index == 0 ? leadingGroupShape : index == count - 1 ? trailingGroupShape : middleGroupShape)
    }
    public static func itemShape(index: Int, count: Int) -> MenuItemShapes {
        itemShapes(shape: count == 1 ? nil : index == 0 ? leadingItemShape : index == count - 1 ? trailingItemShape : middleItemShape)
    }
    public static func itemShapes(shape: Shape? = nil, selectedShape: Shape? = nil) -> MenuItemShapes { MenuItemShapes(shape: shape ?? standaloneItemShape, selectedShape: selectedShape ?? selectedItemShape) }
    public static func groupShapes(shape: Shape? = nil, inactiveShape: Shape? = nil) -> MenuGroupShapes { MenuGroupShapes(shape: shape ?? standaloneGroupShape, inactiveShape: inactiveShape ?? inactiveGroupShape) }

    /// A group's name, above its items.
    public static func DropdownMenuGroupLabel(modifier: Modifier = .empty, contentAlignment: Alignment = .centerStart, padding: EdgeInsets = DropdownMenuGroupLabelHorizontalPadding,
                                              file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
        restartable(siteKey(file, line, column), [modifier, contentAlignment, padding, SameClosure(f: content)]) {
            ProvideTextStyle(LocalMaterialTypography.current.labelLarge) {
                Box(modifier.sizeIn(minWidth: DropdownMenuItemDefaultMinWidth, minHeight: 32, maxWidth: DropdownMenuItemDefaultMaxWidth).paddingRelative(padding), contentAlignment: contentAlignment,
                    file: file, line: line, column: column, content: content)
            }
        }
    }
    /// Text at the end of an item, such as a keyboard shortcut.
    public static func DropdownMenuItemTrailingLabel(modifier: Modifier = .empty, padding: EdgeInsets = DropdownMenuItemTrailingLabelHorizontalPadding, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
        restartable(siteKey(file, line, column), [modifier, padding, SameClosure(f: content)]) {
            ProvideTextStyle(LocalMaterialTypography.current.labelLarge) { Box(modifier.paddingRelative(padding), file: file, line: line, column: column, content: content) }
        }
    }
    /// For a Popup of your own that should sit where a menu would.
    public static func rememberDropdownMenuPopupPositionProvider(_ position: MenuAnchorPosition, offset: CGPoint = .zero, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> DropdownMenuPopupPositionProvider {
        remember(EqualKey(SameFunction(position.xCandidates)), EqualKey(SameFunction(position.yCandidates)), offset.x, offset.y, file: file, line: line, column: column) { DropdownMenuPositionProvider(offset, position) }
    }
}
#endif
