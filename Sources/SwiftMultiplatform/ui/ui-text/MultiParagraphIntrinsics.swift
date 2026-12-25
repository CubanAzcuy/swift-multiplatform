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
// Modified for SwiftMultiplatform: translated to Swift: the paragraphs are not kept separately.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's MultiParagraphIntrinsics: an AnnotatedString with its paragraph styles, and how wide it would like to be.
public final class MultiParagraphIntrinsics {
    public let annotatedString: AnnotatedString
    let style: TextStyle
    let softWrap: Bool
    public let placeholders: [AnnotatedString.Range<Placeholder>]

    public init(annotatedString: AnnotatedString, style: TextStyle, placeholders: [AnnotatedString.Range<Placeholder>] = [],
                softWrap: Bool = true, fontFamilyResolver: (any FontFamily.Resolver)? = nil) {
        var t = annotatedString
        if !placeholders.isEmpty { t.placeholders = placeholders }
        self.annotatedString = t; self.style = style; self.softWrap = softWrap; self.placeholders = t.placeholders
        generation = FontLoads.generation.untrackedValue
        if FontLoads.used { FontLoads.resolve(t, style, with: fontFamilyResolver ?? FontFamilyResolverImpl.shared) }
    }

    public lazy var minIntrinsicWidth: CGFloat = TextLayouter.shared.minIntrinsicWidth(text: annotatedString, style: style)
    public lazy var maxIntrinsicWidth: CGFloat = TextLayouter.shared.layout(
        TextLayoutInput(text: annotatedString, style: style, constraints: Constraints())).maxIntrinsicWidth
    /// Whether an Async font of this text has arrived since it was measured.
    public var hasStaleResolvedFonts: Bool {
        FontLoads.used && (style.fontFamily?.needsResolver == true || annotatedString.spanStyles.contains { $0.item.fontFamily?.needsResolver == true })
            && FontLoads.generation.value != generation
    }
    private let generation: Int
}
#endif
