#if canImport(UIKit)
import UIKit
import CoreText

/// Glyph quads and decorations of a TextLayoutResult at one scale, relative to the layout origin.
/// Built once per (scale, atlas generation) and replayed on every record.
struct RenderedText {
    struct Glyph { let entry: GlyphEntry; let x: Float; let baseline: Float; let yOff: Float; let span: Int32 }
    struct ColorGlyph { let bitmap: ImageBitmap; let x: Float; let baseline: Float; let yOff: Float; let w: Float; let h: Float; let span: Int32 }
    struct Box { let rect: CGRect; let span: Int32 }
    let scale: CGFloat
    let generation: UInt64
    let atlas: ObjectIdentifier
    /// Where a span has no color of its own, the text is light (`GlyphAtlas.thickensLightText`).
    var light = false
    var glyphs: [Glyph] = []
    var colorGlyphs: [ColorGlyph] = []
    var decorations: [Box] = []
    var backgrounds: [Box] = []
    var hasShadow = false
}

extension TextLayoutResult {
    func render(_ atlas: GlyphAtlas, scale: CGFloat, color: Color = .black) -> RenderedText {
        func isLight(_ c: Color) -> Bool { GlyphAtlas.thickensLightText && 0.3 * c.red + 0.59 * c.green + 0.11 * c.blue > 0.5 }
        let light = isLight(color)
        if let r = rendered, r.light == light, r.scale == scale, r.generation == atlas.generation, r.atlas == ObjectIdentifier(atlas) { return r }
        var out = RenderedText(scale: scale, generation: atlas.generation, atlas: ObjectIdentifier(atlas), light: light)
        for l in lines {
            for run in (CTLineGetGlyphRuns(l.ctLine) as? [CTRun]) ?? [] {
                let n = CTRunGetGlyphCount(run)
                guard n > 0 else { continue }
                let attrs = CTRunGetAttributes(run) as NSDictionary
                if attrs[TextLayouter.placeholderKey.rawValue] != nil { continue }   // inline content draws itself
                guard let font = attrs[kCTFontAttributeName as String].map({ $0 as! CTFont }) else { continue }
                let spanIdx = Int32((attrs[TextLayouter.spanKey.rawValue] as? Int) ?? 0)
                let span = spans.indices.contains(Int(spanIdx)) ? spans[Int(spanIdx)] : nil
                if span?.shadow != nil { out.hasShadow = true }
                let baseline = l.baseline - (span?.baselineShift ?? 0)
                var glyphs = [CGGlyph](repeating: 0, count: n)
                var pos = [CGPoint](repeating: .zero, count: n)
                CTRunGetGlyphs(run, CFRange(location: 0, length: n), &glyphs)
                CTRunGetPositions(run, CFRange(location: 0, length: n), &pos)
                let fid = atlas.fontID(font), lightRun = span?.color.map(isLight) ?? light
                let isColor = GlyphAtlas.isColorFont(font)
                let phaseSteps = GlyphAtlas.phaseSteps(font, scale: scale)
                for i in 0..<n {
                    let rawPx = (l.x + pos[i].x) * scale
                    if isColor {
                        guard let cg = atlas.colorGlyph(glyphs[i], font: font, fontID: fid, scale: scale) else { continue }
                        let x = Float((rawPx).rounded() / scale) + cg.bearingX
                        out.colorGlyphs.append(.init(bitmap: cg.bitmap, x: x, baseline: Float(baseline),
                                                     yOff: Float(pos[i].y) + cg.bearingY + cg.height, w: cg.width, h: cg.height, span: spanIdx))
                        continue
                    }
                    let basePx = floor(rawPx + 0.002)
                    let frac = max(0, rawPx - basePx)
                    let phase = UInt8(min(Int(phaseSteps) - 1, Int(floor(frac * phaseSteps))))
                    guard let e = atlas.glyphEntry(glyphs[i], font: font, fontID: fid, scale: scale, phase: phase, light: lightRun) else { continue }
                    out.glyphs.append(.init(entry: e, x: Float(basePx / scale) + e.bearingX, baseline: Float(baseline),
                                            yOff: Float(pos[i].y) + e.bearingY + e.height, span: spanIdx))
                }
                guard let span else { continue }
                if span.background != nil || !span.decoration.isEmpty {
                    let runW = CGFloat(CTRunGetTypographicBounds(run, CFRange(location: 0, length: 0), nil, nil, nil))
                    let x0 = l.x + pos[0].x
                    if span.background != nil {
                        out.backgrounds.append(.init(rect: CGRect(x: x0, y: l.top, width: runW, height: l.bottom - l.top), span: spanIdx))
                    }
                    let thickness = max(1 / scale, CTFontGetUnderlineThickness(font))
                    if span.decoration.contains(.underline) {
                        let y = baseline - CTFontGetUnderlinePosition(font)
                        out.decorations.append(.init(rect: CGRect(x: x0, y: y - thickness / 2, width: runW, height: thickness), span: spanIdx))
                    }
                    if span.decoration.contains(.lineThrough) {
                        let y = baseline - CTFontGetXHeight(font) / 2
                        out.decorations.append(.init(rect: CGRect(x: x0, y: y - thickness / 2, width: runW, height: thickness), span: spanIdx))
                    }
                }
            }
        }
        rendered = out
        return out
    }
}

