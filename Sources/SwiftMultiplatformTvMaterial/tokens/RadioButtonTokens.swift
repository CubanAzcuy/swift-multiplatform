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

enum RadioButtonTokens {
    public static let DisabledSelectedIconColor = ColorSchemeKeyTokens.onSurface
    public static let DisabledSelectedIconOpacity: Float = 0.38
    public static let DisabledUnselectedIconColor = ColorSchemeKeyTokens.onSurface
    public static let DisabledUnselectedIconOpacity: Float = 0.38
    public static let IconSize: CGFloat = 20
    public static let SelectedFocusIconColor = ColorSchemeKeyTokens.primary
    public static let SelectedHoverIconColor = ColorSchemeKeyTokens.primary
    public static let SelectedIconColor = ColorSchemeKeyTokens.primary
    public static let SelectedPressedIconColor = ColorSchemeKeyTokens.primary
    public static let StateLayerSize: CGFloat = 40
    public static let UnselectedFocusIconColor = ColorSchemeKeyTokens.onSurface
    public static let UnselectedHoverIconColor = ColorSchemeKeyTokens.onSurface
    public static let UnselectedIconColor = ColorSchemeKeyTokens.onSurfaceVariant
    public static let UnselectedPressedIconColor = ColorSchemeKeyTokens.onSurface
}
#endif
