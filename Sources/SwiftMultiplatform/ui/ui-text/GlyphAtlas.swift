// Text strategy (glyph atlas, CTTypesetter shaping):
//  - CoreText shaping, CoreGraphics rasterization into 1 B/px `.r8Unorm` atlas pages
//  - shelf packing, rows zeroed lazily so untouched atlas area never becomes dirty memory
//  - integer-pixel glyph origins + CoreGraphics' own subpixel steps (`phaseSteps`)
//  - two-generation shaped-line cache (bounded, no per-entry LRU bookkeeping)
//  - soft page cap -> recycle all pages; old pages retired for 0.35 s so in-flight GPU work stays valid
//  - pages marked `.volatile` while idle so the OS can reclaim them
// Differences: iOS gray-8 raster context (ink on white, inverted to coverage); colour glyphs (emoji) are RGBA
// bitmaps drawn as images (`colorGlyph`) instead of RGBA atlas pages.

#if canImport(UIKit)
import UIKit
import Metal
import CoreText

/// Compose's FontWeight (100...900).
public struct FontWeight: Hashable, Comparable {
    public let weight: Int
    /// Outside 1 to 1000 a debug build stops, as Compose; a released app takes the nearest weight.
    public init(_ weight: Int) {
        assert((1...1000).contains(weight), "Font weight can be in range [1, 1000]. Current value: \(weight)")
        self.weight = min(max(weight, 1), 1000)
    }
    public static func < (a: FontWeight, b: FontWeight) -> Bool { a.weight < b.weight }

    public static let thin = FontWeight(100)
    public static let extraLight = FontWeight(200)
    public static let light = FontWeight(300)
    public static let normal = FontWeight(400)
    public static let medium = FontWeight(500)
    public static let semiBold = FontWeight(600)
    public static let bold = FontWeight(700)
    public static let extraBold = FontWeight(800)
    public static let black = FontWeight(900)
    // UIFont names
    public static let ultraLight = extraLight
    public static let regular = normal
    public static let semibold = semiBold
    public static let heavy = extraBold

    var uiWeight: UIFont.Weight {
        switch weight {
        case ..<150: return .ultraLight
        case ..<250: return .thin
        case ..<350: return .light
        case ..<450: return .regular
        case ..<550: return .medium
        case ..<650: return .semibold
        case ..<750: return .bold
        case ..<850: return .heavy
        default: return .black
        }
    }

    /// One step heavier (Settings > Accessibility > Bold Text).
    var bolder: FontWeight { FontWeight(min(weight + (weight < 350 ? 100 : 200), 900)) }
}

/// Bold Text for the view being laid out, from its traits (`legibilityWeight`): the system setting reaches a view that
/// way, and so does an app's own override. Set before each layout pass, like `PixelGrid.scale`.
enum BoldText {
    private(set) static var isOn = UIAccessibility.isBoldTextEnabled
    /// The weight to ask for. With the setting on, UIKit's system font is a step heavier by itself, except where the weight is pinned (`withDesign`).
    static func weight(_ w: FontWeight, _ design: FontDesign?) -> FontWeight {
        guard isOn else { return w }
        return UIAccessibility.isBoldTextEnabled && (design == .default || design == .monospaced) ? w : w.bolder
    }
    static func use(_ traits: UITraitCollection) {
        let on = traits.legibilityWeight == .bold
        guard on != isOn else { return }
        isOn = on
        TextLayouter.shared.clear()   // cached layouts hold the other weight
    }
}

