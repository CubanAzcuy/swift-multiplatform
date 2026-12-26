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
        if let p = part(at: offset) { return p.result.getBidiRunDirection(offset - p.start) }
        return queryText(id, .rtl, Int32(Swift.min(Swift.max(0, offset), length)), 0) != 0 ? .rtl : .ltr
    }
    /// x of a selection handle: on the side of the character that is selected (`before`: the one in front of `offset`).
    func getHandleHorizontal(_ offset: Int, before: Bool) -> CGFloat {
        guard let id = rendered?.id else { return 0 }
        if let p = part(at: offset) { return p.result.getHandleHorizontal(offset - p.start, before: before) }
        return CGFloat(queryText(id, .handle, Int32(Swift.min(Swift.max(0, offset), length)), before ? 1 : 0)) / textScale
    }

    /// x of the caret before `offset` (Compose's `getHorizontalPosition`).
    public func getHorizontalPosition(_ offset: Int, usePrimaryDirection: Bool = true) -> CGFloat {
        guard let id = rendered?.id else { return 0 }
        if let p = part(at: offset) { return p.result.getHorizontalPosition(offset - p.start, usePrimaryDirection: usePrimaryDirection) }
        return CGFloat(queryText(id, .horizontal, Int32(Swift.min(Swift.max(0, offset), length)), usePrimaryDirection ? 0 : 1)) / textScale
    }

    /// Character offset nearest to `position` (Compose's `getOffsetForPosition`).
    public func getOffsetForPosition(_ position: CGPoint) -> Int {
        guard let id = rendered?.id, !lines.isEmpty else { return 0 }
        if let parts = rendered?.parts, !parts.isEmpty {
            let p = parts.last { $0.top <= position.y } ?? parts[0]
            return p.start + p.result.getOffsetForPosition(CGPoint(x: position.x, y: position.y - p.top))
        }
        return Int(queryText(id, .offsetAt, Int32(getLineForVerticalPosition(position.y)), Float(position.x * textScale)))
    }

    public func getBoundingBox(_ offset: Int) -> CGRect {
        guard !lines.isEmpty, let id = rendered?.id else { return .zero }
        if let p = part(at: offset) { return p.result.getBoundingBox(offset - p.start).offsetBy(dx: 0, dy: p.top) }
        let l = lines[getLineForOffset(offset)], at = Int32(Swift.min(Swift.max(0, offset), length))
        // TextLayout.getBoundingBox: a character's own sides, at the end of a wrapped line too and whichever way it runs.
        let x1 = CGFloat(queryText(id, .boxLeft, at, 0)) / textScale, x2 = CGFloat(queryText(id, .boxRight, at, 0)) / textScale
        return CGRect(x: Swift.min(x1, x2), y: l.top, width: abs(x2 - x1), height: l.bottom - l.top)
    }

    /// The rectangles of android.text.Layout.getSelectionPath, as AndroidParagraph.getPathForRange: right for right-to-left
    /// and mixed lines too. Kotlin gives each as (line, left, right); the height is this layout's line.
    public func getSelectionRects(_ start: Int, _ end: Int) -> [CGRect] {
        let a = Swift.min(Swift.max(0, Swift.min(start, end)), length), b = Swift.min(Swift.max(0, Swift.max(start, end)), length)
        guard a < b, !lines.isEmpty, let id = rendered?.id else { return [] }
        if let parts = rendered?.parts, !parts.isEmpty {
            return parts.flatMap { p in p.result.getSelectionRects(a - p.start, b - p.start).map { $0.offsetBy(dx: 0, dy: p.top) } }
        }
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
        if let p = part(at: offset) { let w = p.result.getWordBoundary(offset - p.start); return TextRange(w.start + p.start, w.end + p.start) }
        return TextRange(Int(queryText(id, .wordStart, o, 0)), Int(queryText(id, .wordEnd, o, 0)))
    }

    /// LayoutIntrinsics.minIntrinsicWidth: of the ten longest pieces between places a line may break, the widest.
    var longestWord: CGFloat {
        if let parts = rendered?.parts, !parts.isEmpty { return parts.map(\.result.longestWord).max() ?? 0 }
        guard let id = rendered?.id else { return 0 }
        return PixelGrid.ceil(CGFloat(queryText(id, .longestWord, 0, 0)) / textScale)
    }

    /// The paragraph that `offset` is in; nil for text that is one layout.
    private func part(at offset: Int) -> (result: TextLayoutResult, start: Int, top: CGFloat)? {
        rendered.flatMap { r in r.parts.last { $0.start <= offset } ?? r.parts.first }
    }
    /// Where Android's PlaceholderSpan at `offset` landed (AndroidParagraph.placeholderRects).
    func placeholderRect(_ spot: Placeholder, at offset: Int, _ line: LayoutLine) -> CGRect? {
        if let p = part(at: offset) {
            return p.result.placeholderRect(spot, at: offset - p.start, line).map { $0.offsetBy(dx: 0, dy: p.top) }
        }
        return rendered?.placeholders[offset].map { CGRect(x: $0.minX / textScale, y: $0.minY / textScale, width: $0.width / textScale, height: $0.height / textScale) }
    }
}

