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

enum AssistChipTokens {
    static var containerHeight: CGFloat { 32 }
    static func containerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerSmall) }
    static func disabledLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledLabelTextOpacity: Float { 0.38 }
    static var draggedContainerElevation: CGFloat { ElevationTokens.level4 }
    static func draggedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func elevatedContainerColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerLow }
    static var elevatedContainerElevation: CGFloat { ElevationTokens.level1 }
    static func elevatedDisabledContainerColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var elevatedDisabledContainerElevation: CGFloat { ElevationTokens.level0 }
    static var elevatedDisabledContainerOpacity: Float { 0.12 }
    static var elevatedFocusContainerElevation: CGFloat { ElevationTokens.level1 }
    static var elevatedHoverContainerElevation: CGFloat { ElevationTokens.level2 }
    static var elevatedPressedContainerElevation: CGFloat { ElevationTokens.level1 }
    static var flatContainerElevation: CGFloat { ElevationTokens.level0 }
    static func flatDisabledOutlineColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var flatDisabledOutlineOpacity: Float { 0.12 }
    static func flatFocusOutlineColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func flatOutlineColor(_ c: MaterialColorScheme) -> Color { c.outlineVariant }
    static var flatOutlineWidth: CGFloat { 1 }
    static func focusIndicatorColor(_ c: MaterialColorScheme) -> Color { c.secondary }
    static func focusLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func hoverLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func labelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func labelTextFont(_ t: MaterialTypography) -> TextStyle { t.labelLarge }
    static func pressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func disabledIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledIconOpacity: Float { 0.38 }
    static func draggedIconColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func focusIconColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func hoverIconColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func iconColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static var iconSize: CGFloat { 18 }
    static func pressedIconColor(_ c: MaterialColorScheme) -> Color { c.primary }
}
#endif
