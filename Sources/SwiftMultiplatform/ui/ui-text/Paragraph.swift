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
// Modified for SwiftMultiplatform: translated to Swift: a class backed by the same laid-out text as TextLayoutResult; the factory functions are its initializers.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What Compose's Paragraph and MultiParagraph both answer, from a laid-out text.
public protocol TextParagraphQueries: AnyObject {
    /// The text as TextLayouter laid it out.
    var layoutResult: TextLayoutResult { get }
}

extension TextParagraphQueries {
    #if os(Android) || os(Linux)
    /// The width it was laid out in, as AndroidParagraph.width; with no limit, the text's.
    public var width: CGFloat {
        let max = layoutResult.layoutInput.constraints.maxW
        return max.isFinite ? max : layoutResult.paragraphSize.width
    }
    #else
    public var width: CGFloat { layoutResult.paragraphSize.width }
    #endif
    public var height: CGFloat { layoutResult.paragraphSize.height }
    public var maxIntrinsicWidth: CGFloat { layoutResult.maxIntrinsicWidth }
    public var minIntrinsicWidth: CGFloat {
        TextLayouter.shared.minIntrinsicWidth(text: layoutResult.layoutInput.text, style: layoutResult.layoutInput.style)
    }
    public var firstBaseline: CGFloat { layoutResult.firstBaseline }
    public var lastBaseline: CGFloat { layoutResult.lastBaseline }
    public var didExceedMaxLines: Bool { layoutResult.didExceedMaxLines }
    public var lineCount: Int { layoutResult.lineCount }
    public var placeholderRects: [CGRect?] { layoutResult.placeholderRects }

    public func getPathForRange(_ start: Int, _ end: Int) -> Path { layoutResult.getPathForRange(start, end) }
    public func getCursorRect(_ offset: Int) -> CGRect { layoutResult.getCursorRect(offset) }
    public func getLineLeft(_ line: Int) -> CGFloat { layoutResult.getLineLeft(line) }
    public func getLineRight(_ line: Int) -> CGFloat { layoutResult.getLineRight(line) }
    public func getLineTop(_ line: Int) -> CGFloat { layoutResult.getLineTop(line) }
    public func getLineBaseline(_ line: Int) -> CGFloat { layoutResult.getLineBaseline(line) }
    public func getLineBottom(_ line: Int) -> CGFloat { layoutResult.getLineBottom(line) }
    public func getLineHeight(_ line: Int) -> CGFloat { layoutResult.getLineHeight(line) }
    public func getLineWidth(_ line: Int) -> CGFloat { layoutResult.getLineWidth(line) }
    public func getLineStart(_ line: Int) -> Int { layoutResult.getLineStart(line) }
    public func getLineEnd(_ line: Int, visibleEnd: Bool = false) -> Int { layoutResult.getLineEnd(line, visibleEnd: visibleEnd) }
    public func isLineEllipsized(_ line: Int) -> Bool { layoutResult.isLineEllipsized(line) }
    public func getLineForOffset(_ offset: Int) -> Int { layoutResult.getLineForOffset(offset) }
    public func getHorizontalPosition(_ offset: Int, usePrimaryDirection: Bool) -> CGFloat {
        layoutResult.getHorizontalPosition(offset, usePrimaryDirection: usePrimaryDirection)
    }
    public func getParagraphDirection(_ offset: Int) -> ResolvedTextDirection { layoutResult.getParagraphDirection(offset) }
    public func getBidiRunDirection(_ offset: Int) -> ResolvedTextDirection { layoutResult.getBidiRunDirection(offset) }
    public func getLineForVerticalPosition(_ vertical: CGFloat) -> Int { layoutResult.getLineForVerticalPosition(vertical) }
    public func getOffsetForPosition(_ position: CGPoint) -> Int { layoutResult.getOffsetForPosition(position) }
    public func getRangeForRect(_ rect: CGRect, _ granularity: TextGranularity, _ inclusionStrategy: TextInclusionStrategy) -> TextRange {
        layoutResult.getRangeForRect(rect, granularity, inclusionStrategy)
    }
    public func getBoundingBox(_ offset: Int) -> CGRect { layoutResult.getBoundingBox(offset) }
    /// The boxes of the characters in `range`, four numbers each (left, top, right, bottom), written to `array` from `arrayStart`.
    public func fillBoundingBoxes(_ range: TextRange, _ array: inout [Float], _ arrayStart: Int) {
        precondition(range.min >= 0 && range.max <= layoutResult.layoutInput.text.length, "range is out of the text")
        precondition(arrayStart >= 0 && array.count - arrayStart >= range.length * 4, "array is too short for the range")
        var i = arrayStart
        for offset in range.min..<range.max {
            let r = getBoundingBox(offset)
            array[i] = Float(r.minX); array[i + 1] = Float(r.minY); array[i + 2] = Float(r.maxX); array[i + 3] = Float(r.maxY)
            i += 4
        }
    }
    public func getWordBoundary(_ offset: Int) -> TextRange { layoutResult.getWordBoundary(offset) }

