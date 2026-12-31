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

enum DateInputModalTokens {
    static func containerColor(_ c: MaterialColorScheme) -> Color { c.surface }
    static var containerElevation: CGFloat { ElevationTokens.level3 }
    static var containerHeight: CGFloat { 512 }
    static func containerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerExtraLarge) }
    static func containerSurfaceTintLayerColor(_ c: MaterialColorScheme) -> Color { c.surfaceTint }
    static var containerWidth: CGFloat { 328 }
    static var headerContainerHeight: CGFloat { 120 }
    static var headerContainerWidth: CGFloat { 328 }
    static func headerHeadlineColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func headerHeadlineFont(_ t: MaterialTypography) -> TextStyle { t.headlineLarge }
    static func headerSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func headerSupportingTextFont(_ t: MaterialTypography) -> TextStyle { t.labelLarge }
}
#endif
