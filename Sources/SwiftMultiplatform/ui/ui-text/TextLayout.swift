/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// androidx.compose.ui.text: TextLayoutInput / TextLayoutResult / TextMeasurer. The same on every platform. Shaping, line breaking
// and every question about where a character is are the platform's: TextLayout.apple.swift (CoreText), and for Android
// StaticLayout through JNI. A platform file has LayoutLine, RenderedText, TextLayouter and an extension of TextLayoutResult.

/// Compose's TextRange (UTF-16 offsets).
public struct TextRange: Hashable, CustomStringConvertible {
    public var start: Int
    public var end: Int
    public init(_ start: Int, _ end: Int) {
        self.start = start; self.end = end
        #if os(Android) || os(Linux)
        precondition(start >= 0 && end >= 0, "start and end cannot be negative. [start: \(start), end: \(end)]")
        #else
        assert(start >= 0 && end >= 0, "start and end cannot be negative. [start: \(start), end: \(end)]")
        #endif
    }
    public init(_ index: Int) { self.init(index, index) }
    public var min: Int { Swift.min(start, end) }
    public var max: Int { Swift.max(start, end) }
    public var length: Int { max - min }
    public var collapsed: Bool { start == end }
    public var reversed: Bool { start > end }
    public static let Zero = TextRange(0)
    public func contains(_ offset: Int) -> Bool { offset >= min && offset < max }
    public func intersects(_ other: TextRange) -> Bool { min < other.max && other.min < max }
    public func contains(_ other: TextRange) -> Bool { min <= other.min && other.max <= max }
    public func coerceIn(_ minimumValue: Int, _ maximumValue: Int) -> TextRange {
        TextRange(Swift.min(Swift.max(start, minimumValue), maximumValue), Swift.min(Swift.max(end, minimumValue), maximumValue))
    }
    public var description: String { "TextRange(\(start), \(end))" }
}

public extension String {
    /// The text in `range` (UTF-16 offsets).
    func substring(_ range: TextRange) -> String {
        let u = utf16, a = u.index(u.startIndex, offsetBy: range.min)
        return String(decoding: u[a..<u.index(a, offsetBy: range.length)], as: UTF16.self)
    }
}

/// Compose's ResolvedTextDirection.
public enum ResolvedTextDirection: Hashable { case ltr, rtl
    public static let Ltr = ResolvedTextDirection.ltr, Rtl = ResolvedTextDirection.rtl
}

/// Everything a layout depends on (Compose's TextLayoutInput); also the layout cache key.
public struct TextLayoutInput: Hashable {
    public var text: AnnotatedString
    public var style: TextStyle
    public var maxLines: Int
    public var minLines: Int
    public var softWrap: Bool
    public var overflow: TextOverflow
    public var constraints: Constraints
    public var layoutDirection: LayoutDirection
#if os(Android) || os(Linux)
    /// The font scale of the density in composition, when it isn't the window's (0).
    var fontScale: Float = 0
#endif

    public init(text: AnnotatedString, style: TextStyle, maxLines: Int = .max, minLines: Int = 1, softWrap: Bool = true,
                overflow: TextOverflow = .clip, constraints: Constraints, layoutDirection: LayoutDirection = .ltr) {
        self.text = text; self.style = style; self.maxLines = max(1, maxLines); self.minLines = max(1, minLines)
        self.softWrap = softWrap; self.overflow = overflow; self.constraints = constraints
        self.layoutDirection = layoutDirection
    }

    public static func == (a: TextLayoutInput, b: TextLayoutInput) -> Bool {
#if os(Android) || os(Linux)
        if a.fontScale != b.fontScale { return false }
#endif
        return a.text == b.text && a.style.layoutEquals(b.style) && a.maxLines == b.maxLines && a.minLines == b.minLines
            && a.softWrap == b.softWrap && a.overflow == b.overflow && a.constraints == b.constraints
            && a.layoutDirection == b.layoutDirection
    }
    public func hash(into h: inout Hasher) {
        h.combine(text); h.combine(style.size); h.combine(style.role); h.combine(maxLines)
        h.combine(constraints.maxW.isFinite ? Int(constraints.maxW * 4) : -1)
    }
}

