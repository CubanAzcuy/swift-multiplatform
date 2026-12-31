/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: converted to Swift by script, values unchanged.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatform

enum OutlinedCardTokens {
    static func containerColor(_ c: MaterialColorScheme) -> Color { c.surface }
    static var containerElevation: CGFloat { ElevationTokens.level0 }
    static func containerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerMedium) }
    static var disabledContainerElevation: CGFloat { ElevationTokens.level0 }
    static func disabledOutlineColor(_ c: MaterialColorScheme) -> Color { c.outline }
    static var disabledOutlineOpacity: Float { 0.12 }
    static var draggedContainerElevation: CGFloat { ElevationTokens.level3 }
    static func draggedOutlineColor(_ c: MaterialColorScheme) -> Color { c.outlineVariant }
    static var focusContainerElevation: CGFloat { ElevationTokens.level0 }
    static func focusOutlineColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var hoverContainerElevation: CGFloat { ElevationTokens.level1 }
    static func hoverOutlineColor(_ c: MaterialColorScheme) -> Color { c.outlineVariant }
    static func iconColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static var iconSize: CGFloat { 24 }
    static func outlineColor(_ c: MaterialColorScheme) -> Color { c.outlineVariant }
    static var outlineWidth: CGFloat { 1 }
    static var pressedContainerElevation: CGFloat { ElevationTokens.level0 }
    static func pressedOutlineColor(_ c: MaterialColorScheme) -> Color { c.outlineVariant }
}
#endif