/// The paragraph in Kotlin.
typealias RenderedText = TextHandle
final class TextHandle {
    let id: Int32
    /// The inline content's places, in pixels, by the offset where each starts; one that is cut off has none.
    var placeholders: [Int: CGRect] = [:]
    /// Text with paragraph styles is one Android layout a paragraph (Compose's MultiParagraph), and `id` is -1: each with
    /// the offset where it starts and how far down it is, in points.
    var parts: [(result: TextLayoutResult, start: Int, top: CGFloat)] = []
    /// The spans' brushes that are RuntimeShaders.
    var shaders: [Brush] = []
    init(_ id: Int32) { self.id = id }; deinit { if id > 0 { Freed.lock.lock(); Freed.texts.append(id); Freed.lock.unlock() } }
}

/// One paragraph laid out by Android's StaticLayout. Pixels.
struct MeasuredText {
    var id: Int32; var width: Float; var lines: [(left: Float, width: Float, top: Float, baseline: Float, bottom: Float, start: Int, end: Int)]; var exceeded: Bool
    /// Per line: 1 ellipsized, 2 a right-to-left paragraph.
    var flags: [Int32] = []
    /// Per placeholder, in the order they were given: where it is, or nil when cut off.
    var placeholders: [CGRect?] = []
}
/// Set by the JNI layer: text, size px, weight, italic, max width px (or -1), max lines, ellipsize, face (FontFaces), spans.
var measureText: ((String, Float, Int32, Bool, Int32, Int32, Bool, Int32, [Int32], ParagraphLook) -> MeasuredText)!
var textScale: CGFloat = 1
#if os(Android)
/// Set by the JNI layer: the executor, then what `measureText` takes of a text but its width and lines.
var warmText: ((JavaObject, String, Float, Int32, Bool, Int32, [Int32], ParagraphLook) -> Void)!
#endif
/// Questions only Android's layout can answer. Pixels.
enum TextQuery: Int32 { case horizontal = 0, offsetAt, wordStart, wordEnd, width, handle, rtl, boxLeft, boxRight, longestWord }
var queryText: ((Int32, TextQuery, Int32, Float) -> Float)!
var querySelection: ((Int32, Int32, Int32) -> [(line: Int, left: Float, right: Float)])!

