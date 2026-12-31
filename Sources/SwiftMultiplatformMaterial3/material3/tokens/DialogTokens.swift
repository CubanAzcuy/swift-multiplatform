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

enum DialogTokens {
    static func actionFocusLabelTextColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func actionHoverLabelTextColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func actionLabelTextColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func actionLabelTextFont(_ t: MaterialTypography) -> TextStyle { t.labelLarge }
    static func actionPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func containerColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerHigh }
    static var containerElevation: CGFloat { ElevationTokens.level3 }
    static func containerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerExtraLarge) }
    static func headlineColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func headlineFont(_ t: MaterialTypography) -> TextStyle { t.headlineSmall }
    static func supportingTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func supportingTextFont(_ t: MaterialTypography) -> TextStyle { t.bodyMedium }
    static func iconColor(_ c: MaterialColorScheme) -> Color { c.secondary }
    static var iconSize: CGFloat { 24 }
}
#endif
