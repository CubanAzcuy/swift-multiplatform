/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
import Shim
import Shim
#if true

// androidx.compose.ui.text: TextLayoutInput / TextLayoutResult / TextMeasurer, MultiParagraph layout.
// CoreText does shaping, bidi and line breaking (CTTypesetter); this file does Compose's paragraph
// model on top: paragraph styles, alignment (incl. justify), indent, line height + LineHeightStyle,
// maxLines/minLines, Clip/Ellipsis/Visible overflow and Compose's layout-width rule.

/// Compose's TextRange (UTF-16 offsets).
public struct TextRange: Hashable, CustomStringConvertible {
    public var start: Int
    public var end: Int
    public init(_ start: Int, _ end: Int) { self.start = start; self.end = end }
    public init(_ index: Int) { start = index; end = index }
    public var min: Int { Swift.min(start, end) }
    public var max: Int { Swift.max(start, end) }
    public var length: Int { max - min }
    public var collapsed: Bool { start == end }
    public var reversed: Bool { start > end }
    public static let Zero = TextRange(0)
    public func contains(_ offset: Int) -> Bool { offset >= min && offset < max }
    public var description: String { "TextRange(\(start), \(end))" }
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

    public init(text: AnnotatedString, style: TextStyle, maxLines: Int = .max, minLines: Int = 1, softWrap: Bool = true,
                overflow: TextOverflow = .clip, constraints: Constraints, layoutDirection: LayoutDirection = .ltr) {
        self.text = text; self.style = style; self.maxLines = max(1, maxLines); self.minLines = max(1, minLines)
        self.softWrap = softWrap; self.overflow = overflow; self.constraints = constraints
        self.layoutDirection = layoutDirection
    }

    public static func == (a: TextLayoutInput, b: TextLayoutInput) -> Bool {
        a.text == b.text && a.text.text.sameCharacters(b.text.text) && a.style.layoutEquals(b.style) && a.maxLines == b.maxLines && a.minLines == b.minLines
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
            && localeList == o.localeList
            && letterSpacing == o.letterSpacing && baselineShift == o.baselineShift && paragraph == o.paragraph
    }
}

/// Per-span draw attributes (resolved once per layout; colours resolve at draw time).
struct ResolvedSpan: Hashable {
    var color: Color?
    var background: Color?
    var decoration: TextDecoration
    var shadow: Shadow?
    var baselineShift: CGFloat      // points, positive = up
}

/// One laid-out line.
struct LayoutLine {
    let start: Int            // UTF-16 offset (absolute)
    let end: Int              // exclusive, includes trailing whitespace / newline
    let visibleEnd: Int
    let base: Int             // offset of the CTLine's string index 0 (paragraph start)
    let x: CGFloat            // left edge of the line content
    let width: CGFloat        // content width without trailing whitespace
    let top: CGFloat
    let baseline: CGFloat
    let bottom: CGFloat
    let isEllipsized: Bool
    let rtl: Bool
    let paragraph: Int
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
    public let maxIntrinsicWidth: CGFloat
    /// Whether the last visible line ended because of maxLines/height (Compose: `isLineEllipsized` / overflow).
    public let didExceedMaxLines: Bool

    init(input: TextLayoutInput, size: CGSize, paragraphSize: CGSize, lines: [LayoutLine], spans: [ResolvedSpan],
         maxIntrinsicWidth: CGFloat, didExceedMaxLines: Bool) {
        layoutInput = input; self.size = size; self.paragraphSize = paragraphSize; self.lines = lines; self.spans = spans
        self.maxIntrinsicWidth = maxIntrinsicWidth; self.didExceedMaxLines = didExceedMaxLines
        didOverflowWidth = paragraphSize.width > size.width + 0.01
        didOverflowHeight = paragraphSize.height > size.height + 0.01 || didExceedMaxLines
    }

    // Render cache (glyph quads per scale and atlas generation).
    var handle: TextHandle?

    public var hasVisualOverflow: Bool { didOverflowWidth || didOverflowHeight }

    /// Compose's `placeholderRects`: where each inline-content placeholder landed (nil when cut off by
    /// maxLines/ellipsis), in text coordinates, in `text.placeholders` order.
    public lazy var placeholderRects: [CGRect?] = layoutInput.text.placeholders.map { ph in
        guard !lines.isEmpty, ph.start < length else { return nil }
        let li = getLineForOffset(ph.start)
        let line = lines[li]
        if ph.start >= line.visibleEnd && li == lines.count - 1 && (line.isEllipsized || didExceedMaxLines) { return nil }
        return nil
    }
    public var lineCount: Int { lines.count }
    public var firstBaseline: CGFloat { lines.first?.baseline ?? 0 }
    public var lastBaseline: CGFloat { lines.last?.baseline ?? 0 }
    public var multiParagraphWidth: CGFloat { paragraphSize.width }

