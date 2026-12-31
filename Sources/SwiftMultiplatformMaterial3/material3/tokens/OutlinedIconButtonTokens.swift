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

enum OutlinedIconButtonTokens {
    static func disabledColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledOpacity: Float { 0.38 }
    static func disabledOutlineColor(_ c: MaterialColorScheme) -> Color { c.outlineVariant }
    static func focusedColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func hoveredColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func color(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func outlineColor(_ c: MaterialColorScheme) -> Color { c.outlineVariant }
    static func pressedColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func selectedContainerColor(_ c: MaterialColorScheme) -> Color { c.inverseSurface }
    static func selectedDisabledContainerColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var selectedDisabledContainerOpacity: Float { 0.1 }
    static func selectedFocusedColor(_ c: MaterialColorScheme) -> Color { c.inverseOnSurface }
    static func selectedHoveredColor(_ c: MaterialColorScheme) -> Color { c.inverseOnSurface }
    static func selectedColor(_ c: MaterialColorScheme) -> Color { c.inverseOnSurface }
    static func selectedPressedColor(_ c: MaterialColorScheme) -> Color { c.inverseOnSurface }
    static func unselectedDisabledOutlineColor(_ c: MaterialColorScheme) -> Color { c.outlineVariant }
    static func unselectedFocusedColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedHoveredColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedOutlineColor(_ c: MaterialColorScheme) -> Color { c.outlineVariant }
    static func unselectedPressedColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
}
#endif