extension TextStyle {
    /// Equality of the fields that affect layout (colour, background, shadow and decoration only redraw).
    func layoutEquals(_ o: TextStyle) -> Bool {
        size == o.size && role == o.role && fontFamily == o.fontFamily && fontFeatureSettings == o.fontFeatureSettings
            && localeList == o.localeList && lineGap == o.lineGap
            && letterSpacing == o.letterSpacing && baselineShift == o.baselineShift && paragraph == o.paragraph
            && background == o.background && textDecoration == o.textDecoration && shadow == o.shadow      // kept in the layout's spans
            && textGeometricTransform == o.textGeometricTransform && fontSynthesis == o.fontSynthesis
    }
    /// Equality of what a whole style only changes in the drawing.
    func drawEquals(_ o: TextStyle) -> Bool { color == o.color && brush == o.brush && alpha == o.alpha && drawStyle == o.drawStyle }
}

/// Per-span draw attributes (resolved once per layout; colours resolve at draw time).
struct ResolvedSpan: Hashable {
    var color: Color?
    var background: Color?
    var decoration: TextDecoration
    var shadow: Shadow?
    var baselineShift: CGFloat      // points, positive = up
    /// A span's own brush and draw style; the whole style's are applied when drawing, as its colour is.
    var brush: Brush? = nil
    var alpha: CGFloat? = nil
    var drawStyle: DrawStyle? = nil
}

/// Compose's equality: the same input laid out to the same size, with the same baselines and placeholders.
extension TextLayoutResult: Hashable {
    public static func == (a: TextLayoutResult, b: TextLayoutResult) -> Bool {
        a === b || a.layoutInput == b.layoutInput && a.layoutInput.style == b.layoutInput.style && a.size == b.size
            && a.firstBaseline == b.firstBaseline && a.lastBaseline == b.lastBaseline && a.placeholderRects == b.placeholderRects
    }
    public func hash(into h: inout Hasher) {
        h.combine(layoutInput); h.combine(size.width); h.combine(size.height); h.combine(firstBaseline); h.combine(lastBaseline)
    }
}

/// Compose's TextLayoutResult. Offsets are UTF-16 (as Kotlin Strings / NSString).
public final class TextLayoutResult {
    public let layoutInput: TextLayoutInput
    /// Size after applying the constraints (Compose's `size`).
    public let size: CGSize
    /// Unconstrained paragraph size (Compose's `multiParagraph.width/height`).
    public let paragraphSize: CGSize
    let lines: [LayoutLine]
    let spans: [ResolvedSpan]
    public let didOverflowWidth: Bool
    public let didOverflowHeight: Bool
    #if os(Android) || os(Linux)
    /// The width of the text on lines as long as they like.
    public var maxIntrinsicWidth: CGFloat {
        guard measuresIntrinsicWidth else { return knownIntrinsicWidth }
        var i = layoutInput
        i.constraints = Constraints(); i.maxLines = .max; i.minLines = 1; i.overflow = .clip
        return TextLayouter.shared.layout(i).paragraphSize.width
    }
    var measuresIntrinsicWidth = false
    #else
    public var maxIntrinsicWidth: CGFloat { knownIntrinsicWidth }
    #endif
    let knownIntrinsicWidth: CGFloat
    /// Whether the last visible line ended because of maxLines/height (Compose: `isLineEllipsized` / overflow).
    public let didExceedMaxLines: Bool

    init(input: TextLayoutInput, size: CGSize, paragraphSize: CGSize, lines: [LayoutLine], spans: [ResolvedSpan],
         maxIntrinsicWidth: CGFloat, didExceedMaxLines: Bool) {
        layoutInput = input; self.size = size; self.paragraphSize = paragraphSize; self.lines = lines; self.spans = spans
        knownIntrinsicWidth = maxIntrinsicWidth; self.didExceedMaxLines = didExceedMaxLines
        didOverflowWidth = paragraphSize.width > size.width + 0.01
        didOverflowHeight = paragraphSize.height > size.height + 0.01 || didExceedMaxLines
    }

