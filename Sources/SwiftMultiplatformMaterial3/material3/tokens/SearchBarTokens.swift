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

enum SearchBarTokens {
    static func avatarShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var avatarSize: CGFloat { 30 }
    static func containerColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerHigh }
    static var containerElevation: CGFloat { ElevationTokens.level3 }
    static var containerHeight: CGFloat { 56 }
    static func containerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static func focusIndicatorColor(_ c: MaterialColorScheme) -> Color { c.secondary }
    static func hoverSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func inputTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func inputTextFont(_ t: MaterialTypography) -> TextStyle { t.bodyLarge }
    static func leadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func pressedSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func supportingTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func supportingTextFont(_ t: MaterialTypography) -> TextStyle { t.bodyLarge }
    static func trailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
}
#endif
