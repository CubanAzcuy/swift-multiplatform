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
// Modified for MetalCompose: TypeScaleTokens' values as Swift styles, made by script. Not here yet: the emphasized ones.
#if os(Android)
import ComposeFoundation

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

    private enum Weight { case regular, medium }
    private static func style(_ size: CGFloat, _ weight: Weight, line: CGFloat, tracking: CGFloat) -> TextStyle {
        TextStyle(fontSize: .sp(size), fontWeight: weight == .medium ? .medium : .regular, letterSpacing: .sp(tracking), lineHeight: .sp(line),
                  lineHeightStyle: LineHeightStyle(alignment: .center, trim: .none))
    }
}
#endif