    private var length: Int { layoutInput.text.length }

    public func getLineStart(_ line: Int) -> Int { lines[line].start }
    public func getLineEnd(_ line: Int, visibleEnd: Bool = false) -> Int {
        var end = lines[line].end
        guard visibleEnd else { return end }
        // LayoutHelper.isLineEndSpace: spaces and the newline at the end of a line don't show.
        let u = layoutInput.text.text.utf16
        var i = u.index(u.startIndex, offsetBy: Swift.min(end, u.count))
        while end > lines[line].start, i > u.startIndex {
            i = u.index(before: i)
            let c = u[i]
            guard c == 32 || c == 10 || c == 0x1680 || (0x2000...0x200A).contains(c) && c != 0x2007 || c == 0x205F || c == 0x3000 else { break }
            end -= 1
        }
        return end
    }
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

    public func getBidiRunDirection(_ offset: Int) -> ResolvedTextDirection {
        guard !lines.isEmpty, let id = handle?.id else { return .ltr }
        return queryText(id, .rtl, Int32(Swift.min(Swift.max(0, offset), length)), 0) != 0 ? .rtl : .ltr
    }
    /// x of a selection handle: on the side of the character that is selected (`before`: the one in front of `offset`).
    func getHandleHorizontal(_ offset: Int, before: Bool) -> CGFloat {
        guard let id = handle?.id else { return 0 }
        return CGFloat(queryText(id, .handle, Int32(Swift.min(Swift.max(0, offset), length)), before ? 1 : 0)) / textScale
    }

    /// x of the caret before `offset` (Compose's `getHorizontalPosition`).
    public func getHorizontalPosition(_ offset: Int, usePrimaryDirection: Bool = true) -> CGFloat {
        guard let id = handle?.id else { return 0 }
        return CGFloat(queryText(id, .horizontal, Int32(Swift.min(Swift.max(0, offset), length)), 0)) / textScale
    }

    /// Character offset nearest to `position` (Compose's `getOffsetForPosition`).
    public func getOffsetForPosition(_ position: CGPoint) -> Int {
        guard let id = handle?.id, !lines.isEmpty else { return 0 }
        return Int(queryText(id, .offsetAt, Int32(getLineForVerticalPosition(position.y)), Float(position.x * textScale)))
    }

    public func getBoundingBox(_ offset: Int) -> CGRect {
        guard !lines.isEmpty else { return .zero }
        let li = getLineForOffset(offset), l = lines[li]
        let x1 = getHorizontalPosition(offset)
        let x2 = offset + 1 >= l.end && li < lines.count - 1 ? l.x + l.width : getHorizontalPosition(Swift.min(offset + 1, length))
        return CGRect(x: Swift.min(x1, x2), y: l.top, width: abs(x2 - x1), height: l.bottom - l.top)
    }

    public func getCursorRect(_ offset: Int) -> CGRect {
        guard !lines.isEmpty else { return CGRect(x: 0, y: 0, width: 0, height: size.height) }
        let l = lines[getLineForOffset(Swift.min(offset, length))]
        return CGRect(x: getHorizontalPosition(offset), y: l.top, width: 0, height: l.bottom - l.top)
    }

    /// The same rectangles as android.text.Layout.getSelectionPath: a line whose end is selected is filled to the edge.
    public func getSelectionRects(_ start: Int, _ end: Int) -> [CGRect] {
        let a = Swift.min(start, end), b = Swift.max(start, end)
        guard a < b, !lines.isEmpty, let id = handle?.id else { return [] }
        let first = getLineForOffset(a), last = getLineForOffset(b), full = CGFloat(queryText(id, .width, 0, 0)) / textScale
        var out: [CGRect] = []
        func add(_ x1: CGFloat, _ x2: CGFloat, _ l: LayoutLine) { if x1 != x2 { out.append(CGRect(x: Swift.min(x1, x2), y: l.top, width: abs(x2 - x1), height: l.bottom - l.top)) } }
        if first == last { add(getHorizontalPosition(a), getHorizontalPosition(b), lines[first]); return out }
        add(getHorizontalPosition(a), l0Right(first), lines[first]); add(l0Right(first), full, lines[first])
        for i in first + 1..<last { add(0, full, lines[i]) }
        add(lines[last].x, getHorizontalPosition(b), lines[last])
        return out
    }
    private func l0Right(_ i: Int) -> CGFloat { lines[i].x + lines[i].width }