/// Builds the UIKit system font for a role without ever re-resolving a dot-prefixed private PostScript name
/// (`.SFUI`/`.SFCompact`): `UIFont(name:)` on those names makes CoreText fall back to TimesNewRomanPSMT.
/// `withDesign` runs FIRST (it can drop traits); the weight trait is re-pinned afterwards, italic is applied
/// via `italicSystemFont` (regular) or synthesized oblique traits otherwise.
func systemUIFont(size: CGFloat, weight: FontWeight, italic: Bool, design: FontDesign) -> UIFont {
    if design == .monospaced {
        var ui = UIFont.monospacedSystemFont(ofSize: size, weight: weight.uiWeight)
        if italic, let d = ui.fontDescriptor.withSymbolicTraits(ui.fontDescriptor.symbolicTraits.union(.traitItalic)) {
            ui = UIFont(descriptor: d, size: size)
        }
        return ui
    }
    if design == .default {
        if italic, weight.weight == 400 { return UIFont.italicSystemFont(ofSize: size) }
        let ui = UIFont.systemFont(ofSize: size, weight: weight.uiWeight)
        if italic, let d = ui.fontDescriptor.withSymbolicTraits(ui.fontDescriptor.symbolicTraits.union(.traitItalic)) {
            return UIFont(descriptor: d, size: size)
        }
        return ui
    }
    let base = UIFont.systemFont(ofSize: size, weight: weight.uiWeight)
    var d = base.fontDescriptor.withDesign(design.ui) ?? base.fontDescriptor
    d = d.addingAttributes([.traits: [UIFontDescriptor.TraitKey.weight: weight.uiWeight]])
    if italic, let dd = d.withSymbolicTraits(d.symbolicTraits.union(.traitItalic)) { d = dd }
    return UIFont(descriptor: d, size: size)
}

/// System font design (SF Pro, New York, SF Pro Rounded, SF Mono). Compose's FontFamily for system fonts.
public enum FontDesign: Hashable {
    case `default`, serif, rounded, monospaced
    var ui: UIFontDescriptor.SystemDesign {
        switch self {
        case .default: return .default
        case .serif: return .serif
        case .rounded: return .rounded
        case .monospaced: return .monospaced
        }
    }
}

/// Font selection: weight, italic and design. The old cases remain as static members
/// (`.regular`, `.medium`, `.semibold`, `.mono`).
public struct FontRole: Hashable {
    public var weight: FontWeight
    public var italic: Bool
    public var design: FontDesign
    public init(weight: FontWeight = .normal, italic: Bool = false, design: FontDesign = .default) {
        self.weight = weight; self.italic = italic; self.design = design
    }

    public static let regular = FontRole()
    public static let medium = FontRole(weight: .medium)
    public static let semibold = FontRole(weight: .semiBold)
    public static let bold = FontRole(weight: .bold)
    public static let mono = FontRole(design: .monospaced)

    public func with(weight: FontWeight? = nil, italic: Bool? = nil, design: FontDesign? = nil) -> FontRole {
        FontRole(weight: weight ?? self.weight, italic: italic ?? self.italic, design: design ?? self.design)
    }
}

/// One line produced by `GlyphAtlas.wrap`.
public struct WrappedLine: Equatable {
    public let text: String
    public let width: Float
}

public struct GlyphEntry {
    public let pageIndex: Int
    public let u0, v0, u1, v1: Float
    public let bearingX, bearingY, width, height: Float   // points, relative to glyph origin on the baseline
}

public struct PositionedGlyph {
    public let entry: GlyphEntry
    public let x, y: Float     // points, relative to line origin (y up from baseline, as CoreText reports)
}

public struct ShapedLine {
    public let glyphs: [PositionedGlyph]
    public let width, ascent, descent, height: Float
    /// Emoji and other glyphs in colour: images at these places (points, y as for the others), as the layout path draws them.
    var colorGlyphs: [(glyph: GlyphAtlas.ColorGlyph, x: Float, y: Float)] = []
}

public final class GlyphAtlas {
    public let device: MTLDevice
    public private(set) var pages: [MTLTexture] = []
    public private(set) var generation: UInt64 = 1

    private let pageSize: Int
    private let padding = 2
    private let softMaxPages = 4
    private let hardMaxPages = 8
    private let retirementSeconds: CFTimeInterval = 0.35
    private var pendingRecycle = false
    private(set) var isVolatile = false

