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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

enum SwitchTokens {
    public static let DisabledSelectedHandleColor = ColorSchemeKeyTokens.surface
    public static let DisabledSelectedHandleOpacity: Float = 1
    public static let DisabledSelectedIconColor = ColorSchemeKeyTokens.onSurface
    public static let DisabledSelectedIconOpacity: Float = 0.38
    public static let DisabledSelectedTrackColor = ColorSchemeKeyTokens.onSurface
    public static let DisabledTrackOpacity: Float = 0.12
    public static let DisabledUnselectedHandleColor = ColorSchemeKeyTokens.onSurface
    public static let DisabledUnselectedHandleOpacity: Float = 0.38
    public static let DisabledUnselectedIconColor = ColorSchemeKeyTokens.surfaceVariant
    public static let DisabledUnselectedIconOpacity: Float = 0.38
    public static let DisabledUnselectedTrackColor = ColorSchemeKeyTokens.surfaceVariant
    public static let DisabledUnselectedTrackOutlineColor = ColorSchemeKeyTokens.onSurface
    public static let HandleShape = ShapeKeyTokens.cornerFull
    public static let PressedHandleHeight: CGFloat = 18
    public static let PressedHandleWidth: CGFloat = 18
    public static let SelectedFocusHandleColor = ColorSchemeKeyTokens.primaryContainer
    public static let SelectedFocusIconColor = ColorSchemeKeyTokens.onPrimaryContainer
    public static let SelectedFocusTrackColor = ColorSchemeKeyTokens.primary
    public static let SelectedHandleColor = ColorSchemeKeyTokens.onPrimary
    public static let SelectedHandleHeight: CGFloat = 18
    public static let SelectedHandleWidth: CGFloat = 18
    public static let SelectedHoverHandleColor = ColorSchemeKeyTokens.primaryContainer
    public static let SelectedHoverIconColor = ColorSchemeKeyTokens.onPrimaryContainer
    public static let SelectedHoverTrackColor = ColorSchemeKeyTokens.primary
    public static let SelectedIconColor = ColorSchemeKeyTokens.onPrimaryContainer
    public static let SelectedIconSize: CGFloat = 12
    public static let SelectedPressedHandleColor = ColorSchemeKeyTokens.primaryContainer
    public static let SelectedPressedIconColor = ColorSchemeKeyTokens.onPrimaryContainer
    public static let SelectedPressedTrackColor = ColorSchemeKeyTokens.primary
    public static let SelectedTrackColor = ColorSchemeKeyTokens.primary
    public static let StateLayerShape = ShapeKeyTokens.cornerFull
    public static let StateLayerSize: CGFloat = 40
    public static let TrackHeight: CGFloat = 24
    public static let TrackOutlineWidth: CGFloat = 1.5
    public static let TrackShape = ShapeKeyTokens.cornerFull
    public static let TrackWidth: CGFloat = 40
    public static let UnselectedFocusHandleColor = ColorSchemeKeyTokens.onSurfaceVariant
    public static let UnselectedFocusIconColor = ColorSchemeKeyTokens.surfaceVariant
    public static let UnselectedFocusTrackColor = ColorSchemeKeyTokens.surfaceVariant
    public static let UnselectedFocusTrackOutlineColor = ColorSchemeKeyTokens.border
    public static let UnselectedHandleColor = ColorSchemeKeyTokens.border
    public static let UnselectedHandleHeight: CGFloat = 12
    public static let UnselectedHandleWidth: CGFloat = 12
    public static let UnselectedHoverHandleColor = ColorSchemeKeyTokens.onSurfaceVariant
    public static let UnselectedHoverIconColor = ColorSchemeKeyTokens.surfaceVariant
    public static let UnselectedHoverTrackColor = ColorSchemeKeyTokens.surfaceVariant
    public static let UnselectedHoverTrackOutlineColor = ColorSchemeKeyTokens.border
    public static let UnselectedIconColor = ColorSchemeKeyTokens.surfaceVariant
    public static let UnselectedIconSize: CGFloat = 12
    public static let UnselectedPressedHandleColor = ColorSchemeKeyTokens.onSurfaceVariant
    public static let UnselectedPressedIconColor = ColorSchemeKeyTokens.surfaceVariant
    public static let UnselectedPressedTrackColor = ColorSchemeKeyTokens.surfaceVariant
    public static let UnselectedPressedTrackOutlineColor = ColorSchemeKeyTokens.border
    public static let UnselectedTrackColor = ColorSchemeKeyTokens.surfaceVariant
    public static let UnselectedTrackOutlineColor = ColorSchemeKeyTokens.border
    public static let IconHandleHeight: CGFloat = 18
    public static let IconHandleWidth: CGFloat = 18
}
#endif
