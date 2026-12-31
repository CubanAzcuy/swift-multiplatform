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

public struct CardColors: Equatable {
    let containerColor, contentColor, focusedContainerColor, focusedContentColor, pressedContainerColor, pressedContentColor: Color
}

public struct CardShape: Equatable {
    let shape, focusedShape, pressedShape: Shape
}

public struct CardScale: Equatable {
    let scale, focusedScale, pressedScale: CGFloat
    public static let None = CardScale(scale: 1, focusedScale: 1, pressedScale: 1)
}

public struct CardBorder: Equatable {
    let border, focusedBorder, pressedBorder: Border
}

public struct CardGlow: Equatable {
    let glow, focusedGlow, pressedGlow: Glow
}
#endif
