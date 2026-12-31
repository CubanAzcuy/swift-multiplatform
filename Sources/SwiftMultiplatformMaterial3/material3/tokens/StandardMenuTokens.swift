/*
 * Copyright 2025 The Android Open Source Project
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

enum StandardMenuTokens {
    static func buttonDisabledIconIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func buttonIconIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func buttonSelectedIconIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func containerColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerLow }
    static func disabledButtonIconIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func iconButtonContainerColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerLow }
    static func iconButtonSelectedContainerColor(_ c: MaterialColorScheme) -> Color { c.tertiaryContainer }
    static func itemContainerColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerLow }
    static func itemDisabledLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var itemDisabledLabelTextOpacity: Float { 0.38 }
    static func itemDisabledLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var itemDisabledLeadingIconOpacity: Float { 0.38 }
    static func itemDisabledSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var itemDisabledSupportingTextOpacity: Float { 0.38 }
    static func itemDisabledTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var itemDisabledTrailingIconOpacity: Float { 0.38 }
    static func itemDisabledTrailingSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var itemDisabledTrailingSupportingTextOpacity: Float { 0.38 }
    static func itemFocusedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func itemFocusedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func itemFocusedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func itemHoveredLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func itemHoveredLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func itemHoveredTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func itemLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func itemLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func itemPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func itemPressedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func itemPressedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func itemSelectedContainerColor(_ c: MaterialColorScheme) -> Color { c.tertiaryContainer }
    static func itemSelectedDisabledContainerColor(_ c: MaterialColorScheme) -> Color { c.tertiaryContainer }
    static var itemSelectedDisabledContainerOpacity: Float { 0.38 }
    static func itemSelectedDisabledLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static var itemSelectedDisabledLabelTextOpacity: Float { 0.38 }
    static func itemSelectedDisabledLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static var itemSelectedDisabledLeadingIconOpacity: Float { 0.38 }
    static func itemSelectedDisabledTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static var itemSelectedDisabledTrailingIconOpacity: Float { 0.38 }
    static func itemSelectedDisabledTrailingSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemSelectedFocusedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemSelectedFocusedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemSelectedFocusedSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemSelectedFocusedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemSelectedFocusedTrailingSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemSelectedHoveredLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemSelectedHoveredLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemSelectedHoveredSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemSelectedHoveredTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemSelectedHoveredTrailingSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemSelectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemSelectedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemSelectedPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemSelectedPressedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemSelectedPressedSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemSelectedPressedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemSelectedPressedTrailingSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemSelectedSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemSelectedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemSelectedTrailingSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func itemTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func itemTrailingSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
}
#endif
