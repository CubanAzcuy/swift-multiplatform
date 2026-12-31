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
// Modified for SwiftMultiplatform: translated to Swift. Named MaterialTypography as in the phone's Material: Typography is the basic theme's here.
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Android TV's Material text styles.
public struct MaterialTypography: Equatable {
    public var displayLarge, displayMedium, displaySmall, headlineLarge, headlineMedium, headlineSmall, titleLarge, titleMedium, titleSmall, bodyLarge, bodyMedium, bodySmall,
        labelLarge, labelMedium, labelSmall: TextStyle
    public init(displayLarge: TextStyle? = nil, displayMedium: TextStyle? = nil, displaySmall: TextStyle? = nil, headlineLarge: TextStyle? = nil,
                headlineMedium: TextStyle? = nil, headlineSmall: TextStyle? = nil, titleLarge: TextStyle? = nil, titleMedium: TextStyle? = nil,
                titleSmall: TextStyle? = nil, bodyLarge: TextStyle? = nil, bodyMedium: TextStyle? = nil, bodySmall: TextStyle? = nil, labelLarge: TextStyle? = nil,
                labelMedium: TextStyle? = nil, labelSmall: TextStyle? = nil) {
        self.displayLarge = displayLarge ?? TypographyTokens.DisplayLarge
        self.displayMedium = displayMedium ?? TypographyTokens.DisplayMedium
        self.displaySmall = displaySmall ?? TypographyTokens.DisplaySmall
        self.headlineLarge = headlineLarge ?? TypographyTokens.HeadlineLarge
        self.headlineMedium = headlineMedium ?? TypographyTokens.HeadlineMedium
        self.headlineSmall = headlineSmall ?? TypographyTokens.HeadlineSmall
        self.titleLarge = titleLarge ?? TypographyTokens.TitleLarge
        self.titleMedium = titleMedium ?? TypographyTokens.TitleMedium
        self.titleSmall = titleSmall ?? TypographyTokens.TitleSmall
        self.bodyLarge = bodyLarge ?? TypographyTokens.BodyLarge
        self.bodyMedium = bodyMedium ?? TypographyTokens.BodyMedium
        self.bodySmall = bodySmall ?? TypographyTokens.BodySmall
        self.labelLarge = labelLarge ?? TypographyTokens.LabelLarge
        self.labelMedium = labelMedium ?? TypographyTokens.LabelMedium
        self.labelSmall = labelSmall ?? TypographyTokens.LabelSmall
    }
    /// The styles given replace these.
    public func copy(displayLarge: TextStyle? = nil, displayMedium: TextStyle? = nil, displaySmall: TextStyle? = nil, headlineLarge: TextStyle? = nil,
                     headlineMedium: TextStyle? = nil, headlineSmall: TextStyle? = nil, titleLarge: TextStyle? = nil, titleMedium: TextStyle? = nil,
                     titleSmall: TextStyle? = nil, bodyLarge: TextStyle? = nil, bodyMedium: TextStyle? = nil, bodySmall: TextStyle? = nil, labelLarge: TextStyle? = nil,
                     labelMedium: TextStyle? = nil, labelSmall: TextStyle? = nil) -> MaterialTypography {
        MaterialTypography(displayLarge: displayLarge ?? self.displayLarge, displayMedium: displayMedium ?? self.displayMedium,
                           displaySmall: displaySmall ?? self.displaySmall, headlineLarge: headlineLarge ?? self.headlineLarge,
                           headlineMedium: headlineMedium ?? self.headlineMedium, headlineSmall: headlineSmall ?? self.headlineSmall,
                           titleLarge: titleLarge ?? self.titleLarge, titleMedium: titleMedium ?? self.titleMedium, titleSmall: titleSmall ?? self.titleSmall,
                           bodyLarge: bodyLarge ?? self.bodyLarge, bodyMedium: bodyMedium ?? self.bodyMedium, bodySmall: bodySmall ?? self.bodySmall,
                           labelLarge: labelLarge ?? self.labelLarge, labelMedium: labelMedium ?? self.labelMedium, labelSmall: labelSmall ?? self.labelSmall)
    }
}
let LocalMaterialTypography = staticCompositionLocalOf { MaterialTypography() }
#endif
