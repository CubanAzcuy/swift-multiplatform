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

enum BaselineButtonTokens {
    static func containerColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static var containerElevation: CGFloat { ElevationTokens.level0 }
    static var containerHeight: CGFloat { 40 }
    static func containerShapeRound(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static func containerShapeSquare(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerMedium) }
    static func disabledContainerColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledContainerElevation: CGFloat { ElevationTokens.level0 }
    static var disabledContainerOpacity: Float { 0.1 }
    static func disabledIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static var disabledIconOpacity: Float { 0.38 }
    static func disabledLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static var disabledLabelTextOpacity: Float { 0.38 }
    static var focusedContainerElevation: CGFloat { ElevationTokens.level0 }
    static func focusedIconColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static func focusedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static var hoveredContainerElevation: CGFloat { ElevationTokens.level1 }
    static func hoveredIconColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static func hoveredLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static func iconColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static var iconLabelSpace: CGFloat { 8 }
    static var iconSize: CGFloat { 20 }
    static func labelTextColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static func labelTextSelectedColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static func labelTextUnselectedColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static var leadingSpace: CGFloat { 24 }
    static var pressedContainerElevation: CGFloat { ElevationTokens.level0 }
    static func pressedContainerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerSmall) }
    static func pressedIconColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static func pressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static func selectedContainerColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func selectedContainerShapeRound(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static func selectedContainerShapeSquare(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerMedium) }
    static func selectedFocusedIconColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static func selectedFocusedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static func selectedHoveredIconColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static func selectedHoveredLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static func selectedIconColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static func selectedPressedIconColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static func selectedPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static var trailingSpace: CGFloat { 24 }
    static func unselectedContainerColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainer }
    static func unselectedFocusedIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedFocusedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedHoveredIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedHoveredLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedPressedIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
}
#endif
