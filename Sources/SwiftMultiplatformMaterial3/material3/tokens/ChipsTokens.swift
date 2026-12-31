/*
 * Copyright 2026 The Android Open Source Project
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

enum ChipsTokens {
    static func avatarShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var avatarSize: CGFloat { 24 }
    static var containerElevation: CGFloat { ElevationTokens.level0 }
    static func disabledLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func disabledLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func disabledTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var draggedContainerElevation: CGFloat { ElevationTokens.level4 }
    static func focusedIndicatorColor(_ c: MaterialColorScheme) -> Color { c.secondary }
    static var height: CGFloat { 32 }
    static func labelText(_ t: MaterialTypography) -> TextStyle { t.labelLarge }
    static var leadingIconSize: CGFloat { 18 }
    static func pressedShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerSmall) }
    static func selectedContainerColor(_ c: MaterialColorScheme) -> Color { c.secondaryContainer }
    static func selectedDisabledContainerColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var selectedDisabledContainerOpacity: Float { 0.12 }
    static func selectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static var selectedOutlineWidth: CGFloat { 0 }
    static func selectedShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static func selectedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static var trailingIconSize: CGFloat { 18 }
    static func unselectedDisabledOutlineColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var unselectedDisabledOutlineOpacity: Float { 0.1 }
    static func unselectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedOutlineColor(_ c: MaterialColorScheme) -> Color { c.outlineVariant }
    static var unselectedOutlineWidth: CGFloat { 1 }
    static func unselectedShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerMedium) }
    static func unselectedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
}
#endif
