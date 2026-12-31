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

public struct ClickableSurfaceShape: Equatable {
    let shape, focusedShape, pressedShape, disabledShape, focusedDisabledShape: Shape
}

public struct SelectableSurfaceShape: Equatable {
    let shape, focusedShape, pressedShape, selectedShape, disabledShape, focusedSelectedShape, focusedDisabledShape, pressedSelectedShape, selectedDisabledShape,
            focusedSelectedDisabledShape: Shape
}

public struct ClickableSurfaceColors: Equatable {
    let containerColor, contentColor, focusedContainerColor, focusedContentColor, pressedContainerColor, pressedContentColor, disabledContainerColor, disabledContentColor: Color
}

public struct SelectableSurfaceColors: Equatable {
    let containerColor, contentColor, focusedContainerColor, focusedContentColor, pressedContainerColor, pressedContentColor, selectedContainerColor, selectedContentColor,
            disabledContainerColor, disabledContentColor, focusedSelectedContainerColor, focusedSelectedContentColor, pressedSelectedContainerColor, pressedSelectedContentColor: Color
}

public struct ClickableSurfaceScale: Equatable {
    let scale, focusedScale, pressedScale, disabledScale, focusedDisabledScale: CGFloat
    public static let None = ClickableSurfaceScale(scale: 1, focusedScale: 1, pressedScale: 1, disabledScale: 1, focusedDisabledScale: 1)
}

public struct SelectableSurfaceScale: Equatable {
    let scale, focusedScale, pressedScale, selectedScale, disabledScale, focusedSelectedScale, focusedDisabledScale, pressedSelectedScale, selectedDisabledScale,
            focusedSelectedDisabledScale: CGFloat
    public static let None = SelectableSurfaceScale(scale: 1, focusedScale: 1, pressedScale: 1, selectedScale: 1, disabledScale: 1, focusedSelectedScale: 1, focusedDisabledScale: 1, pressedSelectedScale: 1, selectedDisabledScale: 1, focusedSelectedDisabledScale: 1)
}

public struct ClickableSurfaceBorder: Equatable {
    let border, focusedBorder, pressedBorder, disabledBorder, focusedDisabledBorder: Border
}

public struct SelectableSurfaceBorder: Equatable {
    let border, focusedBorder, pressedBorder, selectedBorder, disabledBorder, focusedSelectedBorder, focusedDisabledBorder, pressedSelectedBorder, selectedDisabledBorder,
            focusedSelectedDisabledBorder: Border
}

public struct ClickableSurfaceGlow: Equatable {
    let glow, focusedGlow, pressedGlow: Glow
}

public struct SelectableSurfaceGlow: Equatable {
    let glow, focusedGlow, pressedGlow, selectedGlow, focusedSelectedGlow, pressedSelectedGlow: Glow
}

public struct SurfaceColors: Equatable {
    let containerColor, contentColor: Color
}
#endif
