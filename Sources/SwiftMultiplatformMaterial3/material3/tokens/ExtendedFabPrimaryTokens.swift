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

enum ExtendedFabPrimaryTokens {
    static func containerColor(_ c: MaterialColorScheme) -> Color { c.primaryContainer }
    static var containerElevation: CGFloat { ElevationTokens.level3 }
    static var containerHeight: CGFloat { 56 }
    static func containerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerLarge) }
    static var focusContainerElevation: CGFloat { ElevationTokens.level3 }
    static func focusIconColor(_ c: MaterialColorScheme) -> Color { c.onPrimaryContainer }
    static func focusLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onPrimaryContainer }
    static var hoverContainerElevation: CGFloat { ElevationTokens.level4 }
    static func hoverIconColor(_ c: MaterialColorScheme) -> Color { c.onPrimaryContainer }
    static func hoverLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onPrimaryContainer }
    static func iconColor(_ c: MaterialColorScheme) -> Color { c.onPrimaryContainer }
    static var iconSize: CGFloat { 24 }
    static func labelTextColor(_ c: MaterialColorScheme) -> Color { c.onPrimaryContainer }
    static func labelTextFont(_ t: MaterialTypography) -> TextStyle { t.labelLarge }
    static var loweredContainerElevation: CGFloat { ElevationTokens.level1 }
    static var loweredFocusContainerElevation: CGFloat { ElevationTokens.level1 }
    static var loweredHoverContainerElevation: CGFloat { ElevationTokens.level2 }
    static var loweredPressedContainerElevation: CGFloat { ElevationTokens.level1 }
    static var pressedContainerElevation: CGFloat { ElevationTokens.level3 }
    static func pressedIconColor(_ c: MaterialColorScheme) -> Color { c.onPrimaryContainer }
    static func pressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onPrimaryContainer }
}
#endif