    /// Compose's `copy`: this layout with other input and size. The paragraph itself is the same.
    public func copy(layoutInput: TextLayoutInput? = nil, size: CGSize? = nil) -> TextLayoutResult {
        let r = TextLayoutResult(input: layoutInput ?? self.layoutInput, size: size ?? self.size, paragraphSize: paragraphSize,
                                 lines: lines, spans: spans, maxIntrinsicWidth: knownIntrinsicWidth, didExceedMaxLines: didExceedMaxLines)
        #if os(Android) || os(Linux)
        r.measuresIntrinsicWidth = measuresIntrinsicWidth
        #endif
        r.rendered = rendered
        return r
    }

    // Render cache (glyph quads per scale and atlas generation).
    var rendered: RenderedText?

    /// Compose's `multiParagraph`.
    public var multiParagraph: MultiParagraph { MultiParagraph(of: self) }
    public var hasVisualOverflow: Bool { didOverflowWidth || didOverflowHeight }

    /// Compose's `placeholderRects`: where each inline-content placeholder landed (nil when cut off by
    /// maxLines/ellipsis), in text coordinates, in `text.placeholders` order.
    public lazy var placeholderRects: [CGRect?] = layoutInput.text.placeholders.map { ph in
        guard !lines.isEmpty, ph.start < length else { return nil }
        let li = getLineForOffset(ph.start)
        let line = lines[li]
        if ph.start >= line.visibleEnd && li == lines.count - 1 && (line.isEllipsized || didExceedMaxLines) { return nil }
        return placeholderRect(ph.item, at: ph.start, line)
    }
    public var lineCount: Int { lines.count }
    public var firstBaseline: CGFloat { lines.first?.baseline ?? 0 }
    public var lastBaseline: CGFloat { lines.last?.baseline ?? 0 }
    public var multiParagraphWidth: CGFloat { paragraphSize.width }

    var length: Int { layoutInput.text.length }

    public func getLineStart(_ line: Int) -> Int { lines[line].start }
    public func getLineTop(_ line: Int) -> CGFloat { lines[line].top }
    public func getLineBottom(_ line: Int) -> CGFloat { lines[line].bottom }
    public func getLineBaseline(_ line: Int) -> CGFloat { lines[line].baseline }
    public func getLineLeft(_ line: Int) -> CGFloat { lines[line].x }
    public func getLineRight(_ line: Int) -> CGFloat { lines[line].x + lines[line].width }
    public func getLineWidth(_ line: Int) -> CGFloat { lines[line].width }
    public func getLineHeight(_ line: Int) -> CGFloat { lines[line].bottom - lines[line].top }
    public func isLineEllipsized(_ line: Int) -> Bool { lines[line].isEllipsized }

    public func getLineForOffset(_ offset: Int) -> Int {
        guard !lines.isEmpty else { return 0 }
        var lo = 0, hi = lines.count - 1
        while lo < hi {
            let mid = (lo + hi + 1) / 2
            if lines[mid].start <= offset { lo = mid } else { hi = mid - 1 }
        }
        return lo
    }

    public func getLineForVerticalPosition(_ y: CGFloat) -> Int {
        guard !lines.isEmpty else { return 0 }
        if y < lines[0].top { return 0 }
        for (i, l) in lines.enumerated() where y < l.bottom { return i }
        return lines.count - 1
    }

    public func getParagraphDirection(_ offset: Int) -> ResolvedTextDirection {
        lines.isEmpty ? .ltr : (lines[getLineForOffset(offset)].rtl ? .rtl : .ltr)
    }

    public func getCursorRect(_ offset: Int) -> CGRect {
        guard !lines.isEmpty else { return CGRect(x: 0, y: 0, width: 0, height: size.height) }
        let l = lines[getLineForOffset(Swift.min(offset, length))]
        let x = getHorizontalPosition(offset)
        return CGRect(x: x, y: l.top, width: 0, height: l.bottom - l.top)
    }

    public func getPathForRange(_ start: Int, _ end: Int) -> Path {
        let p = Path()
        for r in getSelectionRects(start, end) { p.addRect(r) }
        return p
    }

