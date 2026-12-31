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

enum SwitchTokens {
    static func disabledSelectedHandleColor(_ c: MaterialColorScheme) -> Color { c.surface }
    static var disabledSelectedHandleOpacity: Float { 1 }
    static func disabledSelectedIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledSelectedIconOpacity: Float { 0.38 }
    static func disabledSelectedTrackColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledTrackOpacity: Float { 0.12 }
    static func disabledUnselectedHandleColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledUnselectedHandleOpacity: Float { 0.38 }
    static func disabledUnselectedIconColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerHighest }
    static var disabledUnselectedIconOpacity: Float { 0.38 }
    static func disabledUnselectedTrackColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerHighest }
    static func disabledUnselectedTrackOutlineColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func focusIndicatorColor(_ c: MaterialColorScheme) -> Color { c.secondary }
    static func handleShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var pressedHandleHeight: CGFloat { 28 }
    static var pressedHandleWidth: CGFloat { 28 }
    static func selectedFocusHandleColor(_ c: MaterialColorScheme) -> Color { c.primaryContainer }
    static func selectedFocusIconColor(_ c: MaterialColorScheme) -> Color { c.onPrimaryContainer }
    static func selectedFocusTrackColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func selectedHandleColor(_ c: MaterialColorScheme) -> Color { c.onPrimary }
    static var selectedHandleHeight: CGFloat { 24 }
    static var selectedHandleWidth: CGFloat { 24 }
    static func selectedHoverHandleColor(_ c: MaterialColorScheme) -> Color { c.primaryContainer }
    static func selectedHoverIconColor(_ c: MaterialColorScheme) -> Color { c.onPrimaryContainer }
    static func selectedHoverTrackColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func selectedIconColor(_ c: MaterialColorScheme) -> Color { c.onPrimaryContainer }
    static var selectedIconSize: CGFloat { 16 }
    static func selectedPressedHandleColor(_ c: MaterialColorScheme) -> Color { c.primaryContainer }
    static func selectedPressedIconColor(_ c: MaterialColorScheme) -> Color { c.onPrimaryContainer }
    static func selectedPressedTrackColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func selectedTrackColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func stateLayerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var stateLayerSize: CGFloat { 40 }
    static var trackHeight: CGFloat { 32 }
    static var trackOutlineWidth: CGFloat { 2 }
    static func trackShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var trackWidth: CGFloat { 52 }
    static func unselectedFocusHandleColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedFocusIconColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerHighest }
    static func unselectedFocusTrackColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerHighest }
    static func unselectedFocusTrackOutlineColor(_ c: MaterialColorScheme) -> Color { c.outline }
    static func unselectedHandleColor(_ c: MaterialColorScheme) -> Color { c.outline }
    static var unselectedHandleHeight: CGFloat { 16 }
    static var unselectedHandleWidth: CGFloat { 16 }
    static func unselectedHoverHandleColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedHoverIconColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerHighest }
    static func unselectedHoverTrackColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerHighest }
    static func unselectedHoverTrackOutlineColor(_ c: MaterialColorScheme) -> Color { c.outline }
    static func unselectedIconColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerHighest }
    static var unselectedIconSize: CGFloat { 16 }
    static func unselectedPressedHandleColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func unselectedPressedIconColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerHighest }
    static func unselectedPressedTrackColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerHighest }
    static func unselectedPressedTrackOutlineColor(_ c: MaterialColorScheme) -> Color { c.outline }
    static func unselectedTrackColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerHighest }
    static func unselectedTrackOutlineColor(_ c: MaterialColorScheme) -> Color { c.outline }
    static var iconHandleHeight: CGFloat { 24 }
    static var iconHandleWidth: CGFloat { 24 }
}
#endif
