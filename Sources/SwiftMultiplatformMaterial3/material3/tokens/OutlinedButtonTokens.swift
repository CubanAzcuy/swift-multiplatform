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

enum OutlinedButtonTokens {
    static var disabledContainerOpacity: Float { 0.1 }
    static func disabledIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static var disabledIconOpacity: Float { 0.38 }
    static func disabledLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static var disabledLabelTextOpacity: Float { 0.38 }
    static func disabledOutlineColor(_ c: MaterialColorScheme) -> Color { c.outlineVariant }
    static func focusedIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func focusedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func focusedOutlineColor(_ c: MaterialColorScheme) -> Color { c.outlineVariant }
    static func hoveredIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func hoveredLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func hoveredOutlineColor(_ c: MaterialColorScheme) -> Color { c.outlineVariant }
    static func iconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func labelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func outlineColor(_ c: MaterialColorScheme) -> Color { c.outlineVariant }
    static func pressedIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func pressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func pressedOutlineColor(_ c: MaterialColorScheme) -> Color { c.outlineVariant }
    static func selectedContainerColor(_ c: MaterialColorScheme) -> Color { c.inverseSurface }
    static func selectedDisabledContainerColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func selectedFocusedIconColor(_ c: MaterialColorScheme) -> Color { c.inverseOnSurface }
    static func selectedFocusedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.inverseOnSurface }
    static func selectedHoveredIconColor(_ c: MaterialColorScheme) -> Color { c.inverseOnSurface }
    static func selectedHoveredLabelTextColor(_ c: MaterialColorScheme) -> Color { c.inverseOnSurface }
    static func selectedIconColor(_ c: MaterialColorScheme) -> Color { c.inverseOnSurface }
    static func selectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.inverseOnSurface }
    static func selectedPressedIconColor(_ c: MaterialColorScheme) -> Color { c.inverseOnSurface }
    static func selectedPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.inverseOnSurface }
    static func unselectedDisabledOutlineColor(_ c: MaterialColorScheme) -> Color { c.outlineVariant }
    static func unselectedFocusedIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedFocusedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedFocusedOutlineColor(_ c: MaterialColorScheme) -> Color { c.outlineVariant }
    static func unselectedHoveredIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedHoveredLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedHoveredOutlineColor(_ c: MaterialColorScheme) -> Color { c.outlineVariant }
    static func unselectedIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedPressedIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedPressedOutlineColor(_ c: MaterialColorScheme) -> Color { c.outlineVariant }
}
#endif
