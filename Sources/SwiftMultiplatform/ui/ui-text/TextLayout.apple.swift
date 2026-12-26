/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
import CoreText

// androidx.compose.ui.text: TextLayoutInput / TextLayoutResult / TextMeasurer, MultiParagraph layout.
// CoreText does shaping, bidi and line breaking (CTTypesetter); this file does Compose's paragraph
// model on top: paragraph styles, alignment (incl. justify), indent, line height + LineHeightStyle,
// maxLines/minLines, Clip/Ellipsis/Visible overflow and Compose's layout-width rule.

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

// MARK: - Questions about the laid-out text

extension TextLayoutResult {
    public func getLineEnd(_ line: Int, visibleEnd: Bool = false) -> Int { visibleEnd ? lines[line].visibleEnd : lines[line].end }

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
        // At the end of the text CoreText's own offset counts the trailing spaces, as Android does.
        if offset >= l.end && li == lines.count - 1 && (l.rtl || l.isEllipsized || l.visibleEnd < l.end) || offset >= l.visibleEnd && l.visibleEnd < l.end && offset >= l.end {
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
        // On the text's last line and before a hard break the trailing spaces are places for the caret.
        let ns = layoutInput.text.text as NSString
        let hard = l.end > l.start && [10, 13, 0x2029, 0x2028].contains(ns.character(at: l.end - 1))
        return Swift.min(Swift.max(i + l.base, l.start), hard ? l.end - 1 : l.end >= ns.length ? l.end : l.visibleEnd)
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
                if oe >= l.visibleEnd && !l.rtl && !CTRunGetStatus(run).contains(.rightToLeft) { x2 = Swift.max(x2, l.width) }
                out.append(CGRect(x: l.x + Swift.min(x1, x2), y: l.top, width: abs(x2 - x1), height: l.bottom - l.top))
            }
            if e >= l.end && l.end > l.visibleEnd && b > l.visibleEnd {   // selected newline: a small tail
                out.append(CGRect(x: l.rtl ? l.x - 4 : l.x + l.width, y: l.top, width: 4, height: l.bottom - l.top))
            }
        }
        return out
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
        guard found.collapsed else { return found }
        // Emoji and signs are no words to `.byWords`; Google's word iterator, as UITextView, takes the whole one there. Between spaces there is none.
        for at in [o, o - 1] where at >= 0 && at < ns.length {
            let r = ns.rangeOfComposedCharacterSequence(at: at)
            if ns.substring(with: r).unicodeScalars.contains(where: { !$0.properties.isWhitespace }) { return TextRange(r.location, r.location + r.length) }
        }
        return found
    }

    func placeholderRect(_ p: Placeholder, at offset: Int, _ line: LayoutLine) -> CGRect? {
        let m = TextLayouter.placeholderMetrics(p, font: TextLayouter.placeholderFont(layoutInput.text, style: layoutInput.style, at: offset))
        let x = getHorizontalPosition(offset)
        // AndroidParagraph: Top, Bottom and Center are against the line, the others against the text's own font metrics.
        let y: CGFloat
        switch p.placeholderVerticalAlign {
        case .top: y = line.top
        case .bottom: y = line.bottom - m.height
        case .center: y = (line.top + line.bottom - m.height) / 2
        case .aboveBaseline, .textTop, .textBottom, .textCenter: y = line.baseline - m.ascent
        }
        return CGRect(x: line.rtl ? x - m.width : x, y: y, width: m.width, height: m.height)
    }
}

// MARK: - Fonts

/// Resolves span font attributes to CTFonts (system designs, bundled faces, features, variations).
final class FontResolver {
    static let shared = FontResolver()
    private struct Key: Hashable {
        let size: CGFloat; let weight: Int; let italic: Bool; let family: FontFamily; let features: String?
        let bold: Bool; let language: String?; let slants: Bool
    }
    private var cache: [Key: CTFont] = [:]
    private var registered: Set<URL> = []
    private var namesByURL: [URL: [String]] = [:]

    func reset() { cache.removeAll() }

