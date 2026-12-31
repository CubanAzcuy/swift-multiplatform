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

enum VibrantMenuTokens {
    static func buttonDisabledIconIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func buttonIconIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func buttonSelectedDisabledIconIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiary }
    static func buttonSelectedIconIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiary }
    static func containerColor(_ c: MaterialColorScheme) -> Color { c.tertiaryContainer }
    static func iconButtonContainerColor(_ c: MaterialColorScheme) -> Color { c.tertiaryContainer }
    static func iconButtonSelectedContainerColor(_ c: MaterialColorScheme) -> Color { c.tertiary }
    static func itemColor(_ c: MaterialColorScheme) -> Color { c.tertiaryContainer }
    static func itemDisabledLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static var itemDisabledLabelTextOpacity: Float { 0.38 }
    static func itemDisabledLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static var itemDisabledLeadingIconOpacity: Float { 0.38 }
    static func itemDisabledSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static var itemDisabledSupportingTextOpacity: Float { 0.38 }
    static func itemDisabledTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static var itemDisabledTrailingIconOpacity: Float { 0.38 }
    static func itemDisabledTrailingSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static var itemDisabledTrailingSupportingTextOpacity: Float { 0.38 }
    static func itemFocusedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemFocusedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.tertiary }
    static func itemFocusedSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemFocusedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.tertiary }
    static func itemFocusedTrailingSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemHoveredLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemHoveredLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.tertiary }
    static func itemHoveredSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemHoveredTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.tertiary }
    static func itemHoveredTrailingSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemPressedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.tertiary }
    static func itemPressedSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemPressedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.tertiary }
    static func itemPressedTrailingSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemSelectedContainerColor(_ c: MaterialColorScheme) -> Color { c.tertiary }
    static var itemSelectedDisabledLabelTextOpacity: Float { 0.38 }
    static var itemSelectedDisabledLeadingIconOpacity: Float { 0.38 }
    static var itemSelectedDisabledSupportingTextOpacity: Float { 0.38 }
    static var itemSelectedDisabledTrailingIconOpacity: Float { 0.38 }
    static var itemSelectedDisabledTrailingSupportingTextOpacity: Float { 0.38 }
    static func itemSelectedFocusedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiary }
    static func itemSelectedHoveredLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiary }
    static func itemSelectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiary }
    static func itemSelectedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiary }
    static func itemSelectedPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiary }
    static func itemSelectedSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiary }
    static func itemSelectedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiary }
    static func itemSelectedTrailingSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiary }
    static func itemSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemTrailingSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
}
#endif
