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

extension NavigationDrawerItemDefaults {
    public static let ContentAnimationEnter: EnterTransition = fadeIn() + slideIn { CGPoint(x: -$0.width, y: 0) }
    public static let ContentAnimationExit: ExitTransition = fadeOut() + slideOut { _ in .zero }
    public static var DefaultBorder: Border { Border(border: BorderStroke(2, MaterialThemeValues.colorScheme.border)) }

    /// A small label at the end of an item.
    public static func TrailingBadge(_ text: String, containerColor: Color? = nil, contentColor: Color? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        Box(.background(containerColor ?? TrailingBadgeContainerColor, shape: RoundedCornerShape(percent: 50)).padding(horizontal: 10, vertical: 2), file: file, line: line, column: column) {
            ProvideTextStyle(TrailingBadgeTextStyle) { Text(text, color: contentColor ?? TrailingBadgeContentColor) }
        }
    }
}

public enum NavigationDrawerItemDefaults {
    public static let IconSize: CGFloat = 24
    public static let CollapsedDrawerItemWidth: CGFloat = 56
    public static let ExpandedDrawerItemWidth: CGFloat = 256
    public static let ContainerHeightOneLine: CGFloat = 48
    public static let ContainerHeightTwoLine: CGFloat = 56
    public static let NavigationDrawerItemElevation = Elevation.Level0
    public static var TrailingBadgeContainerColor: Color { MaterialThemeValues.colorScheme.tertiary }
    public static var TrailingBadgeTextStyle: TextStyle { MaterialThemeValues.typography.labelSmall }
    public static var TrailingBadgeContentColor: Color { MaterialThemeValues.colorScheme.onTertiary }
    public static func shape(shape: Shape? = nil, focusedShape: Shape? = nil, pressedShape: Shape? = nil, selectedShape: Shape? = nil, disabledShape: Shape? = nil,
            focusedSelectedShape: Shape? = nil, focusedDisabledShape: Shape? = nil, pressedSelectedShape: Shape? = nil) -> NavigationDrawerItemShape {
        let shape = shape ?? RoundedCornerShape(percent: 50)
        let focusedShape = focusedShape ?? shape
        let pressedShape = pressedShape ?? shape
        let selectedShape = selectedShape ?? shape
        let disabledShape = disabledShape ?? shape
        let focusedSelectedShape = focusedSelectedShape ?? shape
        let focusedDisabledShape = focusedDisabledShape ?? disabledShape
        let pressedSelectedShape = pressedSelectedShape ?? shape
        return NavigationDrawerItemShape(shape: shape, focusedShape: focusedShape, pressedShape: pressedShape, selectedShape: selectedShape, disabledShape: disabledShape,
                focusedSelectedShape: focusedSelectedShape, focusedDisabledShape: focusedDisabledShape, pressedSelectedShape: pressedSelectedShape)
    }
    public static func colors(containerColor: Color = Color.clear, contentColor: Color? = nil, inactiveContentColor: Color? = nil, focusedContainerColor: Color? = nil,
            focusedContentColor: Color? = nil, pressedContainerColor: Color? = nil, pressedContentColor: Color? = nil, selectedContainerColor: Color? = nil,
            selectedContentColor: Color? = nil, disabledContainerColor: Color = Color.clear, disabledContentColor: Color? = nil, disabledInactiveContentColor: Color? = nil,
            focusedSelectedContainerColor: Color? = nil, focusedSelectedContentColor: Color? = nil, pressedSelectedContainerColor: Color? = nil,
            pressedSelectedContentColor: Color? = nil) -> NavigationDrawerItemColors {
        let contentColor = contentColor ?? MaterialThemeValues.colorScheme.onSurface
        let inactiveContentColor = inactiveContentColor ?? contentColor.copy(alpha: 0.4)
        let focusedContainerColor = focusedContainerColor ?? MaterialThemeValues.colorScheme.inverseSurface
        let focusedContentColor = focusedContentColor ?? contentColorFor(focusedContainerColor)
        let pressedContainerColor = pressedContainerColor ?? focusedContainerColor
        let pressedContentColor = pressedContentColor ?? contentColorFor(focusedContainerColor)
        let selectedContainerColor = selectedContainerColor ?? MaterialThemeValues.colorScheme.secondaryContainer.copy(alpha: 0.4)
        let selectedContentColor = selectedContentColor ?? MaterialThemeValues.colorScheme.onSecondaryContainer
        let disabledContentColor = disabledContentColor ?? MaterialThemeValues.colorScheme.onSurface
        let disabledInactiveContentColor = disabledInactiveContentColor ?? disabledContentColor.copy(alpha: 0.4)
        let focusedSelectedContainerColor = focusedSelectedContainerColor ?? focusedContainerColor
        let focusedSelectedContentColor = focusedSelectedContentColor ?? focusedContentColor
        let pressedSelectedContainerColor = pressedSelectedContainerColor ?? pressedContainerColor
        let pressedSelectedContentColor = pressedSelectedContentColor ?? pressedContentColor
        return NavigationDrawerItemColors(containerColor: containerColor, contentColor: contentColor, inactiveContentColor: inactiveContentColor,
                focusedContainerColor: focusedContainerColor, focusedContentColor: focusedContentColor, pressedContainerColor: pressedContainerColor,
                pressedContentColor: pressedContentColor, selectedContainerColor: selectedContainerColor, selectedContentColor: selectedContentColor,
                disabledContainerColor: disabledContainerColor, disabledContentColor: disabledContentColor, disabledInactiveContentColor: disabledInactiveContentColor,
                focusedSelectedContainerColor: focusedSelectedContainerColor, focusedSelectedContentColor: focusedSelectedContentColor,
                pressedSelectedContainerColor: pressedSelectedContainerColor, pressedSelectedContentColor: pressedSelectedContentColor)
    }
    public static func scale(scale: CGFloat = 1, focusedScale: CGFloat = 1.05, pressedScale: CGFloat? = nil, selectedScale: CGFloat? = nil, disabledScale: CGFloat? = nil,
            focusedSelectedScale: CGFloat? = nil, focusedDisabledScale: CGFloat? = nil, pressedSelectedScale: CGFloat? = nil) -> NavigationDrawerItemScale {
        let pressedScale = pressedScale ?? scale
        let selectedScale = selectedScale ?? scale
        let disabledScale = disabledScale ?? scale
        let focusedSelectedScale = focusedSelectedScale ?? focusedScale
        let focusedDisabledScale = focusedDisabledScale ?? disabledScale
        let pressedSelectedScale = pressedSelectedScale ?? scale
        return NavigationDrawerItemScale(scale: scale, focusedScale: focusedScale, pressedScale: pressedScale, selectedScale: selectedScale, disabledScale: disabledScale,
                focusedSelectedScale: focusedSelectedScale, focusedDisabledScale: focusedDisabledScale, pressedSelectedScale: pressedSelectedScale)
    }
    public static func border(border: Border = Border.None, focusedBorder: Border? = nil, pressedBorder: Border? = nil, selectedBorder: Border? = nil, disabledBorder: Border? = nil,
            focusedSelectedBorder: Border? = nil, focusedDisabledBorder: Border? = nil, pressedSelectedBorder: Border? = nil) -> NavigationDrawerItemBorder {
        let focusedBorder = focusedBorder ?? border
        let pressedBorder = pressedBorder ?? focusedBorder
        let selectedBorder = selectedBorder ?? border
        let disabledBorder = disabledBorder ?? border
        let focusedSelectedBorder = focusedSelectedBorder ?? focusedBorder
        let focusedDisabledBorder = focusedDisabledBorder ?? DefaultBorder
        let pressedSelectedBorder = pressedSelectedBorder ?? border
        return NavigationDrawerItemBorder(border: border, focusedBorder: focusedBorder, pressedBorder: pressedBorder, selectedBorder: selectedBorder, disabledBorder: disabledBorder,
                focusedSelectedBorder: focusedSelectedBorder, focusedDisabledBorder: focusedDisabledBorder, pressedSelectedBorder: pressedSelectedBorder)
    }
    public static func glow(glow: Glow = Glow.None, focusedGlow: Glow? = nil, pressedGlow: Glow? = nil, selectedGlow: Glow? = nil, focusedSelectedGlow: Glow? = nil,
            pressedSelectedGlow: Glow? = nil) -> NavigationDrawerItemGlow {
        let focusedGlow = focusedGlow ?? glow
        let pressedGlow = pressedGlow ?? glow
        let selectedGlow = selectedGlow ?? glow
        let focusedSelectedGlow = focusedSelectedGlow ?? focusedGlow
        let pressedSelectedGlow = pressedSelectedGlow ?? glow
        return NavigationDrawerItemGlow(glow: glow, focusedGlow: focusedGlow, pressedGlow: pressedGlow, selectedGlow: selectedGlow, focusedSelectedGlow: focusedSelectedGlow,
                pressedSelectedGlow: pressedSelectedGlow)
    }
}
#endif
