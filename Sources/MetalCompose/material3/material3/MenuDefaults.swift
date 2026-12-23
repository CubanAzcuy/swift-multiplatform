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
// Modified for MetalCompose: translated to Swift. Not here yet: groups and selectable items.
#if os(Android)
import ComposeFoundation
import MetalComposeRuntime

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
    /// For a Popup of your own that should sit where a menu would.
    public static func rememberDropdownMenuPopupPositionProvider(_ position: MenuAnchorPosition, offset: CGPoint = .zero, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> DropdownMenuPopupPositionProvider {
        remember(offset.x, offset.y, file: file, line: line, column: column) { DropdownMenuPositionProvider(offset, position) }
    }
}
#endif