    private struct Shelf { var x = 2, y = 2, rowH = 0, clearedY = 0 }
    private var shelf = Shelf()
    private var retired: [(textures: [MTLTexture], at: CFTimeInterval)] = []

    private struct FontKey: Hashable { let role: FontRole; let sizeTenths: Int }
    /// Keyed by the actual run font (interned id), so fallback fonts' glyph ids never collide.
    struct GlyphKey: Hashable { let font: Int32; let glyph: CGGlyph; let scaleTenths: Int; let phase: UInt8 }
    private struct LineKey: Hashable { let text: String; let font: FontKey; let scaleTenths: Int }

    private var fonts: [FontKey: CTFont] = [:]
    private var fontIDsByName: [String: Int32] = [:]
    private var fontIDsByObject: [ObjectIdentifier: (CTFont, Int32)] = [:]
    /// Colour glyphs (emoji, sbix/COLR fonts) rasterized as RGBA bitmaps, drawn as images.
    struct ColorGlyph { let bitmap: ImageBitmap; let bearingX, bearingY, width, height: Float }
    private var colorGlyphs: [GlyphKey: ColorGlyph] = [:]
    private var colorGlyphBytes = 0
    private var glyphCache: [GlyphKey: GlyphEntry] = [:]
    private var lineCache: [LineKey: ShapedLine] = [:]
    private var lineCachePrev: [LineKey: ShapedLine] = [:]
    private var widthCache: [LineKey: Float] = [:]
    private var widthCachePrev: [LineKey: Float] = [:]
    private let lineCacheLimit = 1600
    private struct WrapKey: Hashable { let text: String; let font: FontKey; let widthTenths: Int }
    private var wrapCache: [WrapKey: [WrappedLine]] = [:]
    private var wrapCachePrev: [WrapKey: [WrappedLine]] = [:]

    /// Glyph rasterization since the last `beginFrame` (diagnostics: first-use glyphs cost CPU in record).
    public private(set) var rasterizedGlyphsThisFrame = 0
    public private(set) var rasterizeMsThisFrame: Double = 0

    // Reused scratch: rasterization allocates nothing in steady state.
    /// One reusable gray bitmap context (grown on demand) instead of a CGContext per glyph.
    private var scratch: CGContext?
    private var scratchW = 0, scratchH = 0
    private var coverage: [UInt8] = []
    private var zeroRow: [UInt8] = []
    private let gray = CGColorSpaceCreateDeviceGray()

    public init(device: MTLDevice, pageSize: Int = 2048) {
        self.device = device
        self.pageSize = pageSize
        appendPage()
    }

    // MARK: Frame hooks

    /// Call once per frame BEFORE building the display list.
    public func beginFrame(now: CFTimeInterval = CACurrentMediaTime()) {
        rasterizedGlyphsThisFrame = 0
        rasterizeMsThisFrame = 0
        if isVolatile { setIdlePurgeable(false) }
        retired.removeAll { now - $0.at >= retirementSeconds }
        if pendingRecycle { recycleAllPages(now: now) }
    }

    /// Mark pages volatile while idle / backgrounded so iOS can take them back under pressure.
    public func setIdlePurgeable(_ volatile: Bool) {
        if volatile {
            guard !isVolatile else { return }
            pages.forEach { $0.setPurgeableIfAllowed(.volatile) }
            isVolatile = true
        } else {
            guard isVolatile else { return }
            isVolatile = false
            var purged = false
            for p in pages where p.setPurgeableIfAllowed(.nonVolatile) == .empty { purged = true }
            if purged { recycleAllPages(now: CACurrentMediaTime()) }
        }
    }

    /// Memory-warning response: drop caches, shrink back to one small page. Safe mid-frame
    /// because the old pages are retired (kept alive) until in-flight command buffers finish.
    /// Font settings changed (Bold Text): drop fonts and every cached glyph and shape.
    public func reset() {
        fonts.removeAll()
        trimMemory()
    }

