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
// Modified for SwiftMultiplatform: translated to Swift. The popup doesn't take the focus: it is in the same window, and the selection would end with its focus.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

enum ContextMenuSpec {
    static let containerWidthMin: CGFloat = 112, containerWidthMax: CGFloat = 280, listItemHeight: CGFloat = 48
    static let menuContainerElevation: CGFloat = 3, cornerRadius: CGFloat = 4
    static let horizontalPadding: CGFloat = 12, verticalPadding: CGFloat = 8, iconSize: CGFloat = 24
    static let dividerHeight: CGFloat = 1, dividerVerticalPadding: CGFloat = 8
    static func textStyle(_ color: Color) -> TextStyle {
        TextStyle(color: color, fontSize: .sp(14), fontWeight: .medium, letterSpacing: .sp(0.1), textAlign: .start, lineHeight: .sp(20))
    }
}

#if os(Android)
/// The menu's window takes the window focus; the focus in the page, and with it the text selection, stays.
private let defaultPopupProperties = PopupProperties(focusable: true)
#else
/// Not focusable where a popup is drawn in the page: it would take keys and Escape from the text behind it.
private let defaultPopupProperties: PopupProperties = {
    var p = PopupProperties(focusable: false)
    p.keepsOutsideTouches = true      // the tap that closes it presses nothing, as with Android's focusable window
    return p
}()
#endif

func ContextMenuPopup(popupPositionProvider: PopupPositionProvider, onDismiss: @escaping () -> Void, modifier: Modifier = .empty,
                      colors: ContextMenuColors? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                      contextMenuBuilderBlock: @escaping (ContextMenuScope) -> Void) {
    let colors = colors ?? computeContextMenuColors()
    #if os(Linux)
    // It has no focus of its own to be told of Back and Escape.
    BackHandler(file: file, line: line, column: column &+ 1) { onDismiss() }
    #endif
    Popup(popupPositionProvider: popupPositionProvider, onDismissRequest: onDismiss, properties: defaultPopupProperties,
          file: file, line: line, column: column) {
        ContextMenuColumnBuilder(modifier: modifier, colors: colors, contextMenuBuilderBlock: contextMenuBuilderBlock)
    }
}

func ContextMenuColumnBuilder(modifier: Modifier = .empty, colors: ContextMenuColors = .default, contextMenuBuilderBlock: @escaping (ContextMenuScope) -> Void) {
    ContextMenuColumn(colors: colors, modifier: modifier) {
        let scope = remember { ContextMenuScope() }
        scope.clear()
        contextMenuBuilderBlock(scope)
        scope.content(colors)
    }
}

func ContextMenuColumn(colors: ContextMenuColors, modifier: Modifier = .empty,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    let scroll = rememberScrollState(file: file, line: line, column: column)
    Column(modifier
        .shadow(ContextMenuSpec.menuContainerElevation, shape: RoundedCornerShape(ContextMenuSpec.cornerRadius))
        .background(colors.backgroundColor)
        .width(IntrinsicSize.Max)
        .padding(vertical: ContextMenuSpec.verticalPadding)
        .verticalScroll(scroll), file: file, line: line, column: column, content: content)
}

/// Very similar to M3 DropdownMenuItemContent.
func ContextMenuItem(label: String, enabled: Bool, colors: ContextMenuColors, modifier: Modifier = .empty,
                     leadingIcon: ((Color) -> Void)? = nil, onClick: @escaping () -> Void) {
    Row(modifier
        // Semantics can call this even if it is disabled.
        .clickable(enabled: enabled, onClickLabel: label) { if enabled { onClick() } }
        .fillMaxWidth()
        .sizeIn(minWidth: ContextMenuSpec.containerWidthMin, minHeight: ContextMenuSpec.listItemHeight,
                maxWidth: ContextMenuSpec.containerWidthMax, maxHeight: ContextMenuSpec.listItemHeight)
        .padding(horizontal: ContextMenuSpec.horizontalPadding),
        spacing: ContextMenuSpec.horizontalPadding, verticalAlignment: .center) {
        if let leadingIcon {
            Box(Modifier.empty.requiredSizeIn(minWidth: ContextMenuSpec.iconSize, maxWidth: ContextMenuSpec.iconSize, maxHeight: ContextMenuSpec.iconSize)) {
                leadingIcon(enabled ? colors.iconColor : colors.disabledIconColor)
            }
        }
        BasicText(label, modifier: Modifier.empty.weight(1, fill: true),
                  style: ContextMenuSpec.textStyle(enabled ? colors.textColor : colors.disabledTextColor), maxLines: 1)
    }
}

/// A menu takes items, not composables of its own: this maps them to the menu's rows.
final class ContextMenuScope {
    private var composables: [(ContextMenuColors) -> Void] = []

    func content(_ colors: ContextMenuColors) {
        for (i, composable) in composables.enumerated() { key(i) { composable(colors) } }
    }
    func clear() { composables.removeAll() }

    /// Adds an item to the list. To close the menu when it is clicked, do that in `onClick`.
    func item(label: @escaping () -> String, modifier: Modifier = .empty, enabled: Bool = true,
              leadingIcon: ((Color) -> Void)? = nil, onClick: @escaping () -> Void) {
        composables.append { colors in
            let resolved = label()
            #if os(Android) || os(Linux)
            precondition(!resolved.allSatisfy(\.isWhitespace), "Label must not be blank")
            #endif
            ContextMenuItem(label: resolved, enabled: enabled, colors: colors, modifier: modifier, leadingIcon: leadingIcon, onClick: onClick)
        }
    }

    func separator() {
        composables.append { colors in
            Box(Modifier.empty.padding(vertical: ContextMenuSpec.dividerVerticalPadding).fillMaxWidth().height(ContextMenuSpec.dividerHeight)
                .background(colors.iconColor)) {}
        }
    }
}

private let disabledAlpha: Float = 0.38

struct ContextMenuColors: Equatable {
    let backgroundColor: Color, textColor: Color, iconColor: Color, disabledTextColor: Color, disabledIconColor: Color
    static let `default` = ContextMenuColors(backgroundColor: .white, textColor: .black, iconColor: .black,
                                             disabledTextColor: Color.black.copy(alpha: disabledAlpha), disabledIconColor: Color.black.copy(alpha: disabledAlpha))
}
#endif
