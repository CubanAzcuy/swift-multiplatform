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

enum FilterChipTokens {
    static var containerHeight: CGFloat { 32 }
    static func containerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerSmall) }
    static func disabledLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledLabelTextOpacity: Float { 0.38 }
    static var draggedContainerElevation: CGFloat { ElevationTokens.level4 }
    static var elevatedContainerElevation: CGFloat { ElevationTokens.level1 }
    static func elevatedDisabledContainerColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var elevatedDisabledContainerElevation: CGFloat { ElevationTokens.level0 }
    static var elevatedDisabledContainerOpacity: Float { 0.12 }
    static var elevatedFocusContainerElevation: CGFloat { ElevationTokens.level1 }
    static var elevatedHoverContainerElevation: CGFloat { ElevationTokens.level2 }
    static var elevatedPressedContainerElevation: CGFloat { ElevationTokens.level1 }
    static func elevatedSelectedContainerColor(_ c: MaterialColorScheme) -> Color { c.secondaryContainer }
    static func elevatedUnselectedContainerColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerLow }
    static var flatContainerElevation: CGFloat { ElevationTokens.level0 }
    static func flatDisabledSelectedContainerColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var flatDisabledSelectedContainerOpacity: Float { 0.12 }
    static func flatDisabledUnselectedOutlineColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var flatDisabledUnselectedOutlineOpacity: Float { 0.12 }
    static func flatSelectedContainerColor(_ c: MaterialColorScheme) -> Color { c.secondaryContainer }
    static var flatSelectedFocusContainerElevation: CGFloat { ElevationTokens.level0 }
    static var flatSelectedHoverContainerElevation: CGFloat { ElevationTokens.level1 }
    static var flatSelectedOutlineWidth: CGFloat { 0 }
    static var flatSelectedPressedContainerElevation: CGFloat { ElevationTokens.level0 }
    static var flatUnselectedFocusContainerElevation: CGFloat { ElevationTokens.level0 }
    static func flatUnselectedFocusOutlineColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static var flatUnselectedHoverContainerElevation: CGFloat { ElevationTokens.level0 }
    static func flatUnselectedOutlineColor(_ c: MaterialColorScheme) -> Color { c.outlineVariant }
    static var flatUnselectedOutlineWidth: CGFloat { 1 }
    static var flatUnselectedPressedContainerElevation: CGFloat { ElevationTokens.level0 }
    static func focusIndicatorColor(_ c: MaterialColorScheme) -> Color { c.secondary }
    static func labelTextFont(_ t: MaterialTypography) -> TextStyle { t.labelLarge }
    static func selectedDraggedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedFocusLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedHoverLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func unselectedDraggedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedFocusLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedHoverLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static var iconSize: CGFloat { 18 }
    static func disabledLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledLeadingIconOpacity: Float { 0.38 }
    static func selectedDraggedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedFocusLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedHoverLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedPressedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func unselectedDraggedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func unselectedFocusLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func unselectedHoverLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func unselectedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func unselectedPressedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func disabledTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledTrailingIconOpacity: Float { 0.38 }
    static func selectedDraggedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedFocusTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedHoverTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedPressedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func unselectedDraggedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedFocusTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedHoverTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedPressedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
}
#endif
