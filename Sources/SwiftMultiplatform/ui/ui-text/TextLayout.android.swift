/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

// The Android half of TextLayout.swift: paragraphs laid out by BoringLayout and StaticLayout, through JNI.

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

extension TextLayoutResult {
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

    public func getBidiRunDirection(_ offset: Int) -> ResolvedTextDirection {
        guard !lines.isEmpty, let id = rendered?.id else { return .ltr }
        return queryText(id, .rtl, Int32(Swift.min(Swift.max(0, offset), length)), 0) != 0 ? .rtl : .ltr
    }
    /// x of a selection handle: on the side of the character that is selected (`before`: the one in front of `offset`).
    func getHandleHorizontal(_ offset: Int, before: Bool) -> CGFloat {
        guard let id = rendered?.id else { return 0 }
        return CGFloat(queryText(id, .handle, Int32(Swift.min(Swift.max(0, offset), length)), before ? 1 : 0)) / textScale
    }

    /// x of the caret before `offset` (Compose's `getHorizontalPosition`).
    public func getHorizontalPosition(_ offset: Int, usePrimaryDirection: Bool = true) -> CGFloat {
        guard let id = rendered?.id else { return 0 }
        return CGFloat(queryText(id, .horizontal, Int32(Swift.min(Swift.max(0, offset), length)), usePrimaryDirection ? 0 : 1)) / textScale
    }

    /// Character offset nearest to `position` (Compose's `getOffsetForPosition`).
    public func getOffsetForPosition(_ position: CGPoint) -> Int {
        guard let id = rendered?.id, !lines.isEmpty else { return 0 }
        return Int(queryText(id, .offsetAt, Int32(getLineForVerticalPosition(position.y)), Float(position.x * textScale)))
    }

    public func getBoundingBox(_ offset: Int) -> CGRect {
        guard !lines.isEmpty else { return .zero }
        let li = getLineForOffset(offset), l = lines[li]
        let x1 = getHorizontalPosition(offset)
        let x2 = offset + 1 >= l.end && li < lines.count - 1 ? l.x + l.width : getHorizontalPosition(Swift.min(offset + 1, length))
        return CGRect(x: Swift.min(x1, x2), y: l.top, width: abs(x2 - x1), height: l.bottom - l.top)
    }

    /// The rectangles of android.text.Layout.getSelectionPath, as AndroidParagraph.getPathForRange: right for right-to-left
    /// and mixed lines too. Kotlin gives each as (line, left, right); the height is this layout's line.
    public func getSelectionRects(_ start: Int, _ end: Int) -> [CGRect] {
        let a = Swift.min(Swift.max(0, Swift.min(start, end)), length), b = Swift.min(Swift.max(0, Swift.max(start, end)), length)
        guard a < b, !lines.isEmpty, let id = rendered?.id else { return [] }
        return querySelection(id, Int32(a), Int32(b)).compactMap { line, left, right in
            guard line < lines.count else { return nil }
            let l = lines[line], x = CGFloat(left) / textScale
            return CGRect(x: x, y: l.top, width: CGFloat(right) / textScale - x, height: l.bottom - l.top)
        }
    }

    /// Compose's `getWordBoundary(offset)`.
    public func getWordBoundary(_ offset: Int) -> TextRange {
        guard let id = rendered?.id else { return TextRange(0) }
        let o = Int32(Swift.min(Swift.max(0, offset), length))
        return TextRange(Int(queryText(id, .wordStart, o, 0)), Int(queryText(id, .wordEnd, o, 0)))
    }

    /// Inline content is not measured yet.
    func placeholderRect(_ p: Placeholder, at offset: Int, _ line: LayoutLine) -> CGRect? { nil }
}

/// The paragraph in Kotlin.
typealias RenderedText = TextHandle
final class TextHandle { let id: Int32; init(_ id: Int32) { self.id = id }; deinit { Freed.texts.append(id) } }

