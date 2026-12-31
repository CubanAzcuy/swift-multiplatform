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
// Modified for SwiftMultiplatform: TypeScaleTokens' values as Swift styles, made by script.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatform

enum TypographyTokens {
    static let bodyLarge = style(16, .regular, line: 24, tracking: 0.5)
    static let bodyMedium = style(14, .regular, line: 20, tracking: 0.2)
    static let bodySmall = style(12, .regular, line: 16, tracking: 0.4)
    static let displayLarge = style(57, .regular, line: 64, tracking: -0.2)
    static let displayMedium = style(45, .regular, line: 52, tracking: 0)
    static let displaySmall = style(36, .regular, line: 44, tracking: 0)
    static let headlineLarge = style(32, .regular, line: 40, tracking: 0)
    static let headlineMedium = style(28, .regular, line: 36, tracking: 0)
    static let headlineSmall = style(24, .regular, line: 32, tracking: 0)
    static let labelLarge = style(14, .medium, line: 20, tracking: 0.1)
    static let labelMedium = style(12, .medium, line: 16, tracking: 0.5)
    static let labelSmall = style(11, .medium, line: 16, tracking: 0.5)
    static let titleLarge = style(22, .regular, line: 28, tracking: 0)
    static let titleMedium = style(16, .medium, line: 24, tracking: 0.2)
    static let titleSmall = style(14, .medium, line: 20, tracking: 0.1)

    static let bodyLargeEmphasized = style(16, .medium, line: 24, tracking: 0.15)
    static let bodyMediumEmphasized = style(14, .medium, line: 20, tracking: 0.25)
    static let bodySmallEmphasized = style(12, .medium, line: 16, tracking: 0.4)
    static let displayLargeEmphasized = style(57, .medium, line: 64, tracking: 0)
    static let displayMediumEmphasized = style(45, .medium, line: 52, tracking: 0)
    static let displaySmallEmphasized = style(36, .medium, line: 44, tracking: 0)
    static let headlineLargeEmphasized = style(32, .medium, line: 40, tracking: 0)
    static let headlineMediumEmphasized = style(28, .medium, line: 36, tracking: 0)
    static let headlineSmallEmphasized = style(24, .medium, line: 32, tracking: 0)
    static let labelLargeEmphasized = style(14, .bold, line: 20, tracking: 0.1)
    static let labelMediumEmphasized = style(12, .bold, line: 16, tracking: 0.5)
    static let labelSmallEmphasized = style(11, .bold, line: 16, tracking: 0.5)
    static let titleLargeEmphasized = style(22, .medium, line: 28, tracking: 0)
    static let titleMediumEmphasized = style(16, .bold, line: 24, tracking: 0.15)
    static let titleSmallEmphasized = style(14, .bold, line: 20, tracking: 0.1)

    private enum Weight { case regular, medium, bold }
    private static func style(_ size: CGFloat, _ weight: Weight, line: CGFloat, tracking: CGFloat) -> TextStyle {
        var s = TextStyle(fontSize: .sp(size), fontWeight: weight == .bold ? .bold : weight == .medium ? .medium : .regular, letterSpacing: .sp(tracking), lineHeight: .sp(line),
                          lineHeightStyle: LineHeightStyle(alignment: .center, trim: .none))
        // Compose names SansSerif in every token style, so it replaces an outer style's family. Apple's own design goes by no family.
        #if os(Android) || os(Linux)
        s.fontFamily = .SansSerif
        #endif
        return s
    }
}
#endif