extension Recorder {
    /// Draws a laid-out text at `origin` (layer points). `color` is used where spans don't set one;
    /// `clipSize` clips to the text bounds (TextOverflow.Clip with visual overflow).
    func addTextLayout(_ layout: TextLayoutResult, origin: CGPoint, color: Color, alpha: Float = 1, clipSize: CGSize? = nil) {
        let rt = layout.render(atlas, scale: scale, color: color)
        let saved = clip
        if let cs = clipSize {
            let b = CGRect(origin: origin, size: cs).applying(transform)
            var c = SIMD4<Float>(Float(b.minX), Float(b.minY), Float(b.maxX), Float(b.maxY))
            if saved.z >= saved.x { c = SIMD4(max(c.x, saved.x), max(c.y, saved.y), min(c.z, saved.z), min(c.w, saved.w)) }
            clip = c
        }
        defer { clip = saved }
        let spans = layout.spans
        func spanColor(_ i: Int32) -> Color {
            var c = (spans.indices.contains(Int(i)) ? spans[Int(i)].color : nil) ?? color
            if alpha < 1 { c = c.copy(alpha: c.a * alpha) }
            return c
        }
        for b in rt.backgrounds {
            guard var bg = spans[Int(b.span)].background else { continue }
            if alpha < 1 { bg = bg.copy(alpha: bg.a * alpha) }
            addRect(b.rect.offsetBy(dx: origin.x, dy: origin.y), brush: .solid(bg), radii: .zero)
        }
        let s = Float(scale)
        let ox = (Float(origin.x) * s).rounded() / s
        if rt.hasShadow {
            for g in rt.glyphs {
                guard let sh = spans[Int(g.span)].shadow, sh.color.a > 0 else { continue }
                var c = sh.color
                if alpha < 1 { c = c.copy(alpha: c.a * alpha) }
                let taps: [(CGFloat, CGFloat)] = sh.blurRadius > 0.5
                    ? [(-0.5, -0.5), (0.5, -0.5), (-0.5, 0.5), (0.5, 0.5), (0, 0)].map { ($0.0 * sh.blurRadius, $0.1 * sh.blurRadius) }
                    : [(0, 0)]
                let tapColor = taps.count > 1 ? c.copy(alpha: c.a * 0.35) : c
                for (dx, dy) in taps {
                    let baseline = ((Float(origin.y + sh.offset.y + dy) + g.baseline) * s).rounded() / s
                    glyph(g.entry, x: ox + Float(sh.offset.x + dx) + g.x, y: baseline - g.yOff, color: tapColor)
                }
            }
        }
        for g in rt.glyphs {
            let baseline = ((Float(origin.y) + g.baseline) * s).rounded() / s
            glyph(g.entry, x: ox + g.x, y: baseline - g.yOff, color: spanColor(g.span))
        }
        for cg in rt.colorGlyphs {
            guard let tex = TextureCache.shared.texture(for: cg.bitmap, device: atlas.device) else { continue }
            let baseline = ((Float(origin.y) + cg.baseline) * s).rounded() / s
            addImage(tex, rect: CGRect(x: CGFloat(ox + cg.x), y: CGFloat(baseline - cg.yOff), width: CGFloat(cg.w), height: CGFloat(cg.h)),
                     uv: SIMD4(0, 0, 1, 1), alpha: spanColor(cg.span).a, colorFilter: nil, nearest: false)
        }
        for d in rt.decorations {
            addRect(d.rect.offsetBy(dx: origin.x, dy: origin.y), brush: .solid(spanColor(d.span)), radii: .zero)
        }
    }
}
#endif
