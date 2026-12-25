/*
 * Copyright 2019 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift: a class; the factory function is its initializer.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's ParagraphIntrinsics: a text and its style, and how wide it would like to be.
public final class ParagraphIntrinsics {
    let text: AnnotatedString
    let style: TextStyle
    let softWrap: Bool

    public init(text: String, style: TextStyle, spanStyles: [AnnotatedString.Range<SpanStyle>] = [],
                placeholders: [AnnotatedString.Range<Placeholder>] = [], softWrap: Bool = true) {
        var t = AnnotatedString(text, spanStyles: spanStyles)
        t.placeholders = placeholders
        self.text = t; self.style = style; self.softWrap = softWrap
    }

    public lazy var minIntrinsicWidth: CGFloat = TextLayouter.shared.minIntrinsicWidth(text: text, style: style)
    public lazy var maxIntrinsicWidth: CGFloat = TextLayouter.shared.layout(
        TextLayoutInput(text: text, style: style, constraints: Constraints())).maxIntrinsicWidth
    /// Fonts load while the text is measured, so none of them goes stale.
    public var hasStaleResolvedFonts: Bool { false }
}
#endif
