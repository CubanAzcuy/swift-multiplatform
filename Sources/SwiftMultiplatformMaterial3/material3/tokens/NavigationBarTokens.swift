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

enum NavigationBarTokens {
    static func containerColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainer }
    static var containerElevation: CGFloat { ElevationTokens.level2 }
    static var containerHeight: CGFloat { 64 }
    static func itemActiveIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func itemActiveIndicatorColor(_ c: MaterialColorScheme) -> Color { c.secondaryContainer }
    static var itemActiveIndicatorIconLabelSpace: CGFloat { 4 }
    static func itemActiveIndicatorShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static func itemActiveLabelTextColor(_ c: MaterialColorScheme) -> Color { c.secondary }
    static var itemBetweenSpace: CGFloat { 0 }
    static func itemInactiveIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func itemInactiveLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func navShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerNone) }
    static var tallContainerHeight: CGFloat { 80 }
    static func labelTextFont(_ t: MaterialTypography) -> TextStyle { t.labelMedium }
}
#endif
