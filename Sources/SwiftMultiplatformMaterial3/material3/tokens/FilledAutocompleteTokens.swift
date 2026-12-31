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

enum FilledAutocompleteTokens {
    static func menuContainerColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainer }
    static var menuContainerElevation: CGFloat { ElevationTokens.level2 }
    static func menuContainerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerExtraSmall) }
    static func textFieldActiveIndicatorColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static var textFieldActiveIndicatorHeight: CGFloat { 1 }
    static func textFieldCaretColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func textFieldContainerColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerHighest }
    static func textFieldContainerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerExtraSmallTop) }
    static func textFieldDisabledActiveIndicatorColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var textFieldDisabledActiveIndicatorHeight: CGFloat { 1 }
    static var textFieldDisabledActiveIndicatorOpacity: Float { 0.38 }
    static func textFieldDisabledContainerColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var textFieldDisabledContainerOpacity: Float { 0.04 }
    static func fieldDisabledInputTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var fieldDisabledInputTextOpacity: Float { 0.38 }
    static func fieldDisabledLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var fieldDisabledLabelTextOpacity: Float { 0.38 }
    static func textFieldDisabledLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var textFieldDisabledLeadingIconOpacity: Float { 0.38 }
    static func fieldDisabledSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var fieldDisabledSupportingTextOpacity: Float { 0.38 }
    static func textFieldDisabledTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var textFieldDisabledTrailingIconOpacity: Float { 0.38 }
    static func textFieldErrorActiveIndicatorColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func textFieldErrorFocusActiveIndicatorColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func textFieldErrorFocusCaretColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func fieldErrorFocusInputTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func fieldErrorFocusLabelTextColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func textFieldErrorFocusLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func fieldErrorFocusSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func textFieldErrorFocusTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func textFieldErrorHoverActiveIndicatorColor(_ c: MaterialColorScheme) -> Color { c.onErrorContainer }
    static func fieldErrorHoverInputTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func fieldErrorHoverLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onErrorContainer }
    static func textFieldErrorHoverLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func fieldErrorHoverSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func textFieldErrorHoverTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onErrorContainer }
    static func fieldErrorInputTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func fieldErrorLabelTextColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func textFieldErrorLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func fieldErrorSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func textFieldErrorTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func textFieldFocusActiveIndicatorColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static var textFieldFocusActiveIndicatorHeight: CGFloat { 2 }
    static func fieldFocusInputTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func fieldFocusLabelTextColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func textFieldFocusLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func fieldFocusSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func textFieldFocusTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func textFieldHoverActiveIndicatorColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var textFieldHoverActiveIndicatorHeight: CGFloat { 1 }
    static func fieldHoverInputTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func fieldHoverLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func textFieldHoverLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func fieldHoverSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func textFieldHoverTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func fieldInputTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func fieldInputTextFont(_ t: MaterialTypography) -> TextStyle { t.bodyLarge }
    static func fieldLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func fieldLabelTextFont(_ t: MaterialTypography) -> TextStyle { t.bodyLarge }
    static func textFieldLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static var textFieldLeadingIconSize: CGFloat { 20 }
    static func fieldSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func fieldSupportingTextFont(_ t: MaterialTypography) -> TextStyle { t.bodySmall }
    static func textFieldTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static var textFieldTrailingIconSize: CGFloat { 24 }
}
#endif
