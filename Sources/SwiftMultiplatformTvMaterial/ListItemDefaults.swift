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

extension ListItemDefaults {
    static var FocusedDisabledBorder: Border { Border(border: BorderStroke(2, MaterialThemeValues.colorScheme.border)) }
}

public enum ListItemDefaults {
    public static let IconSize: CGFloat = 32
    public static let IconSizeDense: CGFloat = 20
    public static let TonalElevation = Elevation.Level0
    static let ContainerShape = RoundedCornerShape(8)
    static let SelectedContainerColorOpacity: Float = 0.4
    static let ContentPadding = EdgeInsets(horizontal: 16, vertical: 12)
    static let ContentPaddingDense = EdgeInsets(horizontal: 12, vertical: 10)
    static var LeadingContentColor: Color { LocalContentColor.current.copy(alpha: 0.8) }
    static let OverlineContentOpacity: Float = 0.6
    static let SupportingContentOpacity: Float = 0.8
    static let LeadingContentEndPadding: CGFloat = 8
    static let TrailingContentStartPadding: CGFloat = 8
    static let MinContainerHeight: CGFloat = 48
    static let MinContainerHeightLeadingContent: CGFloat = 56
    static let MinContainerHeightTwoLine: CGFloat = 64
    static let MinContainerHeightThreeLine: CGFloat = 80
    static let MinDenseContainerHeight: CGFloat = 40
    static let MinDenseContainerHeightLeadingContent: CGFloat = 40
    static let MinDenseContainerHeightTwoLine: CGFloat = 56
    static let MinDenseContainerHeightThreeLine: CGFloat = 72
    public static func shape(shape: Shape? = nil, focusedShape: Shape? = nil, pressedShape: Shape? = nil, selectedShape: Shape? = nil, disabledShape: Shape? = nil,
            focusedSelectedShape: Shape? = nil, focusedDisabledShape: Shape? = nil, pressedSelectedShape: Shape? = nil) -> ListItemShape {
        let shape = shape ?? ContainerShape
        let focusedShape = focusedShape ?? shape
        let pressedShape = pressedShape ?? shape
        let selectedShape = selectedShape ?? shape
        let disabledShape = disabledShape ?? shape
        let focusedSelectedShape = focusedSelectedShape ?? shape
        let focusedDisabledShape = focusedDisabledShape ?? disabledShape
        let pressedSelectedShape = pressedSelectedShape ?? shape
        return ListItemShape(shape: shape, focusedShape: focusedShape, pressedShape: pressedShape, selectedShape: selectedShape, disabledShape: disabledShape,
                focusedSelectedShape: focusedSelectedShape, focusedDisabledShape: focusedDisabledShape, pressedSelectedShape: pressedSelectedShape)
    }
    public static func colors(containerColor: Color = Color.clear, contentColor: Color? = nil, focusedContainerColor: Color? = nil, focusedContentColor: Color? = nil,
            pressedContainerColor: Color? = nil, pressedContentColor: Color? = nil, selectedContainerColor: Color? = nil, selectedContentColor: Color? = nil,
            disabledContainerColor: Color = Color.clear, disabledContentColor: Color? = nil, focusedSelectedContainerColor: Color? = nil, focusedSelectedContentColor: Color? = nil,
            pressedSelectedContainerColor: Color? = nil, pressedSelectedContentColor: Color? = nil) -> ListItemColors {
        let contentColor = contentColor ?? MaterialThemeValues.colorScheme.onSurface
        let focusedContainerColor = focusedContainerColor ?? MaterialThemeValues.colorScheme.inverseSurface
        let focusedContentColor = focusedContentColor ?? contentColorFor(focusedContainerColor)
        let pressedContainerColor = pressedContainerColor ?? focusedContainerColor
        let pressedContentColor = pressedContentColor ?? contentColorFor(focusedContainerColor)
        let selectedContainerColor = selectedContainerColor ?? MaterialThemeValues.colorScheme.secondaryContainer.copy(alpha: SelectedContainerColorOpacity)
        let selectedContentColor = selectedContentColor ?? MaterialThemeValues.colorScheme.onSecondaryContainer
        let disabledContentColor = disabledContentColor ?? MaterialThemeValues.colorScheme.onSurface
        let focusedSelectedContainerColor = focusedSelectedContainerColor ?? focusedContainerColor
        let focusedSelectedContentColor = focusedSelectedContentColor ?? focusedContentColor
        let pressedSelectedContainerColor = pressedSelectedContainerColor ?? pressedContainerColor
        let pressedSelectedContentColor = pressedSelectedContentColor ?? pressedContentColor
        return ListItemColors(containerColor: containerColor, contentColor: contentColor, focusedContainerColor: focusedContainerColor, focusedContentColor: focusedContentColor,
                pressedContainerColor: pressedContainerColor, pressedContentColor: pressedContentColor, selectedContainerColor: selectedContainerColor,
                selectedContentColor: selectedContentColor, disabledContainerColor: disabledContainerColor, disabledContentColor: disabledContentColor,
                focusedSelectedContainerColor: focusedSelectedContainerColor, focusedSelectedContentColor: focusedSelectedContentColor,
                pressedSelectedContainerColor: pressedSelectedContainerColor, pressedSelectedContentColor: pressedSelectedContentColor)
    }
    public static func scale(scale: CGFloat = 1, focusedScale: CGFloat = 1.05, pressedScale: CGFloat? = nil, selectedScale: CGFloat? = nil, disabledScale: CGFloat? = nil,
            focusedSelectedScale: CGFloat? = nil, focusedDisabledScale: CGFloat? = nil, pressedSelectedScale: CGFloat? = nil) -> ListItemScale {
        let pressedScale = pressedScale ?? scale
        let selectedScale = selectedScale ?? scale
        let disabledScale = disabledScale ?? scale
        let focusedSelectedScale = focusedSelectedScale ?? focusedScale
        let focusedDisabledScale = focusedDisabledScale ?? disabledScale
        let pressedSelectedScale = pressedSelectedScale ?? scale
        return ListItemScale(scale: scale, focusedScale: focusedScale, pressedScale: pressedScale, selectedScale: selectedScale, disabledScale: disabledScale,
                focusedSelectedScale: focusedSelectedScale, focusedDisabledScale: focusedDisabledScale, pressedSelectedScale: pressedSelectedScale)
    }
    public static func border(border: Border = Border.None, focusedBorder: Border? = nil, pressedBorder: Border? = nil, selectedBorder: Border? = nil, disabledBorder: Border? = nil,
            focusedSelectedBorder: Border? = nil, focusedDisabledBorder: Border? = nil, pressedSelectedBorder: Border? = nil) -> ListItemBorder {
        let focusedBorder = focusedBorder ?? border
        let pressedBorder = pressedBorder ?? focusedBorder
        let selectedBorder = selectedBorder ?? border
        let disabledBorder = disabledBorder ?? border
        let focusedSelectedBorder = focusedSelectedBorder ?? focusedBorder
        let focusedDisabledBorder = focusedDisabledBorder ?? FocusedDisabledBorder
        let pressedSelectedBorder = pressedSelectedBorder ?? border
        return ListItemBorder(border: border, focusedBorder: focusedBorder, pressedBorder: pressedBorder, selectedBorder: selectedBorder, disabledBorder: disabledBorder,
                focusedSelectedBorder: focusedSelectedBorder, focusedDisabledBorder: focusedDisabledBorder, pressedSelectedBorder: pressedSelectedBorder)
    }
    public static func glow(glow: Glow = Glow.None, focusedGlow: Glow? = nil, pressedGlow: Glow? = nil, selectedGlow: Glow? = nil, focusedSelectedGlow: Glow? = nil,
            pressedSelectedGlow: Glow? = nil) -> ListItemGlow {
        let focusedGlow = focusedGlow ?? glow
        let pressedGlow = pressedGlow ?? glow
        let selectedGlow = selectedGlow ?? glow
        let focusedSelectedGlow = focusedSelectedGlow ?? focusedGlow
        let pressedSelectedGlow = pressedSelectedGlow ?? glow
        return ListItemGlow(glow: glow, focusedGlow: focusedGlow, pressedGlow: pressedGlow, selectedGlow: selectedGlow, focusedSelectedGlow: focusedSelectedGlow,
                pressedSelectedGlow: pressedSelectedGlow)
    }
}
#endif
