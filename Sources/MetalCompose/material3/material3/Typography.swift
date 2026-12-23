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
// Modified for MetalCompose: translated to Swift. Not here yet: the emphasized styles.
// Named MaterialTypography because Typography is the iOS-style theme's here.
#if os(Android)
import MetalComposeRuntime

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
    public init(displayLarge: TextStyle? = nil, displayMedium: TextStyle? = nil, displaySmall: TextStyle? = nil, headlineLarge: TextStyle? = nil, headlineMedium: TextStyle? = nil, headlineSmall: TextStyle? = nil, titleLarge: TextStyle? = nil, titleMedium: TextStyle? = nil, titleSmall: TextStyle? = nil, bodyLarge: TextStyle? = nil, bodyMedium: TextStyle? = nil, bodySmall: TextStyle? = nil, labelLarge: TextStyle? = nil, labelMedium: TextStyle? = nil, labelSmall: TextStyle? = nil) {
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
    }
}
let LocalMaterialTypography = staticCompositionLocalOf { MaterialTypography() }
#endif