    /// Link at a point, if any (used by Text for LinkAnnotation clicks).
    public func linkAt(_ p: CGPoint) -> AnnotatedString.Range<LinkAnnotation>? {
        let text = layoutInput.text
        guard !text.linkAnnotations.isEmpty, !lines.isEmpty else { return nil }
        let li = getLineForVerticalPosition(p.y)
        let l = lines[li]
        guard p.y >= l.top - 4, p.y <= l.bottom + 4, p.x >= l.x - 4, p.x <= l.x + l.width + 4 else { return nil }
        let o = getOffsetForPosition(p)
        let box = getBoundingBox(Swift.min(o, Swift.max(l.start, l.visibleEnd - 1)))
        let off = p.x < box.midX || o >= l.visibleEnd ? Swift.max(l.start, o - (p.x < box.minX ? 1 : 0)) : o
        return text.linkAnnotations.last { $0.start <= off && off < $0.end }
            ?? text.linkAnnotations.last { $0.start <= o && o < $0.end }
    }
}

/// Compose's TextMeasurer (`rememberTextMeasurer()`), backed by the shared layout cache.
public final class TextMeasurer {
    public let defaultLayoutDirection: LayoutDirection
    /// The density whose font scale text is measured with; nil for the window's.
    public let defaultDensity: Density?
    public let defaultFontFamilyResolver: any FontFamily.Resolver
    public init(layoutDirection: LayoutDirection = .ltr, density: Density? = nil, fontFamilyResolver: (any FontFamily.Resolver)? = nil) {
        defaultLayoutDirection = layoutDirection; defaultDensity = density
        defaultFontFamilyResolver = fontFamilyResolver ?? FontFamilyResolverImpl.shared
    }

    public func measure(_ text: AnnotatedString, style: TextStyle = .Default, overflow: TextOverflow = .clip,
                        softWrap: Bool = true, maxLines: Int = .max, minLines: Int = 1,
                        constraints: Constraints = Constraints(minW: 0, maxW: .infinity, minH: 0, maxH: .infinity),
                        layoutDirection: LayoutDirection? = nil,
                        placeholders: [AnnotatedString.Range<Placeholder>] = [], density: Density? = nil,
                        fontFamilyResolver: (any FontFamily.Resolver)? = nil, skipCache: Bool = false, defaultLocaleList: LocaleList? = nil) -> TextLayoutResult {
#if os(Android) || os(Linux)
        precondition(maxLines >= 1, "maxLines should be greater than 0")     // AndroidParagraph's
#endif
        // `skipCache` changes nothing: the one cache is the layouter's, keyed by all that a layout depends on.
        var style = style
        if style.localeList == nil { style.localeList = defaultLocaleList }
        var text = text
        if !placeholders.isEmpty { text.placeholders = placeholders }
        if FontLoads.used { FontLoads.resolve(text, style, with: fontFamilyResolver ?? defaultFontFamilyResolver) }
        var input = TextLayoutInput(text: text, style: style, maxLines: maxLines, minLines: minLines, softWrap: softWrap, overflow: overflow,
                                    constraints: constraints, layoutDirection: layoutDirection ?? defaultLayoutDirection)
        #if os(Android) || os(Linux)
        if let used = density ?? defaultDensity { input.fontScale = TextLayouter.shared.override(used) }
        #else
        if let scale = (density ?? defaultDensity)?.fontScale, scale != 1 {
            input.text = input.text.atTextSize(scale, size: input.style.size); input.style = input.style.atTextSize(scale)
        }
        #endif
        return TextLayouter.shared.layout(input)
    }
    public func measure(_ text: String, style: TextStyle = .Default, overflow: TextOverflow = .clip, softWrap: Bool = true,
                        maxLines: Int = .max, minLines: Int = 1,
                        constraints: Constraints = Constraints(minW: 0, maxW: .infinity, minH: 0, maxH: .infinity),
                        layoutDirection: LayoutDirection? = nil, density: Density? = nil,
                        skipCache: Bool = false, defaultLocaleList: LocaleList? = nil) -> TextLayoutResult {
        measure(AnnotatedString(text), style: style, overflow: overflow, softWrap: softWrap, maxLines: maxLines,
                minLines: minLines, constraints: constraints, layoutDirection: layoutDirection, density: density,
                skipCache: skipCache, defaultLocaleList: defaultLocaleList)
    }
}

