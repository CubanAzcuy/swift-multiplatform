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

public struct ButtonShape: Equatable {
    let shape, focusedShape, pressedShape, disabledShape, focusedDisabledShape: Shape
}

public struct ButtonColors: Equatable {
    let containerColor, contentColor, focusedContainerColor, focusedContentColor, pressedContainerColor, pressedContentColor, disabledContainerColor, disabledContentColor: Color
}

public struct WideButtonContentColor: Equatable {
    let contentColor, focusedContentColor, pressedContentColor, disabledContentColor: Color
}

public struct ButtonScale: Equatable {
    let scale, focusedScale, pressedScale, disabledScale, focusedDisabledScale: CGFloat
    public static let None = ButtonScale(scale: 1, focusedScale: 1, pressedScale: 1, disabledScale: 1, focusedDisabledScale: 1)
}

public struct ButtonBorder: Equatable {
    let border, focusedBorder, pressedBorder, disabledBorder, focusedDisabledBorder: Border
}

public struct ButtonGlow: Equatable {
    let glow, focusedGlow, pressedGlow: Glow
}

let WideButtonContainerColor = Color.clear

extension ButtonShape {
    func toClickableSurfaceShape() -> ClickableSurfaceShape {
        return ClickableSurfaceShape(shape: shape, focusedShape: focusedShape, pressedShape: pressedShape, disabledShape: disabledShape, focusedDisabledShape: focusedDisabledShape)
    }
}

extension ButtonColors {
    func toClickableSurfaceColors() -> ClickableSurfaceColors {
        return ClickableSurfaceColors(containerColor: containerColor, contentColor: contentColor, focusedContainerColor: focusedContainerColor,
                focusedContentColor: focusedContentColor, pressedContainerColor: pressedContainerColor, pressedContentColor: pressedContentColor,
                disabledContainerColor: disabledContainerColor, disabledContentColor: disabledContentColor)
    }
}

extension WideButtonContentColor {
    func toClickableSurfaceColors() -> ClickableSurfaceColors {
        return ClickableSurfaceColors(containerColor: WideButtonContainerColor, contentColor: contentColor, focusedContainerColor: WideButtonContainerColor,
                focusedContentColor: focusedContentColor, pressedContainerColor: WideButtonContainerColor, pressedContentColor: pressedContentColor,
                disabledContainerColor: WideButtonContainerColor, disabledContentColor: disabledContentColor)
    }
}

extension ButtonScale {
    func toClickableSurfaceScale() -> ClickableSurfaceScale {
        return ClickableSurfaceScale(scale: scale, focusedScale: focusedScale, pressedScale: pressedScale, disabledScale: disabledScale, focusedDisabledScale: focusedDisabledScale)
    }
}

extension ButtonBorder {
    func toClickableSurfaceBorder() -> ClickableSurfaceBorder {
        return ClickableSurfaceBorder(border: border, focusedBorder: focusedBorder, pressedBorder: pressedBorder, disabledBorder: disabledBorder,
                focusedDisabledBorder: focusedDisabledBorder)
    }
}

extension ButtonGlow {
    func toClickableSurfaceGlow() -> ClickableSurfaceGlow { ClickableSurfaceGlow(glow: glow, focusedGlow: focusedGlow, pressedGlow: pressedGlow) }
}
#endif