    public func trimMemory() {
        lineCachePrev.removeAll(); widthCachePrev.removeAll()
        lineCache.removeAll(); widthCache.removeAll()
        wrapCache.removeAll(); wrapCachePrev.removeAll()
        colorGlyphs.removeAll(); colorGlyphBytes = 0
        scratch = nil; scratchW = 0; scratchH = 0; zeroRow = []
        recycleAllPages(now: CACurrentMediaTime())
    }

    // MARK: Fonts & metrics

    private func font(_ key: FontKey) -> CTFont {
        if let f = fonts[key] { return f }
        let size = CGFloat(key.sizeTenths) / 10
        let role = key.role
        let weight = BoldText.weight(role.weight, role.design)
        let ui = systemUIFont(size: size, weight: weight, italic: role.italic, design: role.design)
        let ct = ui as CTFont
        fonts[key] = ct
        return ct
    }

    /// Interned id for a CTFont (PostScript name + size + matrix + variation).
    func fontID(_ f: CTFont) -> Int32 {
        let oid = ObjectIdentifier(f)
        if let (_, id) = fontIDsByObject[oid] { return id }
        var key = CTFontCopyPostScriptName(f) as String
        key += "|\(CTFontGetSize(f))"
        let m = CTFontGetMatrix(f)
        if m != .identity { key += "|\(m.a),\(m.b),\(m.c),\(m.d)" }
        if let v = CTFontCopyVariation(f) as? [AnyHashable: Any], !v.isEmpty {
            key += "|" + v.map { "\($0.key)=\($0.value)" }.sorted().joined(separator: ",")
        }
        let id: Int32
        if let existing = fontIDsByName[key] { id = existing } else { id = Int32(fontIDsByName.count + 1); fontIDsByName[key] = id }
        if fontIDsByObject.count > 1024 { fontIDsByObject.removeAll(keepingCapacity: true) }
        fontIDsByObject[oid] = (f, id)   // keeps the font alive so the identifier can't be reused
        return id
    }

    static func isColorFont(_ f: CTFont) -> Bool { CTFontGetSymbolicTraits(f).contains(.traitColorGlyphs) }

    /// RGBA rasterization for colour glyphs (Apple Color Emoji etc.), cached per font/glyph/scale.
    func colorGlyph(_ glyph: CGGlyph, font: CTFont, fontID: Int32, scale: CGFloat) -> ColorGlyph? {
        let key = GlyphKey(font: fontID, glyph: glyph, scaleTenths: Int((scale * 10).rounded()), phase: 0)
        if let c = colorGlyphs[key] { return c }
        var g = glyph
        var rect = CGRect.zero
        CTFontGetBoundingRectsForGlyphs(font, .default, &g, &rect, 1)
        guard rect.width > 0.01, rect.height > 0.01 else { return nil }
        let pad = 1
        let minX = Int(floor(rect.minX * scale)) - pad, minY = Int(floor(rect.minY * scale)) - pad
        let maxX = Int(ceil(rect.maxX * scale)) + pad, maxY = Int(ceil(rect.maxY * scale)) + pad
        let w = max(2, maxX - minX), h = max(2, maxY - minY)
        guard w < 1024, h < 1024,
              let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.scaleBy(x: scale, y: scale)
        var p = CGPoint(x: -CGFloat(minX) / scale, y: -CGFloat(minY) / scale)
        CTFontDrawGlyphs(font, &g, &p, 1, ctx)
        guard let img = ctx.makeImage() else { return nil }
        let c = ColorGlyph(bitmap: ImageBitmap(cgImage: img, density: scale),
                           bearingX: Float(CGFloat(minX) / scale), bearingY: Float(CGFloat(minY) / scale),
                           width: Float(CGFloat(w) / scale), height: Float(CGFloat(h) / scale))
        colorGlyphBytes += w * h * 4
        if colorGlyphBytes > 24 << 20 { colorGlyphs.removeAll(); colorGlyphBytes = w * h * 4 }
        colorGlyphs[key] = c
        return c
    }