public func rememberTextMeasurer(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> TextMeasurer {
    let dir = LocalLayoutDirection.current, density = LocalDensity.current
    let resolver = LocalFontFamilyResolver.current
    return remember(dir, density.fontScale, ObjectIdentifier(resolver), file: file, line: line, column: column) {
        TextMeasurer(layoutDirection: dir, density: density, fontFamilyResolver: resolver)
    }
}

extension TextLayouter {
    /// The largest size that fits (TextAutoSize.StepBased), or the size a CustomTextAutoSize asks for.
    public func layout(_ input: TextLayoutInput, autoSize: TextAutoSize) -> TextLayoutResult {
        let minS: CGFloat, maxS: CGFloat, step: CGFloat
        switch autoSize {
        case .custom(let custom):
            guard let custom = custom.base as? any CustomTextAutoSize else { return layout(input) }
            var inp = input
            inp.style.size = custom.getFontSize(AutoSizeScope(layouter: self, input: input), constraints: input.constraints, text: input.text)
            return layout(inp)
        case let .stepBased(a, b, c): (minS, maxS, step) = (min(a, b), b, c)
        }
        guard maxS > minS else {
            var inp = input
            inp.style.size = maxS
            return layout(inp)
        }
        let steps = Int(((maxS - minS) / step).rounded(.down))
        func at(_ i: Int) -> TextLayoutResult {
            var inp = input
            inp.style.size = minS + CGFloat(i) * step
            return layout(inp)
        }
        func fits(_ r: TextLayoutResult) -> Bool {
            !r.didExceedMaxLines && r.paragraphSize.height <= input.constraints.maxH + 0.5
                && r.paragraphSize.width <= input.constraints.maxW + 0.5 && !(r.lines.contains { $0.width > input.constraints.maxW + 0.5 })
        }
        var lo = 0, hi = steps, best = 0
        while lo <= hi {
            let mid = (lo + hi) / 2
            if fits(at(mid)) { best = mid; lo = mid + 1 } else { hi = mid - 1 }
        }
        return at(best)
    }
}

public extension TextAutoSize {
    /// Compose's `StepBased` with TextUnits: an em is that many times the style's own font size.
    static func StepBased(minFontSize: TextUnit, maxFontSize: TextUnit = .sp(112), stepSize: TextUnit = .sp(0.25)) -> TextAutoSize {
        precondition(minFontSize.isSpecified && maxFontSize.isSpecified && stepSize.isSpecified, "AutoSize.StepBased: TextUnit.Unspecified is not a valid value")
        return .Custom(UnitStepBased(min: minFontSize, max: maxFontSize, step: stepSize))
    }
}

#if canImport(UIKit)
extension TextAutoSize {
    /// The sizes given in sp, multiplied by the text size setting. Sizes given as plain numbers are points.
    func atTextSize(_ scale: CGFloat) -> TextAutoSize {
        guard scale != 1, case .custom(let custom) = self, let u = custom.base as? UnitStepBased else { return self }
        return .Custom(UnitStepBased(min: u.min.scaledSp(scale), max: u.max.scaledSp(scale), step: u.step.scaledSp(scale)))
    }
}
#endif

private struct UnitStepBased: CustomTextAutoSize {
    let min: TextUnit, max: TextUnit, step: TextUnit
    func getFontSize(_ scope: any TextAutoSizeLayoutScope, constraints: Constraints, text: AnnotatedString) -> CGFloat {
        guard let scope = scope as? AutoSizeScope else { return max.value }
        var input = scope.input
        input.constraints = constraints; input.text = text
        let size = input.style.size
        let autoSize = TextAutoSize.StepBased(minFontSize: min.toPoints(fontSize: size) ?? 0, maxFontSize: max.toPoints(fontSize: size) ?? 0,
                                              stepSize: step.toPoints(fontSize: size) ?? 0.25)
        return scope.layouter.layout(input, autoSize: autoSize).layoutInput.style.size
    }
}

private struct AutoSizeScope: TextAutoSizeLayoutScope {
    let layouter: TextLayouter, input: TextLayoutInput
    func performLayout(_ constraints: Constraints, _ text: AnnotatedString, fontSize: CGFloat) -> TextLayoutResult {
        var i = input
        i.constraints = constraints; i.text = text; i.style.size = fontSize
        return layouter.layout(i)
    }
}
#endif
