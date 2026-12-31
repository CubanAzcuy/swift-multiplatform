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

@usableFromInline enum RadioButtonTokens {
    @usableFromInline static let DisabledSelectedIconColor = ColorSchemeKeyTokens.onSurface
    @usableFromInline static let DisabledSelectedIconOpacity: Float = 0.38
    @usableFromInline static let DisabledUnselectedIconColor = ColorSchemeKeyTokens.onSurface
    @usableFromInline static let DisabledUnselectedIconOpacity: Float = 0.38
    @usableFromInline static let IconSize: CGFloat = 20
    @usableFromInline static let SelectedFocusIconColor = ColorSchemeKeyTokens.primary
    @usableFromInline static let SelectedHoverIconColor = ColorSchemeKeyTokens.primary
    @usableFromInline static let SelectedIconColor = ColorSchemeKeyTokens.primary
    @usableFromInline static let SelectedPressedIconColor = ColorSchemeKeyTokens.primary
    @usableFromInline static let StateLayerSize: CGFloat = 40
    @usableFromInline static let UnselectedFocusIconColor = ColorSchemeKeyTokens.onSurface
    @usableFromInline static let UnselectedHoverIconColor = ColorSchemeKeyTokens.onSurface
    @usableFromInline static let UnselectedIconColor = ColorSchemeKeyTokens.onSurfaceVariant
    @usableFromInline static let UnselectedPressedIconColor = ColorSchemeKeyTokens.onSurface
}
#endif