    /// Glyph quad for a run font at a device-pixel phase (public entry for the text layout renderer).
    /// `light`: the letters of light text, see `thickensLightText`. `bold`: widened, for a family without a bold face.
    func glyphEntry(_ glyph: CGGlyph, font: CTFont, fontID: Int32, scale: CGFloat, phase: UInt8, light: Bool = false, bold: Bool = false) -> GlyphEntry? {
        rasterize(glyph: glyph, ctFont: font, fontID: fontID, scale: scale, phase: phase, light: light, bold: bold)
    }

    private func fontKey(_ role: FontRole, _ size: CGFloat) -> FontKey {
        FontKey(role: role, sizeTenths: Int((max(6, size) * 10).rounded()))
    }

    public func lineHeight(role: FontRole, sizePt: CGFloat, multiplier: CGFloat = 1.2) -> Float {
        let f = font(fontKey(role, sizePt))
        return Float((CTFontGetAscent(f) + CTFontGetDescent(f) + CTFontGetLeading(f)) * multiplier / 1.2)
    }

    /// Distance from the top of a line to its baseline (first-line baseline of Text).
    public func ascent(role: FontRole, sizePt: CGFloat) -> CGFloat {
        CTFontGetAscent(font(fontKey(role, sizePt)))
    }

    public func measureWidth(text: String, role: FontRole, sizePt: CGFloat) -> CGFloat {
        let key = LineKey(text: text, font: fontKey(role, sizePt), scaleTenths: 0)
        if let w = widthCache[key] { return CGFloat(w) }
        if let w = widthCachePrev[key] { widthCache[key] = w; return CGFloat(w) }
        let line = makeLine(text, font(key.font))
        let w = Float(CTLineGetTypographicBounds(line, nil, nil, nil))
        if widthCache.count >= lineCacheLimit { widthCachePrev = widthCache; widthCache.removeAll(keepingCapacity: true) }
        widthCache[key] = w
        return CGFloat(w)
    }

    /// Word-wraps `text` to `maxWidth` with CoreText's line breaker (hard newlines always break).
    /// Cached per (text, font, width); the common case (fits on one line) skips the typesetter.
    public func wrap(text: String, role: FontRole, sizePt: CGFloat, maxWidth: CGFloat) -> [WrappedLine] {
        let width = maxWidth.isFinite ? maxWidth : 1e7
        let fk = fontKey(role, sizePt)
        let key = WrapKey(text: text, font: fk, widthTenths: Int((width * 10).rounded(.down)))
        if let c = wrapCache[key] { return c }
        if let c = wrapCachePrev[key] { wrapCache[key] = c; return c }
        var lines: [WrappedLine] = []
        if !text.contains(where: \.isNewline), measureWidth(text: text, role: role, sizePt: sizePt) <= width {
            lines = [WrappedLine(text: text, width: Float(measureWidth(text: text, role: role, sizePt: sizePt)))]
        } else {
            let attrs: [NSAttributedString.Key: Any] = [.init(kCTFontAttributeName as String): font(fk)]
            let attributed = NSAttributedString(string: text, attributes: attrs)
            let ts = CTTypesetterCreateWithAttributedString(attributed)
            let ns = text as NSString
            var start = 0
            while start < ns.length {
                var count = CTTypesetterSuggestLineBreak(ts, start, Double(width))
                if count <= 0 { count = 1 }                         // never stall on a too-narrow width
                let piece = ns.substring(with: NSRange(location: start, length: count))
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                lines.append(WrappedLine(text: piece, width: Float(measureWidth(text: piece, role: role, sizePt: sizePt))))
                start += count
            }
            if lines.isEmpty { lines = [WrappedLine(text: "", width: 0)] }
        }
        if wrapCache.count >= lineCacheLimit { wrapCachePrev = wrapCache; wrapCache.removeAll(keepingCapacity: true) }
        wrapCache[key] = lines
        return lines
    }

