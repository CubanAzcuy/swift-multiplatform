/*
 * Copyright 2023 The Android Open Source Project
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

enum TimeInputTokens {
    static func containerColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerHigh }
    static var containerElevation: CGFloat { ElevationTokens.level3 }
    static func containerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerExtraLarge) }
    static func focusIndicatorColor(_ c: MaterialColorScheme) -> Color { c.secondary }
    static func headlineColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func headlineFont(_ t: MaterialTypography) -> TextStyle { t.labelMedium }
    static var periodSelectorContainerHeight: CGFloat { 72 }
    static func periodSelectorContainerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerSmall) }
    static var periodSelectorContainerWidth: CGFloat { 52 }
    static func periodSelectorLabelTextFont(_ t: MaterialTypography) -> TextStyle { t.titleMedium }
    static func periodSelectorOutlineColor(_ c: MaterialColorScheme) -> Color { c.outline }
    static var periodSelectorOutlineWidth: CGFloat { 1 }
    static func periodSelectorSelectedContainerColor(_ c: MaterialColorScheme) -> Color { c.tertiaryContainer }
    static func periodSelectorSelectedFocusLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func periodSelectorSelectedHoverLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func periodSelectorSelectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func periodSelectorSelectedPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func periodSelectorUnselectedFocusLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func periodSelectorUnselectedHoverLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func periodSelectorUnselectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func periodSelectorUnselectedPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func timeFieldContainerColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerHighest }
    static var timeFieldContainerHeight: CGFloat { 72 }
    static func timeFieldContainerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerSmall) }
    static var timeFieldContainerWidth: CGFloat { 96 }
    static func timeFieldFocusContainerColor(_ c: MaterialColorScheme) -> Color { c.primaryContainer }
    static func timeFieldFocusLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onPrimaryContainer }
    static func timeFieldFocusOutlineColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static var timeFieldFocusOutlineWidth: CGFloat { 2 }
    static func timeFieldHoverLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func timeFieldLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func timeFieldLabelTextFont(_ t: MaterialTypography) -> TextStyle { t.displayMedium }
    static func timeFieldSeparatorColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func timeFieldSeparatorFont(_ t: MaterialTypography) -> TextStyle { t.displayLarge }
    static func timeFieldSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func timeFieldSupportingTextFont(_ t: MaterialTypography) -> TextStyle { t.bodySmall }
}
#endif
