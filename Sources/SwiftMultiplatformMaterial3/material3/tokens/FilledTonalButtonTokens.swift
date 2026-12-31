/*
 * Copyright 2021 The Android Open Source Project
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

enum FilledTonalButtonTokens {
    static func containerColor(_ c: MaterialColorScheme) -> Color { c.secondaryContainer }
    static var containerElevation: CGFloat { ElevationTokens.level0 }
    static var containerHeight: CGFloat { 40 }
    static func containerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static func disabledContainerColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledContainerElevation: CGFloat { ElevationTokens.level0 }
    static var disabledContainerOpacity: Float { 0.12 }
    static func disabledLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledLabelTextOpacity: Float { 0.38 }
    static var focusContainerElevation: CGFloat { ElevationTokens.level0 }
    static func focusLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static var hoverContainerElevation: CGFloat { ElevationTokens.level1 }
    static func hoverLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func labelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func labelTextFont(_ t: MaterialTypography) -> TextStyle { t.labelLarge }
    static var pressedContainerElevation: CGFloat { ElevationTokens.level0 }
    static func pressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func disabledIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledIconOpacity: Float { 0.38 }
    static func focusIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func hoverIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func iconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static var iconSize: CGFloat { 18 }
    static func pressedIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
}
#endif
