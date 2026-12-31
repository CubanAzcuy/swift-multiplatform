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

public enum SurfaceDefaults {
    public static var shape: Shape { Shape.rectangle }
    public static func colors(containerColor: Color? = nil, contentColor: Color? = nil) -> SurfaceColors {
        let containerColor = containerColor ?? MaterialThemeValues.colorScheme.surface
        let contentColor = contentColor ?? contentColorFor(containerColor)
        return SurfaceColors(containerColor: containerColor, contentColor: contentColor)
    }
    static let border: Border = Border.None
    static let glow: Glow = Glow.None
}

public enum ClickableSurfaceDefaults {
    public static func shape(shape: Shape? = nil, focusedShape: Shape? = nil, pressedShape: Shape? = nil, disabledShape: Shape? = nil,
            focusedDisabledShape: Shape? = nil) -> ClickableSurfaceShape {
        let shape = shape ?? MaterialThemeValues.shapes.medium
        let focusedShape = focusedShape ?? shape
        let pressedShape = pressedShape ?? shape
        let disabledShape = disabledShape ?? shape
        let focusedDisabledShape = focusedDisabledShape ?? disabledShape
        return ClickableSurfaceShape(shape: shape, focusedShape: focusedShape, pressedShape: pressedShape, disabledShape: disabledShape, focusedDisabledShape: focusedDisabledShape)
    }
    public static func colors(containerColor: Color? = nil, contentColor: Color? = nil, focusedContainerColor: Color? = nil, focusedContentColor: Color? = nil,
            pressedContainerColor: Color? = nil, pressedContentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> ClickableSurfaceColors {
        let containerColor = containerColor ?? MaterialThemeValues.colorScheme.surface
        let contentColor = contentColor ?? contentColorFor(containerColor)
        let focusedContainerColor = focusedContainerColor ?? MaterialThemeValues.colorScheme.inverseSurface
        let focusedContentColor = focusedContentColor ?? contentColorFor(focusedContainerColor)
        let pressedContainerColor = pressedContainerColor ?? focusedContainerColor
        let pressedContentColor = pressedContentColor ?? contentColorFor(pressedContainerColor)
        let disabledContainerColor = disabledContainerColor ?? MaterialThemeValues.colorScheme.surfaceVariant.copy(alpha: DisabledContainerAlpha)
        let disabledContentColor = disabledContentColor ?? MaterialThemeValues.colorScheme.onSurface
        return ClickableSurfaceColors(containerColor: containerColor, contentColor: contentColor, focusedContainerColor: focusedContainerColor,
                focusedContentColor: focusedContentColor, pressedContainerColor: pressedContainerColor, pressedContentColor: pressedContentColor,
                disabledContainerColor: disabledContainerColor, disabledContentColor: disabledContentColor)
    }
    public static func scale(scale: CGFloat = 1, focusedScale: CGFloat = 1.1, pressedScale: CGFloat? = nil, disabledScale: CGFloat? = nil,
            focusedDisabledScale: CGFloat? = nil) -> ClickableSurfaceScale {
        let pressedScale = pressedScale ?? scale
        let disabledScale = disabledScale ?? scale
        let focusedDisabledScale = focusedDisabledScale ?? disabledScale
        return ClickableSurfaceScale(scale: scale, focusedScale: focusedScale, pressedScale: pressedScale, disabledScale: disabledScale, focusedDisabledScale: focusedDisabledScale)
    }
    public static func border(border: Border = Border.None, focusedBorder: Border? = nil, pressedBorder: Border? = nil, disabledBorder: Border? = nil,
            focusedDisabledBorder: Border? = nil) -> ClickableSurfaceBorder {
        let focusedBorder = focusedBorder ?? border
        let pressedBorder = pressedBorder ?? focusedBorder
        let disabledBorder = disabledBorder ?? border
        let focusedDisabledBorder = focusedDisabledBorder ?? Border(border: BorderStroke(2, MaterialThemeValues.colorScheme.border), inset: 0, shape: ShapeDefaults.Small)
        return ClickableSurfaceBorder(border: border, focusedBorder: focusedBorder, pressedBorder: pressedBorder, disabledBorder: disabledBorder,
                focusedDisabledBorder: focusedDisabledBorder)
    }
    public static func glow(glow: Glow = Glow.None, focusedGlow: Glow? = nil, pressedGlow: Glow? = nil) -> ClickableSurfaceGlow {
        let focusedGlow = focusedGlow ?? glow
        let pressedGlow = pressedGlow ?? glow
        return ClickableSurfaceGlow(glow: glow, focusedGlow: focusedGlow, pressedGlow: pressedGlow)
    }
}

public enum SelectableSurfaceDefaults {
    public static func shape(shape: Shape? = nil, focusedShape: Shape? = nil, pressedShape: Shape? = nil, selectedShape: Shape? = nil, disabledShape: Shape? = nil,
            focusedSelectedShape: Shape? = nil, focusedDisabledShape: Shape? = nil, pressedSelectedShape: Shape? = nil, selectedDisabledShape: Shape? = nil,
            focusedSelectedDisabledShape: Shape? = nil) -> SelectableSurfaceShape {
        let shape = shape ?? MaterialThemeValues.shapes.medium
        let focusedShape = focusedShape ?? shape
        let pressedShape = pressedShape ?? shape
        let selectedShape = selectedShape ?? shape
        let disabledShape = disabledShape ?? shape
        let focusedSelectedShape = focusedSelectedShape ?? shape
        let focusedDisabledShape = focusedDisabledShape ?? disabledShape
        let pressedSelectedShape = pressedSelectedShape ?? shape
        let selectedDisabledShape = selectedDisabledShape ?? disabledShape
        let focusedSelectedDisabledShape = focusedSelectedDisabledShape ?? disabledShape
        return SelectableSurfaceShape(shape: shape, focusedShape: focusedShape, pressedShape: pressedShape, selectedShape: selectedShape, disabledShape: disabledShape,
                focusedSelectedShape: focusedSelectedShape, focusedDisabledShape: focusedDisabledShape, pressedSelectedShape: pressedSelectedShape,
                selectedDisabledShape: selectedDisabledShape, focusedSelectedDisabledShape: focusedSelectedDisabledShape)
    }
    public static func colors(containerColor: Color? = nil, contentColor: Color? = nil, focusedContainerColor: Color? = nil, focusedContentColor: Color? = nil,
            pressedContainerColor: Color? = nil, pressedContentColor: Color? = nil, selectedContainerColor: Color? = nil, selectedContentColor: Color? = nil,
            disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil, focusedSelectedContainerColor: Color? = nil, focusedSelectedContentColor: Color? = nil,
            pressedSelectedContainerColor: Color? = nil, pressedSelectedContentColor: Color? = nil) -> SelectableSurfaceColors {
        let containerColor = containerColor ?? MaterialThemeValues.colorScheme.surface
        let contentColor = contentColor ?? contentColorFor(containerColor)
        let focusedContainerColor = focusedContainerColor ?? MaterialThemeValues.colorScheme.inverseSurface
        let focusedContentColor = focusedContentColor ?? contentColorFor(focusedContainerColor)
        let pressedContainerColor = pressedContainerColor ?? focusedContainerColor
        let pressedContentColor = pressedContentColor ?? contentColorFor(pressedContainerColor)
        let selectedContainerColor = selectedContainerColor ?? MaterialThemeValues.colorScheme.inverseSurface.copy(alpha: SelectedContainerAlpha)
        let selectedContentColor = selectedContentColor ?? MaterialThemeValues.colorScheme.inverseOnSurface
        let disabledContainerColor = disabledContainerColor ?? MaterialThemeValues.colorScheme.surfaceVariant.copy(alpha: DisabledContainerAlpha)
        let disabledContentColor = disabledContentColor ?? MaterialThemeValues.colorScheme.onSurface
        let focusedSelectedContainerColor = focusedSelectedContainerColor ?? MaterialThemeValues.colorScheme.inverseSurface.copy(alpha: SelectedContainerAlpha)
        let focusedSelectedContentColor = focusedSelectedContentColor ?? MaterialThemeValues.colorScheme.inverseOnSurface
        let pressedSelectedContainerColor = pressedSelectedContainerColor ?? focusedSelectedContainerColor
        let pressedSelectedContentColor = pressedSelectedContentColor ?? focusedSelectedContentColor
        return SelectableSurfaceColors(containerColor: containerColor, contentColor: contentColor, focusedContainerColor: focusedContainerColor,
                focusedContentColor: focusedContentColor, pressedContainerColor: pressedContainerColor, pressedContentColor: pressedContentColor,
                selectedContainerColor: selectedContainerColor, selectedContentColor: selectedContentColor, disabledContainerColor: disabledContainerColor,
                disabledContentColor: disabledContentColor, focusedSelectedContainerColor: focusedSelectedContainerColor, focusedSelectedContentColor: focusedSelectedContentColor,
                pressedSelectedContainerColor: pressedSelectedContainerColor, pressedSelectedContentColor: pressedSelectedContentColor)
    }
    public static func scale(scale: CGFloat = 1, focusedScale: CGFloat = 1.1, pressedScale: CGFloat? = nil, selectedScale: CGFloat? = nil, disabledScale: CGFloat? = nil,
            focusedSelectedScale: CGFloat? = nil, focusedDisabledScale: CGFloat? = nil, pressedSelectedScale: CGFloat? = nil, selectedDisabledScale: CGFloat? = nil,
            focusedSelectedDisabledScale: CGFloat? = nil) -> SelectableSurfaceScale {
        let pressedScale = pressedScale ?? scale
        let selectedScale = selectedScale ?? scale
        let disabledScale = disabledScale ?? scale
        let focusedSelectedScale = focusedSelectedScale ?? focusedScale
        let focusedDisabledScale = focusedDisabledScale ?? disabledScale
        let pressedSelectedScale = pressedSelectedScale ?? scale
        let selectedDisabledScale = selectedDisabledScale ?? disabledScale
        let focusedSelectedDisabledScale = focusedSelectedDisabledScale ?? disabledScale
        return SelectableSurfaceScale(scale: scale, focusedScale: focusedScale, pressedScale: pressedScale, selectedScale: selectedScale, disabledScale: disabledScale,
                focusedSelectedScale: focusedSelectedScale, focusedDisabledScale: focusedDisabledScale, pressedSelectedScale: pressedSelectedScale,
                selectedDisabledScale: selectedDisabledScale, focusedSelectedDisabledScale: focusedSelectedDisabledScale)
    }
    public static func border(border: Border = Border.None, focusedBorder: Border? = nil, pressedBorder: Border? = nil, selectedBorder: Border? = nil, disabledBorder: Border? = nil,
            focusedSelectedBorder: Border? = nil, focusedDisabledBorder: Border? = nil, pressedSelectedBorder: Border? = nil, selectedDisabledBorder: Border? = nil,
            focusedSelectedDisabledBorder: Border? = nil) -> SelectableSurfaceBorder {
        let focusedBorder = focusedBorder ?? border
        let pressedBorder = pressedBorder ?? focusedBorder
        let selectedBorder = selectedBorder ?? border
        let disabledBorder = disabledBorder ?? border
        let focusedSelectedBorder = focusedSelectedBorder ?? focusedBorder
        let focusedDisabledBorder = focusedDisabledBorder ?? disabledBorder
        let pressedSelectedBorder = pressedSelectedBorder ?? border
        let selectedDisabledBorder = selectedDisabledBorder ?? disabledBorder
        let focusedSelectedDisabledBorder = focusedSelectedDisabledBorder ?? disabledBorder
        return SelectableSurfaceBorder(border: border, focusedBorder: focusedBorder, pressedBorder: pressedBorder, selectedBorder: selectedBorder, disabledBorder: disabledBorder,
                focusedSelectedBorder: focusedSelectedBorder, focusedDisabledBorder: focusedDisabledBorder, pressedSelectedBorder: pressedSelectedBorder,
                selectedDisabledBorder: selectedDisabledBorder, focusedSelectedDisabledBorder: focusedSelectedDisabledBorder)
    }
    public static func glow(glow: Glow = Glow.None, focusedGlow: Glow? = nil, pressedGlow: Glow? = nil, selectedGlow: Glow? = nil, focusedSelectedGlow: Glow? = nil,
            pressedSelectedGlow: Glow? = nil) -> SelectableSurfaceGlow {
        let focusedGlow = focusedGlow ?? glow
        let pressedGlow = pressedGlow ?? glow
        let selectedGlow = selectedGlow ?? glow
        let focusedSelectedGlow = focusedSelectedGlow ?? focusedGlow
        let pressedSelectedGlow = pressedSelectedGlow ?? glow
        return SelectableSurfaceGlow(glow: glow, focusedGlow: focusedGlow, pressedGlow: pressedGlow, selectedGlow: selectedGlow, focusedSelectedGlow: focusedSelectedGlow,
                pressedSelectedGlow: pressedSelectedGlow)
    }
}

let DisabledContainerAlpha: Float = 0.4

let SelectedContainerAlpha: Float = 0.5
#endif
