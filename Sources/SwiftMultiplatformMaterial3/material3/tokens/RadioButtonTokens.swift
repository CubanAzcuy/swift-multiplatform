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

enum RadioButtonTokens {
    static func disabledSelectedIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledSelectedIconOpacity: Float { 0.38 }
    static func disabledUnselectedIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledUnselectedIconOpacity: Float { 0.38 }
    static var iconSize: CGFloat { 20 }
    static func selectedFocusIconColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func selectedHoverIconColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func selectedIconColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func selectedPressedIconColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static var stateLayerSize: CGFloat { 40 }
    static func unselectedFocusIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func unselectedHoverIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func unselectedIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedPressedIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
}
#endif