    public func getPathForRange(_ start: Int, _ end: Int) -> Path {
        let p = Path()
        for r in getSelectionRects(start, end) { p.addRect(r) }
        return p
    }

    /// Compose's `getWordBoundary(offset)`.
    public func getWordBoundary(_ offset: Int) -> TextRange {
        guard let id = handle?.id else { return TextRange(0) }
        let o = Int32(Swift.min(Swift.max(0, offset), length))
        return TextRange(Int(queryText(id, .wordStart, o, 0)), Int(queryText(id, .wordEnd, o, 0)))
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


final class TextHandle { let id: Int32; init(_ id: Int32) { self.id = id }; deinit { Freed.texts.append(id) } }

/// One paragraph laid out by Android's StaticLayout. Pixels.
struct MeasuredText { var id: Int32; var width: Float; var lines: [(left: Float, width: Float, top: Float, baseline: Float, bottom: Float, start: Int, end: Int)]; var exceeded: Bool }
/// Set by the JNI layer: text, size px, weight, italic, max width px (or -1), max lines, ellipsize, monospace, spans.
var measureText: ((String, Float, Int32, Bool, Int32, Int32, Bool, Bool, [Int32]) -> MeasuredText)!
var textScale: CGFloat = 1
/// Questions only Android's layout can answer. Pixels.
enum TextQuery: Int32 { case horizontal = 0, offsetAt, wordStart, wordEnd, width, handle, rtl }
var queryText: ((Int32, TextQuery, Int32, Float) -> Float)!

extension SpanStyle {
    var isColorOrWeight: Bool { self == SpanStyle(color: color, fontWeight: fontWeight) }
    var isMono: Bool? { if case .system(let d)? = fontFamily?.kind { return d == .monospaced }; return nil }
}
/// Nine words a span: start, end, which fields are set, colour, background, size px, weight, italic, monospace.
/// A font change carries the whole face, so nested spans are merged over the ones around them.
func droidSpans(_ text: AnnotatedString, _ st: TextStyle, _ s: CGFloat) -> [Int32] {
    var out: [Int32] = []
    for (n, r) in text.spanStyles.enumerated() {
        let i = r.item; var has: Int32 = 0, size: Float = 0
        if i.color != nil { has |= 1 }
        if i.background != nil { has |= 2 }
        if i.fontSize.isSpecified { has |= 4; size = Float((i.fontSize.isEm ? i.fontSize.value * st.size : i.fontSize.value) * s) }
        var weight = st.role.weight, italic = st.role.italic, mono = st.role.design == .monospaced
        if i.fontWeight != nil || i.fontStyle != nil || i.fontFamily != nil {
            has |= 8
            for o in text.spanStyles[...n] where o.start <= r.start && o.end >= r.end {
                weight = o.item.fontWeight ?? weight; mono = o.item.isMono ?? mono
                if let f = o.item.fontStyle { italic = f == .italic }
            }
        }
        if let d = i.textDecoration { if d.contains(.underline) { has |= 16 }; if d.contains(.lineThrough) { has |= 32 } }
        func argb(_ c: Color?) -> Int32 { c.map { Int32(bitPattern: $0.toArgb()) } ?? 0 }
        out += [Int32(r.start), Int32(r.end), has, argb(i.color), argb(i.background), Int32(bitPattern: size.bitPattern), Int32(weight.weight), italic ? 1 : 0, mono ? 1 : 0]
    }
    return out
}

public final class TextLayouter {
    public static let shared = TextLayouter()
    private var cache: [TextLayoutInput: TextLayoutResult] = [:]
    private var cachePrev: [TextLayoutInput: TextLayoutResult] = [:]
    var misses = 0
    public func clear() { cache.removeAll(); cachePrev.removeAll() }
    public func layout(_ input: TextLayoutInput) -> TextLayoutResult {
        var key = input
        key.constraints.minH = 0; key.constraints.maxH = .infinity
        if let c = cache[key] ?? cachePrev[key] { cache[key] = c; return sized(c, input) }
        misses += 1
        if cache.count >= 1500 { cachePrev = cache; cache.removeAll(keepingCapacity: true) }
        let s = textScale, w = key.constraints.maxW, wrap = input.softWrap && w.isFinite, st = input.style
        // One style over the whole text is part of the base style; anything else becomes Android spans.
        let whole = input.text.spanStyles.count == 1 && input.text.spanStyles[0].start == 0 && input.text.spanStyles[0].end >= input.text.length
            && input.text.spanStyles[0].item.isColorOrWeight
        let span = whole ? input.text.spanStyles[0].item : nil
        let ellipsis = input.overflow != .clip && input.overflow != .visible
        let m = measureText(input.text.text, Float(st.size * s), Int32((span?.fontWeight ?? st.role.weight).weight), st.role.italic,
                            wrap || (ellipsis && w.isFinite) ? Int32((w * s).rounded(.down)) : -1, Int32(clamping: input.maxLines), ellipsis, st.role.design == .monospaced,
                            whole ? [] : droidSpans(input.text, st, s))
        let units = input.text.text.utf8.contains(10) ? Array(input.text.text.utf16) : []
        func newline(_ i: Int) -> Bool { i < units.count && units[i] == 10 }
        let lines = m.lines.map { l in
            LayoutLine(start: l.start, end: l.end, visibleEnd: l.end - (l.end > l.start && newline(l.end - 1) ? 1 : 0), base: 0, x: CGFloat(l.left) / s, width: CGFloat(l.width) / s,
                       top: CGFloat(l.top) / s, baseline: CGFloat(l.baseline) / s, bottom: CGFloat(l.bottom) / s, isEllipsized: false, rtl: false, paragraph: 0)
        }
        let size = CGSize(width: CGFloat(m.width) / s, height: lines.last?.bottom ?? 0)
        let spans = [ResolvedSpan(color: span?.color ?? st.color, background: nil, decoration: [], shadow: nil, baselineShift: 0)]
        let r = TextLayoutResult(input: key, size: size, paragraphSize: size, lines: lines, spans: spans, maxIntrinsicWidth: size.width, didExceedMaxLines: m.exceeded)
        r.handle = TextHandle(m.id)
        cache[key] = r
        return sized(r, input)
    }
    private func sized(_ r: TextLayoutResult, _ input: TextLayoutInput) -> TextLayoutResult {
        let size = input.constraints.constrain(CGSize(width: PixelGrid.ceil(r.paragraphSize.width), height: PixelGrid.ceil(r.paragraphSize.height)))
        if size == r.size { return r }
        let a = TextLayoutResult(input: input, size: size, paragraphSize: r.paragraphSize, lines: r.lines, spans: r.spans,
                                 maxIntrinsicWidth: r.maxIntrinsicWidth, didExceedMaxLines: r.didExceedMaxLines)
        a.handle = r.handle
        return a
    }
    public func layout(_ input: TextLayoutInput, autoSize: TextAutoSize) -> TextLayoutResult { layout(input) }
    public func minIntrinsicWidth(text: AnnotatedString, style: TextStyle) -> CGFloat {
        text.text.split(separator: " ").map { layout(TextLayoutInput(text: AnnotatedString(String($0)), style: style, constraints: Constraints())).maxIntrinsicWidth }.max() ?? 0
    }
}

/// Compose's TextMeasurer (`rememberTextMeasurer()`), backed by the shared layout cache.
public final class TextMeasurer {
    public let defaultLayoutDirection: LayoutDirection
    public init(layoutDirection: LayoutDirection = .ltr) { defaultLayoutDirection = layoutDirection }

    public func measure(_ text: AnnotatedString, style: TextStyle = .Default, overflow: TextOverflow = .clip,
                        softWrap: Bool = true, maxLines: Int = .max, minLines: Int = 1,
                        constraints: Constraints = Constraints(minW: 0, maxW: .infinity, minH: 0, maxH: .infinity),
                        layoutDirection: LayoutDirection? = nil) -> TextLayoutResult {
        TextLayouter.shared.layout(TextLayoutInput(text: text, style: style, maxLines: maxLines, minLines: minLines,
                                                   softWrap: softWrap, overflow: overflow, constraints: constraints,
                                                   layoutDirection: layoutDirection ?? defaultLayoutDirection))
    }
    public func measure(_ text: String, style: TextStyle = .Default, overflow: TextOverflow = .clip, softWrap: Bool = true,
                        maxLines: Int = .max, minLines: Int = 1,
                        constraints: Constraints = Constraints(minW: 0, maxW: .infinity, minH: 0, maxH: .infinity),
                        layoutDirection: LayoutDirection? = nil) -> TextLayoutResult {
        measure(AnnotatedString(text), style: style, overflow: overflow, softWrap: softWrap, maxLines: maxLines,
                minLines: minLines, constraints: constraints, layoutDirection: layoutDirection)
    }
}

public func rememberTextMeasurer(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> TextMeasurer {
    let dir = LocalLayoutDirection.current
    return remember(dir, file: file, line: line, column: column) { TextMeasurer(layoutDirection: dir) }
}
#endif
