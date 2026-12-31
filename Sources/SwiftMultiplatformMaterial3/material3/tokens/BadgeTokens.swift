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

enum BadgeTokens {
    static func color(_ c: MaterialColorScheme) -> Color { c.error }
    static func largeColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func largeLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onError }
    static func largeLabelTextFont(_ t: MaterialTypography) -> TextStyle { t.labelSmall }
    static func largeShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var largeSize: CGFloat { 16 }
    static func shape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var size: CGFloat { 6 }
}
#endif
