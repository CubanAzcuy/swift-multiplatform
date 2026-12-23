#if canImport(UIKit)
import UIKit
import CoreText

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
        a.text == b.text && a.style.layoutEquals(b.style) && a.maxLines == b.maxLines && a.minLines == b.minLines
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
    let ctLine: CTLine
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
    var rendered: RenderedText?

    public var hasVisualOverflow: Bool { didOverflowWidth || didOverflowHeight }

    /// Compose's `placeholderRects`: where each inline-content placeholder landed (nil when cut off by
    /// maxLines/ellipsis), in text coordinates, in `text.placeholders` order.
    public lazy var placeholderRects: [CGRect?] = layoutInput.text.placeholders.map { ph in
        guard !lines.isEmpty, ph.start < length else { return nil }
        let li = getLineForOffset(ph.start)
        let line = lines[li]
        if ph.start >= line.visibleEnd && li == lines.count - 1 && (line.isEllipsized || didExceedMaxLines) { return nil }
        let m = TextLayouter.placeholderMetrics(ph.item, style: layoutInput.style)
        let x = getHorizontalPosition(ph.start)
        return CGRect(x: line.rtl ? x - m.width : x, y: line.baseline - m.ascent, width: m.width, height: m.height)
    }
    public var lineCount: Int { lines.count }
    public var firstBaseline: CGFloat { lines.first?.baseline ?? 0 }
    public var lastBaseline: CGFloat { lines.last?.baseline ?? 0 }
    public var multiParagraphWidth: CGFloat { paragraphSize.width }

    private var length: Int { layoutInput.text.length }

    public func getLineStart(_ line: Int) -> Int { lines[line].start }
    public func getLineEnd(_ line: Int, visibleEnd: Bool = false) -> Int { visibleEnd ? lines[line].visibleEnd : lines[line].end }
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
        guard !lines.isEmpty else { return .ltr }
        let l = lines[getLineForOffset(offset)]
        for run in (CTLineGetGlyphRuns(l.ctLine) as? [CTRun]) ?? [] {
            let r = CTRunGetStringRange(run)
            if offset - l.base >= r.location && offset - l.base < r.location + r.length {
                return CTRunGetStatus(run).contains(.rightToLeft) ? .rtl : .ltr
            }
        }
        return l.rtl ? .rtl : .ltr
    }

    /// x of the caret before `offset` (Compose's `getHorizontalPosition`).
    public func getHorizontalPosition(_ offset: Int, usePrimaryDirection: Bool = true) -> CGFloat {
        guard !lines.isEmpty else { return 0 }
        let li = getLineForOffset(offset)
        let l = lines[li]
        if offset >= l.end && li == lines.count - 1 || offset >= l.visibleEnd && l.visibleEnd < l.end && offset >= l.end {
            return l.rtl ? l.x : l.x + l.width
        }
        var secondary: CGFloat = 0
        let primary = CTLineGetOffsetForStringIndex(l.ctLine, offset - l.base, &secondary)
        return l.x + (usePrimaryDirection ? primary : secondary)
    }

    /// Character offset nearest to `position` (Compose's `getOffsetForPosition`).
    public func getOffsetForPosition(_ position: CGPoint) -> Int {
        guard !lines.isEmpty else { return 0 }
        let l = lines[getLineForVerticalPosition(position.y)]
        let i = CTLineGetStringIndexForPosition(l.ctLine, CGPoint(x: position.x - l.x, y: 0))
        if i == kCFNotFound { return l.start }
        return Swift.min(Swift.max(i + l.base, l.start), l.visibleEnd)
    }

    public func getBoundingBox(_ offset: Int) -> CGRect {
        guard !lines.isEmpty else { return .zero }
        let li = getLineForOffset(offset)
        let l = lines[li]
        let x1 = getHorizontalPosition(offset)
        let next = Swift.min(offset + 1, l.end)
        var x2 = next == offset ? x1 : l.x + CTLineGetOffsetForStringIndex(l.ctLine, next - l.base, nil)
        if next >= l.visibleEnd && offset < l.visibleEnd && !l.rtl { x2 = Swift.max(x2, l.x + l.width) }
        return CGRect(x: Swift.min(x1, x2), y: l.top, width: abs(x2 - x1), height: l.bottom - l.top)
    }

    public func getCursorRect(_ offset: Int) -> CGRect {
        guard !lines.isEmpty else { return CGRect(x: 0, y: 0, width: 0, height: size.height) }
        let l = lines[getLineForOffset(Swift.min(offset, length))]
        let x = getHorizontalPosition(offset)
        return CGRect(x: x, y: l.top, width: 0, height: l.bottom - l.top)
    }

    /// Selection highlight rects (one per line segment; bidi runs are split correctly by CoreText offsets).
    public func getSelectionRects(_ start: Int, _ end: Int) -> [CGRect] {
        let a = Swift.min(start, end), b = Swift.max(start, end)
        guard a < b else { return [] }
        var out: [CGRect] = []
        for l in lines where l.end > a && l.start < b {
            let s = Swift.max(a, l.start), e = Swift.min(b, l.end)
            // Walk runs so mixed-direction lines highlight each run's slice.
            for run in (CTLineGetGlyphRuns(l.ctLine) as? [CTRun]) ?? [] {
                let r = CTRunGetStringRange(run)
                let rs = r.location + l.base, re = rs + r.length
                let os = Swift.max(s, rs), oe = Swift.min(e, re)
                guard os < oe else { continue }
                let x1 = CTLineGetOffsetForStringIndex(l.ctLine, os - l.base, nil)
                var x2 = CTLineGetOffsetForStringIndex(l.ctLine, oe - l.base, nil)
                if oe >= l.visibleEnd && !CTRunGetStatus(run).contains(.rightToLeft) { x2 = Swift.max(x2, l.width) }
                out.append(CGRect(x: l.x + Swift.min(x1, x2), y: l.top, width: abs(x2 - x1), height: l.bottom - l.top))
            }
            if e >= l.end && l.end > l.visibleEnd && b > l.visibleEnd {   // selected newline: a small tail
                out.append(CGRect(x: l.rtl ? l.x - 4 : l.x + l.width, y: l.top, width: 4, height: l.bottom - l.top))
            }
        }
        return out
    }

    public func getPathForRange(_ start: Int, _ end: Int) -> Path {
        let p = Path()
        for r in getSelectionRects(start, end) { p.addRect(r) }
        return p
    }

    /// Compose's `getWordBoundary(offset)`.
    public func getWordBoundary(_ offset: Int) -> TextRange {
        let ns = layoutInput.text.text as NSString
        guard ns.length > 0 else { return TextRange(0) }
        let o = Swift.min(Swift.max(0, offset), ns.length)
        var found = TextRange(o)
        ns.enumerateSubstrings(in: NSRange(location: 0, length: ns.length), options: [.byWords, .substringNotRequired]) { _, r, _, stop in
            if o >= r.location && o <= r.location + r.length { found = TextRange(r.location, r.location + r.length); stop.pointee = true }
            else if r.location > o { stop.pointee = true }
        }
        return found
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

// MARK: - Fonts

/// Resolves span font attributes to CTFonts (system designs, bundled faces, features, variations).
final class FontResolver {
    static let shared = FontResolver()
    private struct Key: Hashable {
        let size: CGFloat; let weight: Int; let italic: Bool; let family: FontFamily; let features: String?
        let bold: Bool; let language: String?
    }
    private var cache: [Key: CTFont] = [:]
    private var registered: Set<URL> = []
    private var namesByURL: [URL: [String]] = [:]

    func reset() { cache.removeAll() }

    func font(size: CGFloat, weight: FontWeight, italic: Bool, family: FontFamily, features: String?,
              language: String? = nil) -> CTFont {
        let bold = BoldText.isOn
        let key = Key(size: size, weight: weight.weight, italic: italic, family: family, features: features, bold: bold,
                      language: language)
        if let f = cache[key] { return f }
        let w: FontWeight
        if case .system(let design) = family.kind { w = BoldText.weight(weight, design) } else { w = BoldText.weight(weight, nil) }
        var ui: UIFont
        switch family.kind {
        case .system(let design):
            ui = systemUIFont(size: size, weight: w, italic: italic, design: design)
        case .faces(let faces):
            ui = face(faces, weight: w, italic: italic, size: size)
        }
        var ct = ui as CTFont
        if let features, !features.isEmpty {
            let settings = Self.parseFeatures(features)
            if !settings.isEmpty {
                let attrs: [CFString: Any] = [kCTFontFeatureSettingsAttribute: settings]
                // CTFontCreateCopyWithAttributes clones the CTFont in place. Re-creating from a copied
                // descriptor would re-resolve the private ".SFUI"/".SFCompact" name; CoreText rejects client
                // requests for dot-prefixed names and falls back to TimesNewRomanPSMT.
                ct = CTFontCreateCopyWithAttributes(ct, size, nil, CTFontDescriptorCreateWithAttributes(attrs as CFDictionary))
            }
        }
        if let language {
            // Language-specific fallback (e.g. Hiragino for ja vs PingFang for zh on unified Han).
            let cascade = CTFontCopyDefaultCascadeListForLanguages(ct, [language] as CFArray)
            if let cascade {
                let attrs: [CFString: Any] = [kCTFontCascadeListAttribute: cascade]
                ct = CTFontCreateCopyWithAttributes(ct, size, nil, CTFontDescriptorCreateWithAttributes(attrs as CFDictionary))
            }
        }
        cache[key] = ct
        return ct
    }

    private func face(_ faces: [Font], weight: FontWeight, italic: Bool, size: CGFloat) -> UIFont {
        guard !faces.isEmpty else { return .systemFont(ofSize: size) }
        // Compose's FontMatcher: same style first, then the closest weight (ties prefer heavier for >= 400).
        let style: FontStyle = italic ? .italic : .normal
        let pool = faces.filter { $0.style == style }.isEmpty ? faces : faces.filter { $0.style == style }
        let best = pool.min { a, b in
            let da = abs(a.weight.weight - weight.weight), db = abs(b.weight.weight - weight.weight)
            return da != db ? da < db : (weight.weight >= 400 ? a.weight > b.weight : a.weight < b.weight)
        }!
        var name: String?
        switch best.source {
        case .name(let n): name = n
        case .file(let url): name = register(url).first
        }
        // Never hand a dot-prefixed private PostScript name to UIFont(name:) (TimesNewRomanPSMT fallback).
        var ui = name.flatMap { $0.hasPrefix(".") ? nil : UIFont(name: $0, size: size) }
                      ?? .systemFont(ofSize: size, weight: weight.uiWeight)
        if !best.variationSettings.isEmpty {
            var variation: [NSNumber: CGFloat] = [:]
            for (tag, v) in best.variationSettings {
                let code = tag.utf8.prefix(4).reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
                variation[NSNumber(value: code)] = v
            }
            let d = ui.fontDescriptor.addingAttributes([UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): variation])
            ui = UIFont(descriptor: d, size: size)
        }
        if italic && best.style != .italic {   // synthesize oblique like Android's FontSynthesis
            var m = CGAffineTransform(a: 1, b: 0, c: 0.2, d: 1, tx: 0, ty: 0)
            ui = CTFontCreateCopyWithAttributes(ui as CTFont, size, &m, nil) as UIFont
        }
        return ui
    }

    /// Registers a font file once; returns its PostScript names.
    @discardableResult
    func register(_ url: URL) -> [String] {
        if let n = namesByURL[url] { return n }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        let descs = (CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor]) ?? []
        let names = descs.compactMap { CTFontDescriptorCopyAttribute($0, kCTFontNameAttribute) as? String }
        namesByURL[url] = names
        registered.insert(url)
        return names
    }

    /// "tnum, smcp, liga 0, ss01=1" → OpenType feature settings.
    static func parseFeatures(_ s: String) -> [[CFString: Any]] {
        s.split(separator: ",").compactMap { item in
            let parts = item.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "\"", with: "")
                .replacingOccurrences(of: "'", with: "").split(whereSeparator: { $0 == " " || $0 == "=" })
            guard let tag = parts.first, tag.count == 4 else { return nil }
            var value = 1
            if parts.count > 1 { value = parts[1] == "off" ? 0 : (parts[1] == "on" ? 1 : Int(parts[1]) ?? 1) }
            return [kCTFontOpenTypeFeatureTag: String(tag), kCTFontOpenTypeFeatureValue: value]
        }
    }
}

