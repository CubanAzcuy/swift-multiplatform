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
// Modified for SwiftMultiplatform: translated to Swift. The width is read where the item is measured, so opening the drawer composes an item once and not for every frame.
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

extension NavigationDrawerScope {
    /// A destination in a navigation drawer: an icon, and its text while the drawer is open.
    public func NavigationDrawerItem(selected: Bool, onClick: @escaping () -> Void, leadingContent: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, onLongClick: (() -> Void)? = nil,
                                     supportingContent: (() -> Void)? = nil, trailingContent: (() -> Void)? = nil, tonalElevation: CGFloat = NavigationDrawerItemDefaults.NavigationDrawerItemElevation,
                                     shape: NavigationDrawerItemShape? = nil, colors: NavigationDrawerItemColors? = nil, scale: NavigationDrawerItemScale = .None, border: NavigationDrawerItemBorder? = nil,
                                     glow: NavigationDrawerItemGlow? = nil, interactionSource: MutableInteractionSource? = nil,
                                     file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
        let hasFocus = hasFocus
        restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), SameClosure(f: leadingContent), modifier, enabled, SameClosure(f: onLongClick), SameClosure(f: supportingContent),
                                                  SameClosure(f: trailingContent), tonalElevation, shape as Any, colors as Any, scale, border as Any, glow as Any, interactionSource as Any, SameClosure(f: content), hasFocus]) {
            let animatedWidth = animateValueAsState(hasFocus ? NavigationDrawerItemDefaults.ExpandedDrawerItemWidth : NavigationDrawerItemDefaults.CollapsedDrawerItemWidth, converter: .cgFloat,
                                                    file: file, line: line, column: column)
            let itemHeight = supportingContent == nil ? NavigationDrawerItemDefaults.ContainerHeightOneLine : NavigationDrawerItemDefaults.ContainerHeightTwoLine
            ListItem(selected: selected, onClick: onClick, headlineContent: { WhileOpen(hasFocus, content) },
                     modifier: modifier.layout(file: file, line: line, column: column) { measurable, constraints in
                         let w = PixelGrid.round(animatedWidth.value), h = PixelGrid.round(itemHeight)
                         let p = measurable.measure(Constraints(minW: w, maxW: w, minH: h, maxH: h))
                         return layout(p.width, p.height) { _ in p.place(x: 0, y: 0) }
                     },
                     enabled: enabled, onLongClick: onLongClick, supportingContent: supportingContent.map { c in { WhileOpen(hasFocus, c) } },
                     leadingContent: { Box(.size(NavigationDrawerItemDefaults.IconSize), content: leadingContent) }, trailingContent: trailingContent.map { c in { WhileOpen(hasFocus, c) } },
                     tonalElevation: tonalElevation, shape: (shape ?? NavigationDrawerItemDefaults.shape()).toToggleableListItemShape(),
                     colors: (colors ?? NavigationDrawerItemDefaults.colors()).toToggleableListItemColors(hasFocus), scale: scale.toToggleableListItemScale(),
                     border: (border ?? NavigationDrawerItemDefaults.border()).toToggleableListItemBorder(), glow: (glow ?? NavigationDrawerItemDefaults.glow()).toToggleableListItemGlow(),
                     interactionSource: interactionSource, file: file, line: line, column: column)
        }
    }
}
private func WhileOpen(_ open: Bool, _ content: @escaping () -> Void) {
    AnimatedVisibility(open, enter: NavigationDrawerItemDefaults.ContentAnimationEnter, exit: NavigationDrawerItemDefaults.ContentAnimationExit) { _ in content() }
}


extension NavigationDrawerItemShape {
    func toToggleableListItemShape() -> ListItemShape {
        ListItemDefaults.shape(shape: shape, focusedShape: focusedShape, pressedShape: pressedShape, selectedShape: selectedShape, disabledShape: disabledShape,
                               focusedSelectedShape: focusedSelectedShape, focusedDisabledShape: focusedDisabledShape, pressedSelectedShape: pressedSelectedShape)
    }
}

extension NavigationDrawerItemScale {
    func toToggleableListItemScale() -> ListItemScale {
        ListItemDefaults.scale(scale: scale, focusedScale: focusedScale, pressedScale: pressedScale, selectedScale: selectedScale, disabledScale: disabledScale,
                               focusedSelectedScale: focusedSelectedScale, focusedDisabledScale: focusedDisabledScale, pressedSelectedScale: pressedSelectedScale)
    }
}

extension NavigationDrawerItemBorder {
    func toToggleableListItemBorder() -> ListItemBorder {
        ListItemDefaults.border(border: border, focusedBorder: focusedBorder, pressedBorder: pressedBorder, selectedBorder: selectedBorder, disabledBorder: disabledBorder,
                                focusedSelectedBorder: focusedSelectedBorder, focusedDisabledBorder: focusedDisabledBorder, pressedSelectedBorder: pressedSelectedBorder)
    }
}

extension NavigationDrawerItemGlow {
    func toToggleableListItemGlow() -> ListItemGlow {
        ListItemDefaults.glow(glow: glow, focusedGlow: focusedGlow, pressedGlow: pressedGlow, selectedGlow: selectedGlow, focusedSelectedGlow: focusedSelectedGlow,
                              pressedSelectedGlow: pressedSelectedGlow)
    }
}

extension NavigationDrawerItemColors {
    func toToggleableListItemColors(_ hasFocus: Bool) -> ListItemColors {
        ListItemDefaults.colors(containerColor: containerColor, contentColor: hasFocus ? contentColor : inactiveContentColor, focusedContainerColor: focusedContainerColor,
                                focusedContentColor: focusedContentColor, pressedContainerColor: pressedContainerColor, pressedContentColor: pressedContentColor,
                                selectedContainerColor: selectedContainerColor, selectedContentColor: selectedContentColor, disabledContainerColor: disabledContainerColor,
                                disabledContentColor: hasFocus ? disabledContentColor : disabledInactiveContentColor, focusedSelectedContainerColor: focusedSelectedContainerColor,
                                focusedSelectedContentColor: focusedSelectedContentColor, pressedSelectedContainerColor: pressedSelectedContainerColor,
                                pressedSelectedContentColor: pressedSelectedContentColor)
    }
}
#endif
