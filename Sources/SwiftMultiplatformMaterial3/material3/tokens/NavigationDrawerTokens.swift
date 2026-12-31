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
// Modified for SwiftMultiplatform: translated to Swift, only the values used so far.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatform
enum NavigationDrawerTokens {
    static func activeIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func activeIndicatorColor(_ c: MaterialColorScheme) -> Color { c.secondaryContainer }
    static let activeIndicatorHeight: CGFloat = 56
    static let activeIndicatorShape = Shape.rounded(percent: 50)          // CornerFull
    static func activeLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func containerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerLargeEnd) }
    static let containerWidth: CGFloat = 360
    static func inactiveIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func inactiveLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func modalContainerColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerLow }
    static func standardContainerColor(_ c: MaterialColorScheme) -> Color { c.surface }
    static var standardContainerElevation: CGFloat { ElevationTokens.level0 }
}
#endif
