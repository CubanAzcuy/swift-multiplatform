/*
 * Copyright 2021 The Android Open Source Project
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

enum SnackbarTokens {
    static func actionFocusLabelTextColor(_ c: MaterialColorScheme) -> Color { c.inversePrimary }
    static func actionHoverLabelTextColor(_ c: MaterialColorScheme) -> Color { c.inversePrimary }
    static func actionLabelTextColor(_ c: MaterialColorScheme) -> Color { c.inversePrimary }
    static func actionLabelTextFont(_ t: MaterialTypography) -> TextStyle { t.labelLarge }
    static func actionPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.inversePrimary }
    static func containerColor(_ c: MaterialColorScheme) -> Color { c.inverseSurface }
    static var containerElevation: CGFloat { ElevationTokens.level3 }
    static func containerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerExtraSmall) }
    static func iconColor(_ c: MaterialColorScheme) -> Color { c.inverseOnSurface }
    static func focusIconColor(_ c: MaterialColorScheme) -> Color { c.inverseOnSurface }
    static func hoverIconColor(_ c: MaterialColorScheme) -> Color { c.inverseOnSurface }
    static func pressedIconColor(_ c: MaterialColorScheme) -> Color { c.inverseOnSurface }
    static var iconSize: CGFloat { 24 }
    static func supportingTextColor(_ c: MaterialColorScheme) -> Color { c.inverseOnSurface }
    static func supportingTextFont(_ t: MaterialTypography) -> TextStyle { t.bodyMedium }
    static var singleLineContainerHeight: CGFloat { 48 }
    static var twoLinesContainerHeight: CGFloat { 68 }
}
#endif
