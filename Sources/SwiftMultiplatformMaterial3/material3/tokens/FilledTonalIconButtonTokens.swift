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

enum FilledTonalIconButtonTokens {
    static func containerColor(_ c: MaterialColorScheme) -> Color { c.secondaryContainer }
    static func disabledContainerColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledContainerOpacity: Float { 0.1 }
    static func disabledColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledOpacity: Float { 0.38 }
    static func focusedColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func hoveredColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func color(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func pressedColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func selectedContainerColor(_ c: MaterialColorScheme) -> Color { c.secondary }
    static func selectedFocusedColor(_ c: MaterialColorScheme) -> Color { c.onSecondary }
    static func selectedHoveredColor(_ c: MaterialColorScheme) -> Color { c.onSecondary }
    static func selectedColor(_ c: MaterialColorScheme) -> Color { c.onSecondary }
    static func selectedPressedColor(_ c: MaterialColorScheme) -> Color { c.onSecondary }
    static func unselectedContainerColor(_ c: MaterialColorScheme) -> Color { c.secondaryContainer }
    static func unselectedFocusedColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func unselectedHoveredColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func unselectedColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func unselectedPressedColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
}
#endif
