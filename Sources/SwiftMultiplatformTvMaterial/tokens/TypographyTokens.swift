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
// Modified for SwiftMultiplatform: translated to Swift. TypeScaleTokens and TypefaceTokens are written into the styles.
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

@usableFromInline enum TypographyTokens {
    @usableFromInline static let DisplayLarge = style(57, .normal, line: 64, tracking: -0.2)
    @usableFromInline static let DisplayMedium = style(45, .normal, line: 52, tracking: 0)
    @usableFromInline static let DisplaySmall = style(36, .normal, line: 44, tracking: 0)
    @usableFromInline static let HeadlineLarge = style(32, .normal, line: 40, tracking: 0)
    @usableFromInline static let HeadlineMedium = style(28, .normal, line: 36, tracking: 0)
    @usableFromInline static let HeadlineSmall = style(24, .normal, line: 32, tracking: 0)
    @usableFromInline static let TitleLarge = style(22, .normal, line: 28, tracking: 0)
    @usableFromInline static let TitleMedium = style(16, .medium, line: 24, tracking: 0.2)
    @usableFromInline static let TitleSmall = style(14, .medium, line: 20, tracking: 0.1)
    @usableFromInline static let BodyLarge = style(16, .normal, line: 24, tracking: 0.5)
    @usableFromInline static let BodyMedium = style(14, .normal, line: 20, tracking: 0.2)
    @usableFromInline static let BodySmall = style(12, .normal, line: 16, tracking: 0.2)
    @usableFromInline static let LabelLarge = style(14, .medium, line: 20, tracking: 0.1)
    @usableFromInline static let LabelMedium = style(12, .medium, line: 16, tracking: 0.5)
    @usableFromInline static let LabelSmall = style(11, .medium, line: 16, tracking: 0.5)
    private static func style(_ size: CGFloat, _ weight: FontWeight, line: CGFloat, tracking: CGFloat) -> TextStyle {
        TextStyle.Default.copy(fontWeight: weight, fontSize: .sp(size), fontFamily: .SansSerif, letterSpacing: .sp(tracking), lineHeight: .sp(line))
    }
}
#endif
