// Copyright 2025, Christopher Banes and the Haze project contributors
// SPDX-License-Identifier: Apache-2.0

// Modified for SwiftMultiplatform: the blur is the renderer's own pass over what is already drawn beneath, so the picked sources only say where there is one. Noise is left out.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
import SwiftMultiplatform

func platformIsBlurEnabledByDefault() -> Bool { true }

extension ContentDrawScope {
    /// Blurs this element's own content: recorded into a layer with the blur, then the colours, then the mask.
    func drawHazeContent(_ d: HazeBlurDraw) {
        let s = d.style, shown = d.layerBounds, all = shown.insetBy(dx: -s.blurRadius, dy: -s.blurRadius)
        let edge: TileMode = s.isBounded ? .clamp : .decal
        // Only what is shown has pixels to blur when the edge repeats.
        let area = s.isBounded ? shown : all
        var effect: RenderEffect?
        if s.blurRadius > 0 {
            var spec = BlurRadiusSpec.uniform(s.blurRadius)
            if let progressive = s.progressive {
                // The strength's places count in the element, the blur's in the area.
                let own = size
                spec = .shader(maxRadius: s.blurRadius) { _, _ in
                    var b = progressive.asBrush(own).placed(in: CGRect(origin: .zero, size: own))
                    if !b.absolute, b.kind == .linear || b.kind == .radial {
                        func place(_ p: SIMD2<Float>) -> SIMD2<Float> { SIMD2(p.x * Float(own.width), p.y * Float(own.height)) }
                        b = b.moved(place(b.from), b.kind == .linear ? place(b.to) : SIMD2(b.to.x > 0 ? b.to.x : Float(min(own.width, own.height) / 2), 0))
                        b.absolute = true
                    }
                    return b.seen(through: CGAffineTransform(translationX: area.minX, y: area.minY))
                }
            }
            effect = spec.createRenderEffect(size: area.size, density: Density(density: PixelGrid.scale), edgeTreatment: edge)
        }
        for case let .colorFilter(f, _) in s.colorEffects { effect = effect?.then(.colorFilter(f)) ?? .colorFilter(f) }
        let group = s.alpha < 1 || s.mask != nil ? beginLayer(alpha: s.alpha, colorFilter: nil) : nil
        let end = beginEffectLayer(effect, rect: area, shown: shown)
        if s.backgroundColor.a > 0 { drawRect(s.backgroundColor, topLeft: area.origin, size: area.size) }
        drawContent()
        end?()
        for e in s.colorEffects {
            switch e {
            case let .tint(c, mode): drawRect(c, topLeft: shown.origin, size: shown.size, blendMode: mode)
            case let .tintBrush(b, mode): drawRect(b, blendMode: mode)
            case .colorFilter: break
            }
        }
        if let mask = s.mask { drawRect(mask, blendMode: .dstIn) }
        group?()
    }
}
extension DrawScope {
    func drawHazeBlur(_ d: HazeBlurDraw) {
        // The pass knows neither noise nor other blend modes; plain tints are put together into one.
        var tint = Color(0, 0, 0, 0)
        for case let .tint(c, .srcOver) in d.style.colorEffects { tint = tint.a == 0 ? c : c.compositeOver(tint) }
        var g = GlassSpec(rect: CGRect(origin: origin, size: size), radii: .zero, cornerStyle: 0, blur: RenderEffect.sigma(forRadius: d.style.blurRadius), refraction: 0, bezel: 0,
                          tint: tint, saturation: 1, highlight: 0, dispersion: 0, alpha: Float(d.style.alpha), rimWidth: 0)
        // From one end of the element to the other, all or nothing: the fade of the scroll edges. Any other gradient, and a mask, by its own strengths.
        if d.style.mask == nil, case let .linearGradient(_, start, a, end, b)? = d.style.progressive, start.y == 0, end.y == .infinity, end.x == .infinity || end.x == start.x,
           min(a, b) == 0, max(a, b) == 1 {
            g.edgeFade = a > b ? 1 : -1
        } else {
            for b in [d.style.progressive?.asBrush(size), d.style.mask] { if let b { g.fade(by: b) } }
        }
        g.adaptsToSetting = false
        recorder.addGlass(g)
    }
}
extension GlassSpec {
    /// Shows as strongly as the brush's alpha. A brush that is no line or circle (a sweep, a picture, a shader) changes nothing.
    mutating func fade(by brush: Brush) {
        if brush.kind == .solid { alpha *= brush.start.a; return }
        guard brush.kind == .linear || brush.kind == .radial, fades.count < 2 else { return }
        let b = brush.fractions(of: CGRect(origin: .zero, size: rect.size)), stops = b.stops ?? [ColorStop(0, b.start), ColorStop(1, b.end)]
        func strength(_ t: Float) -> Float {
            guard let after = stops.firstIndex(where: { $0.offset >= t }) else { return stops.last?.color.a ?? 1 }
            guard after > 0, stops[after].offset > stops[after - 1].offset else { return stops[after].color.a }
            let from = stops[after - 1], to = stops[after]
            return from.color.a + (to.color.a - from.color.a) * (t - from.offset) / (to.offset - from.offset)
        }
        let radial = b.kind == .radial, last = Float(Fade.samples - 1)
        // A radius of nothing is half the shorter side.
        let to = radial ? SIMD2(b.to.x > 0.01 ? b.to.x : Float(min(rect.width, rect.height) / 2), 0) : b.to
        fades.append(Fade(from: b.from, to: to, isRadial: radial, strengths: (0..<Fade.samples).map { strength(Float($0) / last) }))
    }
}
#endif
