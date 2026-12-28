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
    /// The glyph outlines already built, by line and span: an animated brush records at every frame.
    final class Outlines { var paths: [Int64: CGPath] = [:] }
    let outlines = Outlines()
    /// Where a span has no color of its own, the text is light (`GlyphAtlas.thickensLightText`).
    var light = false
    var glyphs: [Glyph] = []
    var colorGlyphs: [ColorGlyph] = []
    var decorations: [Box] = []
    var backgrounds: [Box] = []
    var hasShadow = false
    /// Which spans have glyphs on which lines, for the text that is drawn from outlines.
    struct LineSpan: Equatable { let line: Int32; let span: Int32 }
    var glyphSpans: [LineSpan] = []
}

extension ResolvedSpan {
    /// The brush and draw style this span's letters are filled with; nil where plain glyphs in one colour do.
    func outlined(_ whole: TextPaint) -> (brush: Brush?, alpha: CGFloat?, style: DrawStyle)? {
        let style = drawStyle ?? whole.drawStyle ?? .fill
        // The whole text's brush wins over a span's colour, as the shader of Android's paint does.
        let fill = brush ?? whole.brush
        if fill == nil && style == .fill { return nil }
        return (fill, brush != nil ? alpha : whole.alpha, style)
    }
}

extension TextLayoutResult {
    /// The outlines of one line's glyphs that belong to `span`, from the layout's origin. Colour glyphs have none.
    func glyphOutlines(line: Int, span: Int32) -> CGPath {
        let l = lines[line], path = CGMutablePath()
        for run in (CTLineGetGlyphRuns(l.ctLine) as? [CTRun]) ?? [] {
            let n = CTRunGetGlyphCount(run)
            let attrs = CTRunGetAttributes(run) as NSDictionary
            guard n > 0, attrs[TextLayouter.placeholderKey.rawValue] == nil,
                  Int32((attrs[TextLayouter.spanKey.rawValue] as? Int) ?? 0) == span,
                  let font = attrs[kCTFontAttributeName as String].map({ $0 as! CTFont }), !GlyphAtlas.isColorFont(font) else { continue }
            let baseline = l.baseline - (spans.indices.contains(Int(span)) ? spans[Int(span)].baselineShift : 0)
            var glyphs = [CGGlyph](repeating: 0, count: n)
            var pos = [CGPoint](repeating: .zero, count: n)
            CTRunGetGlyphs(run, CFRange(location: 0, length: n), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: n), &pos)
            let matrix = CTRunGetTextMatrix(run)
            for i in 0..<n {
                let p = pos[i].applying(matrix)
                var t = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: l.x + p.x, ty: baseline - p.y)
                if let outline = CTFontCreatePathForGlyph(font, glyphs[i], &t) { path.addPath(outline) }
            }
        }
        return path
    }

    func render(_ atlas: GlyphAtlas, scale: CGFloat, color: Color = .black) -> RenderedText {
        func isLight(_ c: Color) -> Bool { GlyphAtlas.thickensLightText && 0.3 * c.r + 0.59 * c.g + 0.11 * c.b > 0.5 }
        let light = isLight(color)
        if let r = rendered, r.light == light, r.scale == scale, r.generation == atlas.generation, r.atlas == ObjectIdentifier(atlas) { return r }
        var out = RenderedText(scale: scale, generation: atlas.generation, atlas: ObjectIdentifier(atlas), light: light)
        // TextMotion.Animated, Skia's subpixel positioning: each letter exactly where it falls, not on a pixel or one of its steps.
        // CoreText's advances are linear already, which is the other half of it.
        let animated = layoutInput.style.paragraph.textMotion == .Animated
        for (line, l) in lines.enumerated() {
            for run in (CTLineGetGlyphRuns(l.ctLine) as? [CTRun]) ?? [] {
                let n = CTRunGetGlyphCount(run)
                guard n > 0 else { continue }
                let attrs = CTRunGetAttributes(run) as NSDictionary
                if attrs[TextLayouter.placeholderKey.rawValue] != nil { continue }   // inline content draws itself
                guard let font = attrs[kCTFontAttributeName as String].map({ $0 as! CTFont }) else { continue }
                let spanIdx = Int32((attrs[TextLayouter.spanKey.rawValue] as? Int) ?? 0)
                let span = spans.indices.contains(Int(spanIdx)) ? spans[Int(spanIdx)] : nil
                if let shadow = span?.shadow, shadow != .None { out.hasShadow = true }
                let baseline = l.baseline - (span?.baselineShift ?? 0)
                var glyphs = [CGGlyph](repeating: 0, count: n)
                var pos = [CGPoint](repeating: .zero, count: n)
                CTRunGetGlyphs(run, CFRange(location: 0, length: n), &glyphs)
                CTRunGetPositions(run, CFRange(location: 0, length: n), &pos)
                // A stretched or sheared font (TextGeometricTransform) has its matrix on the run, not in the positions.
                let matrix = CTRunGetTextMatrix(run)
                if matrix != .identity { for i in 0..<n { pos[i] = pos[i].applying(matrix) } }
                let fid = atlas.fontID(font), lightRun = span?.color.map(isLight) ?? light
                let isColor = GlyphAtlas.isColorFont(font)
                let phaseSteps = GlyphAtlas.phaseSteps(font, scale: scale)
                let bold = attrs[TextLayouter.fakeBoldKey.rawValue] != nil
                for i in 0..<n {
                    let rawPx = (l.x + pos[i].x) * scale
                    if isColor {
                        guard let cg = atlas.colorGlyph(glyphs[i], font: font, fontID: fid, scale: scale) else { continue }
                        let x = Float((animated ? rawPx : rawPx.rounded()) / scale) + cg.bearingX
                        out.colorGlyphs.append(.init(bitmap: cg.bitmap, x: x, baseline: Float(baseline),
                                                     yOff: Float(pos[i].y) + cg.bearingY + cg.height, w: cg.width, h: cg.height, span: spanIdx))
                        continue
                    }
                    let basePx = animated ? rawPx : floor(rawPx + 0.002)
                    let frac = max(0, rawPx - basePx)
                    let phase = UInt8(min(Int(phaseSteps) - 1, Int(floor(frac * phaseSteps))))
                    guard let e = atlas.glyphEntry(glyphs[i], font: font, fontID: fid, scale: scale, phase: phase, light: lightRun, bold: bold) else { continue }
                    out.glyphs.append(.init(entry: e, x: Float(basePx / scale) + e.bearingX, baseline: Float(baseline),
                                            yOff: Float(pos[i].y) + e.bearingY + e.height, span: spanIdx))
                    if out.glyphSpans.last != .init(line: Int32(line), span: spanIdx) { out.glyphSpans.append(.init(line: Int32(line), span: spanIdx)) }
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
    func addTextLayout(_ layout: TextLayoutResult, origin: CGPoint, color: Color, alpha: Float = 1, clipSize: CGSize? = nil,
                       paint: TextPaint = TextPaint()) {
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
        // TextMotion.Animated: not on whole pixels, so that moving text does not step.
        let animated = layout.layoutInput.style.paragraph.textMotion == .Animated
        let ox = animated ? Float(origin.x) : (Float(origin.x) * s).rounded() / s
        // Letters with a brush or a Stroke are filled from their outlines; the rest come from the glyph atlas.
        var outlined: [Int32: (brush: Brush?, alpha: CGFloat?, style: DrawStyle)] = [:]
        for (i, span) in spans.enumerated() { if let o = span.outlined(paint) { outlined[Int32(i)] = o } }
        if rt.hasShadow {
            for g in rt.glyphs {
                guard outlined[g.span] == nil, let sh = spans[Int(g.span)].shadow, sh != .None, sh.color.a > 0, !Self.isBlurred(sh) else { continue }
                var c = sh.color
                if alpha < 1 { c = c.copy(alpha: c.a * alpha) }
                let at = Float(origin.y + sh.offset.y) + g.baseline
                let baseline = animated ? at : (at * s).rounded() / s
                glyph(g.entry, x: ox + Float(sh.offset.x) + g.x, y: baseline - g.yOff, color: c)
            }
            for entry in rt.glyphSpans where outlined[entry.span] == nil {
                guard let sh = spans[Int(entry.span)].shadow, sh.color.a > 0, Self.isBlurred(sh) else { continue }
                addShadow(sh, of: glyphOutlines(layout, rt, entry), stroke: nil, alpha: alpha,
                          origin: CGPoint(x: CGFloat(ox), y: animated ? origin.y : (origin.y * scale).rounded() / scale))
            }
        }
        addGlyphs(rt.glyphs, skips: { !outlined.isEmpty && outlined[$0] != nil }, color: spanColor) { g in
            let baseline = animated ? Float(origin.y) + g.baseline : ((Float(origin.y) + g.baseline) * s).rounded() / s
            return (ox + g.x, baseline - g.yOff)
        }
        for cg in rt.colorGlyphs {
            guard let tex = TextureCache.shared.texture(for: cg.bitmap, device: atlas.device) else { continue }
            let baseline = animated ? Float(origin.y) + cg.baseline : ((Float(origin.y) + cg.baseline) * s).rounded() / s
            addImage(tex, rect: CGRect(x: CGFloat(ox + cg.x), y: CGFloat(baseline - cg.yOff), width: CGFloat(cg.w), height: CGFloat(cg.h)),
                     uv: SIMD4(0, 0, 1, 1), alpha: spanColor(cg.span).a, colorFilter: nil, nearest: false)
        }
        if !outlined.isEmpty { addOutlines(layout, rt, outlined, origin: CGPoint(x: CGFloat(ox), y: animated ? origin.y : (origin.y * scale).rounded() / scale), color: spanColor, alpha: alpha) }
        DrawScope.drawBullets(layout, self, origin: CGPoint(x: CGFloat(ox), y: origin.y), color: color, alpha: alpha)
        for d in rt.decorations {
            let rect = d.rect.offsetBy(dx: origin.x, dy: origin.y)
            if let o = outlined[d.span], let brush = o.brush {
                let area = CGRect(origin: origin, size: layout.paragraphSize)
                addRect(rect, brush: brush.placed(in: area).multipliedAlpha(Float(o.alpha ?? 1) * alpha), radii: .zero)
            } else {
                addRect(rect, brush: .solid(spanColor(d.span)), radii: .zero)
            }
        }
    }

    /// Below that a blur can't be seen, and the glyphs are drawn once more in the shadow's colour.
    private static func isBlurred(_ sh: Shadow) -> Bool { sh.blurRadius > 0.5 }

    private func glyphOutlines(_ layout: TextLayoutResult, _ rt: RenderedText, _ entry: RenderedText.LineSpan) -> CGPath {
        let key = Int64(entry.line) << 32 | Int64(UInt32(bitPattern: entry.span))
        if let p = rt.outlines.paths[key] { return p }
        let path = layout.glyphOutlines(line: Int(entry.line), span: entry.span)
        rt.outlines.paths[key] = path
        return path
    }

    /// The outlines in the shadow's colour under a Gaussian of Skia's sigma for that radius (`SkBlurMask::ConvertRadiusToSigma`).
    private func addShadow(_ sh: Shadow, of path: CGPath, stroke: StrokeStyle?, alpha: Float, origin: CGPoint) {
        let t = transform, tScale = max(abs(t.a * t.d - t.b * t.c).squareRoot(), 0.01)
        let sigma = Self.isBlurred(sh) ? 0.57735 * sh.blurRadius + 0.5 / scale : 0
        guard !path.isEmpty, let m = PathMasks.shared.mask(path, evenOdd: false, stroke: stroke, scale: scale * tScale, blur: sigma, device: atlas.device) else { return }
        addMask(m.texture, rect: m.rect.offsetBy(dx: origin.x + sh.offset.x, dy: origin.y + sh.offset.y), brush: .solid(sh.color), alpha: alpha)
    }

    /// Fills or strokes the glyph outlines. A gradient spans the whole paragraph, as ShaderBrushSpan's does.
    private func addOutlines(_ layout: TextLayoutResult, _ rt: RenderedText,
                             _ outlined: [Int32: (brush: Brush?, alpha: CGFloat?, style: DrawStyle)], origin: CGPoint,
                             color: (Int32) -> Color, alpha: Float) {
        let area = CGRect(origin: .zero, size: layout.paragraphSize)
        let t = transform
        let tScale = max(abs(t.a * t.d - t.b * t.c).squareRoot(), 0.01)
        for entry in rt.glyphSpans {
            guard let o = outlined[entry.span] else { continue }
            let path = glyphOutlines(layout, rt, entry)
            var stroke = o.style.strokeStyle
            if stroke?.width == 0 { stroke?.width = 1 / scale }
            guard !path.isEmpty, let m = PathMasks.shared.mask(path, evenOdd: false, stroke: stroke, scale: scale * tScale,
                                                               device: atlas.device) else { continue }
            let rect = m.rect.offsetBy(dx: origin.x, dy: origin.y)
            if let sh = layout.spans[Int(entry.span)].shadow, sh != .None, sh.color.a > 0 {
                addShadow(sh, of: path, stroke: stroke, alpha: alpha, origin: origin)
            }
            if let brush = o.brush {
                addMask(m.texture, rect: rect, brush: brush.placed(in: area.offsetBy(dx: origin.x, dy: origin.y)),
                        alpha: Float(o.alpha ?? 1) * alpha)
            } else {
                addMask(m.texture, rect: rect, brush: .solid(color(entry.span)), alpha: 1)
            }
        }
    }
}
#endif