// MARK: - Layout

/// Lays out text (Compose's TextDelegate / MultiParagraph) with a two-generation result cache.
public final class TextLayouter {
    public static let shared = TextLayouter()
    private var cache: [TextLayoutInput: TextLayoutResult] = [:]
    private var cachePrev: [TextLayoutInput: TextLayoutResult] = [:]
    private let limit = 1500
    private struct IntrinsicKey: Hashable { let text: AnnotatedString; let size: CGFloat; let role: FontRole
        let family: FontFamily?; let spacing: TextUnit; let features: String?; let paragraph: ParagraphStyle }
    private var minIntrinsics: [IntrinsicKey: CGFloat] = [:]

    public func clear() {
        cache.removeAll(); cachePrev.removeAll(); minIntrinsics.removeAll(); attrCache.removeAll(); FontResolver.shared.reset()
    }

    public func layout(_ input: TextLayoutInput) -> TextLayoutResult {
        // Height only matters for ellipsis; width only when wrapping/ellipsizing. Normalizing the key lets a
        // text measured under different irrelevant constraints (Row/Column passes, intrinsics) hit the cache.
        var key = input
        let ellipsis = input.overflow != .clip && input.overflow != .visible
        if !ellipsis { key.constraints.minH = 0; key.constraints.maxH = .infinity }
        if !(input.softWrap || ellipsis) && key.constraints.minW < key.constraints.maxW { key.constraints.maxW = .infinity }
        let r: TextLayoutResult
        if let c = cache[key] { r = c }
        else if let c = cachePrev[key] { cache[key] = c; r = c }
        else {
            r = Self.compute(key)
            if cache.count >= limit { cachePrev = cache; cache.removeAll(keepingCapacity: true) }
            cache[key] = r
        }
        if key.constraints == input.constraints { return r }
        // Re-apply the real constraints to the size (Compose's constraints.constrain(paragraph size)).
        let size = input.constraints.constrain(CGSize(width: PixelGrid.ceil(r.paragraphSize.width), height: PixelGrid.ceil(r.paragraphSize.height)))
        if size == r.size { return r }
        let adj = TextLayoutResult(input: input, size: size, paragraphSize: r.paragraphSize, lines: r.lines, spans: r.spans,
                                   maxIntrinsicWidth: r.maxIntrinsicWidth, didExceedMaxLines: r.didExceedMaxLines)
        adj.rendered = r.rendered
        return adj
    }

