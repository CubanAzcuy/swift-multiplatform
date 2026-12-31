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

extension WideButtonDefaults {
    public static func Background(enabled: Bool, interactionSource: MutableInteractionSource, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        let focused = interactionSource.collectIsFocusedAsState().value, pressed = interactionSource.collectIsPressedAsState().value, c = MaterialThemeValues.colorScheme
        Box(.fillMaxSize().background(enabled && (pressed || focused) ? c.onSurface : c.surfaceVariant.copy(alpha: 0.4)), file: file, line: line, column: column) {}
    }
}

enum BaseWideButtonDefaults {
    public static let SubtitleAlpha: Float = 0.8
    public static let MinWidth: CGFloat = 240
    public static let MinHeight: CGFloat = 48
    public static let MinHeightWithSubtitle: CGFloat = 64
    public static let HorizontalContentGap: CGFloat = 12
    public static let VerticalContentGap: CGFloat = 4
}

public enum WideButtonDefaults {
    static let HorizontalPadding: CGFloat = 16
    static let VerticalPadding: CGFloat = 10
    static let ContentPadding = EdgeInsets(start: HorizontalPadding, top: VerticalPadding, end: HorizontalPadding, bottom: VerticalPadding)
    static let ContainerShape = RoundedCornerShape(12)
    public static func shape(shape: Shape? = nil, focusedShape: Shape? = nil, pressedShape: Shape? = nil, disabledShape: Shape? = nil,
            focusedDisabledShape: Shape? = nil) -> ButtonShape {
        let shape = shape ?? ContainerShape
        let focusedShape = focusedShape ?? shape
        let pressedShape = pressedShape ?? shape
        let disabledShape = disabledShape ?? shape
        let focusedDisabledShape = focusedDisabledShape ?? disabledShape
        return ButtonShape(shape: shape, focusedShape: focusedShape, pressedShape: pressedShape, disabledShape: disabledShape, focusedDisabledShape: focusedDisabledShape)
    }
    public static func contentColor(color: Color? = nil, focusedColor: Color? = nil, pressedColor: Color? = nil, disabledColor: Color? = nil) -> WideButtonContentColor {
        let color = color ?? MaterialThemeValues.colorScheme.onSurface
        let focusedColor = focusedColor ?? MaterialThemeValues.colorScheme.inverseOnSurface
        let pressedColor = pressedColor ?? focusedColor
        let disabledColor = disabledColor ?? color
        return WideButtonContentColor(contentColor: color, focusedContentColor: focusedColor, pressedContentColor: pressedColor, disabledContentColor: disabledColor)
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
        let focusedDisabledBorder = focusedDisabledBorder ?? Border(border: BorderStroke(2, MaterialThemeValues.colorScheme.border), inset: 0, shape: ContainerShape)
        return ButtonBorder(border: border, focusedBorder: focusedBorder, pressedBorder: pressedBorder, disabledBorder: disabledBorder, focusedDisabledBorder: focusedDisabledBorder)
    }
    public static func glow(glow: Glow = Glow.None, focusedGlow: Glow? = nil, pressedGlow: Glow? = nil) -> ButtonGlow {
        let focusedGlow = focusedGlow ?? glow
        let pressedGlow = pressedGlow ?? glow
        return ButtonGlow(glow: glow, focusedGlow: focusedGlow, pressedGlow: pressedGlow)
    }
}
#endif