    /// `transform`: Compose's TextGeometricTransform, as the font's matrix, so that widths, breaks and glyphs all follow it.
    func font(size: CGFloat, weight: FontWeight, italic: Bool, family: FontFamily, features: String?,
              language: String? = nil, transform: TextGeometricTransform? = nil, synthesis: FontSynthesis? = nil) -> CTFont {
        let plain = font(size: size, weight: weight, italic: italic, family: family, features: features, language: language,
                         slants: (synthesis ?? .All).isStyleOn)
        guard let transform, transform != .None else { return plain }
        // Android's skew goes to the right when negative.
        var m = CTFontGetMatrix(plain).concatenating(CGAffineTransform(a: transform.scaleX, b: 0, c: -transform.skewX, d: 1, tx: 0, ty: 0))
        return CTFontCreateCopyWithAttributes(plain, size, &m, nil)
    }

    private func font(size: CGFloat, weight: FontWeight, italic: Bool, family: FontFamily, features: String?,
                      language: String?, slants: Bool) -> CTFont {
        let bold = BoldText.isOn
        let key = Key(size: size, weight: weight.weight, italic: italic, family: family, features: features, bold: bold,
                      language: language, slants: slants)
        if let f = cache[key] { return f }
        if cache.count > 500 { cache.removeAll(keepingCapacity: true) }      // an animated or auto-sized text asks for ever new sizes
        let w: FontWeight
        if case .system(let design) = family.kind { w = BoldText.weight(weight, design) } else { w = BoldText.weight(weight, nil) }
        var ui: UIFont
        switch family.kind {
        case .system(let design):
            ui = systemUIFont(size: size, weight: w, italic: italic, design: design)
        case .faces(let faces):
            ui = family.needsResolver ? resolved(family, weight: w, italic: italic, size: size, slants: slants)
                : face(faces, weight: w, italic: italic, size: size, slants: slants)
        case .loaded(let typeface):
            ui = loaded(typeface, weight: w, italic: italic, size: size, slants: slants)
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

    private func face(_ faces: [Font], weight: FontWeight, italic: Bool, size: CGFloat, slants: Bool) -> UIFont {
        guard !faces.isEmpty else { return .systemFont(ofSize: size) }
        // The faces of one weight and style are tried in turn: the first that is there.
        let matched = FontMatcher().matchFont(faces, weight, italic ? .italic : .normal)
        let best = matched.count > 1 ? matched.first { named($0, size) != nil } ?? matched[0] : matched[0]
        return styled(named(best, size) ?? .systemFont(ofSize: size, weight: weight.uiWeight),
                      best, italic: italic, size: size, slants: slants)
    }

    private func named(_ font: Font, _ size: CGFloat) -> UIFont? {
        var name: String?
        switch font.source {
        case .name(let n): name = n
        case .file(let url): name = register(url).first
        case .resource, .custom: return nil
        }
        // Never hand a dot-prefixed private PostScript name to UIFont(name:) (TimesNewRomanPSMT fallback).
        return name.flatMap { $0.hasPrefix(".") ? nil : UIFont(name: $0, size: size) }
    }

    /// `ui` as the face `best`: its variation settings, and a slant made up where it has none.
    private func styled(_ base: UIFont, _ best: Font, italic: Bool, size: CGFloat, slants: Bool) -> UIFont {
        var ui = base
        if !best.variationSettings.isEmpty {
            var variation: [NSNumber: CGFloat] = [:]
            for (tag, v) in best.variationSettings {
                let code = tag.utf8.prefix(4).reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
                variation[NSNumber(value: code)] = v
            }
            let d = ui.fontDescriptor.addingAttributes([UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): variation])
            ui = UIFont(descriptor: d, size: size)
        }
        if italic && slants && best.style != .italic {   // synthesize oblique like Android's FontSynthesis
            var m = CGAffineTransform(a: 1, b: 0, c: 0.2, d: 1, tx: 0, ty: 0)
            ui = CTFontCreateCopyWithAttributes(ui as CTFont, size, &m, nil) as UIFont
        }
        return ui
    }

    /// A family with fonts that are not simply there: what the resolver has for it now.
    private func resolved(_ family: FontFamily, weight: FontWeight, italic: Bool, size: CGFloat, slants: Bool) -> UIFont {
        guard let typeface = FontLoads.typeface(family, weight, italic: italic), let best = typeface.face else {
            return systemUIFont(size: size, weight: weight, italic: italic, design: .default)
        }
        var ui: UIFont?
        if let native = typeface.native { ui = CTFontCreateCopyWithAttributes(native, size, nil, nil) as UIFont }
        else if let own = typeface.own { ui = named(own, size) }
        let fallback = UIFont.systemFont(ofSize: size, weight: weight.uiWeight)
        // A loader has set its own axes; a name or file takes the face's.
        if case .custom = best.source { return styled(ui ?? fallback, typeface.own ?? Font(""), italic: false, size: size, slants: false)
            .slanted(italic && slants && best.style != .italic, size) }
        return styled(ui ?? fallback, best, italic: italic, size: size, slants: slants)
    }

    /// Compose's LoadedFontFamily: the typeface at the weight and slant asked for.
    private func loaded(_ typeface: Typeface, weight: FontWeight, italic: Bool, size: CGFloat, slants: Bool) -> UIFont {
        var ui: UIFont?
        if let native = typeface.native { ui = CTFontCreateCopyWithAttributes(native, size, nil, nil) as UIFont }
        else if let own = typeface.own { ui = named(own, size).map { styled($0, own, italic: false, size: size, slants: false) } }
        guard var ui else { return systemUIFont(size: size, weight: weight, italic: italic, design: .default) }
        if weight.weight >= 600, let d = ui.fontDescriptor.withSymbolicTraits(ui.fontDescriptor.symbolicTraits.union(.traitBold)) {
            ui = UIFont(descriptor: d, size: size)
        }
        return ui.slanted(italic && slants && !ui.fontDescriptor.symbolicTraits.contains(.traitItalic), size)
    }

    /// Whether `family` has no bold face for `weight`, so that the letters are widened (FontSynthesis). The weight asked for,
    /// not the Bold Text setting's: iOS leaves an app's own fonts alone there.
    func fakesBold(_ family: FontFamily, _ weight: FontWeight, italic: Bool, synthesis: FontSynthesis?) -> Bool {
        guard case .faces(let faces) = family.kind, !faces.isEmpty, weight.weight >= 600 else { return false }
        let best = family.needsResolver ? FontLoads.typeface(family, weight, italic: italic)?.face
            : FontMatcher().matchFont(faces, weight, italic ? .italic : .normal)[0]
        return best.map { (synthesis ?? .All).synthesizesWeight($0, weight) } ?? false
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

private extension UIFont {
    /// A made-up oblique, when `on`.
    func slanted(_ on: Bool, _ size: CGFloat) -> UIFont {
        guard on else { return self }
        var m = CGAffineTransform(a: 1, b: 0, c: 0.2, d: 1, tx: 0, ty: 0)
        return CTFontCreateCopyWithAttributes(self as CTFont, size, &m, nil) as UIFont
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
        let family: FontFamily?; let spacing: TextUnit; let features: String?; let paragraph: ParagraphStyle
        let transform: TextGeometricTransform?; let locale: LocaleList?; let synthesis: FontSynthesis? }
    private var minIntrinsics: [IntrinsicKey: CGFloat] = [:]

    public func clear() {
        ParagraphLayoutCache.epoch &+= 1
        cache.removeAll(); cachePrev.removeAll(); minIntrinsics.removeAll(); attrCache.removeAll(); FontResolver.shared.reset()
    }

    public func layout(_ input: TextLayoutInput) -> TextLayoutResult {
        if FontLoads.used { FontLoads.observe(input.style.fontFamily, input.text.spanStyles) }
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
        if key.constraints == input.constraints && input.style.drawEquals(r.layoutInput.style) { return r }
        // Re-apply the real constraints to the size (Compose's constraints.constrain(paragraph size)).
        let size = input.constraints.constrain(CGSize(width: PixelGrid.ceil(r.paragraphSize.width), height: PixelGrid.ceil(r.paragraphSize.height)))
        if size == r.size && input.style.drawEquals(r.layoutInput.style) { return r }
        let adj = TextLayoutResult(input: input, size: size, paragraphSize: r.paragraphSize, lines: r.lines, spans: r.spans,
                                   maxIntrinsicWidth: r.maxIntrinsicWidth, didExceedMaxLines: r.didExceedMaxLines)
        adj.rendered = r.rendered
        return adj
    }

    // Attributed strings per (text, style) so re-layouts at new widths skip span resolution.
    private struct AttrKey: Hashable { let text: AnnotatedString; let size: CGFloat; let role: FontRole
        let family: FontFamily?; let spacing: TextUnit; let features: String?; let shift: BaselineShift?
        let deco: TextDecoration?; let bg: Color?; let shadow: Shadow?; let locale: LocaleList?
        let transform: TextGeometricTransform?; let synthesis: FontSynthesis? }
    private var attrCache: [AttrKey: (NSMutableAttributedString, [ResolvedSpan])] = [:]
    func cachedAttributed(_ text: AnnotatedString, style: TextStyle) -> (NSMutableAttributedString, [ResolvedSpan]) {
        let k = AttrKey(text: text, size: style.size, role: style.role, family: style.fontFamily, spacing: style.letterSpacing,
                        features: style.fontFeatureSettings, shift: style.baselineShift, deco: style.textDecoration,
                        bg: style.background, shadow: style.shadow, locale: style.localeList, transform: style.textGeometricTransform, synthesis: style.fontSynthesis)
        if let v = attrCache[k] { return v }
        let v = Self.attributed(text, style: style)
        if attrCache.count > 3000 { attrCache.removeAll(keepingCapacity: true) }
        attrCache[k] = v
        return v
    }

    /// Widest unbreakable word (Compose's minIntrinsicWidth).
    public func minIntrinsicWidth(text: AnnotatedString, style: TextStyle) -> CGFloat {
        if FontLoads.used { FontLoads.observe(style.fontFamily, text.spanStyles) }
        let key = IntrinsicKey(text: text, size: style.size, role: style.role, family: style.fontFamily,
                               spacing: style.letterSpacing, features: style.fontFeatureSettings, paragraph: style.paragraph,
                               transform: style.textGeometricTransform, locale: style.localeList, synthesis: style.fontSynthesis)
        if let v = minIntrinsics[key] { return v }
        let (attr, _) = Self.attributed(text, style: style)
        let ns = text.text as NSString
        var widest: CGFloat = 0
        // As Compose: the pieces between line break opportunities (so also inside Chinese, after hyphens and in URLs).
        let breaks = CFStringTokenizerCreate(nil, ns as CFString, CFRange(location: 0, length: ns.length), kCFStringTokenizerUnitLineBreak, nil)
        var pieces: [NSRange] = []
        while !CFStringTokenizerAdvanceToNextToken(breaks).isEmpty {
            let token = CFStringTokenizerGetCurrentTokenRange(breaks)
            var end = token.location + token.length
            while end > token.location, [32, 10, 9, 13, 0x2028, 0x2029].contains(ns.character(at: end - 1)) { end -= 1 }
            if end > token.location { pieces.append(NSRange(location: token.location, length: end - token.location)) }
        }
        // As Compose's LayoutIntrinsics, only the ten longest are measured: a line each for a long text's every word costs too much.
        for piece in pieces.sorted(by: { $0.length > $1.length }).prefix(10) {
            let line = CTLineCreateWithAttributedString(attr.attributedSubstring(from: piece))
            widest = max(widest, CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)))
        }
        let first = style.paragraph.textIndent?.firstLine.toPoints(fontSize: style.size) ?? 0
        let rest = style.paragraph.textIndent?.restLine.toPoints(fontSize: style.size) ?? 0
        let indent = max(first, rest) + bulletExtraIndent(text, 0, max(ns.length, 1), indent: first, fontSize: style.size)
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
    static let fakeBoldKey = NSAttributedString.Key("MCFakeBold")

    /// Builds the attributed string: fonts, kerning (letterSpacing) and span indices.
    static func attributed(_ text: AnnotatedString, style: TextStyle) -> (NSMutableAttributedString, [ResolvedSpan]) {
        let ns = text.text as NSString
        // The style's own colour is applied when drawing: kept in the layout, text would show the old one after a theme
        // change (a new colour alone needs no new layout), and `color` would lose to it.
        var base = style.spanStyle
        base.fontSize = .sp(style.size)      // the size it is laid out at
        base.foreground = TextForegroundStyle(color: nil)
        base.drawStyle = nil
        var spans: [ResolvedSpan] = []
        var spanIndex: [ResolvedSpan: Int] = [:]
        let out = NSMutableAttributedString(string: text.text)

        func apply(_ s: SpanStyle, _ range: NSRange) {
            let size = s.fontSize.toPoints(fontSize: style.size) ?? style.size
            let family: FontFamily = s.fontFamily ?? FontFamily(design: style.role.design)
            let font = FontResolver.shared.font(size: size, weight: s.fontWeight ?? style.role.weight,
                                                italic: (s.fontStyle ?? (style.role.italic ? .italic : .normal)) == .italic,
                                                family: family, features: s.fontFeatureSettings,
                                                language: s.localeList?.tags.first, transform: s.textGeometricTransform,
                                                synthesis: s.fontSynthesis)
            var attrs: [NSAttributedString.Key: Any] = [.init(kCTFontAttributeName as String): font]
            if FontResolver.shared.fakesBold(family, s.fontWeight ?? style.role.weight,
                                             italic: (s.fontStyle ?? (style.role.italic ? .italic : .normal)) == .italic, synthesis: s.fontSynthesis) {
                attrs[fakeBoldKey] = true
            }
            if let ls = s.letterSpacing.toPoints(fontSize: size), ls != 0 { attrs[.init(kCTKernAttributeName as String)] = ls }
            if let lang = s.localeList?.tags.first { attrs[.init(kCTLanguageAttributeName as String)] = lang }
            let rs = ResolvedSpan(color: s.color, background: s.background, decoration: s.textDecoration ?? .none,
                                  shadow: s.shadow, baselineShift: (s.baselineShift.flatMap { $0.isSpecified ? $0.multiplier : nil } ?? 0) * size,
                                  brush: s.brush, alpha: s.alpha, drawStyle: s.drawStyle)
            let idx: Int
            if let i = spanIndex[rs] { idx = i } else { idx = spans.count; spans.append(rs); spanIndex[rs] = idx }
            attrs[spanKey] = idx
            out.setAttributes(attrs, range: range)
        }

        let linkSpans: [AnnotatedString.Range<SpanStyle>] = text.linkAnnotations.compactMap { l in
            l.item.styles?.style.map { AnnotatedString.Range($0, start: l.start, end: l.end) }
        }
        let all = text.spanStyles + linkSpans
        if all.isEmpty {
            apply(base, NSRange(location: 0, length: ns.length))
        } else {
            var cuts = Set([0, ns.length])
            for r in all { cuts.insert(max(0, min(ns.length, r.start))); cuts.insert(max(0, min(ns.length, r.end))) }
            let sorted = cuts.sorted()
            // The spans open at each stretch, in their own order: testing every span for every stretch is quadratic.
            let byStart = all.indices.sorted { all[$0].start < all[$1].start }
            var next = 0, open: [Int] = []
            for i in 0..<(sorted.count - 1) {
                let a = sorted[i], b = sorted[i + 1]
                guard b > a else { continue }
                while next < byStart.count, all[byStart[next]].start <= a {
                    let j = byStart[next]; next += 1
                    open.insert(j, at: open.firstIndex { $0 > j } ?? open.count)
                }
                open.removeAll { all[$0].end < b }
                var s = base
                for j in open {
                    var item = all[j].item
                    // An em size is relative to what is around it, and lines of both spans are drawn.
                    if item.fontSize.isEm { item.fontSize = .sp(item.fontSize.value * (s.fontSize.toPoints(fontSize: style.size) ?? style.size)) }
                    let lines = s.textDecoration
                    s = s.merge(item)
                    if let lines, let added = item.textDecoration { s.textDecoration = lines.union(added) }
                }
                apply(s, NSRange(location: a, length: b - a))
            }
        }
        if ns.length == 0 { apply(base, NSRange(location: 0, length: 0)) }
        // Inline content: the first character carries a run delegate with the placeholder's size, the rest
        // of the range collapses to zero width; all of it is hidden when drawn.
        for ph in text.placeholders {
            let a = max(0, ph.start), b = min(ns.length, ph.end)
            guard b > a else { continue }
            let m = placeholderMetrics(ph.item, font: placeholderFont(text, style: style, at: a))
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
    static func placeholderMetrics(_ p: Placeholder, font: CTFont) -> (width: CGFloat, height: CGFloat, ascent: CGFloat, descent: CGFloat) {
        let size = CTFontGetSize(font)
        let w = p.width.toPoints(fontSize: size) ?? size, h = p.height.toPoints(fontSize: size) ?? size
        let asc = CTFontGetAscent(font), desc = CTFontGetDescent(font)
        switch p.placeholderVerticalAlign {
        case .aboveBaseline: return (w, h, h, 0)
        case .top, .textTop: return (w, h, asc, max(0, h - asc))
        case .bottom, .textBottom: return (w, h, max(0, h - desc), desc)
        case .center, .textCenter:
            let mid = (asc - desc) / 2
            return (w, h, mid + h / 2, max(0, h / 2 - mid))
        }
    }

    /// The font of the text a placeholder stands in: PlaceholderSpan reads its size and metrics from the paint there.
    static func placeholderFont(_ text: AnnotatedString, style: TextStyle, at offset: Int) -> CTFont {
        var s = style.spanStyle
        s.fontSize = .sp(style.size)
        for r in text.spanStyles where r.start <= offset && r.end > offset { s = s.merge(r.item) }
        return FontResolver.shared.font(size: s.fontSize.toPoints(fontSize: style.size) ?? style.size, weight: s.fontWeight ?? style.role.weight,
                                        italic: (s.fontStyle ?? (style.role.italic ? .italic : .normal)) == .italic,
                                        family: s.fontFamily ?? FontFamily(design: style.role.design), features: s.fontFeatureSettings,
                                        language: s.localeList?.tags.first, transform: s.textGeometricTransform, synthesis: s.fontSynthesis)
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
        let maxLines = !input.softWrap && ellipsis ? 1 : max(1, input.maxLines)      // finalMaxLines
        let maxHeight = ellipsis && c.maxH.isFinite ? c.maxH : CGFloat.greatestFiniteMagnitude
        var usedHeight: CGFloat = 0
        let defaultFont = FontResolver.shared.font(size: style.size, weight: style.role.weight, italic: style.role.italic,
                                                   family: style.fontFamily ?? FontFamily(design: style.role.design),
                                                   features: style.fontFeatureSettings, transform: style.textGeometricTransform,
                                                   synthesis: style.fontSynthesis)

        paraLoop: for (pi, p) in paras.enumerated() {
            let ps = p.style
            let rtl: Bool = {
                switch ps.textDirection {
                case .ltr: return false
                case .rtl: return true
                case .contentOrRtl: return firstStrongRTL(ns, p.start, p.end) ?? true
                case .contentOrLtr: return firstStrongRTL(ns, p.start, p.end) ?? false
                // Unspecified is the layout's direction in Compose; Apple's text goes by its words, and only starts at the layout's edge.
                case .content, .unspecified: return firstStrongRTL(ns, p.start, p.end) ?? (input.layoutDirection == .rtl)
                }
            }()
            let fontSize = style.size
            var firstIndent = ps.textIndent?.firstLine.toPoints(fontSize: fontSize) ?? 0
            var restIndent = ps.textIndent?.restLine.toPoints(fontSize: fontSize) ?? 0
            let bulletRoom = bulletExtraIndent(text, p.start, p.end, indent: firstIndent, fontSize: fontSize)
            firstIndent += bulletRoom; restIndent += bulletRoom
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

            let ts = CTTypesetterCreateWithAttributedString(sub)      // shaped once: the whole line and the breaks
            let full = CTTypesetterCreateLine(ts, CFRange(location: 0, length: 0))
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
                // What LineHeightStyle will trim of the first line's top and of this one's bottom, were it the last.
                var trimmed: CGFloat = 0
                if let lh, lh > a + d {
                    let extra = lh - (a + d), ratio = lhs.alignment.topRatio
                    let above = ratio >= 0 ? extra * ratio : extra * a / max(a + d, 1)
                    if lhs.trim.contains(.firstLineTop) { trimmed += above }
                    if lhs.trim.contains(.lastLineBottom) { trimmed += extra - above }
                }
                if !raws.isEmpty && usedHeight + h - trimmed > maxHeight + 0.5 { exceeded = true; return false }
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
                let subNS = sub.string as NSString
                let hyphenate = ps.hyphens == .auto
                let locale = (style.localeList?.tags.first).map { Locale(identifier: $0) } ?? Locale.current
                // Greedy breaks at `width` (CoreText), with optional hyphenation of the word that didn't fit.
                struct Brk { let start: Int; let count: Int; let hyphen: Bool }
                // Greedy lines past the limit are never shown: two more say that text follows, and leave the last shown line as it is
                // when a lone word is moved off the end. Balanced and high quality need the whole count.
                let strategy = ps.lineBreak?.strategy
                let cap = maxLines == .max || strategy == .Balanced || strategy == .HighQuality ? Int.max : maxLines - raws.count + 2
                func breaks(_ width: CGFloat) -> [Brk] {
                    var out: [Brk] = []
                    var s = 0
                    while s < sub.length && out.count < cap {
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
                    switch ps.lineBreak?.strategy {
                    case .Balanced?:
                        // Balanced: the narrowest width that keeps the line count (Android's BALANCED).
                        var lo = wrapWidth * 0.4, hi = wrapWidth
                        for _ in 0..<10 {
                            let mid = (lo + hi) / 2
                            if breaks(mid).count <= lines.count { hi = mid } else { lo = mid }
                        }
                        lines = breaks(hi)
                    case .HighQuality?:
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
                        if !hyphenate, lines.count < cap, lines.count <= maxLines, let last = lines.last, words(last) == 1,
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

        // Compose's width rule: maxIntrinsic clamped to the constraints (or the full width when min == max). What the line limit left
        // out counts too, and the last line is cut to this width.
        if exceeded {
            for p in paras.dropFirst((raws.last?.para ?? -1) + 1) where p.end > p.start {
                let line = CTLineCreateWithAttributedString(attr.attributedSubstring(from: NSRange(location: p.start, length: p.end - p.start)))
                maxIntrinsic = max(maxIntrinsic, CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)) + (p.style.textIndent?.firstLine.toPoints(fontSize: style.size) ?? 0))
            }
        }
        let maxW = widthMatters && c.maxW.isFinite ? c.maxW : CGFloat.greatestFiniteMagnitude
        let layoutWidth: CGFloat = c.minW == maxW ? maxW : min(max(maxIntrinsic, c.minW), maxW)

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
                let avail = Double(max(1, (layoutWidth < 1e6 ? layoutWidth : wrapWidth) - last.indent))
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

        // Vertical metrics + alignment.
        var lines: [LayoutLine] = []
        var y: CGFloat = 0
        // Compose's paragraphs are the ParagraphStyle ranges, hard breaks do not start one: LineHeightStyle trims the first and
        // last line of each (MultiParagraph).
        let edges = Set(input.text.paragraphStyles.flatMap { [$0.start, $0.end] })
        let owner: [Int] = raws.map { r in edges.lazy.filter { $0 > 0 && $0 <= paras[r.para].start }.count }
        for (i, r) in raws.enumerated() {
            let isFirst = i == 0 || owner[i - 1] != owner[i], isFinal = i == raws.count - 1 || owner[i + 1] != owner[i]
            let natural = r.asc + r.desc
            var top = y, baseline: CGFloat, bottom: CGFloat
            if let lh = r.lineHeight {
                let extra = lh - natural
                let ratio = r.lhStyle.alignment.topRatio
                var above: CGFloat = ratio >= 0 ? extra * ratio : natural > 0 ? extra * r.asc / natural : extra / 2
                var below = extra - above
                let trimTop = isFirst && r.lhStyle.trim.contains(.firstLineTop)
                let trimBottom = isFinal && r.lhStyle.trim.contains(.lastLineBottom)
                if r.lhStyle.mode == .tight {
                    // The first line's top and the last line's bottom: trimmed they only move in, else only out.
                    if isFirst { above = trimTop ? min(above, 0) : max(above, 0) }
                    if isFinal { below = trimBottom ? min(below, 0) : max(below, 0) }
                } else if extra <= 0 && r.lhStyle.mode != .fixed {
                    above = 0; below = 0
                } else {
                    // What a small line height cuts off the first and last line is padded back (TextLayout.android.kt, getLineHeightPaddings).
                    if isFirst && (trimTop || extra < 0) { above = 0 }
                    if isFinal && (trimBottom || extra < 0) { below = 0 }
                }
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
        if input.minLines > 1, input.minLines > lines.count {
            // MinLinesConstrainer: one real line, and what each further line adds (trim included).
            func box(_ t: String) -> CGFloat {
                let i = TextLayoutInput(text: AnnotatedString(t), style: input.style, constraints: Constraints())
                return TextLayouter.shared.layout(i).paragraphSize.height
            }
            let one = box("H")
            height = max(height, one + (box("H\nH") - one) * CGFloat(input.minLines - 1))
        }
        let paraSize = CGSize(width: layoutWidth < 1e6 ? layoutWidth : maxIntrinsic, height: height)
        let size = c.constrain(CGSize(width: PixelGrid.ceil(paraSize.width), height: PixelGrid.ceil(paraSize.height)))
        return TextLayoutResult(input: input, size: size, paragraphSize: paraSize, lines: lines, spans: spans,
                                maxIntrinsicWidth: maxIntrinsic, didExceedMaxLines: exceeded)
    }
}
#endif