    // Attributed strings per (text, style) so re-layouts at new widths skip span resolution.
    private struct AttrKey: Hashable { let text: AnnotatedString; let size: CGFloat; let role: FontRole
        let family: FontFamily?; let spacing: TextUnit; let features: String?; let shift: BaselineShift?
        let deco: TextDecoration?; let bg: Color?; let shadow: Shadow?; let color: Color?; let locale: LocaleList? }
    private var attrCache: [AttrKey: (NSMutableAttributedString, [ResolvedSpan])] = [:]
    func cachedAttributed(_ text: AnnotatedString, style: TextStyle) -> (NSMutableAttributedString, [ResolvedSpan]) {
        let k = AttrKey(text: text, size: style.size, role: style.role, family: style.fontFamily, spacing: style.letterSpacing,
                        features: style.fontFeatureSettings, shift: style.baselineShift, deco: style.textDecoration,
                        bg: style.background, shadow: style.shadow, color: style.color, locale: style.localeList)
        if let v = attrCache[k] { return v }
        let v = Self.attributed(text, style: style)
        if attrCache.count > 3000 { attrCache.removeAll(keepingCapacity: true) }
        attrCache[k] = v
        return v
    }

    /// TextAutoSize: binary search over the steps for the largest size without visual overflow.
    public func layout(_ input: TextLayoutInput, autoSize: TextAutoSize) -> TextLayoutResult {
        guard case let .stepBased(minS, maxS, step) = autoSize, maxS > minS else { return layout(input) }
        let steps = Int(((maxS - minS) / step).rounded(.down))
        func at(_ i: Int) -> TextLayoutResult {
            var inp = input
            inp.style.size = minS + CGFloat(i) * step
            if inp.overflow == .visible || inp.overflow == .clip { }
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

    /// Widest unbreakable word (Compose's minIntrinsicWidth).
    public func minIntrinsicWidth(text: AnnotatedString, style: TextStyle) -> CGFloat {
        let key = IntrinsicKey(text: text, size: style.size, role: style.role, family: style.fontFamily,
                               spacing: style.letterSpacing, features: style.fontFeatureSettings, paragraph: style.paragraph)
        if let v = minIntrinsics[key] { return v }
        let (attr, _) = Self.attributed(text, style: style)
        let ns = text.text as NSString
        var widest: CGFloat = 0
        var start = -1
        func flush(_ end: Int) {
            guard start >= 0, end > start else { return }
            let line = CTLineCreateWithAttributedString(attr.attributedSubstring(from: NSRange(location: start, length: end - start)))
            widest = max(widest, CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)))
            start = -1
        }
        for i in 0..<ns.length {
            let c = ns.character(at: i)
            if c == 32 || c == 10 || c == 9 || c == 13 || c == 0x2029 { flush(i) } else if start < 0 { start = i }
        }
        flush(ns.length)
        let indent = style.paragraph.textIndent.map { max($0.firstLine.toPoints(fontSize: style.size) ?? 0, $0.restLine.toPoints(fontSize: style.size) ?? 0) } ?? 0
        let v = PixelGrid.ceil(widest + indent)
        if minIntrinsics.count > 2000 { minIntrinsics.removeAll() }
        minIntrinsics[key] = v
        return v
    }

