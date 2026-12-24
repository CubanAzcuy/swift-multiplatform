/*
 * Copyright 2021 The Android Open Source Project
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
// Named MaterialTypography because Typography is the iOS-style theme's here.
#if os(Android) || os(Linux)
import SwiftMultiplatformRuntime

/// Material's text styles.
public struct MaterialTypography: Equatable {
    public var displayLarge: TextStyle
    public var displayMedium: TextStyle
    public var displaySmall: TextStyle
    public var headlineLarge: TextStyle
    public var headlineMedium: TextStyle
    public var headlineSmall: TextStyle
    public var titleLarge: TextStyle
    public var titleMedium: TextStyle
    public var titleSmall: TextStyle
    public var bodyLarge: TextStyle
    public var bodyMedium: TextStyle
    public var bodySmall: TextStyle
    public var labelLarge: TextStyle
    public var labelMedium: TextStyle
    public var labelSmall: TextStyle
    public var displayLargeEmphasized: TextStyle
    public var displayMediumEmphasized: TextStyle
    public var displaySmallEmphasized: TextStyle
    public var headlineLargeEmphasized: TextStyle
    public var headlineMediumEmphasized: TextStyle
    public var headlineSmallEmphasized: TextStyle
    public var titleLargeEmphasized: TextStyle
    public var titleMediumEmphasized: TextStyle
    public var titleSmallEmphasized: TextStyle
    public var bodyLargeEmphasized: TextStyle
    public var bodyMediumEmphasized: TextStyle
    public var bodySmallEmphasized: TextStyle
    public var labelLargeEmphasized: TextStyle
    public var labelMediumEmphasized: TextStyle
    public var labelSmallEmphasized: TextStyle
    /// Every style in `fontFamily`, unless one that is given names its own.
    public init(fontFamily: FontFamily, displayLarge: TextStyle? = nil, displayMedium: TextStyle? = nil, displaySmall: TextStyle? = nil, headlineLarge: TextStyle? = nil, headlineMedium: TextStyle? = nil, headlineSmall: TextStyle? = nil, titleLarge: TextStyle? = nil, titleMedium: TextStyle? = nil, titleSmall: TextStyle? = nil, bodyLarge: TextStyle? = nil, bodyMedium: TextStyle? = nil, bodySmall: TextStyle? = nil, labelLarge: TextStyle? = nil, labelMedium: TextStyle? = nil, labelSmall: TextStyle? = nil, displayLargeEmphasized: TextStyle? = nil, displayMediumEmphasized: TextStyle? = nil, displaySmallEmphasized: TextStyle? = nil, headlineLargeEmphasized: TextStyle? = nil, headlineMediumEmphasized: TextStyle? = nil, headlineSmallEmphasized: TextStyle? = nil, titleLargeEmphasized: TextStyle? = nil, titleMediumEmphasized: TextStyle? = nil, titleSmallEmphasized: TextStyle? = nil, bodyLargeEmphasized: TextStyle? = nil, bodyMediumEmphasized: TextStyle? = nil, bodySmallEmphasized: TextStyle? = nil, labelLargeEmphasized: TextStyle? = nil, labelMediumEmphasized: TextStyle? = nil, labelSmallEmphasized: TextStyle? = nil) {
        self.init()
        let given: [(WritableKeyPath<MaterialTypography, TextStyle>, TextStyle?)] = [(\.displayLarge, displayLarge), (\.displayMedium, displayMedium), (\.displaySmall, displaySmall), (\.headlineLarge, headlineLarge), (\.headlineMedium, headlineMedium), (\.headlineSmall, headlineSmall), (\.titleLarge, titleLarge), (\.titleMedium, titleMedium), (\.titleSmall, titleSmall), (\.bodyLarge, bodyLarge), (\.bodyMedium, bodyMedium), (\.bodySmall, bodySmall), (\.labelLarge, labelLarge), (\.labelMedium, labelMedium), (\.labelSmall, labelSmall), (\.displayLargeEmphasized, displayLargeEmphasized), (\.displayMediumEmphasized, displayMediumEmphasized), (\.displaySmallEmphasized, displaySmallEmphasized), (\.headlineLargeEmphasized, headlineLargeEmphasized), (\.headlineMediumEmphasized, headlineMediumEmphasized), (\.headlineSmallEmphasized, headlineSmallEmphasized), (\.titleLargeEmphasized, titleLargeEmphasized), (\.titleMediumEmphasized, titleMediumEmphasized), (\.titleSmallEmphasized, titleSmallEmphasized), (\.bodyLargeEmphasized, bodyLargeEmphasized), (\.bodyMediumEmphasized, bodyMediumEmphasized), (\.bodySmallEmphasized, bodySmallEmphasized), (\.labelLargeEmphasized, labelLargeEmphasized), (\.labelMediumEmphasized, labelMediumEmphasized), (\.labelSmallEmphasized, labelSmallEmphasized)]
        for (path, style) in given {
            var s = style ?? self[keyPath: path]
            if s.fontFamily == nil { s.fontFamily = fontFamily }
            self[keyPath: path] = s
        }
    }
    public init(displayLarge: TextStyle? = nil, displayMedium: TextStyle? = nil, displaySmall: TextStyle? = nil, headlineLarge: TextStyle? = nil, headlineMedium: TextStyle? = nil, headlineSmall: TextStyle? = nil, titleLarge: TextStyle? = nil, titleMedium: TextStyle? = nil, titleSmall: TextStyle? = nil, bodyLarge: TextStyle? = nil, bodyMedium: TextStyle? = nil, bodySmall: TextStyle? = nil, labelLarge: TextStyle? = nil, labelMedium: TextStyle? = nil, labelSmall: TextStyle? = nil,
                displayLargeEmphasized: TextStyle? = nil, displayMediumEmphasized: TextStyle? = nil, displaySmallEmphasized: TextStyle? = nil, headlineLargeEmphasized: TextStyle? = nil, headlineMediumEmphasized: TextStyle? = nil, headlineSmallEmphasized: TextStyle? = nil, titleLargeEmphasized: TextStyle? = nil, titleMediumEmphasized: TextStyle? = nil, titleSmallEmphasized: TextStyle? = nil, bodyLargeEmphasized: TextStyle? = nil, bodyMediumEmphasized: TextStyle? = nil, bodySmallEmphasized: TextStyle? = nil, labelLargeEmphasized: TextStyle? = nil, labelMediumEmphasized: TextStyle? = nil, labelSmallEmphasized: TextStyle? = nil) {
        self.displayLarge = displayLarge ?? TypographyTokens.displayLarge
        self.displayMedium = displayMedium ?? TypographyTokens.displayMedium
        self.displaySmall = displaySmall ?? TypographyTokens.displaySmall
        self.headlineLarge = headlineLarge ?? TypographyTokens.headlineLarge
        self.headlineMedium = headlineMedium ?? TypographyTokens.headlineMedium
        self.headlineSmall = headlineSmall ?? TypographyTokens.headlineSmall
        self.titleLarge = titleLarge ?? TypographyTokens.titleLarge
        self.titleMedium = titleMedium ?? TypographyTokens.titleMedium
        self.titleSmall = titleSmall ?? TypographyTokens.titleSmall
        self.bodyLarge = bodyLarge ?? TypographyTokens.bodyLarge
        self.bodyMedium = bodyMedium ?? TypographyTokens.bodyMedium
        self.bodySmall = bodySmall ?? TypographyTokens.bodySmall
        self.labelLarge = labelLarge ?? TypographyTokens.labelLarge
        self.labelMedium = labelMedium ?? TypographyTokens.labelMedium
        self.labelSmall = labelSmall ?? TypographyTokens.labelSmall
        self.displayLargeEmphasized = displayLargeEmphasized ?? TypographyTokens.displayLargeEmphasized
        self.displayMediumEmphasized = displayMediumEmphasized ?? TypographyTokens.displayMediumEmphasized
        self.displaySmallEmphasized = displaySmallEmphasized ?? TypographyTokens.displaySmallEmphasized
        self.headlineLargeEmphasized = headlineLargeEmphasized ?? TypographyTokens.headlineLargeEmphasized
        self.headlineMediumEmphasized = headlineMediumEmphasized ?? TypographyTokens.headlineMediumEmphasized
        self.headlineSmallEmphasized = headlineSmallEmphasized ?? TypographyTokens.headlineSmallEmphasized
        self.titleLargeEmphasized = titleLargeEmphasized ?? TypographyTokens.titleLargeEmphasized
        self.titleMediumEmphasized = titleMediumEmphasized ?? TypographyTokens.titleMediumEmphasized
        self.titleSmallEmphasized = titleSmallEmphasized ?? TypographyTokens.titleSmallEmphasized
        self.bodyLargeEmphasized = bodyLargeEmphasized ?? TypographyTokens.bodyLargeEmphasized
        self.bodyMediumEmphasized = bodyMediumEmphasized ?? TypographyTokens.bodyMediumEmphasized
        self.bodySmallEmphasized = bodySmallEmphasized ?? TypographyTokens.bodySmallEmphasized
        self.labelLargeEmphasized = labelLargeEmphasized ?? TypographyTokens.labelLargeEmphasized
        self.labelMediumEmphasized = labelMediumEmphasized ?? TypographyTokens.labelMediumEmphasized
        self.labelSmallEmphasized = labelSmallEmphasized ?? TypographyTokens.labelSmallEmphasized
    }
}
let LocalMaterialTypography = staticCompositionLocalOf { MaterialTypography() }
#endif