/// One paragraph laid out by Android's StaticLayout. Pixels.
struct MeasuredText { var id: Int32; var width: Float; var lines: [(left: Float, width: Float, top: Float, baseline: Float, bottom: Float, start: Int, end: Int)]; var exceeded: Bool }
/// Set by the JNI layer: text, size px, weight, italic, max width px (or -1), max lines, ellipsize, face (FontFaces), spans.
var measureText: ((String, Float, Int32, Bool, Int32, Int32, Bool, Int32, [Int32], ParagraphLook) -> MeasuredText)!
var textScale: CGFloat = 1
/// Questions only Android's layout can answer. Pixels.
enum TextQuery: Int32 { case horizontal = 0, offsetAt, wordStart, wordEnd, width, handle, rtl }
var queryText: ((Int32, TextQuery, Int32, Float) -> Float)!
var querySelection: ((Int32, Int32, Int32) -> [(line: Int, left: Float, right: Float)])!

extension SpanStyle {
    var isColorOrWeight: Bool { self == SpanStyle(color: color, fontWeight: fontWeight) }
}
/// The number Kotlin knows a typeface by: 0 the default, 1 monospace, 2 serif, then each face of a FontFamily that was used.
enum FontFaces {
    nonisolated(unsafe) private static var faces: [String] = []
    static func spec(_ code: Int) -> String? { faces.indices.contains(code - 3) ? faces[code - 3] : nil }
    static func code(_ design: FontDesign, _ family: FontFamily?, weight: FontWeight, italic: Bool) -> Int32 {
        guard case .faces(let list)? = family?.kind, !list.isEmpty else { return design == .monospaced ? 1 : design == .serif ? 2 : 0 }
        let best = FontMatcher().matchFont(list, weight, italic ? .italic : .normal)[0]
        var spec: String
        switch best.source {
        case .name(let n): spec = n
        case .file(let url): spec = url.path
        }
        spec += "\t" + best.variationSettings.sorted { $0.key < $1.key }.map { "'\($0.key)' \($0.value)" }.joined(separator: ", ")
        if let i = faces.firstIndex(of: spec) { return Int32(i + 3) }
        faces.append(spec)
        return Int32(faces.count + 2)
    }
}
/// What a style says about the whole paragraph. Pixels; 0 is Android's own.
struct ParagraphLook {
    var minWidth: Int32 = 0, letterSpacing: Float = 0, lineHeight: Float = 0
    /// What sp are worth: 0 the user's setting.
    var fontScale: Float = 0
    /// 1, 2 no extra room above the first and under the last line; 4, 8 where the extra room goes; 16 letter spacing is in ems;
    /// 32 underlined; 64 struck through; from 256 on the alignment.
    var bits: Int32 = 0
    init(_ st: TextStyle, minWidth: CGFloat, _ s: CGFloat, fontScale: Float = 0) {
        self.fontScale = fontScale
        switch st.letterSpacing { case .unspecified: break; case .sp(let v): letterSpacing = Float(v * s); case .em(let v): letterSpacing = Float(v); bits |= 16 }
        if st.lineHeight.isSpecified {
            lineHeight = Float((st.lineHeight.isEm ? st.lineHeight.value * st.size : st.lineHeight.value) * s)
            let how = st.paragraph.lineHeightStyle ?? .Default
            bits |= Int32(how.trim.rawValue)
            switch how.alignment { case .top: break; case .center: bits |= 4; case .proportional: bits |= 8; case .bottom: bits |= 12 }
        }
        if let d = st.textDecoration { if d.contains(.underline) { bits |= 32 }; if d.contains(.lineThrough) { bits |= 64 } }
        switch st.textAlign { case .left: bits |= 2 << 8; case .right: bits |= 3 << 8; case .center: bits |= 4 << 8; case .justify: bits |= 5 << 8; case .end: bits |= 6 << 8; default: return }
        self.minWidth = Int32((minWidth * s).rounded(.down))
    }
}
/// Nine words a span: start, end, which fields are set, colour, background, size px, weight, italic, face.
/// A font change carries the whole face, so nested spans are merged over the ones around them.
func droidSpans(_ text: AnnotatedString, _ st: TextStyle, _ s: CGFloat) -> [Int32] {
    var out: [Int32] = []
    let all = text.spanStyles + text.linkAnnotations.compactMap { l in l.item.styles?.style.map { AnnotatedString.Range($0, start: l.start, end: l.end) } }
    func argb(_ c: Color?) -> Int32 { c.map { Int32(bitPattern: $0.toArgb()) } ?? 0 }
    var fonts: [AnnotatedString.Range<SpanStyle>] = []
    for r in all {
        let i = r.item; var has: Int32 = 0, size: Float = 0
        if i.color != nil { has |= 1 }
        if i.background != nil { has |= 2 }
        if i.fontSize.isSpecified { has |= 4; size = Float((i.fontSize.isEm ? i.fontSize.value * st.size : i.fontSize.value) * s) }
        if let d = i.textDecoration { if d.contains(.underline) { has |= 16 }; if d.contains(.lineThrough) { has |= 32 } }
        if i.fontWeight != nil || i.fontStyle != nil || i.fontFamily != nil { fonts.append(r) }
        if has != 0 { out += [Int32(r.start), Int32(r.end), has, argb(i.color), argb(i.background), Int32(bitPattern: size.bitPattern), 0, 0, 0] }
    }
    // A face is one of its own, so it is put together for every stretch between two changes (Compose's flattenFontStylesAndApply).
    let cuts = fonts.isEmpty ? [] : Set(fonts.flatMap { [$0.start, $0.end] }).sorted()
    for (a, b) in zip(cuts, cuts.dropFirst()) {
        var weight = st.role.weight, italic = st.role.italic, design = st.role.design, family = st.fontFamily, covered = false
        for o in fonts where o.start <= a && o.end >= b {
            covered = true
            weight = o.item.fontWeight ?? weight
            switch o.item.fontFamily?.kind {
            case .system(let d)?: design = d; family = nil
            case .faces?: family = o.item.fontFamily
            case nil: break
            }
            if let f = o.item.fontStyle { italic = f == .italic }
        }
        if covered { out += [Int32(a), Int32(b), 8, 0, 0, 0, Int32(weight.weight), italic ? 1 : 0, FontFaces.code(design, family, weight: weight, italic: italic)] }
    }
    return out
}