    /// Where UIKit's text system starts each line of a paragraph.
    private static func standardBreaks(_ text: NSAttributedString, width: CGFloat, first: CGFloat, rest: CGFloat, rtl: Bool) -> [Int]? {
        let copy = NSMutableAttributedString(attributedString: text), all = NSRange(location: 0, length: text.length)
        let p = NSMutableParagraphStyle()
        p.lineBreakStrategy = .standard; p.baseWritingDirection = rtl ? .rightToLeft : .leftToRight
        p.firstLineHeadIndent = first; p.headIndent = rest
        copy.removeAttribute(.init(kCTParagraphStyleAttributeName as String), range: all)
        copy.addAttribute(.paragraphStyle, value: p, range: all)
        let storage = NSTextContentStorage(), manager = NSTextLayoutManager(), container = NSTextContainer(size: CGSize(width: width, height: 0))
        container.lineFragmentPadding = 0
        storage.addTextLayoutManager(manager); manager.textContainer = container
        storage.attributedString = copy
        var starts: [Int] = [], paragraphs = 0
        manager.enumerateTextLayoutFragments(from: nil, options: .ensuresLayout) { f in
            paragraphs += 1
            starts += f.textLineFragments.map { $0.characterRange.location }
            return true
        }
        return paragraphs == 1 ? starts : nil
    }

    static let spanKey = NSAttributedString.Key("MCSpan")

    /// Builds the attributed string: fonts, kerning (letterSpacing) and span indices.
    static func attributed(_ text: AnnotatedString, style: TextStyle) -> (NSMutableAttributedString, [ResolvedSpan]) {
        let ns = text.text as NSString
        // The style's own colour is applied when drawing: kept in the layout, text would show the old one after a theme
        // change (a new colour alone needs no new layout), and `color` would lose to it.
        var base = style.spanStyle
        base.color = nil
        var spans: [ResolvedSpan] = []
        var spanIndex: [ResolvedSpan: Int] = [:]
        let out = NSMutableAttributedString(string: text.text)

        func apply(_ s: SpanStyle, _ range: NSRange) {
            let size = s.fontSize.toPoints(fontSize: style.size) ?? style.size
            let family: FontFamily = s.fontFamily ?? FontFamily(design: style.role.design)
            let font = FontResolver.shared.font(size: size, weight: s.fontWeight ?? style.role.weight,
                                                italic: (s.fontStyle ?? (style.role.italic ? .italic : .normal)) == .italic,
                                                family: family, features: s.fontFeatureSettings,
                                                language: s.localeList?.tags.first)
            var attrs: [NSAttributedString.Key: Any] = [.init(kCTFontAttributeName as String): font]
            if let ls = s.letterSpacing.toPoints(fontSize: size), ls != 0 { attrs[.init(kCTKernAttributeName as String)] = ls }
            if let lang = s.localeList?.tags.first { attrs[.init(kCTLanguageAttributeName as String)] = lang }
            let rs = ResolvedSpan(color: s.color, background: s.background, decoration: s.textDecoration ?? .none,
                                  shadow: s.shadow, baselineShift: (s.baselineShift?.multiplier ?? 0) * size)
            let idx: Int
            if let i = spanIndex[rs] { idx = i } else { idx = spans.count; spans.append(rs); spanIndex[rs] = idx }
            attrs[spanKey] = idx
            out.setAttributes(attrs, range: range)
        }

        let linkSpans: [AnnotatedString.Range<SpanStyle>] = text.linkAnnotations.compactMap { l in
            let st = l.item.styles?.style ?? SpanStyle(color: nil, textDecoration: .underline)
            return AnnotatedString.Range(st, start: l.start, end: l.end)
        }
        let all = text.spanStyles + linkSpans
        if all.isEmpty {
            apply(base, NSRange(location: 0, length: ns.length))
        } else {
            var cuts = Set([0, ns.length])
            for r in all { cuts.insert(max(0, min(ns.length, r.start))); cuts.insert(max(0, min(ns.length, r.end))) }
            let sorted = cuts.sorted()
            for i in 0..<(sorted.count - 1) {
                let a = sorted[i], b = sorted[i + 1]
                guard b > a else { continue }
                var s = base
                for r in all where r.start <= a && r.end >= b { s = s.merge(r.item) }
                apply(s, NSRange(location: a, length: b - a))
            }
        }
        if ns.length == 0 { apply(base, NSRange(location: 0, length: 0)) }
        // Inline content: the first character carries a run delegate with the placeholder's size, the rest
        // of the range collapses to zero width; all of it is hidden when drawn.
        for ph in text.placeholders {
            let a = max(0, ph.start), b = min(ns.length, ph.end)
            guard b > a else { continue }
            let m = placeholderMetrics(ph.item, style: style)
            out.addAttribute(.init(kCTRunDelegateAttributeName as String), value: runDelegate(m.width, m.ascent, m.descent),
                             range: NSRange(location: a, length: 1))
            if b - a > 1 {
                out.addAttribute(.init(kCTRunDelegateAttributeName as String), value: runDelegate(0, 0, 0),
                                 range: NSRange(location: a + 1, length: b - a - 1))
            }
            out.addAttribute(placeholderKey, value: true, range: NSRange(location: a, length: b - a))
        }
        return (out, spans)
    }