    public func paint(_ canvas: GraphicsCanvas, color: Color = .unspecified, shadow: Shadow? = nil,
                      textDecoration: TextDecoration? = nil, drawStyle: DrawStyle? = nil, blendMode: BlendMode = .srcOver) {
        canvas.scope.drawText(layoutResult, color: color.isSpecified ? color : nil, shadow: shadow, textDecoration: textDecoration,
                              drawStyle: drawStyle, blendMode: blendMode)
    }
    public func paint(_ canvas: GraphicsCanvas, brush: Brush, alpha: CGFloat? = nil, shadow: Shadow? = nil,
                      textDecoration: TextDecoration? = nil, drawStyle: DrawStyle? = nil, blendMode: BlendMode = .srcOver) {
        canvas.scope.drawText(layoutResult, brush: brush, alpha: alpha, shadow: shadow, textDecoration: textDecoration,
                              drawStyle: drawStyle, blendMode: blendMode)
    }
}

/// Compose's Paragraph: one laid-out piece of text.
public final class Paragraph: TextParagraphQueries {
    public let layoutResult: TextLayoutResult

    /// Compose's `Paragraph(paragraphIntrinsics, constraints, maxLines, overflow)`: as wide as `constraints.maxW`.
    public init(paragraphIntrinsics: ParagraphIntrinsics, constraints: Constraints, maxLines: Int = .max,
                overflow: TextOverflow = .clip) {
        layoutResult = paragraphLayout(paragraphIntrinsics.text, paragraphIntrinsics.style, constraints, maxLines, overflow,
                                       paragraphIntrinsics.softWrap)
    }
    /// Compose's `Paragraph(text, style, constraints, density, fontFamilyResolver, spanStyles, placeholders, maxLines, overflow)`.
    public convenience init(text: String, style: TextStyle, constraints: Constraints,
                            spanStyles: [AnnotatedString.Range<SpanStyle>] = [],
                            placeholders: [AnnotatedString.Range<Placeholder>] = [], maxLines: Int = .max,
                            overflow: TextOverflow = .clip, fontFamilyResolver: (any FontFamily.Resolver)? = nil) {
        self.init(paragraphIntrinsics: ParagraphIntrinsics(text: text, style: style, spanStyles: spanStyles, placeholders: placeholders,
                                                          fontFamilyResolver: fontFamilyResolver),
                  constraints: constraints, maxLines: maxLines, overflow: overflow)
    }
}

/// A paragraph takes the whole width it is given, and as much height as its lines need.
func paragraphLayout(_ text: AnnotatedString, _ style: TextStyle, _ constraints: Constraints, _ maxLines: Int,
                     _ overflow: TextOverflow, _ softWrap: Bool) -> TextLayoutResult {
    precondition(constraints.minH == 0 && constraints.minW == 0, "Setting Constraints.minWidth and Constraints.minHeight is not supported")
    precondition(maxLines >= 1, "maxLines should be greater than 0")
    var c = constraints
    if c.maxW.isFinite { c.minW = c.maxW }
    return TextLayouter.shared.layout(TextLayoutInput(text: text, style: style, maxLines: maxLines, softWrap: softWrap,
                                                      overflow: overflow, constraints: c))
}
#endif
