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

enum CheckboxTokens {
    public static let ContainerHeight: CGFloat = 18
    public static let ContainerShape = RoundedCornerShape(2)
    public static let ContainerWidth: CGFloat = 18
    public static let IconSize: CGFloat = 18
    public static let SelectedContainerColor = ColorSchemeKeyTokens.primary
    public static let SelectedDisabledContainerColor = ColorSchemeKeyTokens.onSurface
    public static let SelectedDisabledContainerOpacity: Float = 0.38
    public static let SelectedDisabledContainerOutlineWidth: CGFloat = 0
    public static let SelectedDisabledIconColor = ColorSchemeKeyTokens.surface
    public static let SelectedErrorContainerColor = ColorSchemeKeyTokens.error
    public static let SelectedErrorFocusContainerColor = ColorSchemeKeyTokens.error
    public static let SelectedErrorFocusIconColor = ColorSchemeKeyTokens.onError
    public static let SelectedErrorFocusOutlineWidth: CGFloat = 0
    public static let SelectedErrorHoverContainerColor = ColorSchemeKeyTokens.error
    public static let SelectedErrorHoverIconColor = ColorSchemeKeyTokens.onError
    public static let SelectedErrorHoverOutlineWidth: CGFloat = 0
    public static let SelectedErrorIconColor = ColorSchemeKeyTokens.onError
    public static let SelectedErrorPressedContainerColor = ColorSchemeKeyTokens.error
    public static let SelectedErrorPressedIconColor = ColorSchemeKeyTokens.onError
    public static let SelectedErrorPressedOutlineWidth: CGFloat = 0
    public static let SelectedFocusContainerColor = ColorSchemeKeyTokens.primary
    public static let SelectedFocusIconColor = ColorSchemeKeyTokens.onPrimary
    public static let SelectedFocusOutlineWidth: CGFloat = 0
    public static let SelectedHoverContainerColor = ColorSchemeKeyTokens.primary
    public static let SelectedHoverIconColor = ColorSchemeKeyTokens.onPrimary
    public static let SelectedHoverOutlineWidth: CGFloat = 0
    public static let SelectedIconColor = ColorSchemeKeyTokens.onPrimary
    public static let SelectedOutlineWidth: CGFloat = 0
    public static let SelectedPressedContainerColor = ColorSchemeKeyTokens.primary
    public static let SelectedPressedIconColor = ColorSchemeKeyTokens.onPrimary
    public static let SelectedPressedOutlineWidth: CGFloat = 0
    public static let StateLayerShape = ShapeKeyTokens.cornerFull
    public static let StateLayerSize: CGFloat = 40
    public static let UnselectedDisabledContainerOpacity: Float = 0.38
    public static let UnselectedDisabledOutlineColor = ColorSchemeKeyTokens.onSurface
    public static let UnselectedDisabledOutlineWidth: CGFloat = 2
    public static let UnselectedErrorFocusOutlineColor = ColorSchemeKeyTokens.error
    public static let UnselectedErrorFocusOutlineWidth: CGFloat = 2
    public static let UnselectedErrorHoverOutlineColor = ColorSchemeKeyTokens.error
    public static let UnselectedErrorHoverOutlineWidth: CGFloat = 2
    public static let UnselectedErrorOutlineColor = ColorSchemeKeyTokens.error
    public static let UnselectedErrorPressedOutlineColor = ColorSchemeKeyTokens.error
    public static let UnselectedErrorPressedOutlineWidth: CGFloat = 2
    public static let UnselectedFocusOutlineColor = ColorSchemeKeyTokens.onSurface
    public static let UnselectedFocusOutlineWidth: CGFloat = 2
    public static let UnselectedHoverOutlineColor = ColorSchemeKeyTokens.onSurface
    public static let UnselectedHoverOutlineWidth: CGFloat = 2
    public static let UnselectedOutlineColor = ColorSchemeKeyTokens.onSurfaceVariant
    public static let UnselectedOutlineWidth: CGFloat = 2
    public static let UnselectedPressedOutlineColor = ColorSchemeKeyTokens.onSurface
    public static let UnselectedPressedOutlineWidth: CGFloat = 2
}
#endif
