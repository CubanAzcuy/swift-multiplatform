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

enum BaseButtonDefaults {
    public static let MinWidth: CGFloat = 58
    public static let MinHeight: CGFloat = 40
}

public enum ButtonDefaults {
    static let ContainerShape = Shape.circle
    static let ButtonHorizontalPadding: CGFloat = 16
    static let ButtonVerticalPadding: CGFloat = 10
    static let ButtonWithIconHorizontalStartPadding: CGFloat = 12
    public static let ContentPadding = EdgeInsets(start: ButtonHorizontalPadding, top: ButtonVerticalPadding, end: ButtonHorizontalPadding, bottom: ButtonVerticalPadding)
    public static let ButtonWithIconContentPadding = EdgeInsets(start: ButtonWithIconHorizontalStartPadding, top: ButtonVerticalPadding, end: ButtonHorizontalPadding, bottom: ButtonVerticalPadding)
    public static let IconSize: CGFloat = 20
    public static let IconSpacing: CGFloat = 8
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
        let contentColor = contentColor ?? MaterialThemeValues.colorScheme.onSurface.copy(alpha: 0.8)
        let focusedContainerColor = focusedContainerColor ?? MaterialThemeValues.colorScheme.onSurface
        let focusedContentColor = focusedContentColor ?? MaterialThemeValues.colorScheme.inverseOnSurface
        let pressedContainerColor = pressedContainerColor ?? focusedContainerColor
        let pressedContentColor = pressedContentColor ?? focusedContentColor
        let disabledContainerColor = disabledContainerColor ?? MaterialThemeValues.colorScheme.surfaceVariant.copy(alpha: 0.4)
        let disabledContentColor = disabledContentColor ?? MaterialThemeValues.colorScheme.onSurface.copy(alpha: 0.4)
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
        let focusedDisabledBorder = focusedDisabledBorder ?? Border(border: BorderStroke(1.5, MaterialThemeValues.colorScheme.onSurfaceVariant.copy(alpha: 0.2)), shape: ContainerShape)
        return ButtonBorder(border: border, focusedBorder: focusedBorder, pressedBorder: pressedBorder, disabledBorder: disabledBorder, focusedDisabledBorder: focusedDisabledBorder)
    }
    public static func glow(glow: Glow = Glow.None, focusedGlow: Glow? = nil, pressedGlow: Glow? = nil) -> ButtonGlow {
        let focusedGlow = focusedGlow ?? glow
        let pressedGlow = pressedGlow ?? glow
        return ButtonGlow(glow: glow, focusedGlow: focusedGlow, pressedGlow: pressedGlow)
    }
}

public enum OutlinedButtonDefaults {
    static let ContainerShape = Shape.circle
    static let ButtonHorizontalPadding: CGFloat = 16
    static let ButtonVerticalPadding: CGFloat = 10
    static let ButtonWithIconHorizontalStartPadding: CGFloat = 12
    public static let ContentPadding = EdgeInsets(start: ButtonHorizontalPadding, top: ButtonVerticalPadding, end: ButtonHorizontalPadding, bottom: ButtonVerticalPadding)
    public static let IconSize: CGFloat = 20
    public static let IconSpacing: CGFloat = 8
    public static let ButtonWithIconContentPadding = EdgeInsets(start: ButtonWithIconHorizontalStartPadding, top: ButtonVerticalPadding, end: ButtonHorizontalPadding, bottom: ButtonVerticalPadding)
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
        let contentColor = contentColor ?? MaterialThemeValues.colorScheme.onSurface.copy(alpha: 0.8)
        let focusedContainerColor = focusedContainerColor ?? MaterialThemeValues.colorScheme.onSurface
        let focusedContentColor = focusedContentColor ?? MaterialThemeValues.colorScheme.inverseOnSurface
        let pressedContainerColor = pressedContainerColor ?? focusedContainerColor
        let pressedContentColor = pressedContentColor ?? focusedContentColor
        let disabledContainerColor = disabledContainerColor ?? containerColor
        let disabledContentColor = disabledContentColor ?? MaterialThemeValues.colorScheme.onSurface.copy(alpha: 0.4)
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
        let border = border ?? Border(border: BorderStroke(1.5, MaterialThemeValues.colorScheme.onSurfaceVariant.copy(alpha: 0.4)), shape: ContainerShape)
        let focusedBorder = focusedBorder ?? Border(border: BorderStroke(1.65, MaterialThemeValues.colorScheme.onSurfaceVariant), shape: ContainerShape)
        let pressedBorder = pressedBorder ?? Border(border: BorderStroke(1.5, MaterialThemeValues.colorScheme.onSurfaceVariant), shape: ContainerShape)
        let disabledBorder = disabledBorder ?? Border(border: BorderStroke(1.5, MaterialThemeValues.colorScheme.onSurfaceVariant.copy(alpha: 0.2)), shape: ContainerShape)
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