    static let placeholderKey = NSAttributedString.Key("MCPlaceholder")

    /// Size and baseline-relative extent of a placeholder (Compose's PlaceholderVerticalAlign rules).
    static func placeholderMetrics(_ p: Placeholder, style: TextStyle) -> (width: CGFloat, height: CGFloat, ascent: CGFloat, descent: CGFloat) {
        let size = style.size
        let w = p.width.toPoints(fontSize: size) ?? size, h = p.height.toPoints(fontSize: size) ?? size
        let f = UIFont.systemFont(ofSize: size)
        let asc = f.ascender, desc = -f.descender
        switch p.placeholderVerticalAlign {
        case .aboveBaseline: return (w, h, h, 0)
        case .top, .textTop: return (w, h, asc, max(0, h - asc))
        case .bottom, .textBottom: return (w, h, max(0, h - desc), desc)
        case .center, .textCenter:
            let mid = (asc - desc) / 2
            return (w, h, mid + h / 2, max(0, h / 2 - mid))
        }
    }

    private final class RunBox { let w, a, d: CGFloat; init(_ w: CGFloat, _ a: CGFloat, _ d: CGFloat) { self.w = w; self.a = a; self.d = d } }
    private static func runDelegate(_ w: CGFloat, _ a: CGFloat, _ d: CGFloat) -> CTRunDelegate {
        var cb = CTRunDelegateCallbacks(
            version: kCTRunDelegateVersion1,
            dealloc: { Unmanaged<RunBox>.fromOpaque($0).release() },
            getAscent: { Unmanaged<RunBox>.fromOpaque($0).takeUnretainedValue().a },
            getDescent: { Unmanaged<RunBox>.fromOpaque($0).takeUnretainedValue().d },
            getWidth: { Unmanaged<RunBox>.fromOpaque($0).takeUnretainedValue().w })
        return CTRunDelegateCreate(&cb, Unmanaged.passRetained(RunBox(w, a, d)).toOpaque())!
    }

    private struct Para { let start: Int; let end: Int; let style: ParagraphStyle; let next: Int }

    /// Paragraph ranges: hard breaks plus ParagraphStyle boundaries (as Compose's MultiParagraph).
    private static func paragraphs(_ text: AnnotatedString, base: ParagraphStyle) -> [Para] {
        let ns = text.text as NSString
        var cuts: [(Int, Int)] = []   // (end of content, start of next)
        var i = 0
        while i < ns.length {
            let c = ns.character(at: i)
            if c == 10 || c == 0x2029 || c == 0x2028 { cuts.append((i, i + 1)) }
            else if c == 13 { let n = (i + 1 < ns.length && ns.character(at: i + 1) == 10) ? 2 : 1; cuts.append((i, i + n)); i += n - 1 }
            i += 1
        }
        var bounds = Set<Int>()
        for p in text.paragraphStyles { bounds.insert(p.start); bounds.insert(p.end) }
        var result: [Para] = []
        var start = 0
        func style(_ a: Int, _ b: Int) -> ParagraphStyle {
            var s = base
            for p in text.paragraphStyles where p.start <= a && p.end >= b && p.end > p.start { s = s.merge(p.item) }
            return s
        }
        var cutIdx = 0
        while true {
            let hard = cutIdx < cuts.count ? cuts[cutIdx] : (ns.length, ns.length + 1)
            if let soft = bounds.filter({ $0 > start && $0 < hard.0 }).min() {
                result.append(Para(start: start, end: soft, style: style(start, soft), next: soft))
                start = soft
                continue
            }
            result.append(Para(start: start, end: min(hard.0, ns.length), style: style(start, max(start, hard.0)), next: hard.1))
            if hard.1 > ns.length { break }
            start = hard.1
            cutIdx += 1
            if start == ns.length { result.append(Para(start: start, end: start, style: style(start, start), next: start + 1)); break }
        }
        return result
    }

    static func firstStrongRTL(_ ns: NSString, _ a: Int, _ b: Int) -> Bool? {
        var i = a
        while i < b {
            let c = ns.character(at: i)
            if (0x0590...0x08FF).contains(c) || (0xFB1D...0xFDFF).contains(c) || (0xFE70...0xFEFF).contains(c) { return true }
            if (0x41...0x5A).contains(c) || (0x61...0x7A).contains(c) || (0xC0...0x24F).contains(c)
                || (0x370...0x58F).contains(c) || (0x900...0x1FFF).contains(c) || (0x3040...0x9FFF).contains(c)
                || (0xAC00...0xD7AF).contains(c) { return false }
            i += 1
        }
        return nil
    }

