/*
 * Copyright 2025 The Android Open Source Project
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

enum CheckboxTokens {
    static var containerShape: Shape { .rounded(2) }
    static var containerSize: CGFloat { 18 }
    static func focusIndicatorColor(_ c: MaterialColorScheme) -> Color { c.secondary }
    static var iconSize: CGFloat { 18 }
    static func selectedContainerColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func selectedDisabledContainerColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var selectedDisabledContainerOpacity: Float { 0.38 }
    static var selectedDisabledContainerOutlineWidth: CGFloat { 0 }
    static func selectedDisabledIconColor(_ c: MaterialColorScheme) -> Color { c.surface }
    static func selectedErrorContainerColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func selectedErrorFocusContainerColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func selectedErrorFocusIconColor(_ c: MaterialColorScheme) -> Color { c.onError }
    static func selectedErrorHoverContainerColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func selectedErrorHoverIconColor(_ c: MaterialColorScheme) -> Color { c.onError }
    static func selectedErrorIconColor(_ c: MaterialColorScheme) -> Color { c.onError }
    static func selectedErrorPressedContainerColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func selectedErrorPressedIconColor(_ c: MaterialColorScheme) -> Color { c.onError }
    static func selectedFocusContainerColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func selectedFocusIconColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static var selectedFocusOutlineWidth: CGFloat { 0 }
    static func selectedHoverContainerColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func selectedHoverIconColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static var selectedHoverOutlineWidth: CGFloat { 0 }
    static func selectedIconColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static var selectedOutlineWidth: CGFloat { 0 }
    static func selectedPressedContainerColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func selectedPressedIconColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static var selectedPressedOutlineWidth: CGFloat { 0 }
    static func stateLayerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var stateLayerSize: CGFloat { 40 }
    static var unselectedDisabledContainerOpacity: Float { 0.38 }
    static func unselectedDisabledOutlineColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var unselectedDisabledOutlineWidth: CGFloat { 2 }
    static func unselectedErrorFocusOutlineColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func unselectedErrorHoverOutlineColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func unselectedErrorOutlineColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func unselectedErrorPressedOutlineColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func unselectedFocusOutlineColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var unselectedFocusOutlineWidth: CGFloat { 2 }
    static func unselectedHoverOutlineColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var unselectedHoverOutlineWidth: CGFloat { 2 }
    static func unselectedOutlineColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static var unselectedOutlineWidth: CGFloat { 2 }
    static func unselectedPressedOutlineColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var unselectedPressedOutlineWidth: CGFloat { 2 }
}
#endif