public final class TextLayouter {
    public static let shared = TextLayouter()
    private var cache: [TextLayoutInput: TextLayoutResult] = [:]
    private var cachePrev: [TextLayoutInput: TextLayoutResult] = [:]
    var misses = 0
    /// The user's font size setting that the measured texts were made for.
    var fontScale: CGFloat = 1
    public func clear() { cache.removeAll(); cachePrev.removeAll() }
    func override(_ d: Density) -> Float { d.fontScale == fontScale ? 0 : Float(d.fontScale) }
    public func layout(_ input: TextLayoutInput) -> TextLayoutResult {
        var key = input
        key.constraints.minH = 0; key.constraints.maxH = .infinity
        if let c = cache[key] ?? cachePrev[key] { cache[key] = c; return sized(c, input) }
        misses += 1
        if cache.count >= 1500 { cachePrev = cache; cache.removeAll(keepingCapacity: true) }
        let s = textScale, w = key.constraints.maxW, wrap = input.softWrap && w.isFinite, st = input.style
        // One style over the whole text is part of the base style; anything else becomes Android spans.
        let whole = input.text.linkAnnotations.isEmpty && input.text.spanStyles.count == 1 && input.text.spanStyles[0].start == 0 && input.text.spanStyles[0].end >= input.text.length
            && input.text.spanStyles[0].item.isColorOrWeight
        let span = whole ? input.text.spanStyles[0].item : nil
        let ellipsis = input.overflow != .clip && input.overflow != .visible
        let m = measureText(input.text.text, Float(st.size * s), Int32((span?.fontWeight ?? st.role.weight).weight), st.role.italic,
                            wrap || (ellipsis && w.isFinite) ? Int32((w * s).rounded(.down)) : -1, Int32(clamping: !input.softWrap && ellipsis ? 1 : max(1, input.maxLines)), ellipsis,
                            FontFaces.code(st.role.design, st.fontFamily, weight: span?.fontWeight ?? st.role.weight, italic: st.role.italic),
                            whole ? [] : droidSpans(input.text, st, s), ParagraphLook(st, minWidth: key.constraints.minW, s, fontScale: input.fontScale))
        let units = input.text.text.utf8.contains(10) ? Array(input.text.text.utf16) : []
        func newline(_ i: Int) -> Bool { i < units.count && units[i] == 10 }
        // StaticLayout keeps its own maxLines only when it ellipsizes: the other lines are cut here.
        let kept = Int(clamping: max(1, input.maxLines))
        let lines = m.lines.prefix(kept).map { l in
            LayoutLine(start: l.start, end: l.end, visibleEnd: l.end - (l.end > l.start && newline(l.end - 1) ? 1 : 0), base: 0, x: CGFloat(l.left) / s, width: CGFloat(l.width) / s,
                       top: CGFloat(l.top) / s, baseline: CGFloat(l.baseline) / s, bottom: CGFloat(l.bottom) / s, isEllipsized: false, rtl: false, paragraph: 0)
        }
        let size = CGSize(width: CGFloat(m.width) / s, height: lines.last?.bottom ?? 0)
        // The style's own colour is applied when drawing: kept in the layout, text would show the old one after a theme change.
        let spans = [ResolvedSpan(color: span?.color, background: nil, decoration: [], shadow: nil, baselineShift: 0)]
        let r = TextLayoutResult(input: key, size: size, paragraphSize: size, lines: lines, spans: spans, maxIntrinsicWidth: size.width, didExceedMaxLines: m.exceeded || m.lines.count > kept)
        r.rendered = TextHandle(m.id)
        cache[key] = r
        return sized(r, input)
    }
    /// MinLinesConstrainer.coerceMinLines: one line, and what each further line adds.
    private func minHeight(_ input: TextLayoutInput) -> CGFloat {
        let line = "HHHHHHHHHH"
        func height(_ t: String, _ n: Int) -> CGFloat {
            var i = TextLayoutInput(text: AnnotatedString(t), style: input.style, maxLines: n, constraints: Constraints())
            i.fontScale = input.fontScale
            return layout(i).size.height
        }
        let one = height(line, 1)
        return PixelGrid.round(one + (height(line + "\n" + line, 2) - one) * CGFloat(input.minLines - 1))
    }
    private func sized(_ r: TextLayoutResult, _ input: TextLayoutInput) -> TextLayoutResult {
        let least = input.minLines > 1 ? minHeight(input) : 0
        let size = input.constraints.constrain(CGSize(width: PixelGrid.ceil(r.paragraphSize.width), height: max(least, PixelGrid.ceil(r.paragraphSize.height))))
        if size == r.size && input.style.color == r.layoutInput.style.color { return r }
        let a = TextLayoutResult(input: input, size: size, paragraphSize: r.paragraphSize, lines: r.lines, spans: r.spans,
                                 maxIntrinsicWidth: r.maxIntrinsicWidth, didExceedMaxLines: r.didExceedMaxLines)
        a.rendered = r.rendered
        return a
    }
    public func minIntrinsicWidth(text: AnnotatedString, style: TextStyle) -> CGFloat {
        // Compose takes the pieces between line break opportunities and measures the ten longest. Spans stay on them.
        var pieces: [(start: Int, end: Int)] = [], start = 0, at = 0
        func cut(_ end: Int) { if end > start { pieces.append((start, end)) }; start = end }
        for c in text.text.unicodeScalars {
            let next = at + (c.value > 0xFFFF ? 2 : 1)
            switch c.value {
            case 32, 9, 10, 13, 0x2028, 0x2029: cut(at); start = next
            case 0x2D, 0x2F, 0x2010, 0x2013: cut(next)
            case 0x2E80...0x9FFF, 0xF900...0xFAFF, 0x20000...0x3FFFF:
                // Each ideograph or kana may start a line; closing punctuation stays with what is before it.
                if !(0x3001...0x3002).contains(c.value) { cut(at) }
            default: break
            }
            at = next
        }
        cut(at)
        return pieces.sorted { $0.end - $0.start > $1.end - $1.start }.prefix(10).map {
            layout(TextLayoutInput(text: text.subSequence($0.start, $0.end), style: style, constraints: Constraints())).maxIntrinsicWidth
        }.max() ?? 0
    }
}
#endif
