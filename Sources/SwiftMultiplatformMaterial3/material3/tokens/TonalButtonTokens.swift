/*
 * Copyright 2024 The Android Open Source Project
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

enum TonalButtonTokens {
    static func containerColor(_ c: MaterialColorScheme) -> Color { c.secondaryContainer }
    static var containerElevation: CGFloat { ElevationTokens.level0 }
    static func disabledContainerColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledContainerElevation: CGFloat { ElevationTokens.level0 }
    static var disabledContainerOpacity: Float { 0.1 }
    static func disabledIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static var disabledIconOpacity: Float { 0.38 }
    static func disabledLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static var disabledLabelTextOpacity: Float { 0.38 }
    static var focusedContainerElevation: CGFloat { ElevationTokens.level0 }
    static func focusedIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func focusedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static var hoveredContainerElevation: CGFloat { ElevationTokens.level1 }
    static func hoveredIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func hoveredLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func iconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func labelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static var pressedContainerElevation: CGFloat { ElevationTokens.level0 }
    static func pressedIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func pressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedContainerColor(_ c: MaterialColorScheme) -> Color { c.secondary }
    static func selectedFocusedIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondary }
    static func selectedFocusedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondary }
    static func selectedHoveredIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondary }
    static func selectedHoveredLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondary }
    static func selectedIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondary }
    static func selectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondary }
    static func selectedPressedIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondary }
    static func selectedPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondary }
    static func unselectedContainerColor(_ c: MaterialColorScheme) -> Color { c.secondaryContainer }
    static func unselectedFocusedIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func unselectedFocusedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func unselectedHoveredIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func unselectedHoveredLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func unselectedIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func unselectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func unselectedPressedIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func unselectedPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
}
#endif