extension SpanStyle {
    var isColorOrWeight: Bool { self == SpanStyle(color: color, fontWeight: fontWeight) }
}
/// The number Kotlin knows a typeface by: 0 the default, 1 monospace, 2 serif, then each face of a FontFamily that was used.
enum FontFaces {
    nonisolated(unsafe) private static var faces: [String] = []
    static func spec(_ code: Int) -> String? { faces.indices.contains(code - 3) ? faces[code - 3] : nil }
    /// The weight and slant Android is asked to draw with: a family's own face keeps its, unless they are to be made up
    /// (FontSynthesis); the system's families have what is asked for.
    static func drawn(_ family: FontFamily?, weight: FontWeight, italic: Bool, _ synthesis: FontSynthesis?) -> (weight: FontWeight, italic: Bool) {
        if case .loaded(let t)? = family?.kind, let asIs = t.asIs { return asIs }
        let asked = resolvedFontWeight(weight)
        guard case .faces(let list)? = family?.kind, !list.isEmpty else { return (asked, italic) }
        let style: FontStyle = italic ? .italic : .normal
        var face = FontMatcher().matchFont(list, asked, style)[0]
        if family!.needsResolver {
            guard let chosen = FontLoads.typeface(family!, asked, italic: italic)?.face else { return (asked, italic) }
            face = chosen
        }
        return (synthesis ?? .All).synthesizeTypeface(face, asked, style)
    }
    static func code(_ design: FontDesign, _ family: FontFamily?, weight: FontWeight, italic: Bool) -> Int32 {
        let plain: Int32 = design == .monospaced ? 1 : design == .serif ? 2 : 0
        let spec: String
        switch family?.kind {
        case .faces(let list)? where !list.isEmpty:
            if family!.needsResolver {
                // What the resolver has now; until a font arrives, the default in its place.
                guard let t = FontLoads.typeface(family!, resolvedFontWeight(weight), italic: italic), let face = t.face else { return plain }
                if case .custom = face.source { guard let own = t.own else { return plain }; spec = own.spec } else { spec = face.spec }
            } else {
                // The faces of one weight and style are tried in turn, one to a line: Kotlin takes the first that loads.
                spec = FontMatcher().matchFont(list, resolvedFontWeight(weight), italic ? .italic : .normal).map(\.spec).joined(separator: "\n")
            }
        case .loaded(let t)?:
            guard let own = t.own else { return plain }
            spec = own.spec
        case .system?:
            guard family!.name == "sans-serif" else { return plain }
            spec = "sans-serif"
        default: return plain
        }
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
    /// What Android alone reads, after the span words in the shared buffer: see `droidExtra`.
    var extra: [Int32] = []
    init(_ st: TextStyle, minWidth: CGFloat, _ s: CGFloat, fontScale: Float = 0) {
        self.fontScale = fontScale
        switch st.letterSpacing { case .unspecified: break; case .sp(let v): letterSpacing = Float(v * s); case .em(let v): letterSpacing = Float(v); bits |= 16 }
        if st.lineHeight.isSpecified {
            lineHeight = Float((st.lineHeight.isEm ? st.lineHeight.value * st.size : st.lineHeight.value) * s)
            let how = st.paragraph.lineHeightStyle ?? .Default
            bits |= Int32(how.trim.rawValue)
            // topRatio: 0 is "in proportion", else ten thousandths and one.
            if how.alignment.topRatio >= 0 { bits |= Int32((how.alignment.topRatio * 10000).rounded() + 1) << 12 }
        }
        if st.paragraph.textMotion == .Animated { bits |= 1 << 26 }
        if st.paragraph.platformStyle?.paragraphStyle?.includeFontPadding == true {
            bits |= 1 << 27
            if st.paragraph.lineHeightStyle == nil { bits |= 1 << 28 }      // Compose's plain LineHeightSpan
        }
        switch st.paragraph.platformStyle?.paragraphStyle?.emojiSupportMatch {
        case EmojiSupportMatch.None?: bits |= 1 << 29
        case EmojiSupportMatch.All?: bits |= 1 << 30
        default: break
        }
        if let d = st.textDecoration { if d.contains(.underline) { bits |= 32 }; if d.contains(.lineThrough) { bits |= 64 } }
        switch st.textAlign { case .left: bits |= 2 << 8; case .right: bits |= 3 << 8; case .center: bits |= 4 << 8; case .justify: bits |= 5 << 8; case .end: bits |= 6 << 8; default: break }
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
    // The base style's background is under every span (applySpanStyle's fallback span).
    if let b = st.background { out += [0, Int32(text.length), 2, 0, argb(b), 0, 0, 0, 0] }
    for r in all {
        let i = r.item; var has: Int32 = 0, size: Float = 0
        if i.color != nil { has |= 1 }
        if i.background != nil { has |= 2 }
#if os(Android)
        // Sizes in em are relative to what is around them: droidExtra sends those.
        if i.fontSize.isSp { has |= 4; size = Float(i.fontSize.value * s) }
#else
        if i.fontSize.isSpecified { has |= 4; size = Float((i.fontSize.isEm ? i.fontSize.value * st.size : i.fontSize.value) * s) }
#endif
        if let d = i.textDecoration { if d.contains(.underline) { has |= 16 }; if d.contains(.lineThrough) { has |= 32 } }
        if i.fontWeight != nil || i.fontStyle != nil || i.fontFamily != nil || i.fontSynthesis != nil { fonts.append(r) }
        if has != 0 { out += [Int32(r.start), Int32(r.end), has, argb(i.color), argb(i.background), Int32(bitPattern: size.bitPattern), 0, 0, 0] }
    }
    // A face is one of its own, so it is put together for every stretch between two changes (Compose's flattenFontStylesAndApply).
    let cuts = fonts.isEmpty ? [] : Set(fonts.flatMap { [$0.start, $0.end] }).sorted()
    for (a, b) in zip(cuts, cuts.dropFirst()) {
        var weight = st.role.weight, italic = st.role.italic, design = st.role.design, family = st.fontFamily, covered = false
        var synthesis = st.fontSynthesis
        for o in fonts where o.start <= a && o.end >= b {
            covered = true
            weight = o.item.fontWeight ?? weight
            switch o.item.fontFamily?.kind {
            case .system(let d)?: design = d; family = o.item.fontFamily?.isKept == true ? o.item.fontFamily : nil
            case .faces?, .loaded?: family = o.item.fontFamily
            case nil: break
            }
            if let f = o.item.fontStyle { italic = f == .italic }
            synthesis = o.item.fontSynthesis ?? synthesis
        }
        if covered {
            let drawn = FontFaces.drawn(family, weight: weight, italic: italic, synthesis)
            out += [Int32(a), Int32(b), 8, 0, 0, 0, Int32(drawn.weight.weight), drawn.italic ? 1 : 0, FontFaces.code(design, family, weight: weight, italic: italic)]
        }
    }
    return out
}

/// A path effect of a span's outline as words, in pixels.
func spanPathEffect(_ e: PathEffect, _ s: CGFloat) -> [Int32] {
    func bits(_ v: CGFloat) -> Int32 { Int32(bitPattern: Float(v).bitPattern) }
    switch e {
    case let .dash(intervals, phase): return [1, Int32(intervals.count), bits(phase * s)] + intervals.map { bits($0 * s) }
    case let .corner(radius): return [2, bits(radius * s)]
    case let .chain(outer, inner):
        let a = spanPathEffect(outer, s), b = spanPathEffect(inner, s)
        return a.isEmpty ? b : b.isEmpty ? a : [3] + a + b
    case let .stamped(shape, advance, phase, style):
        // The shape's outline after its length, as the recorder writes a path (Bridge.kt's spanPath).
        var path: [Int32] = []
        func point(_ p: CGPoint) { path += [bits(p.x * s), bits(p.y * s)] }
        for v in shape.path.cgPath.verbs {
            switch v {
            case .move(let a): path.append(0); point(a)
            case .line(let a): path.append(1); point(a)
            case let .quad(a, b): path.append(2); point(a); point(b)
            case let .cubic(a, b, c): path.append(3); point(a); point(b); point(c)
            case .close: path.append(4)
            }
        }
        return [4, bits(advance * s), bits(phase * s), style == .translate ? 0 : style == .rotate ? 1 : 2, Int32(path.count)] + path
    }
}

/// The paragraph's settings that Android alone reads, then records of what a span or the base style asks for beyond the
/// nine span words: (kind, start, end, values). An end of -1 is the base style, set on the paint.
/// Header: ellipsis (0 none, 1 end, 2 start, 3 middle), direction (0 left to right, 1 right to left, 2 first strong or left to
/// right, 3 first strong or right to left), hyphenation, break strategy, strictness, word break, first and rest indent,
/// which indents are in em, line height mode, the height to ellipsize in (-1 none).
func droidExtra(_ input: TextLayoutInput, _ s: CGFloat, maxHeight: Int32) -> [Int32] {
    let st = input.style, p = st.paragraph
    func bits(_ v: CGFloat) -> Int32 { Int32(bitPattern: Float(v).bitPattern) }
    let ellipsis: Int32 = input.overflow == .ellipsis ? 1 : input.overflow == .startEllipsis ? 2 : input.overflow == .middleEllipsis ? 3 : 0
    let rtl = input.layoutDirection == .rtl
    let direction: Int32
    switch p.textDirection {
    case .ltr: direction = 0
    case .rtl: direction = 1
    case .contentOrLtr: direction = 2
    case .contentOrRtl: direction = 3
    case .content: direction = rtl ? 3 : 2
    case .unspecified: direction = rtl ? 1 : 0
    }
    let line = p.lineBreak ?? .simple
    var first: Int32 = 0, rest: Int32 = 0, em: Int32 = 0
    if let t = p.textIndent, t.firstLine.isSpecified, t.restLine.isSpecified {
        first = bits(t.firstLine.isEm ? t.firstLine.value : t.firstLine.value * s); if t.firstLine.isEm { em |= 1 }
        rest = bits(t.restLine.isEm ? t.restLine.value : t.restLine.value * s); if t.restLine.isEm { em |= 2 }
    }
    let bulletRoom = bulletExtraIndent(input.text, 0, max(input.text.length, 1), indent: CGFloat(p.textIndent?.firstLine.toPoints(fontSize: st.size) ?? 0),
                                       fontSize: st.size)
    if bulletRoom > 0 {
        let a = p.textIndent?.firstLine.toPoints(fontSize: st.size) ?? 0, b = p.textIndent?.restLine.toPoints(fontSize: st.size) ?? 0
        first = bits((a + bulletRoom) * s); rest = bits((b + bulletRoom) * s); em = 0
    }
    var out: [Int32] = [ellipsis, direction, p.hyphens == .auto ? 1 : 0, Int32(line.strategy.rawValue), Int32(line.strictness.rawValue), Int32(line.wordBreak.rawValue),
                        first, rest, em, Int32((p.lineHeightStyle ?? .Default).mode.number), maxHeight]
    func record(_ kind: Int32, _ start: Int, _ end: Int, _ values: [Int32]) {
        out += [kind, Int32(start), Int32(end)] + values
    }
    func string(_ v: String) -> [Int32] { let u = v.utf16.prefix(500); return [Int32(u.count)] + u.map { Int32($0) } }
    func style(_ i: SpanStyle, _ a: Int, _ b: Int) {
        if let v = i.baselineShift, v.isSpecified, v.multiplier != 0 { record(2, a, b < 0 ? input.text.length : b, [bits(v.multiplier)]) }
        if let v = i.shadow, v != .None {
            record(3, a, b, [Int32(bitPattern: v.color.toArgb()), bits(v.offset.x), bits(v.offset.y), bits(v.blurRadius)])
        }
        if let v = i.fontFeatureSettings, b >= 0 || v != "" { record(4, a, b, string(v)) }
        if let v = i.localeList, !v.tags.isEmpty { record(5, a, b, string(v.tags.joined(separator: ","))) }
        if let v = i.textGeometricTransform, v != .None { record(10, a, b, [bits(v.scaleX), bits(v.skewX)]) }
        if b >= 0 {
            // ShaderBrushSpan: kind, tile modes, alpha, the gradient's places in pixels, colours and stops. An image (kind 3) has
            // where it starts and its scale for places and its own number for a colour. A runtime shader is only named here:
            // the recording sends it, with its uniforms (Recorder.addTextLayout).
            if let v = i.brush, v.kind == .shader, let shader = v.shader, shader.runs {
                record(11, a, b, [2, shader.id, bits(i.alpha ?? .nan)])
            }
            if let v = i.brush, v.kind == .image, let image = v.image {
                record(8, a, b, [10, 3, Int32(v.tileMode.rawValue | v.tileModeY.rawValue << 8), bits(i.alpha ?? .nan),
                                 bits(CGFloat(v.from.x) * s), bits(CGFloat(v.from.y) * s), bits(s / image.density), bits(0),
                                 1, image.id, bits(0)])
            }
            if let v = i.brush, v.kind == .linear || v.kind == .radial || v.kind == .sweep {
                let stops = v.stops ?? [ColorStop(0, v.start), ColorStop(1, v.end)]
                let places = [v.from.x, v.from.y, v.to.x, v.to.y].map { bits(CGFloat($0) * s) }
                var values: [Int32] = [v.kind == .linear ? 0 : v.kind == .radial ? 1 : 2, Int32(v.tileMode.rawValue | v.tileModeY.rawValue << 8),
                                       bits(i.alpha ?? .nan)] + places + [Int32(stops.count)]
                    + stops.map { Int32(bitPattern: $0.color.toArgb()) } + stops.map { bits(CGFloat($0.offset)) }
                // As Recorder.putGradient: the parts too where sRGB doesn't hold a colour.
                if stops.contains(where: \.color.isWideGamut) {
                    values += stops.flatMap { [$0.color.r, $0.color.g, $0.color.b, $0.color.a].map { Int32(bitPattern: $0.bitPattern) } }
                }
                record(8, a, b, [Int32(values.count)] + values)
            }
            // DrawStyleSpan.
            if let v = i.drawStyle {
                let st = v.strokeStyle, effect = st?.pathEffect.map { spanPathEffect($0, s) } ?? []
                record(9, a, b, [Int32(4 + effect.count), bits(st.map { $0.width * s } ?? -1), st?.cap == .round ? 1 : st?.cap == .square ? 2 : 0,
                                 st?.join == .round ? 1 : st?.join == .bevel ? 2 : 0, bits(st?.miter ?? 4)] + effect)
            }
            if i.fontSize.isEm { record(6, a, b, [bits(i.fontSize.value)]) }
            if i.letterSpacing.isSpecified { record(1, a, b, [i.letterSpacing.isEm ? 1 : 0, bits(i.letterSpacing.isEm ? i.letterSpacing.value : i.letterSpacing.value * s)]) }
        }
    }
    style(SpanStyle(fontFeatureSettings: st.fontFeatureSettings, baselineShift: st.baselineShift, shadow: st.shadow, localeList: st.localeList,
                    textGeometricTransform: st.textGeometricTransform), 0, -1)
    for r in input.text.spanStyles { style(r.item, r.start, r.end) }
    for l in input.text.linkAnnotations { if let i = l.item.styles?.style { style(i, l.start, l.end) } }
    for r in input.text.placeholders {
        let v = r.item
        func unit(_ u: TextUnit) -> [Int32] { [bits(u.isEm ? u.value : u.value * s), u.isEm ? 1 : 0] }
        record(7, r.start, r.end, unit(v.width) + unit(v.height) + [v.placeholderVerticalAlign.number])
    }
    return out
}
/// AndroidParagraphHelper: text that is surely one line takes its line height from the paragraph, not from a span
/// (AndroidParagraph.calculateLineHeight).
func singleLineRule(_ input: TextLayoutInput) -> Bool {
    let p = input.style.paragraph, text = input.text
    if input.softWrap || !text.placeholders.isEmpty || !text.bulletAnnotations.isEmpty { return false }
    if let t = p.textIndent, t != .None { return false }
    if let shift = input.style.baselineShift, shift.isSpecified, shift.multiplier != 0 { return false }
    if input.layoutDirection == .rtl || p.textDirection == .rtl || p.textDirection == .contentOrRtl { return false }
    var count = 0
    for u in text.text.utf16 {
        count += 1
        if count > 512 || u == 10 { return false }
        switch u {
        case 0x0590...0x08FF, 0x200E, 0x200F, 0x202A...0x202E, 0x2066...0x2069, 0xD800...0xDFFF, 0xFB1D...0xFDFF, 0xFE70...0xFEFE: return false
        default: break
        }
    }
    return !text.spanStyles.contains { r in
        let s = r.item
        return s.fontSize.isSpecified || s.fontFamily != nil || s.fontWeight != nil || s.fontStyle != nil || s.fontSynthesis != nil || s.fontFeatureSettings != nil
            || s.letterSpacing.isSpecified || s.baselineShift != nil || s.textGeometricTransform != nil || s.localeList != nil
    }
}
extension LineHeightStyle.Mode {
    var number: Int { switch self { case .fixed: return 0; case .minimum: return 1; case .tight: return 2; case .perLine: return 3 } }
}
extension PlaceholderVerticalAlign {
    /// PlaceholderSpan's ALIGN_ numbers.
    var number: Int32 {
        switch self { case .aboveBaseline: return 0; case .top: return 1; case .bottom: return 2; case .center: return 3; case .textTop: return 4; case .textBottom: return 5; case .textCenter: return 6 }
    }
}

public final class TextLayouter {
    public static let shared = TextLayouter()
    private var cache: [TextLayoutInput: TextLayoutResult] = [:]
    private var cachePrev: [TextLayoutInput: TextLayoutResult] = [:]
    var misses = 0
    /// The user's font size setting that the measured texts were made for.
    var fontScale: CGFloat = 1
    public func clear() { ParagraphLayoutCache.epoch &+= 1; cache.removeAll(); cachePrev.removeAll() }
    func override(_ d: Density) -> Float { d.fontScale == fontScale ? 0 : Float(d.fontScale) }
    public func layout(_ input: TextLayoutInput) -> TextLayoutResult {
        // After the layout: it is this text that may have found EmojiCompat still loading.
        defer { EmojiCompatStatus.observe() }
        if FontLoads.used { FontLoads.observe(input.style.fontFamily, input.text.spanStyles) }
        var key = input
        key.constraints.minH = 0
        // An ellipsis also cuts where the height does, when the text may have more than one line.
        let cutsAtHeight = input.overflow == .ellipsis && input.softWrap && input.maxLines > 1
        if !cutsAtHeight { key.constraints.maxH = .infinity }
        if let c = cache[key] ?? cachePrev[key] { cache[key] = c; return sized(c, input) }
        misses += 1
        if cache.count >= 1500 { cachePrev = cache; cache.removeAll(keepingCapacity: true) }
        if !input.text.paragraphStyles.isEmpty {
            let r = paragraphs(key)
            cache[key] = r
            return sized(r, input)
        }
        let s = textScale, w = key.constraints.maxW, wrap = input.softWrap && w.isFinite, st = input.style
        let ellipsis = input.overflow != .clip && input.overflow != .visible
        let maxHeight = cutsAtHeight && key.constraints.maxH.isFinite ? Int32((key.constraints.maxH * s).rounded(.down)) : -1
        let p = paragraphRequest(input, minWidth: key.constraints.minW, maxHeight: maxHeight)
        let span = p.span
        let m = measureText(input.text.text, p.size, p.weight, p.italic,
                            wrap || (ellipsis && w.isFinite) ? Int32((w * s).rounded(.down)) : -1, Int32(clamping: !input.softWrap && ellipsis ? 1 : max(1, input.maxLines)), ellipsis,
                            p.face, p.spans, p.look)
        let units = input.text.text.utf8.contains(10) ? Array(input.text.text.utf16) : []
        func newline(_ i: Int) -> Bool { i < units.count && units[i] == 10 }
        // StaticLayout keeps its own maxLines only when it ellipsizes: the other lines are cut here.
        let kept = Int(clamping: max(1, input.maxLines))
        let lines = m.lines.prefix(kept).enumerated().map { i, l in
            let flags = i < m.flags.count ? m.flags[i] : 0
            return LayoutLine(start: l.start, end: l.end, visibleEnd: l.end - (l.end > l.start && newline(l.end - 1) ? 1 : 0), base: 0, x: CGFloat(l.left) / s, width: CGFloat(l.width) / s,
                       top: CGFloat(l.top) / s, baseline: CGFloat(l.baseline) / s, bottom: CGFloat(l.bottom) / s, isEllipsized: flags & 1 != 0, rtl: flags & 2 != 0, paragraph: 0)
        }
        let size = CGSize(width: CGFloat(m.width) / s, height: lines.last?.bottom ?? 0)
        // The style's own colour is applied when drawing: kept in the layout, text would show the old one after a theme change.
        let spans = [ResolvedSpan(color: span?.color, background: nil, decoration: [], shadow: nil, baselineShift: 0)]
        let r = TextLayoutResult(input: key, size: size, paragraphSize: size, lines: lines, spans: spans, maxIntrinsicWidth: size.width, didExceedMaxLines: m.exceeded || m.lines.count > kept)
        // Lines that were wrapped or left out say nothing of the whole text's width: that is only measured when asked for.
        r.measuresIntrinsicWidth = m.lines.count > 1 || r.didExceedMaxLines
        let handle = TextHandle(m.id)
        // Kotlin answers from the start of the text on, for the ranges it could set.
        let places = input.text.placeholders.filter { $0.start >= 0 && $0.start < $0.end && $0.end <= input.text.length }.sorted { $0.start < $1.start }
        for (p, rect) in zip(places, m.placeholders) { handle.placeholders[p.start] = rect }
        handle.shaders = (input.text.spanStyles.map(\.item) + input.text.linkAnnotations.compactMap { $0.item.styles?.style })
            .compactMap { $0.brush?.kind == .shader ? $0.brush : nil }
        r.rendered = handle
        cache[key] = r
        return sized(r, input)
    }
    /// What Kotlin is told of a paragraph, to lay it out or to warm Android's word cache with it. `span`: the one style
    /// over the whole text, which is part of the base style.
    private func paragraphRequest(_ input: TextLayoutInput, minWidth: CGFloat, maxHeight: Int32)
        -> (size: Float, weight: Int32, italic: Bool, face: Int32, spans: [Int32], look: ParagraphLook, span: SpanStyle?) {
        let s = textScale, st = input.style
        // One style over the whole text is part of the base style; anything else becomes Android spans.
        let whole = input.text.linkAnnotations.isEmpty && input.text.spanStyles.count == 1 && input.text.spanStyles[0].start == 0 && input.text.spanStyles[0].end >= input.text.length
            && input.text.spanStyles[0].item.isColorOrWeight && st.background == nil && input.text.placeholders.isEmpty
        let span = whole ? input.text.spanStyles[0].item : nil
        var look = ParagraphLook(st, minWidth: minWidth, s, fontScale: input.fontScale)
        var styled = input
        if whole { styled.text = AnnotatedString(input.text.text) }
        look.extra = droidExtra(styled, s, maxHeight: maxHeight)
        if look.lineHeight > 0 && look.bits & 1 << 27 == 0 && singleLineRule(input) { look.bits |= 128 }
        let weight = span?.fontWeight ?? st.role.weight
        let drawn = FontFaces.drawn(st.fontFamily, weight: weight, italic: st.role.italic, st.fontSynthesis)
        return (Float(st.size * s), Int32(drawn.weight.weight), drawn.italic,
                FontFaces.code(st.role.design, st.fontFamily, weight: weight, italic: st.role.italic),
                whole ? [] : droidSpans(input.text, st, s), look, span)
    }
#if os(Android)
    /// BasicText.android.kt's BackgroundTextMeasurement: the text goes to Android as it will for its layout, and is
    /// measured on another thread. Nothing comes back and the cache here is not touched.
    func measureInBackground(_ input: TextLayoutInput, _ executor: TextMeasurementExecutor) {
        if input.text.paragraphStyles.isEmpty {
            let p = paragraphRequest(input, minWidth: 0, maxHeight: -1)
            warmText(executor.java, input.text.text, p.size, p.weight, p.italic, p.face, p.spans, p.look)
        } else {
            // MultiParagraphIntrinsics: each paragraph by itself.
            let ranges = paragraphRanges(input.text)
            for (a, b) in paragraphPieces(input.text.length, ranges) {
                measureInBackground(paragraphPiece(input, ranges, a, b, (0, .infinity), .max), executor)
            }
        }
    }
#endif
    private func paragraphRanges(_ text: AnnotatedString) -> [AnnotatedString.Range<ParagraphStyle>] {
        let length = text.length
        return text.paragraphStyles.filter { $0.start >= 0 && $0.start <= $0.end && $0.end <= length }
    }
    private func paragraphPieces(_ length: Int, _ ranges: [AnnotatedString.Range<ParagraphStyle>]) -> [(Int, Int)] {
        let cuts = Set([0, length] + ranges.flatMap { [$0.start, $0.end] }).sorted()
        return length == 0 ? [(0, 0)] : Array(zip(cuts, cuts.dropFirst()))
    }
    private func paragraphPiece(_ input: TextLayoutInput, _ ranges: [AnnotatedString.Range<ParagraphStyle>], _ a: Int, _ b: Int,
                                _ width: (CGFloat, CGFloat), _ maxLines: Int, _ maxH: CGFloat = .infinity) -> TextLayoutInput {
        var style = input.style
        for r in ranges where r.start <= a && r.end >= b { style = style.merge(r.item) }
        let cut = input.text.subSequence(a, b)
        var part = AnnotatedString(cut.text, spanStyles: cut.spanStyles, linkAnnotations: cut.linkAnnotations,
                                   bulletAnnotations: cut.bulletAnnotations)
        part.placeholders = cut.placeholders
        var i = TextLayoutInput(text: part, style: style, maxLines: maxLines, softWrap: input.softWrap, overflow: input.overflow,
                                constraints: Constraints(minW: width.0, maxW: width.1, minH: 0, maxH: maxH), layoutDirection: input.layoutDirection)
        i.fontScale = input.fontScale
        return i
    }
    /// Compose's MultiParagraph: the text cut where its paragraph styles begin and end, each piece laid out with its own
    /// style in the width they have together, one under the other until the lines run out.
    private func paragraphs(_ input: TextLayoutInput) -> TextLayoutResult {
        let length = input.text.length
        let ranges = paragraphRanges(input.text)
        func piece(_ a: Int, _ b: Int, _ width: (CGFloat, CGFloat), _ maxLines: Int, _ maxH: CGFloat = .infinity) -> TextLayoutInput {
            paragraphPiece(input, ranges, a, b, width, maxLines, maxH)
        }
        let pieces = paragraphPieces(length, ranges)
        let widest = pieces.map { layout(piece($0.0, $0.1, (0, .infinity), .max)).size.width }.max() ?? 0
        let most = input.softWrap || input.overflow != .clip && input.overflow != .visible ? input.constraints.maxW : .infinity
        let width = min(max(widest, input.constraints.minW), most)
        var lines: [LayoutLine] = [], parts: [(result: TextLayoutResult, start: Int, top: CGFloat)] = []
        var top: CGFloat = 0, exceeded = false
        for (n, (a, b)) in pieces.enumerated() {
            if lines.count >= input.maxLines { exceeded = true; break }
            // Each gets the height that is left (MultiParagraph), so an ellipsis cuts there.
            let left = input.constraints.maxH.isFinite ? max(0, input.constraints.maxH - top.rounded(.up)) : .infinity
            let r = layout(piece(a, b, (width, width), input.maxLines - lines.count, left))
            parts.append((r, a, top))
            lines += r.lines.map { l in
                LayoutLine(start: l.start + a, end: l.end + a, visibleEnd: l.visibleEnd + a, base: a, x: l.x, width: l.width, top: l.top + top,
                           baseline: l.baseline + top, bottom: l.bottom + top, isEllipsized: l.isEllipsized, rtl: l.rtl, paragraph: n)
            }
            top += r.paragraphSize.height
            if r.didExceedMaxLines { exceeded = true; break }
        }
        let size = CGSize(width: width, height: top)
        let spans = [ResolvedSpan(color: nil, background: nil, decoration: [], shadow: nil, baselineShift: 0)]
        let out = TextLayoutResult(input: input, size: size, paragraphSize: size, lines: lines, spans: spans, maxIntrinsicWidth: widest, didExceedMaxLines: exceeded)
        let handle = TextHandle(-1)
        handle.parts = parts
        out.rendered = handle
        return out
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
        if size == r.size && input.style.drawEquals(r.layoutInput.style) { return r }
        // As wide as asked for at least (TextDelegate.layoutText's coerceIn), whatever the text takes.
        let paragraph = CGSize(width: max(r.paragraphSize.width, input.constraints.minW), height: r.paragraphSize.height)
        let a = TextLayoutResult(input: input, size: size, paragraphSize: paragraph, lines: r.lines, spans: r.spans,
                                 maxIntrinsicWidth: r.knownIntrinsicWidth, didExceedMaxLines: r.didExceedMaxLines)
        a.measuresIntrinsicWidth = r.measuresIntrinsicWidth
        a.rendered = r.rendered
        return a
    }
    public func minIntrinsicWidth(text: AnnotatedString, style: TextStyle) -> CGFloat {
        if FontLoads.used { FontLoads.observe(style.fontFamily, text.spanStyles) }
        return layout(TextLayoutInput(text: text, style: style, constraints: Constraints())).longestWord
    }
}
#endif
