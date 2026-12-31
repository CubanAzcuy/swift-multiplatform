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

enum OutlinedSegmentedButtonTokens {
    static var containerHeight: CGFloat { 40 }
    static func disabledIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledIconOpacity: Float { 0.38 }
    static func disabledLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledLabelTextOpacity: Float { 0.38 }
    static func disabledOutlineColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledOutlineOpacity: Float { 0.12 }
    static func labelTextFont(_ t: MaterialTypography) -> TextStyle { t.labelLarge }
    static func outlineColor(_ c: MaterialColorScheme) -> Color { c.outline }
    static var outlineWidth: CGFloat { 1 }
    static func selectedContainerColor(_ c: MaterialColorScheme) -> Color { c.secondaryContainer }
    static func selectedFocusIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedFocusLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedHoverIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedHoverLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedPressedIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func shape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static func unselectedFocusIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func unselectedFocusLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func unselectedHoverIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func unselectedHoverLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func unselectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func unselectedPressedIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func unselectedPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func unselectedIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var iconSize: CGFloat { 18 }
}
#endif
