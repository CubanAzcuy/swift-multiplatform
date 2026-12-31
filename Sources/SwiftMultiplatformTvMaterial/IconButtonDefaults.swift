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

public enum IconButtonDefaults {
    static let ContainerShape = Shape.circle
    public static let SmallIconSize: CGFloat = 16
    public static let MediumIconSize: CGFloat = 20
    public static let LargeIconSize: CGFloat = 28
    public static let SmallButtonSize: CGFloat = 28
    public static let MediumButtonSize: CGFloat = 40
    public static let LargeButtonSize: CGFloat = 56
    public static func shape(shape: Shape? = nil, focusedShape: Shape? = nil, pressedShape: Shape? = nil, disabledShape: Shape? = nil,
            focusedDisabledShape: Shape? = nil) -> ButtonShape {
        let shape = shape ?? ContainerShape
        let focusedShape = focusedShape ?? shape
        let pressedShape = pressedShape ?? shape
        let disabledShape = disabledShape ?? shape
        let focusedDisabledShape = focusedDisabledShape ?? disabledShape
        return ButtonShape(shape: shape, focusedShape: focusedShape, pressedShape: pressedShape, disabledShape: disabledShape, focusedDisabledShape: focusedDisabledShape)
    }
    public static func colors(containerColor: Color? = nil, contentColor: Color? = nil, focusedContainerColor: Color? = nil, focusedContentColor: Color? = nil,
            pressedContainerColor: Color? = nil, pressedContentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> ButtonColors {
        let containerColor = containerColor ?? MaterialThemeValues.colorScheme.surfaceVariant.copy(alpha: 0.8)
        let contentColor = contentColor ?? MaterialThemeValues.colorScheme.onSurface
        let focusedContainerColor = focusedContainerColor ?? MaterialThemeValues.colorScheme.onSurface
        let focusedContentColor = focusedContentColor ?? MaterialThemeValues.colorScheme.inverseOnSurface
        let pressedContainerColor = pressedContainerColor ?? focusedContainerColor
        let pressedContentColor = pressedContentColor ?? focusedContentColor
        let disabledContainerColor = disabledContainerColor ?? MaterialThemeValues.colorScheme.surfaceVariant.copy(alpha: 0.4)
        let disabledContentColor = disabledContentColor ?? contentColor
        return ButtonColors(containerColor: containerColor, contentColor: contentColor, focusedContainerColor: focusedContainerColor, focusedContentColor: focusedContentColor,
                pressedContainerColor: pressedContainerColor, pressedContentColor: pressedContentColor, disabledContainerColor: disabledContainerColor,
                disabledContentColor: disabledContentColor)
    }
    public static func scale(scale: CGFloat = 1, focusedScale: CGFloat = 1.1, pressedScale: CGFloat? = nil, disabledScale: CGFloat? = nil,
            focusedDisabledScale: CGFloat? = nil) -> ButtonScale {
        let pressedScale = pressedScale ?? scale
        let disabledScale = disabledScale ?? scale
        let focusedDisabledScale = focusedDisabledScale ?? disabledScale
        return ButtonScale(scale: scale, focusedScale: focusedScale, pressedScale: pressedScale, disabledScale: disabledScale, focusedDisabledScale: focusedDisabledScale)
    }
    public static func border(border: Border = Border.None, focusedBorder: Border? = nil, pressedBorder: Border? = nil, disabledBorder: Border? = nil,
            focusedDisabledBorder: Border? = nil) -> ButtonBorder {
        let focusedBorder = focusedBorder ?? border
        let pressedBorder = pressedBorder ?? focusedBorder
        let disabledBorder = disabledBorder ?? border
        let focusedDisabledBorder = focusedDisabledBorder ?? Border(border: BorderStroke(2, MaterialThemeValues.colorScheme.border.copy(alpha: 0.2)), shape: ContainerShape)
        return ButtonBorder(border: border, focusedBorder: focusedBorder, pressedBorder: pressedBorder, disabledBorder: disabledBorder, focusedDisabledBorder: focusedDisabledBorder)
    }
    public static func glow(glow: Glow = Glow.None, focusedGlow: Glow? = nil, pressedGlow: Glow? = nil) -> ButtonGlow {
        let focusedGlow = focusedGlow ?? glow
        let pressedGlow = pressedGlow ?? glow
        return ButtonGlow(glow: glow, focusedGlow: focusedGlow, pressedGlow: pressedGlow)
    }
}

public enum OutlinedIconButtonDefaults {
    static let ContainerShape = Shape.circle
    public static let SmallIconSize: CGFloat = 16
    public static let MediumIconSize: CGFloat = 20
    public static let LargeIconSize: CGFloat = 28
    public static let SmallButtonSize: CGFloat = 28
    public static let MediumButtonSize: CGFloat = 40
    public static let LargeButtonSize: CGFloat = 56
    public static func shape(shape: Shape? = nil, focusedShape: Shape? = nil, pressedShape: Shape? = nil, disabledShape: Shape? = nil,
            focusedDisabledShape: Shape? = nil) -> ButtonShape {
        let shape = shape ?? ContainerShape
        let focusedShape = focusedShape ?? shape
        let pressedShape = pressedShape ?? shape
        let disabledShape = disabledShape ?? shape
        let focusedDisabledShape = focusedDisabledShape ?? disabledShape
        return ButtonShape(shape: shape, focusedShape: focusedShape, pressedShape: pressedShape, disabledShape: disabledShape, focusedDisabledShape: focusedDisabledShape)
    }
    public static func colors(containerColor: Color = Color.clear, contentColor: Color? = nil, focusedContainerColor: Color? = nil, focusedContentColor: Color? = nil,
            pressedContainerColor: Color? = nil, pressedContentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> ButtonColors {
        let contentColor = contentColor ?? MaterialThemeValues.colorScheme.onSurface
        let focusedContainerColor = focusedContainerColor ?? MaterialThemeValues.colorScheme.onSurface
        let focusedContentColor = focusedContentColor ?? MaterialThemeValues.colorScheme.inverseOnSurface
        let pressedContainerColor = pressedContainerColor ?? focusedContainerColor
        let pressedContentColor = pressedContentColor ?? focusedContentColor
        let disabledContainerColor = disabledContainerColor ?? containerColor
        let disabledContentColor = disabledContentColor ?? contentColor
        return ButtonColors(containerColor: containerColor, contentColor: contentColor, focusedContainerColor: focusedContainerColor, focusedContentColor: focusedContentColor,
                pressedContainerColor: pressedContainerColor, pressedContentColor: pressedContentColor, disabledContainerColor: disabledContainerColor,
                disabledContentColor: disabledContentColor)
    }
    public static func scale(scale: CGFloat = 1, focusedScale: CGFloat = 1.1, pressedScale: CGFloat? = nil, disabledScale: CGFloat? = nil,
            focusedDisabledScale: CGFloat? = nil) -> ButtonScale {
        let pressedScale = pressedScale ?? scale
        let disabledScale = disabledScale ?? scale
        let focusedDisabledScale = focusedDisabledScale ?? disabledScale
        return ButtonScale(scale: scale, focusedScale: focusedScale, pressedScale: pressedScale, disabledScale: disabledScale, focusedDisabledScale: focusedDisabledScale)
    }
    public static func border(border: Border? = nil, focusedBorder: Border? = nil, pressedBorder: Border? = nil, disabledBorder: Border? = nil,
            focusedDisabledBorder: Border? = nil) -> ButtonBorder {
        let border = border ?? Border(border: BorderStroke(2, MaterialThemeValues.colorScheme.onSurfaceVariant.copy(alpha: 0.4)), shape: ContainerShape)
        let focusedBorder = focusedBorder ?? Border(border: BorderStroke(2, MaterialThemeValues.colorScheme.onSurface), shape: ContainerShape)
        let pressedBorder = pressedBorder ?? Border(border: BorderStroke(2, MaterialThemeValues.colorScheme.onSurface), shape: ContainerShape)
        let disabledBorder = disabledBorder ?? Border(border: BorderStroke(2, MaterialThemeValues.colorScheme.onSurfaceVariant.copy(alpha: 0.2)), shape: ContainerShape)
        let focusedDisabledBorder = focusedDisabledBorder ?? disabledBorder
        return ButtonBorder(border: border, focusedBorder: focusedBorder, pressedBorder: pressedBorder, disabledBorder: disabledBorder, focusedDisabledBorder: focusedDisabledBorder)
    }
    public static func glow(glow: Glow = Glow.None, focusedGlow: Glow? = nil, pressedGlow: Glow? = nil) -> ButtonGlow {
        let focusedGlow = focusedGlow ?? glow
        let pressedGlow = pressedGlow ?? glow
        return ButtonGlow(glow: glow, focusedGlow: focusedGlow, pressedGlow: pressedGlow)
    }
}
#endif
