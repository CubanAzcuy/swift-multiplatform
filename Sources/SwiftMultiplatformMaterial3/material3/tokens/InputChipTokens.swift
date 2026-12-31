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

enum InputChipTokens {
    static var containerElevation: CGFloat { ElevationTokens.level0 }
    static var containerHeight: CGFloat { 32 }
    static func containerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerSmall) }
    static func disabledLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledLabelTextOpacity: Float { 0.38 }
    static func disabledSelectedContainerColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledSelectedContainerOpacity: Float { 0.12 }
    static func disabledUnselectedOutlineColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledUnselectedOutlineOpacity: Float { 0.12 }
    static var draggedContainerElevation: CGFloat { ElevationTokens.level4 }
    static func focusIndicatorColor(_ c: MaterialColorScheme) -> Color { c.secondary }
    static func labelTextFont(_ t: MaterialTypography) -> TextStyle { t.labelLarge }
    static func selectedContainerColor(_ c: MaterialColorScheme) -> Color { c.secondaryContainer }
    static func selectedDraggedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedFocusLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedHoverLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static var selectedOutlineWidth: CGFloat { 0 }
    static func selectedPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func unselectedDraggedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedFocusLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedFocusOutlineColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedHoverLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedOutlineColor(_ c: MaterialColorScheme) -> Color { c.outlineVariant }
    static var unselectedOutlineWidth: CGFloat { 1 }
    static func unselectedPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func avatarShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var avatarSize: CGFloat { 24 }
    static var disabledAvatarOpacity: Float { 0.38 }
    static func disabledLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledLeadingIconOpacity: Float { 0.38 }
    static var leadingIconSize: CGFloat { 18 }
    static func selectedDraggedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedFocusLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func selectedHoverLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func selectedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func selectedPressedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func unselectedDraggedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedFocusLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func unselectedHoverLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func unselectedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedPressedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func disabledTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledTrailingIconOpacity: Float { 0.38 }
    static func selectedDraggedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func selectedFocusTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedHoverTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedPressedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static var trailingIconSize: CGFloat { 18 }
    static func unselectedDraggedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func unselectedFocusTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedHoverTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedPressedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
}
#endif