    private func makeLine(_ text: String, _ f: CTFont) -> CTLine {
        let attrs: [NSAttributedString.Key: Any] = [.init(kCTFontAttributeName as String): f]
        return CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
    }

    // MARK: Shaping

    public func shapeLine(text: String, role: FontRole, sizePt: CGFloat, scale: CGFloat) -> ShapedLine {
        let fk = fontKey(role, sizePt)
        let scale = max(1, scale)
        let key = LineKey(text: text, font: fk, scaleTenths: Int((scale * 10).rounded()))
        if let c = lineCache[key] { return c }
        if let c = lineCachePrev[key] { lineCache[key] = c; return c }

        let ctFont = font(fk)
        let line = makeLine(text, ctFont)
        var asc: CGFloat = 0, desc: CGFloat = 0, lead: CGFloat = 0
        let width = CGFloat(CTLineGetTypographicBounds(line, &asc, &desc, &lead))

        var out: [PositionedGlyph] = []
        out.reserveCapacity(text.utf16.count)
        var colored: [(glyph: ColorGlyph, x: Float, y: Float)] = []

        for run in (CTLineGetGlyphRuns(line) as? [CTRun]) ?? [] {
            let n = CTRunGetGlyphCount(run)
            guard n > 0 else { continue }
            var glyphs = [CGGlyph](repeating: 0, count: n)
            var pos = [CGPoint](repeating: .zero, count: n)
            CTRunGetGlyphs(run, CFRange(location: 0, length: n), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: n), &pos)
            let attrs = CTRunGetAttributes(run) as NSDictionary
            let runFont = (attrs[kCTFontAttributeName as String] as! CTFont?) ?? ctFont
            let fid = fontID(runFont), phaseSteps = Self.phaseSteps(runFont, scale: scale)
            let isColor = Self.isColorFont(runFont)
            for i in 0..<n {
                // Integer device-pixel origin + quantized fractional phase.
                let rawPx = pos[i].x * scale
                if isColor {
                    if let c = colorGlyph(glyphs[i], font: runFont, fontID: fid, scale: scale) { colored.append((c, Float(rawPx.rounded() / scale), Float(pos[i].y))) }
                    continue
                }
                let basePx = floor(rawPx + 0.002)
                let frac = max(0, rawPx - basePx)
                let phase = UInt8(min(Int(phaseSteps) - 1, Int(floor(frac * phaseSteps))))
                if let e = rasterize(glyph: glyphs[i], ctFont: runFont, fontID: fid, scale: scale, phase: phase) {
                    out.append(PositionedGlyph(entry: e, x: Float(basePx / scale), y: Float(pos[i].y)))
                }
            }
        }
        var shaped = ShapedLine(glyphs: out, width: Float(width), ascent: Float(asc),
                                descent: Float(desc), height: Float(asc + desc + lead))
        shaped.colorGlyphs = colored
        if lineCache.count >= lineCacheLimit { lineCachePrev = lineCache; lineCache.removeAll(keepingCapacity: true) }
        lineCache[key] = shaped
        return shaped
    }

    // MARK: Rasterization

    /// Positions per pixel that CoreGraphics gives a glyph, rounding down: 1 from 33.4 px font size, 2 from half of that,
    /// 3 from a third (iOS stops there, macOS goes on; measured from 8 to 60 px at 1x, 2x and 3x; NativeTextRoundingTests).
    static func phaseSteps(_ font: CTFont, scale: CGFloat) -> CGFloat {
        let steps = max(1, ceil(33.4 / max(1, CTFontGetSize(font) * scale)))
        #if targetEnvironment(macCatalyst)
        return min(8, steps)
        #else
        return min(3, steps)
        #endif
    }

    /// macOS smooths fonts by widening the letters, and light text gets wider ones than dark text (white has a seventh more ink than black at
    /// 13 pt), so the Mac keeps both. iOS draws every color alike.
    #if targetEnvironment(macCatalyst)
    static let thickensLightText = true
    #else
    static let thickensLightText = false
    #endif

    /// Skia's fake bold: how much wider the letters' edge gets, by the size (1/24 up to 9, 1/32 from 36).
    static func fakeBoldWidth(_ size: CGFloat) -> CGFloat {
        let t = min(max((size - 9) / 27, 0), 1)
        return size * (1 / 24 + (1 / 32 - 1 / 24) * t)
    }

    private func rasterize(glyph: CGGlyph, ctFont: CTFont, fontID: Int32, scale: CGFloat, phase: UInt8, light: Bool = false, bold: Bool = false) -> GlyphEntry? {
        if isVolatile { setIdlePurgeable(false) }
        let key = GlyphKey(font: fontID, glyph: glyph, scaleTenths: Int((scale * 10).rounded()), phase: (light ? phase | 0x80 : phase) | (bold ? 0x40 : 0))
        if let c = glyphCache[key] { return c }
        let t0 = CACurrentMediaTime()
        rasterizedGlyphsThisFrame += 1
        defer { rasterizeMsThisFrame += (CACurrentMediaTime() - t0) * 1000 }

        var g = glyph
        var rect = CGRect.zero
        CTFontGetBoundingRectsForGlyphs(ctFont, .default, &g, &rect, 1)
        guard rect.width > 0.01, rect.height > 0.01 else { return nil }
        let widened = bold ? Self.fakeBoldWidth(CTFontGetSize(ctFont)) : 0
        if bold { rect = rect.insetBy(dx: -widened / 2, dy: -widened / 2) }

        let pad = 2
        let minX = Int(floor(rect.minX * scale)) - pad, minY = Int(floor(rect.minY * scale)) - pad
        let maxX = Int(ceil(rect.maxX * scale)) + pad + 1, maxY = Int(ceil(rect.maxY * scale)) + pad
        let w = max(2, maxX - minX), h = max(2, maxY - minY)
        guard w < pageSize - 8, h < pageSize - 8 else { return nil }

        let count = w * h
        if coverage.count < count { coverage = [UInt8](repeating: 0, count: count) }
        if scratch == nil || w > scratchW || h > scratchH {
            scratchW = max(w, scratchW, 128); scratchH = max(h, scratchH, 128)
            scratch = CGContext(data: nil, width: scratchW, height: scratchH, bitsPerComponent: 8,
                                bytesPerRow: scratchW, space: gray, bitmapInfo: CGImageAlphaInfo.none.rawValue)
            if let ctx = scratch {
                ctx.setAllowsAntialiasing(true); ctx.setShouldAntialias(true)
                ctx.setAllowsFontSubpixelPositioning(true); ctx.setShouldSubpixelPositionFonts(true)
                ctx.setAllowsFontSubpixelQuantization(false); ctx.setShouldSubpixelQuantizeFonts(false)
            }
        }
        guard let ctx = scratch, let base = ctx.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
        // Draw black ink on white paper in the bottom-left w×h corner (CG's origin), as before.
        let stride = scratchW, firstRow = scratchH - h
        for r in 0..<h { memset(base + (firstRow + r) * stride, light ? 0 : 0xFF, w) }
        let shiftPt = CGFloat(phase) / Self.phaseSteps(ctFont, scale: scale) / scale
        ctx.saveGState()
        ctx.scaleBy(x: scale, y: scale)
        ctx.setFillColor(gray: light ? 1 : 0, alpha: 1)
        if bold {
            ctx.setStrokeColor(gray: light ? 1 : 0, alpha: 1); ctx.setLineWidth(widened); ctx.setTextDrawingMode(.fillStroke)
        }
        var p = CGPoint(x: -CGFloat(minX) / scale + shiftPt, y: -CGFloat(minY) / scale)
        CTFontDrawGlyphs(ctFont, &g, &p, 1, ctx)
        ctx.restoreGState()
        coverage.withUnsafeMutableBufferPointer { cov in   // ink darkness -> coverage
            let out = cov.baseAddress!
            for r in 0..<h {
                let src = base + (firstRow + r) * stride, dst = out + r * w
                if light { memcpy(dst, src, w) } else { for c in 0..<w { dst[c] = 255 &- src[c] } }
            }
        }

        guard let slot = allocate(w: w, h: h) else { return nil }
        let e = GlyphEntry(pageIndex: slot.page, u0: slot.u0, v0: slot.v0, u1: slot.u1, v1: slot.v1,
                           bearingX: Float(CGFloat(minX) / scale), bearingY: Float(CGFloat(minY) / scale),
                           width: Float(CGFloat(w) / scale), height: Float(CGFloat(h) / scale))
        glyphCache[key] = e
        return e
    }

    // MARK: Pages

    private func appendPage() {
        // First page is small (512² = 256 KiB); later pages full size (2048² = 4 MiB at 1 B/px).
        let size = pages.isEmpty ? min(512, pageSize) : pageSize
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: size, height: size, mipmapped: false)
        d.usage = .shaderRead
        d.storageMode = .shared
        guard let t = device.makeTexture(descriptor: d) else { return }
        t.label = "GlyphAtlas.page\(pages.count)"
        pages.append(t)
        shelf = Shelf()
    }

    private func clearRows(_ page: MTLTexture, upTo y: Int) {
        let limit = min(page.height, y)
        guard limit > shelf.clearedY else { return }
        // One upload for all newly used rows (was one replace call per row).
        let rows = limit - shelf.clearedY
        if zeroRow.count < page.width * rows { zeroRow = [UInt8](repeating: 0, count: page.width * max(rows, 64)) }
        zeroRow.withUnsafeBytes { p in
            page.replace(region: MTLRegionMake2D(0, shelf.clearedY, page.width, rows), mipmapLevel: 0,
                         withBytes: p.baseAddress!, bytesPerRow: page.width)
        }
        shelf.clearedY = limit
    }

    private func allocate(w: Int, h: Int) -> (page: Int, u0: Float, v0: Float, u1: Float, v1: Float)? {
        var page = pages[pages.count - 1]
        if shelf.x + w + padding > page.width { shelf.x = padding; shelf.y += shelf.rowH + padding; shelf.rowH = 0 }
        if shelf.y + h + padding > page.height || w + padding * 2 > page.width {
            if pages.count >= softMaxPages { pendingRecycle = true }   // applied at next beginFrame
            if pages.count >= hardMaxPages { return nil }
            appendPage()
            page = pages[pages.count - 1]
            guard w + padding * 2 <= page.width, h + padding * 2 <= page.height else { return nil }
        }
        clearRows(page, upTo: shelf.y + h + padding)
        coverage.withUnsafeBytes { p in
            page.replace(region: MTLRegionMake2D(shelf.x, shelf.y, w, h), mipmapLevel: 0,
                         withBytes: p.baseAddress!, bytesPerRow: w)
        }
        let inv = 1 / Float(page.width)
        let r = (pages.count - 1, Float(shelf.x) * inv, Float(shelf.y) * inv,
                 Float(shelf.x + w) * inv, Float(shelf.y + h) * inv)
        shelf.x += w + padding
        shelf.rowH = max(shelf.rowH, h)
        return r
    }

    private func recycleAllPages(now: CFTimeInterval) {
        if !pages.isEmpty { retired.append((pages, now)) }   // keep alive for in-flight GPU work
        pages.removeAll(keepingCapacity: true)
        glyphCache.removeAll(keepingCapacity: true)
        lineCache.removeAll(keepingCapacity: true)
        lineCachePrev.removeAll(keepingCapacity: true)
        generation &+= 1
        pendingRecycle = false
        appendPage()
    }
}
#endif
