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

@usableFromInline enum CheckboxTokens {
    @usableFromInline static let ContainerHeight: CGFloat = 18
    @usableFromInline static let ContainerShape = RoundedCornerShape(2)
    @usableFromInline static let ContainerWidth: CGFloat = 18
    @usableFromInline static let IconSize: CGFloat = 18
    @usableFromInline static let SelectedContainerColor = ColorSchemeKeyTokens.primary
    @usableFromInline static let SelectedDisabledContainerColor = ColorSchemeKeyTokens.onSurface
    @usableFromInline static let SelectedDisabledContainerOpacity: Float = 0.38
    @usableFromInline static let SelectedDisabledContainerOutlineWidth: CGFloat = 0
    @usableFromInline static let SelectedDisabledIconColor = ColorSchemeKeyTokens.surface
    @usableFromInline static let SelectedErrorContainerColor = ColorSchemeKeyTokens.error
    @usableFromInline static let SelectedErrorFocusContainerColor = ColorSchemeKeyTokens.error
    @usableFromInline static let SelectedErrorFocusIconColor = ColorSchemeKeyTokens.onError
    @usableFromInline static let SelectedErrorFocusOutlineWidth: CGFloat = 0
    @usableFromInline static let SelectedErrorHoverContainerColor = ColorSchemeKeyTokens.error
    @usableFromInline static let SelectedErrorHoverIconColor = ColorSchemeKeyTokens.onError
    @usableFromInline static let SelectedErrorHoverOutlineWidth: CGFloat = 0
    @usableFromInline static let SelectedErrorIconColor = ColorSchemeKeyTokens.onError
    @usableFromInline static let SelectedErrorPressedContainerColor = ColorSchemeKeyTokens.error
    @usableFromInline static let SelectedErrorPressedIconColor = ColorSchemeKeyTokens.onError
    @usableFromInline static let SelectedErrorPressedOutlineWidth: CGFloat = 0
    @usableFromInline static let SelectedFocusContainerColor = ColorSchemeKeyTokens.primary
    @usableFromInline static let SelectedFocusIconColor = ColorSchemeKeyTokens.onPrimary
    @usableFromInline static let SelectedFocusOutlineWidth: CGFloat = 0
    @usableFromInline static let SelectedHoverContainerColor = ColorSchemeKeyTokens.primary
    @usableFromInline static let SelectedHoverIconColor = ColorSchemeKeyTokens.onPrimary
    @usableFromInline static let SelectedHoverOutlineWidth: CGFloat = 0
    @usableFromInline static let SelectedIconColor = ColorSchemeKeyTokens.onPrimary
    @usableFromInline static let SelectedOutlineWidth: CGFloat = 0
    @usableFromInline static let SelectedPressedContainerColor = ColorSchemeKeyTokens.primary
    @usableFromInline static let SelectedPressedIconColor = ColorSchemeKeyTokens.onPrimary
    @usableFromInline static let SelectedPressedOutlineWidth: CGFloat = 0
    @usableFromInline static let StateLayerShape = ShapeKeyTokens.cornerFull
    @usableFromInline static let StateLayerSize: CGFloat = 40
    @usableFromInline static let UnselectedDisabledContainerOpacity: Float = 0.38
    @usableFromInline static let UnselectedDisabledOutlineColor = ColorSchemeKeyTokens.onSurface
    @usableFromInline static let UnselectedDisabledOutlineWidth: CGFloat = 2
    @usableFromInline static let UnselectedErrorFocusOutlineColor = ColorSchemeKeyTokens.error
    @usableFromInline static let UnselectedErrorFocusOutlineWidth: CGFloat = 2
    @usableFromInline static let UnselectedErrorHoverOutlineColor = ColorSchemeKeyTokens.error
    @usableFromInline static let UnselectedErrorHoverOutlineWidth: CGFloat = 2
    @usableFromInline static let UnselectedErrorOutlineColor = ColorSchemeKeyTokens.error
    @usableFromInline static let UnselectedErrorPressedOutlineColor = ColorSchemeKeyTokens.error
    @usableFromInline static let UnselectedErrorPressedOutlineWidth: CGFloat = 2
    @usableFromInline static let UnselectedFocusOutlineColor = ColorSchemeKeyTokens.onSurface
    @usableFromInline static let UnselectedFocusOutlineWidth: CGFloat = 2
    @usableFromInline static let UnselectedHoverOutlineColor = ColorSchemeKeyTokens.onSurface
    @usableFromInline static let UnselectedHoverOutlineWidth: CGFloat = 2
    @usableFromInline static let UnselectedOutlineColor = ColorSchemeKeyTokens.onSurfaceVariant
    @usableFromInline static let UnselectedOutlineWidth: CGFloat = 2
    @usableFromInline static let UnselectedPressedOutlineColor = ColorSchemeKeyTokens.onSurface
    @usableFromInline static let UnselectedPressedOutlineWidth: CGFloat = 2
}
#endif
