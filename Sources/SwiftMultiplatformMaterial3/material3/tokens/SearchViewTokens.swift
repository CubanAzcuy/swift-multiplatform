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

enum SearchViewTokens {
    static func containerColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerHigh }
    static var containerElevation: CGFloat { ElevationTokens.level3 }
    static func dividerColor(_ c: MaterialColorScheme) -> Color { c.outline }
    static func dockedContainerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerExtraLarge) }
    static var dockedHeaderContainerHeight: CGFloat { 56 }
    static func fullScreenContainerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerNone) }
    static var fullScreenHeaderContainerHeight: CGFloat { 72 }
    static func headerInputTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func headerInputTextFont(_ t: MaterialTypography) -> TextStyle { t.bodyLarge }
    static func headerLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func headerSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func headerSupportingTextFont(_ t: MaterialTypography) -> TextStyle { t.bodyLarge }
    static func headerTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
}
#endif
