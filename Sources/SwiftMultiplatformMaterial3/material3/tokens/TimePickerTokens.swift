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

enum TimePickerTokens {
    static func clockDialColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerHighest }
    static var clockDialContainerSize: CGFloat { 256 }
    static func clockDialLabelTextFont(_ t: MaterialTypography) -> TextStyle { t.bodyLarge }
    static func clockDialSelectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static func clockDialSelectorCenterContainerColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func clockDialSelectorCenterContainerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var clockDialSelectorCenterContainerSize: CGFloat { 8 }
    static func clockDialSelectorHandleContainerColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func clockDialSelectorHandleContainerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var clockDialSelectorHandleContainerSize: CGFloat { 48 }
    static func clockDialSelectorTrackContainerColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static var clockDialSelectorTrackContainerWidth: CGFloat { 2 }
    static func clockDialShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static func clockDialUnselectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func containerColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerHigh }
    static var containerElevation: CGFloat { ElevationTokens.level3 }
    static func containerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerExtraLarge) }
    static func headlineColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func headlineFont(_ t: MaterialTypography) -> TextStyle { t.labelMedium }
    static func periodSelectorContainerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerSmall) }
    static var periodSelectorHorizontalContainerHeight: CGFloat { 38 }
    static var periodSelectorHorizontalContainerWidth: CGFloat { 216 }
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
    static var periodSelectorVerticalContainerHeight: CGFloat { 80 }
    static var periodSelectorVerticalContainerWidth: CGFloat { 52 }
    static var timeSelector24HVerticalContainerWidth: CGFloat { 114 }
    static var timeSelectorContainerHeight: CGFloat { 80 }
    static func timeSelectorContainerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerSmall) }
    static var timeSelectorContainerWidth: CGFloat { 96 }
    static func timeSelectorLabelTextFont(_ t: MaterialTypography) -> TextStyle { t.displayLarge }
    static func timeSelectorSelectedContainerColor(_ c: MaterialColorScheme) -> Color { c.primaryContainer }
    static func timeSelectorSelectedFocusLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onPrimaryContainer }
    static func timeSelectorSelectedHoverLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onPrimaryContainer }
    static func timeSelectorSelectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onPrimaryContainer }
    static func timeSelectorSelectedPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onPrimaryContainer }
    static func timeSelectorSeparatorColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func timeSelectorSeparatorFont(_ t: MaterialTypography) -> TextStyle { t.displayLarge }
    static func timeSelectorUnselectedContainerColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerHighest }
    static func timeSelectorUnselectedFocusLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func timeSelectorUnselectedHoverLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func timeSelectorUnselectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func timeSelectorUnselectedPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
}
#endif