    static func compute(_ input: TextLayoutInput) -> TextLayoutResult {
        let style = input.style
        let text = input.text
        let ns = text.text as NSString
        let (attr, spans) = TextLayouter.shared.cachedAttributed(text, style: style)
        let c = input.constraints
        let ellipsis = input.overflow != .clip && input.overflow != .visible
        let widthMatters = input.softWrap || ellipsis
        let wrapWidth: CGFloat = widthMatters && c.maxW.isFinite ? c.maxW : .greatestFiniteMagnitude
        let paras = paragraphs(text, base: style.paragraph)

        struct Raw { let line: CTLine; let start, end, visibleEnd, base: Int; let width, asc, desc, lead: CGFloat
            let indent: CGFloat; let rtl: Bool; let para: Int; let lastInPara: Bool; var ellipsized: Bool; let justify: Bool
            let lineHeight: CGFloat?; let lhStyle: LineHeightStyle }
        var raws: [Raw] = []
        var maxIntrinsic: CGFloat = 0
        var exceeded = false
        let maxLines = input.maxLines
        let maxHeight = ellipsis && c.maxH.isFinite ? c.maxH : CGFloat.greatestFiniteMagnitude
        var usedHeight: CGFloat = 0
        let defaultFont = FontResolver.shared.font(size: style.size, weight: style.role.weight, italic: style.role.italic,
                                                   family: style.fontFamily ?? FontFamily(design: style.role.design),
                                                   features: style.fontFeatureSettings)

        paraLoop: for (pi, p) in paras.enumerated() {
            let ps = p.style
            let rtl: Bool = {
                switch ps.textDirection {
                case .ltr: return false
                case .rtl: return true
                case .contentOrRtl: return firstStrongRTL(ns, p.start, p.end) ?? true
                case .contentOrLtr: return firstStrongRTL(ns, p.start, p.end) ?? false
                default: return firstStrongRTL(ns, p.start, p.end) ?? (input.layoutDirection == .rtl)
                }
            }()
            let fontSize = style.size
            let firstIndent = ps.textIndent?.firstLine.toPoints(fontSize: fontSize) ?? 0
            let restIndent = ps.textIndent?.restLine.toPoints(fontSize: fontSize) ?? 0
            let lh = ps.lineHeight.toPoints(fontSize: fontSize)
            let lhs = ps.lineHeightStyle ?? .Default
            let sub = NSMutableAttributedString(attributedString: attr.attributedSubstring(from: NSRange(location: p.start, length: p.end - p.start)))
            var dir: CTWritingDirection = rtl ? .rightToLeft : .leftToRight
            let pstyle = withUnsafeBytes(of: &dir) { buf -> CTParagraphStyle in
                var setting = CTParagraphStyleSetting(spec: .baseWritingDirection, valueSize: MemoryLayout<CTWritingDirection>.size,
                                                      value: buf.baseAddress!)
                return CTParagraphStyleCreate(&setting, 1)
            }
            sub.addAttribute(.init(kCTParagraphStyleAttributeName as String), value: pstyle, range: NSRange(location: 0, length: sub.length))

            func metrics(_ line: CTLine) -> (CGFloat, CGFloat, CGFloat, CGFloat) {
                var a: CGFloat = 0, d: CGFloat = 0, l: CGFloat = 0
                let w = CGFloat(CTLineGetTypographicBounds(line, &a, &d, &l))
                if CTLineGetGlyphCount(line) == 0 {
                    a = CTFontGetAscent(defaultFont); d = CTFontGetDescent(defaultFont); l = CTFontGetLeading(defaultFont)
                }
                return (w, a, d, l)
            }

            let full = CTLineCreateWithAttributedString(sub)
            let (fullW, _, _, _) = metrics(full)
            let fullTrailing = CGFloat(CTLineGetTrailingWhitespaceWidth(full))
            maxIntrinsic = max(maxIntrinsic, fullW + firstIndent)

            func visibleEnd(_ a: Int, _ b: Int) -> Int {
                var e = b
                while e > a, let u = Optional(ns.character(at: e - 1)), u == 32 || u == 9 || u == 10 || u == 13 || u == 0x2029 { e -= 1 }
                return e
            }

            func emit(_ line: CTLine, _ s: Int, _ e: Int, indent: CGFloat, last: Bool, base: Int? = nil) -> Bool {
                if raws.count >= maxLines { exceeded = true; return false }
                let (w, a, d, l) = metrics(line)
                let trailing = CGFloat(CTLineGetTrailingWhitespaceWidth(line))
                let h = lh ?? (a + d + l + (raws.isEmpty ? 0 : style.lineGap))
                if !raws.isEmpty && usedHeight + h > maxHeight + 0.5 { exceeded = true; return false }
                usedHeight += h
                raws.append(Raw(line: line, start: s, end: e, visibleEnd: visibleEnd(s, min(e, p.end)), base: base ?? p.start,
                                width: w - trailing, asc: a, desc: d, lead: l, indent: indent, rtl: rtl, para: pi,
                                lastInPara: last, ellipsized: false, justify: ps.textAlign == .justify && !last,
                                lineHeight: lh, lhStyle: lhs))
                return true
            }

            let end = pi == paras.count - 1 ? p.end : min(p.next, ns.length)
            if fullW - fullTrailing + firstIndent <= wrapWidth || p.end == p.start {
                if !emit(full, p.start, end, indent: firstIndent, last: true) { break paraLoop }
            } else {
                let ts = CTTypesetterCreateWithAttributedString(sub)
                let subNS = sub.string as NSString
                let hyphenate = ps.hyphens == .auto
                let locale = (style.localeList?.tags.first).map { Locale(identifier: $0) } ?? Locale.current
                // Greedy breaks at `width` (CoreText), with optional hyphenation of the word that didn't fit.
                struct Brk { let start: Int; let count: Int; let hyphen: Bool }
                func breaks(_ width: CGFloat) -> [Brk] {
                    var out: [Brk] = []
                    var s = 0
                    while s < sub.length {
                        let indent = out.isEmpty ? firstIndent : restIndent
                        let avail = max(1, width - indent)
                        var count = CTTypesetterSuggestLineBreak(ts, s, Double(avail))
                        if count <= 0 { count = 1 }
                        var hyphen = false
                        if hyphenate, s + count < sub.length {
                            // The word after the break: try its hyphenation points from the end.
                            var ws = s + count
                            // A word too long for the line is broken inside itself: hyphenate that one.
                            if ws > s, subNS.character(at: ws - 1) != 32, subNS.character(at: ws) != 32 {
                                while ws > s, subNS.character(at: ws - 1) != 32 { ws -= 1 }
                            }
                            while ws < subNS.length, subNS.character(at: ws) == 32 { ws += 1 }
                            var we = ws
                            while we < subNS.length, let u = Optional(subNS.character(at: we)), u != 32 && u != 10 && u != 0x2029 { we += 1 }
                            if we - ws >= 5 {
                                var idx = we - 2
                                while idx > ws + 1 {
                                    let h = CFStringGetHyphenationLocationBeforeIndex(sub.string as CFString, idx,
                                                                                       CFRange(location: ws, length: we - ws), 0, locale as CFLocale, nil)
                                    guard h != kCFNotFound, h > ws + 1 else { break }
                                    let trial = NSMutableAttributedString(attributedString: sub.attributedSubstring(from: NSRange(location: s, length: h - s)))
                                    trial.append(NSAttributedString(string: "\u{2010}", attributes: sub.attributes(at: h - 1, effectiveRange: nil)))
                                    let w = CGFloat(CTLineGetTypographicBounds(CTLineCreateWithAttributedString(trial), nil, nil, nil))
                                    if w <= avail { count = h - s; hyphen = true; break }
                                    idx = h - 1
                                }
                            }
                        }
                        out.append(Brk(start: s, count: count, hyphen: hyphen))
                        s += count
                    }
                    return out
                }
                func words(_ b: Brk) -> Int {
                    subNS.substring(with: NSRange(location: b.start, length: b.count))
                        .split(whereSeparator: { $0 == " " || $0 == "\n" }).count
                }
                var lines = breaks(wrapWidth)
                if lines.count > 1, wrapWidth.isFinite && wrapWidth < .greatestFiniteMagnitude {
                    switch ps.lineBreak {
                    case .heading?:
                        // Balanced: the narrowest width that keeps the line count (Android's BALANCED).
                        var lo = wrapWidth * 0.4, hi = wrapWidth
                        for _ in 0..<10 {
                            let mid = (lo + hi) / 2
                            if breaks(mid).count <= lines.count { hi = mid } else { lo = mid }
                        }
                        lines = breaks(hi)
                    case .paragraph?:
                        // High quality: no single-word last line when a slightly narrower width avoids it.
                        if let last = lines.last, words(last) == 1 {
                            var w = wrapWidth
                            while w > wrapWidth * 0.8 {
                                w -= 4
                                let t = breaks(w)
                                if t.count == lines.count, let l2 = t.last, words(l2) > 1 { lines = t; break }
                            }
                        }
                    case nil:
                        // As SwiftUI and UILabel (NSParagraphStyle's standard strategy): no lone word on the last line when the line
                        // above can give it one. TextKit decides; it is asked only then, so other paragraphs cost nothing.
                        if !hyphenate, lines.count <= maxLines, let last = lines.last, words(last) == 1,
                           let starts = Self.standardBreaks(sub, width: wrapWidth, first: firstIndent, rest: restIndent, rtl: rtl),
                           starts.count == lines.count {
                            lines = starts.indices.map { Brk(start: starts[$0], count: ($0 + 1 < starts.count ? starts[$0 + 1] : sub.length) - starts[$0], hyphen: false) }
                        }
                    default: break
                    }
                }
                for (i, b) in lines.enumerated() {
                    let indent = i == 0 ? firstIndent : restIndent
                    let isLast = i == lines.count - 1
                    let e = isLast ? end : p.start + b.start + b.count
                    if b.hyphen {
                        let piece = NSMutableAttributedString(attributedString: sub.attributedSubstring(from: NSRange(location: b.start, length: b.count)))
                        piece.append(NSAttributedString(string: "\u{2010}", attributes: sub.attributes(at: b.start + b.count - 1, effectiveRange: nil)))
                        if !emit(CTLineCreateWithAttributedString(piece), p.start + b.start, e, indent: indent, last: isLast,
                                 base: p.start + b.start) { break paraLoop }
                    } else {
                        let line = CTTypesetterCreateLine(ts, CFRange(location: b.start, length: b.count))
                        if !emit(line, p.start + b.start, e, indent: indent, last: isLast) { break paraLoop }
                    }
                }
            }
        }
        if !exceeded, input.maxLines < Int.max, raws.count == maxLines {
            // Text continues past the last line only if a later paragraph exists.
            if let last = raws.last, last.end < ns.length { exceeded = true }
        }

        // Ellipsize the last visible line.
        if exceeded || (ellipsis && raws.count == 1 && raws[0].width > wrapWidth + 0.5 && !input.softWrap) || (ellipsis && raws.last.map { $0.width + $0.indent > wrapWidth + 0.5 } == true) {
            if ellipsis, var last = raws.popLast() {
                let p = paras[last.para]
                let restRange = NSRange(location: last.start, length: p.end - last.start)
                let rest = NSMutableAttributedString(attributedString: attr.attributedSubstring(from: restRange))
                if let ps = CTLineGetGlyphRuns(last.line) as? [CTRun], let r0 = ps.first,
                   let pst = (CTRunGetAttributes(r0) as NSDictionary)[kCTParagraphStyleAttributeName as String] {
                    rest.addAttribute(.init(kCTParagraphStyleAttributeName as String), value: pst, range: NSRange(location: 0, length: rest.length))
                }
                let restLine = CTLineCreateWithAttributedString(rest)
                let tokenAttrs = rest.length > 0 ? rest.attributes(at: max(0, min(rest.length - 1, (last.visibleEnd - last.start) - 1)), effectiveRange: nil)
                                                 : attr.attributes(at: 0, effectiveRange: nil)
                let token = CTLineCreateWithAttributedString(NSAttributedString(string: "\u{2026}", attributes: tokenAttrs))
                let type: CTLineTruncationType = input.overflow == .startEllipsis ? .start : input.overflow == .middleEllipsis ? .middle : .end
                let avail = Double(max(1, (c.maxW.isFinite ? c.maxW : wrapWidth) - last.indent))
                let restVisible = CGFloat(CTLineGetTypographicBounds(restLine, nil, nil, nil)) - CGFloat(CTLineGetTrailingWhitespaceWidth(restLine))
                var truncated: CTLine?
                if restVisible <= CGFloat(avail) {
                    // The rest fits but text was cut by maxLines/height: end the line with the token.
                    let combined = NSMutableAttributedString(attributedString: rest)
                    while combined.length > 0, let ch = combined.string.unicodeScalars.last,
                          CharacterSet.whitespacesAndNewlines.contains(ch) {
                        combined.deleteCharacters(in: NSRange(location: combined.length - 1, length: 1))
                    }
                    combined.append(NSAttributedString(string: "\u{2026}", attributes: tokenAttrs))
                    let cl = CTLineCreateWithAttributedString(combined)
                    truncated = CTLineCreateTruncatedLine(cl, avail, type, token) ?? cl
                } else {
                    truncated = CTLineCreateTruncatedLine(restLine, avail, type, token)
                }
                let line = truncated ?? token
                var a: CGFloat = 0, d: CGFloat = 0, l: CGFloat = 0
                let w = CGFloat(CTLineGetTypographicBounds(line, &a, &d, &l))
                last = Raw(line: line, start: last.start, end: last.end, visibleEnd: last.visibleEnd, base: last.start,
                           width: w - CGFloat(CTLineGetTrailingWhitespaceWidth(line)), asc: max(a, last.asc), desc: max(d, last.desc),
                           lead: last.lead, indent: last.indent, rtl: last.rtl, para: last.para, lastInPara: true,
                           ellipsized: true, justify: false, lineHeight: last.lineHeight, lhStyle: last.lhStyle)
                raws.append(last)
            }
        }

        // Compose's width rule: maxIntrinsic clamped to the constraints (or the full width when min == max).
        let maxW = widthMatters && c.maxW.isFinite ? c.maxW : CGFloat.greatestFiniteMagnitude
        let layoutWidth: CGFloat = c.minW == maxW ? maxW : min(max(maxIntrinsic, c.minW), maxW)

        // Vertical metrics + alignment.
        var lines: [LayoutLine] = []
        var y: CGFloat = 0
        for (i, r) in raws.enumerated() {
            let natural = r.asc + r.desc
            var top = y, baseline: CGFloat, bottom: CGFloat
            if let lh = r.lineHeight {
                let extra = lh - natural
                var above: CGFloat
                switch r.lhStyle.alignment {
                case .top: above = 0
                case .bottom: above = extra
                case .center: above = extra / 2
                case .proportional: above = natural > 0 ? extra * r.asc / natural : extra / 2
                }
                var below = extra - above
                if i == 0 && r.lhStyle.trim.contains(.firstLineTop) && extra > 0 { above = 0 }
                if i == raws.count - 1 && r.lhStyle.trim.contains(.lastLineBottom) && extra > 0 { below = 0 }
                baseline = top + above + r.asc
                bottom = baseline + r.desc + below
            } else {
                baseline = top + r.asc
                bottom = baseline + r.desc + r.lead + (i < raws.count - 1 ? style.lineGap : 0)
            }
            if bottom < top { bottom = top }
            var line = r.line
            var width = r.width
            let avail = layoutWidth - r.indent
            if r.justify, avail.isFinite, avail < 1e6, let j = CTLineCreateJustifiedLine(r.line, 1, Double(avail)) {
                line = j; width = avail
            }
            let align = paras[r.para].style.textAlign
            let x: CGFloat
            let freeSpace = (layoutWidth < 1e6 ? layoutWidth : width + r.indent) - width
            switch align {
            case .center: x = freeSpace / 2
            case .left: x = r.indent
            case .right: x = freeSpace - r.indent
            case .end: x = r.rtl ? r.indent : freeSpace - r.indent
            case .justify, .start, .unspecified:
                // Unless a direction is asked for, start is the layout's start (Compose, SwiftUI), also for left-to-right words.
                let fromRight = r.rtl || (paras[r.para].style.textDirection == .unspecified && input.layoutDirection == .rtl)
                // From the pixel edge the text ends at, not from its exact width.
                x = fromRight ? freeSpace + (PixelGrid.ceil(layoutWidth) - layoutWidth) - r.indent : r.indent
            }
            lines.append(LayoutLine(ctLine: line, start: r.start, end: r.end, visibleEnd: r.visibleEnd, base: r.base, x: x,
                                    width: width, top: top, baseline: baseline, bottom: bottom, isEllipsized: r.ellipsized,
                                    rtl: r.rtl, paragraph: r.para))
            y = bottom
            top = y
        }
        var height = y
        if input.minLines > lines.count, let first = lines.first ?? Optional.none {
            let per = style.paragraph.lineHeight.toPoints(fontSize: style.size) ?? (first.bottom - first.top + (lines.count == 1 ? style.lineGap : 0))
            height = max(height, per * CGFloat(input.minLines) - style.lineGap)
        } else if input.minLines > 1, lines.isEmpty {
            height = (CTFontGetAscent(defaultFont) + CTFontGetDescent(defaultFont)) * CGFloat(input.minLines)
        }
        let paraSize = CGSize(width: layoutWidth < 1e6 ? layoutWidth : maxIntrinsic, height: height)
        let size = c.constrain(CGSize(width: PixelGrid.ceil(paraSize.width), height: PixelGrid.ceil(paraSize.height)))
        return TextLayoutResult(input: input, size: size, paragraphSize: paraSize, lines: lines, spans: spans,
                                maxIntrinsicWidth: maxIntrinsic, didExceedMaxLines: exceeded)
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
