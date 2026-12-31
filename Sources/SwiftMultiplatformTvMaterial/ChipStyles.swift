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

public struct ClickableChipShape: Equatable {
    let shape, focusedShape, pressedShape, disabledShape, focusedDisabledShape: Shape
    func toClickableSurfaceShape() -> ClickableSurfaceShape {
        return ClickableSurfaceShape(shape: shape, focusedShape: focusedShape, pressedShape: pressedShape, disabledShape: disabledShape, focusedDisabledShape: focusedDisabledShape)
    }
}

public struct SelectableChipShape: Equatable {
    let shape, focusedShape, pressedShape, selectedShape, disabledShape, focusedSelectedShape, focusedDisabledShape, pressedSelectedShape, selectedDisabledShape,
            focusedSelectedDisabledShape: Shape
    func toSelectableSurfaceShape() -> SelectableSurfaceShape {
        return SelectableSurfaceShape(shape: shape, focusedShape: focusedShape, pressedShape: pressedShape, selectedShape: selectedShape, disabledShape: disabledShape,
                focusedSelectedShape: focusedSelectedShape, focusedDisabledShape: focusedDisabledShape, pressedSelectedShape: pressedSelectedShape,
                selectedDisabledShape: selectedDisabledShape, focusedSelectedDisabledShape: focusedSelectedDisabledShape)
    }
}

public struct ClickableChipColors: Equatable {
    let containerColor, contentColor, focusedContainerColor, focusedContentColor, pressedContainerColor, pressedContentColor, disabledContainerColor, disabledContentColor: Color
    func toClickableSurfaceColors() -> ClickableSurfaceColors {
        return ClickableSurfaceColors(containerColor: containerColor, contentColor: contentColor, focusedContainerColor: focusedContainerColor,
                focusedContentColor: focusedContentColor, pressedContainerColor: pressedContainerColor, pressedContentColor: pressedContentColor,
                disabledContainerColor: disabledContainerColor, disabledContentColor: disabledContentColor)
    }
}

public struct SelectableChipColors: Equatable {
    let containerColor, contentColor, focusedContainerColor, focusedContentColor, pressedContainerColor, pressedContentColor, selectedContainerColor, selectedContentColor,
            disabledContainerColor, disabledContentColor, focusedSelectedContainerColor, focusedSelectedContentColor, pressedSelectedContainerColor, pressedSelectedContentColor: Color
    func toSelectableSurfaceColors() -> SelectableSurfaceColors {
        return SelectableSurfaceColors(containerColor: containerColor, contentColor: contentColor, focusedContainerColor: focusedContainerColor,
                focusedContentColor: focusedContentColor, pressedContainerColor: pressedContainerColor, pressedContentColor: pressedContentColor,
                selectedContainerColor: selectedContainerColor, selectedContentColor: selectedContentColor, disabledContainerColor: disabledContainerColor,
                disabledContentColor: disabledContentColor, focusedSelectedContainerColor: focusedSelectedContainerColor, focusedSelectedContentColor: focusedSelectedContentColor,
                pressedSelectedContainerColor: pressedSelectedContainerColor, pressedSelectedContentColor: pressedSelectedContentColor)
    }
}

public struct ClickableChipScale: Equatable {
    let scale, focusedScale, pressedScale, disabledScale, focusedDisabledScale: CGFloat
    public static let None = ClickableChipScale(scale: 1, focusedScale: 1, pressedScale: 1, disabledScale: 1, focusedDisabledScale: 1)
    func toClickableSurfaceScale() -> ClickableSurfaceScale {
        return ClickableSurfaceScale(scale: scale, focusedScale: focusedScale, pressedScale: pressedScale, disabledScale: disabledScale, focusedDisabledScale: focusedDisabledScale)
    }
}

public struct SelectableChipScale: Equatable {
    let scale, focusedScale, pressedScale, selectedScale, disabledScale, focusedSelectedScale, focusedDisabledScale, pressedSelectedScale, selectedDisabledScale,
            focusedSelectedDisabledScale: CGFloat
    public static let None = SelectableChipScale(scale: 1, focusedScale: 1, pressedScale: 1, selectedScale: 1, disabledScale: 1, focusedSelectedScale: 1, focusedDisabledScale: 1, pressedSelectedScale: 1, selectedDisabledScale: 1, focusedSelectedDisabledScale: 1)
    func toSelectableSurfaceScale() -> SelectableSurfaceScale {
        return SelectableSurfaceScale(scale: scale, focusedScale: focusedScale, pressedScale: pressedScale, selectedScale: selectedScale, disabledScale: disabledScale,
                focusedSelectedScale: focusedSelectedScale, focusedDisabledScale: focusedDisabledScale, pressedSelectedScale: pressedSelectedScale,
                selectedDisabledScale: selectedDisabledScale, focusedSelectedDisabledScale: focusedSelectedDisabledScale)
    }
}

public struct ClickableChipBorder: Equatable {
    let border, focusedBorder, pressedBorder, disabledBorder, focusedDisabledBorder: Border
    func toClickableSurfaceBorder() -> ClickableSurfaceBorder {
        return ClickableSurfaceBorder(border: border, focusedBorder: focusedBorder, pressedBorder: pressedBorder, disabledBorder: disabledBorder,
                focusedDisabledBorder: focusedDisabledBorder)
    }
}

public struct SelectableChipBorder: Equatable {
    let border, focusedBorder, pressedBorder, selectedBorder, disabledBorder, focusedSelectedBorder, focusedDisabledBorder, pressedSelectedBorder, selectedDisabledBorder,
            focusedSelectedDisabledBorder: Border
    func toSelectableSurfaceBorder() -> SelectableSurfaceBorder {
        return SelectableSurfaceBorder(border: border, focusedBorder: focusedBorder, pressedBorder: pressedBorder, selectedBorder: selectedBorder, disabledBorder: disabledBorder,
                focusedSelectedBorder: focusedSelectedBorder, focusedDisabledBorder: focusedDisabledBorder, pressedSelectedBorder: pressedSelectedBorder,
                selectedDisabledBorder: selectedDisabledBorder, focusedSelectedDisabledBorder: focusedSelectedDisabledBorder)
    }
}

public struct ClickableChipGlow: Equatable {
    let glow, focusedGlow, pressedGlow: Glow
    func toClickableSurfaceGlow() -> ClickableSurfaceGlow { ClickableSurfaceGlow(glow: glow, focusedGlow: focusedGlow, pressedGlow: pressedGlow) }
}

public struct SelectableChipGlow: Equatable {
    let glow, focusedGlow, pressedGlow, selectedGlow, focusedSelectedGlow, pressedSelectedGlow: Glow
    func toSelectableSurfaceGlow() -> SelectableSurfaceGlow {
        return SelectableSurfaceGlow(glow: glow, focusedGlow: focusedGlow, pressedGlow: pressedGlow, selectedGlow: selectedGlow, focusedSelectedGlow: focusedSelectedGlow,
                pressedSelectedGlow: pressedSelectedGlow)
    }
}
#endif
