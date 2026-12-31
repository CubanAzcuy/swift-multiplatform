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

enum DatePickerModalTokens {
    static func containerColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerHigh }
    static var containerElevation: CGFloat { ElevationTokens.level3 }
    static var containerHeight: CGFloat { 568 }
    static func containerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerExtraLarge) }
    static var containerWidth: CGFloat { 360 }
    static var dateContainerHeight: CGFloat { 40 }
    static func dateContainerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var dateContainerWidth: CGFloat { 40 }
    static func dateLabelTextFont(_ t: MaterialTypography) -> TextStyle { t.bodyLarge }
    static func dateSelectedContainerColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func dateSelectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static var dateStateLayerHeight: CGFloat { 40 }
    static func dateStateLayerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var dateStateLayerWidth: CGFloat { 40 }
    static func dateTodayContainerOutlineColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static var dateTodayContainerOutlineWidth: CGFloat { 1 }
    static func dateTodayLabelTextColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func dateUnselectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var headerContainerHeight: CGFloat { 120 }
    static var headerContainerWidth: CGFloat { 360 }
    static func headerHeadlineColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func headerHeadlineFont(_ t: MaterialTypography) -> TextStyle { t.headlineLarge }
    static func headerSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func headerSupportingTextFont(_ t: MaterialTypography) -> TextStyle { t.labelLarge }
    static func rangeSelectionActiveIndicatorContainerColor(_ c: MaterialColorScheme) -> Color { c.secondaryContainer }
    static var rangeSelectionActiveIndicatorContainerHeight: CGFloat { 40 }
    static func rangeSelectionActiveIndicatorContainerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var rangeSelectionContainerElevation: CGFloat { ElevationTokens.level0 }
    static func rangeSelectionContainerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerNone) }
    static func selectionDateInRangeLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static var rangeSelectionHeaderContainerHeight: CGFloat { 128 }
    static func rangeSelectionHeaderHeadlineFont(_ t: MaterialTypography) -> TextStyle { t.titleLarge }
    static func rangeSelectionMonthSubheadColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func rangeSelectionMonthSubheadFont(_ t: MaterialTypography) -> TextStyle { t.titleSmall }
    static func weekdaysLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func weekdaysLabelTextFont(_ t: MaterialTypography) -> TextStyle { t.bodyLarge }
    static var selectionYearContainerHeight: CGFloat { 36 }
    static var selectionYearContainerWidth: CGFloat { 72 }
    static func selectionYearLabelTextFont(_ t: MaterialTypography) -> TextStyle { t.bodyLarge }
    static func selectionYearSelectedContainerColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func selectionYearSelectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static var selectionYearStateLayerHeight: CGFloat { 36 }
    static func selectionYearStateLayerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var selectionYearStateLayerWidth: CGFloat { 72 }
    static func selectionYearUnselectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
}
#endif
