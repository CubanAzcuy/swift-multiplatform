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

public struct NavigationDrawerItemShape: Equatable {
    public let shape, focusedShape, pressedShape, selectedShape, disabledShape, focusedSelectedShape, focusedDisabledShape, pressedSelectedShape: Shape
    public init(shape: Shape, focusedShape: Shape, pressedShape: Shape, selectedShape: Shape, disabledShape: Shape, focusedSelectedShape: Shape, focusedDisabledShape: Shape,
            pressedSelectedShape: Shape) {
        self.shape = shape; self.focusedShape = focusedShape; self.pressedShape = pressedShape; self.selectedShape = selectedShape; self.disabledShape = disabledShape
        self.focusedSelectedShape = focusedSelectedShape; self.focusedDisabledShape = focusedDisabledShape; self.pressedSelectedShape = pressedSelectedShape
    }
}

public struct NavigationDrawerItemColors: Equatable {
    public let containerColor, contentColor, inactiveContentColor, focusedContainerColor, focusedContentColor, pressedContainerColor, pressedContentColor, selectedContainerColor,
            selectedContentColor, disabledContainerColor, disabledContentColor, disabledInactiveContentColor, focusedSelectedContainerColor, focusedSelectedContentColor,
            pressedSelectedContainerColor, pressedSelectedContentColor: Color
    public init(containerColor: Color, contentColor: Color, inactiveContentColor: Color, focusedContainerColor: Color, focusedContentColor: Color, pressedContainerColor: Color,
            pressedContentColor: Color, selectedContainerColor: Color, selectedContentColor: Color, disabledContainerColor: Color, disabledContentColor: Color,
            disabledInactiveContentColor: Color, focusedSelectedContainerColor: Color, focusedSelectedContentColor: Color, pressedSelectedContainerColor: Color,
            pressedSelectedContentColor: Color) {
        self.containerColor = containerColor; self.contentColor = contentColor; self.inactiveContentColor = inactiveContentColor; self.focusedContainerColor = focusedContainerColor
        self.focusedContentColor = focusedContentColor; self.pressedContainerColor = pressedContainerColor; self.pressedContentColor = pressedContentColor
        self.selectedContainerColor = selectedContainerColor; self.selectedContentColor = selectedContentColor; self.disabledContainerColor = disabledContainerColor
        self.disabledContentColor = disabledContentColor; self.disabledInactiveContentColor = disabledInactiveContentColor
        self.focusedSelectedContainerColor = focusedSelectedContainerColor; self.focusedSelectedContentColor = focusedSelectedContentColor
        self.pressedSelectedContainerColor = pressedSelectedContainerColor; self.pressedSelectedContentColor = pressedSelectedContentColor
    }
}

public struct NavigationDrawerItemScale: Equatable {
    public let scale, focusedScale, pressedScale, selectedScale, disabledScale, focusedSelectedScale, focusedDisabledScale, pressedSelectedScale: CGFloat
    public init(scale: CGFloat, focusedScale: CGFloat, pressedScale: CGFloat, selectedScale: CGFloat, disabledScale: CGFloat, focusedSelectedScale: CGFloat,
            focusedDisabledScale: CGFloat, pressedSelectedScale: CGFloat) {
        self.scale = scale; self.focusedScale = focusedScale; self.pressedScale = pressedScale; self.selectedScale = selectedScale; self.disabledScale = disabledScale
        self.focusedSelectedScale = focusedSelectedScale; self.focusedDisabledScale = focusedDisabledScale; self.pressedSelectedScale = pressedSelectedScale
    }
    public static let None = NavigationDrawerItemScale(scale: 1, focusedScale: 1, pressedScale: 1, selectedScale: 1, disabledScale: 1, focusedSelectedScale: 1, focusedDisabledScale: 1, pressedSelectedScale: 1)
}

public struct NavigationDrawerItemBorder: Equatable {
    public let border, focusedBorder, pressedBorder, selectedBorder, disabledBorder, focusedSelectedBorder, focusedDisabledBorder, pressedSelectedBorder: Border
    public init(border: Border, focusedBorder: Border, pressedBorder: Border, selectedBorder: Border, disabledBorder: Border, focusedSelectedBorder: Border,
            focusedDisabledBorder: Border, pressedSelectedBorder: Border) {
        self.border = border; self.focusedBorder = focusedBorder; self.pressedBorder = pressedBorder; self.selectedBorder = selectedBorder; self.disabledBorder = disabledBorder
        self.focusedSelectedBorder = focusedSelectedBorder; self.focusedDisabledBorder = focusedDisabledBorder; self.pressedSelectedBorder = pressedSelectedBorder
    }
}

public struct NavigationDrawerItemGlow: Equatable {
    public let glow, focusedGlow, pressedGlow, selectedGlow, focusedSelectedGlow, pressedSelectedGlow: Glow
    public init(glow: Glow, focusedGlow: Glow, pressedGlow: Glow, selectedGlow: Glow, focusedSelectedGlow: Glow, pressedSelectedGlow: Glow) {
        self.glow = glow; self.focusedGlow = focusedGlow; self.pressedGlow = pressedGlow; self.selectedGlow = selectedGlow; self.focusedSelectedGlow = focusedSelectedGlow
        self.pressedSelectedGlow = pressedSelectedGlow
    }
}
#endif
