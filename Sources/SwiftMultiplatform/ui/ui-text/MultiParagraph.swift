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
// Modified for SwiftMultiplatform: translated to Swift: backed by the same laid-out text as TextLayoutResult.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's MultiParagraph: an AnnotatedString laid out, one paragraph under the other.
public final class MultiParagraph: TextParagraphQueries {
    public let layoutResult: TextLayoutResult
    public let intrinsics: MultiParagraphIntrinsics
    public let maxLines: Int

    public init(intrinsics: MultiParagraphIntrinsics, constraints: Constraints, maxLines: Int = .max, overflow: TextOverflow = .clip) {
        self.intrinsics = intrinsics; self.maxLines = maxLines
        layoutResult = paragraphLayout(intrinsics.annotatedString, intrinsics.style, constraints, maxLines, overflow, intrinsics.softWrap)
    }
    public convenience init(annotatedString: AnnotatedString, style: TextStyle, constraints: Constraints,
                            placeholders: [AnnotatedString.Range<Placeholder>] = [], maxLines: Int = .max,
                            overflow: TextOverflow = .clip) {
        self.init(intrinsics: MultiParagraphIntrinsics(annotatedString: annotatedString, style: style, placeholders: placeholders),
                  constraints: constraints, maxLines: maxLines, overflow: overflow)
    }
    /// `TextLayoutResult.multiParagraph`.
    init(of result: TextLayoutResult) {
        let input = result.layoutInput
        layoutResult = result; maxLines = input.maxLines
        intrinsics = MultiParagraphIntrinsics(annotatedString: input.text, style: input.style, softWrap: input.softWrap)
    }

    public var annotatedString: AnnotatedString { layoutResult.layoutInput.text }
}
#endif
