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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

extension TabRowScope {
    /// One tab. It is chosen by getting the focus (`onFocus`), not by a click.
    public func Tab(selected: Bool, onFocus: @escaping () -> Void, modifier: Modifier = .empty, onClick: @escaping () -> Void = {}, enabled: Bool = true, colors: TabColors? = nil,
                    interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
        let hasFocus = hasFocus
        restartable(siteKey(file, line, column), [selected, SameClosure(f: onFocus), modifier, SameClosure(f: onClick), enabled, colors as Any, interactionSource as Any, SameClosure(f: content), hasFocus]) {
            Surface(selected: selected, onClick: onClick,
                    modifier: modifier.onFocusChanged(file: file, line: line, column: column) { if $0.isFocused { onFocus() } }
                        .semantics(file: file, line: line, column: column) { $0.selected = selected; $0.role = .tab },
                    enabled: enabled, shape: SelectableSurfaceDefaults.shape(shape: .rectangle),
                    colors: (colors ?? TabDefaults.pillIndicatorTabColors()).toSelectableSurfaceColors(doesTabRowHaveFocus: hasFocus, enabled: enabled), scale: .None,
                    interactionSource: interactionSource, file: file, line: line, column: column) {
                Row(horizontalArrangement: .center, verticalAlignment: .center, content: content)
            }
        }
    }
}

extension TabColors {
    func toSelectableSurfaceColors(doesTabRowHaveFocus: Bool, enabled: Bool) -> SelectableSurfaceColors {
        SelectableSurfaceDefaults.colors(containerColor: .clear, contentColor: doesTabRowHaveFocus ? contentColor : inactiveContentColor, focusedContainerColor: .clear, focusedContentColor: focusedContentColor,
                                         pressedContainerColor: .clear, selectedContainerColor: .clear, selectedContentColor: enabled ? selectedContentColor : disabledSelectedContentColor,
                                         disabledContainerColor: .clear, disabledContentColor: doesTabRowHaveFocus ? disabledContentColor : disabledInactiveContentColor,
                                         focusedSelectedContainerColor: .clear, focusedSelectedContentColor: focusedSelectedContentColor, pressedSelectedContainerColor: .clear)
    }
}

public struct TabColors: Equatable {
    let contentColor, inactiveContentColor, selectedContentColor, focusedContentColor, focusedSelectedContentColor, disabledContentColor, disabledInactiveContentColor,
            disabledSelectedContentColor: Color
}

public enum TabDefaults {
    public static func underlinedIndicatorTabColors(contentColor: Color? = nil, inactiveContentColor: Color? = nil, selectedContentColor: Color? = nil,
            focusedContentColor: Color? = nil, focusedSelectedContentColor: Color? = nil, disabledContentColor: Color? = nil, disabledInactiveContentColor: Color? = nil,
            disabledSelectedContentColor: Color? = nil) -> TabColors {
        let contentColor = contentColor ?? LocalContentColor.current
        let inactiveContentColor = inactiveContentColor ?? contentColor.copy(alpha: 0.4)
        let selectedContentColor = selectedContentColor ?? MaterialThemeValues.colorScheme.onPrimaryContainer
        let focusedContentColor = focusedContentColor ?? MaterialThemeValues.colorScheme.primary
        let focusedSelectedContentColor = focusedSelectedContentColor ?? focusedContentColor
        let disabledContentColor = disabledContentColor ?? contentColor
        let disabledInactiveContentColor = disabledInactiveContentColor ?? disabledContentColor.copy(alpha: 0.4)
        let disabledSelectedContentColor = disabledSelectedContentColor ?? selectedContentColor
        return TabColors(contentColor: contentColor, inactiveContentColor: inactiveContentColor, selectedContentColor: selectedContentColor, focusedContentColor: focusedContentColor,
                focusedSelectedContentColor: focusedSelectedContentColor, disabledContentColor: disabledContentColor, disabledInactiveContentColor: disabledInactiveContentColor,
                disabledSelectedContentColor: disabledSelectedContentColor)
    }
    public static func pillIndicatorTabColors(contentColor: Color? = nil, inactiveContentColor: Color? = nil, selectedContentColor: Color? = nil, focusedContentColor: Color? = nil,
            focusedSelectedContentColor: Color? = nil, disabledContentColor: Color? = nil, disabledInactiveContentColor: Color? = nil,
            disabledSelectedContentColor: Color? = nil) -> TabColors {
        let contentColor = contentColor ?? LocalContentColor.current
        let inactiveContentColor = inactiveContentColor ?? contentColor.copy(alpha: 0.4)
        let selectedContentColor = selectedContentColor ?? MaterialThemeValues.colorScheme.onPrimaryContainer
        let focusedContentColor = focusedContentColor ?? MaterialThemeValues.colorScheme.surfaceVariant
        let focusedSelectedContentColor = focusedSelectedContentColor ?? focusedContentColor
        let disabledContentColor = disabledContentColor ?? contentColor
        let disabledInactiveContentColor = disabledInactiveContentColor ?? disabledContentColor.copy(alpha: 0.4)
        let disabledSelectedContentColor = disabledSelectedContentColor ?? selectedContentColor
        return TabColors(contentColor: contentColor, inactiveContentColor: inactiveContentColor, selectedContentColor: selectedContentColor, focusedContentColor: focusedContentColor,
                focusedSelectedContentColor: focusedSelectedContentColor, disabledContentColor: disabledContentColor, disabledInactiveContentColor: disabledInactiveContentColor,
                disabledSelectedContentColor: disabledSelectedContentColor)
    }
}
#endif
