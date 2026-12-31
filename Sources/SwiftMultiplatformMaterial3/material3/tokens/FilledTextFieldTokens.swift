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

enum FilledTextFieldTokens {
    static func activeIndicatorColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static var activeIndicatorHeight: CGFloat { 1 }
    static func caretColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func containerColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerHighest }
    static func containerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerExtraSmallTop) }
    static func disabledActiveIndicatorColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledActiveIndicatorHeight: CGFloat { 1 }
    static var disabledActiveIndicatorOpacity: Float { 0.38 }
    static func disabledContainerColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledContainerOpacity: Float { 0.04 }
    static func disabledInputColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledInputOpacity: Float { 0.38 }
    static func disabledLabelColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledLabelOpacity: Float { 0.38 }
    static func disabledLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledLeadingIconOpacity: Float { 0.38 }
    static func disabledSupportingColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledSupportingOpacity: Float { 0.38 }
    static func disabledTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledTrailingIconOpacity: Float { 0.38 }
    static func errorActiveIndicatorColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func errorFocusActiveIndicatorColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func errorFocusCaretColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func errorFocusInputColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func errorFocusLabelColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func errorFocusLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func errorFocusSupportingColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func errorFocusTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func errorHoverActiveIndicatorColor(_ c: MaterialColorScheme) -> Color { c.onErrorContainer }
    static func errorHoverInputColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func errorHoverLabelColor(_ c: MaterialColorScheme) -> Color { c.onErrorContainer }
    static func errorHoverLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func errorHoverSupportingColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func errorHoverTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onErrorContainer }
    static func errorInputColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func errorLabelColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func errorLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func errorSupportingColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func errorTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.error }
    static func focusActiveIndicatorColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static var focusActiveIndicatorHeight: CGFloat { 2 }
    static func focusInputColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func focusLabelColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func focusLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func focusSupportingColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func focusTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func hoverActiveIndicatorColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var hoverActiveIndicatorHeight: CGFloat { 1 }
    static func hoverInputColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func hoverLabelColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func hoverLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func hoverSupportingColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func hoverTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func inputColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func inputFont(_ t: MaterialTypography) -> TextStyle { t.bodyLarge }
    static func inputPlaceholderColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func inputPrefixColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func inputSuffixColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func labelColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func labelFont(_ t: MaterialTypography) -> TextStyle { t.bodyLarge }
    static func leadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static var leadingIconSize: CGFloat { 24 }
    static func supportingColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func supportingFont(_ t: MaterialTypography) -> TextStyle { t.bodySmall }
    static func trailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static var trailingIconSize: CGFloat { 24 }
}
#endif
