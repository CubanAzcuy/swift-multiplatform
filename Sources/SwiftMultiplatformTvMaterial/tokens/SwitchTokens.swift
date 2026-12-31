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
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

@usableFromInline enum SwitchTokens {
    @usableFromInline static let DisabledSelectedHandleColor = ColorSchemeKeyTokens.surface
    @usableFromInline static let DisabledSelectedHandleOpacity: Float = 1
    @usableFromInline static let DisabledSelectedIconColor = ColorSchemeKeyTokens.onSurface
    @usableFromInline static let DisabledSelectedIconOpacity: Float = 0.38
    @usableFromInline static let DisabledSelectedTrackColor = ColorSchemeKeyTokens.onSurface
    @usableFromInline static let DisabledTrackOpacity: Float = 0.12
    @usableFromInline static let DisabledUnselectedHandleColor = ColorSchemeKeyTokens.onSurface
    @usableFromInline static let DisabledUnselectedHandleOpacity: Float = 0.38
    @usableFromInline static let DisabledUnselectedIconColor = ColorSchemeKeyTokens.surfaceVariant
    @usableFromInline static let DisabledUnselectedIconOpacity: Float = 0.38
    @usableFromInline static let DisabledUnselectedTrackColor = ColorSchemeKeyTokens.surfaceVariant
    @usableFromInline static let DisabledUnselectedTrackOutlineColor = ColorSchemeKeyTokens.onSurface
    @usableFromInline static let HandleShape = ShapeKeyTokens.cornerFull
    @usableFromInline static let PressedHandleHeight: CGFloat = 18
    @usableFromInline static let PressedHandleWidth: CGFloat = 18
    @usableFromInline static let SelectedFocusHandleColor = ColorSchemeKeyTokens.primaryContainer
    @usableFromInline static let SelectedFocusIconColor = ColorSchemeKeyTokens.onPrimaryContainer
    @usableFromInline static let SelectedFocusTrackColor = ColorSchemeKeyTokens.primary
    @usableFromInline static let SelectedHandleColor = ColorSchemeKeyTokens.onPrimary
    @usableFromInline static let SelectedHandleHeight: CGFloat = 18
    @usableFromInline static let SelectedHandleWidth: CGFloat = 18
    @usableFromInline static let SelectedHoverHandleColor = ColorSchemeKeyTokens.primaryContainer
    @usableFromInline static let SelectedHoverIconColor = ColorSchemeKeyTokens.onPrimaryContainer
    @usableFromInline static let SelectedHoverTrackColor = ColorSchemeKeyTokens.primary
    @usableFromInline static let SelectedIconColor = ColorSchemeKeyTokens.onPrimaryContainer
    @usableFromInline static let SelectedIconSize: CGFloat = 12
    @usableFromInline static let SelectedPressedHandleColor = ColorSchemeKeyTokens.primaryContainer
    @usableFromInline static let SelectedPressedIconColor = ColorSchemeKeyTokens.onPrimaryContainer
    @usableFromInline static let SelectedPressedTrackColor = ColorSchemeKeyTokens.primary
    @usableFromInline static let SelectedTrackColor = ColorSchemeKeyTokens.primary
    @usableFromInline static let StateLayerShape = ShapeKeyTokens.cornerFull
    @usableFromInline static let StateLayerSize: CGFloat = 40
    @usableFromInline static let TrackHeight: CGFloat = 24
    @usableFromInline static let TrackOutlineWidth: CGFloat = 1.5
    @usableFromInline static let TrackShape = ShapeKeyTokens.cornerFull
    @usableFromInline static let TrackWidth: CGFloat = 40
    @usableFromInline static let UnselectedFocusHandleColor = ColorSchemeKeyTokens.onSurfaceVariant
    @usableFromInline static let UnselectedFocusIconColor = ColorSchemeKeyTokens.surfaceVariant
    @usableFromInline static let UnselectedFocusTrackColor = ColorSchemeKeyTokens.surfaceVariant
    @usableFromInline static let UnselectedFocusTrackOutlineColor = ColorSchemeKeyTokens.border
    @usableFromInline static let UnselectedHandleColor = ColorSchemeKeyTokens.border
    @usableFromInline static let UnselectedHandleHeight: CGFloat = 12
    @usableFromInline static let UnselectedHandleWidth: CGFloat = 12
    @usableFromInline static let UnselectedHoverHandleColor = ColorSchemeKeyTokens.onSurfaceVariant
    @usableFromInline static let UnselectedHoverIconColor = ColorSchemeKeyTokens.surfaceVariant
    @usableFromInline static let UnselectedHoverTrackColor = ColorSchemeKeyTokens.surfaceVariant
    @usableFromInline static let UnselectedHoverTrackOutlineColor = ColorSchemeKeyTokens.border
    @usableFromInline static let UnselectedIconColor = ColorSchemeKeyTokens.surfaceVariant
    @usableFromInline static let UnselectedIconSize: CGFloat = 12
    @usableFromInline static let UnselectedPressedHandleColor = ColorSchemeKeyTokens.onSurfaceVariant
    @usableFromInline static let UnselectedPressedIconColor = ColorSchemeKeyTokens.surfaceVariant
    @usableFromInline static let UnselectedPressedTrackColor = ColorSchemeKeyTokens.surfaceVariant
    @usableFromInline static let UnselectedPressedTrackOutlineColor = ColorSchemeKeyTokens.border
    @usableFromInline static let UnselectedTrackColor = ColorSchemeKeyTokens.surfaceVariant
    @usableFromInline static let UnselectedTrackOutlineColor = ColorSchemeKeyTokens.border
    @usableFromInline static let IconHandleHeight: CGFloat = 18
    @usableFromInline static let IconHandleWidth: CGFloat = 18
}
#endif
