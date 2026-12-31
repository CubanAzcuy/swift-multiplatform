/*
 * Copyright 2019 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift: ShaderBrush.transform, Brush.composite and an app's own ShaderBrush for the Brush struct, and ImageShader on Apple.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's `ShaderBrush` subclass: a brush an app makes for the size of what is drawn. `Brush(yours)` is the brush.
/// Its places count from the drawing's top left corner. Brushes that are equal draw the same.
public protocol CustomShaderBrush: Equatable {
    func createShader(size: CGSize) -> Shader
}

/// What a brush needs beyond colours and places. Never changed once made.
package final class BrushExtra: Equatable {
    /// ShaderBrush's `transform`, in the drawing's coordinates.
    var transform: CGAffineTransform?
    /// The same once placed, in the layer's coordinates, where the places alone can't say it.
    var local: CGAffineTransform?
    var custom: (make: (CGSize) -> Brush, value: any CustomShaderBrush, same: (any CustomShaderBrush) -> Bool)?
    var composite: (dst: Brush, src: Brush, mode: BlendMode)?
    /// What `custom` made last, for one size, as Compose's ShaderBrush keeps its shader. Not part of `==` or `copy()`.
    var made: (size: CGSize, brush: Brush)?
    /// What the whole is faded by (a composite or an app's brush has no colours of its own to fade).
    var fade: Float = 1

    func copy() -> BrushExtra {
        let e = BrushExtra()
        e.transform = transform; e.local = local; e.custom = custom; e.composite = composite; e.fade = fade
        return e
    }
    var isEmpty: Bool { transform == nil && local == nil && custom == nil && composite == nil && fade == 1 }

    package static func == (a: BrushExtra, b: BrushExtra) -> Bool {
        if a === b { return true }
        guard a.transform == b.transform, a.local == b.local, a.fade == b.fade else { return false }
        switch (a.custom, b.custom) {
        case (nil, nil): break
        case let (x?, y?): if !x.same(y.value) { return false }
        default: return false
        }
        switch (a.composite, b.composite) {
        case (nil, nil): return true
        case let (x?, y?): return x.dst == y.dst && x.src == y.src && x.mode == y.mode
        default: return false
        }
    }
}

public extension Brush {
    init(_ custom: some CustomShaderBrush) {
        self.init(kind: .custom, start: Color(1, 1, 1), end: Color(1, 1, 1), from: .zero, to: .zero)
        let e = BrushExtra()
        func box<B: CustomShaderBrush>(_ b: B) { e.custom = ({ b.createShader(size: $0) }, b, { ($0 as? B) == b }) }
        box(custom)
        extra = e
        open = true
    }

    /// Compose's `Brush.composite(dstBrush, srcBrush, blendMode)`: `srcBrush` blended onto `dstBrush`, inside the shape.
    static func composite(_ dstBrush: Brush, _ srcBrush: Brush, _ blendMode: BlendMode) -> Brush {
        var b = Brush(kind: .composite, start: Color(1, 1, 1), end: Color(1, 1, 1), from: .zero, to: .zero)
        let e = BrushExtra()
        e.composite = (dstBrush, srcBrush, blendMode)
        b.extra = e
        b.open = true
        return b
    }

    /// Compose's `ShaderBrush.transform`: moves, turns or stretches the colours, not the shape. A plain colour has none.
    var transform: Matrix? {
        get {
            guard let t = extra?.transform else { return nil }
            var m = Matrix()
            m[0, 0] = Float(t.a); m[0, 1] = Float(t.b); m[1, 0] = Float(t.c); m[1, 1] = Float(t.d); m[3, 0] = Float(t.tx); m[3, 1] = Float(t.ty)
            return m
        }
        set {
            guard kind != .solid else { return }
            changeExtra { $0.transform = newValue.flatMap { $0.isIdentity() ? nil : $0.affine } }
        }
    }
}

extension Brush {
    mutating func changeExtra(_ change: (BrushExtra) -> Void) {
        let e = extra?.copy() ?? BrushExtra()
        change(e)
        extra = e.isEmpty ? nil : e
    }

    /// Drawn in several steps through a mask of the shape: a composite, a brush turned in a way its places can't say, and
    /// on Apple a picture.
    var needsLayer: Bool {
        if kind == .composite || kind == .custom { return true }
        #if os(Android) || os(Linux)
        return false      // android.graphics.Shader takes its matrix, and pictures, itself
        #else
        return kind == .image || extra?.local != nil
        #endif
    }

    /// `placed(in:)` for a brush with more than places.
    func placedExtra(_ e: BrushExtra, in area: CGRect) -> Brush {
        if let custom = e.custom {
            var made: Brush
            if let kept = e.made, kept.size == area.size { made = kept.brush } else { made = custom.make(area.size); e.made = (area.size, made) }
            if let outer = e.transform { made.changeExtra { $0.transform = ($0.transform ?? .identity).concatenating(outer) } }
            return made.multipliedAlpha(e.fade).placed(in: area)
        }
        if let c = e.composite {
            var parts = (c.dst, c.src)
            if let outer = e.transform {
                if parts.0.kind != .solid { parts.0.changeExtra { $0.transform = ($0.transform ?? .identity).concatenating(outer) } }
                if parts.1.kind != .solid { parts.1.changeExtra { $0.transform = ($0.transform ?? .identity).concatenating(outer) } }
            }
            var b = self
            b.changeExtra { $0.transform = nil; $0.composite = (parts.0.placed(in: area), parts.1.placed(in: area), c.mode) }
            b.open = false
            return b
        }
        guard let m = e.transform else { return self }
        var b = self
        b.changeExtra { $0.transform = nil }
        b = b.placed(in: area)
        // About the drawing's top left corner.
        let t = CGAffineTransform(translationX: -area.minX, y: -area.minY).concatenating(m).concatenating(CGAffineTransform(translationX: area.minX, y: area.minY))
        if let folded = b.folded(t) { return folded }
        b.changeExtra { $0.local = t }
        return b
    }

    /// A gradient whose places alone say the same as `t` around it: any `t` for a linear one, a move and even scale (and a
    /// turn, for a radial one) for the others.
    private func folded(_ t: CGAffineTransform) -> Brush? {
        let det = t.a * t.d - t.b * t.c
        guard absolute, det != 0 else { return nil }
        func at(_ p: SIMD2<Float>) -> CGPoint { CGPoint(x: CGFloat(p.x), y: CGFloat(p.y)).applying(t) }
        func simd(_ p: CGPoint) -> SIMD2<Float> { SIMD2(Float(p.x), Float(p.y)) }
        switch kind {
        case .linear:
            let dx = CGFloat(to.x - from.x), dy = CGFloat(to.y - from.y), l = dx * dx + dy * dy
            guard l > 0 else { return nil }
            // Lines of one colour stay lines; the new axis is at right angles to them.
            let nx = (t.d * dx - t.b * dy) / det / l, ny = (-t.c * dx + t.a * dy) / det / l, n = nx * nx + ny * ny
            let a = at(from)
            return moved(simd(a), simd(CGPoint(x: a.x + nx / n, y: a.y + ny / n)))
        case .radial:
            let scale = hypot(t.a, t.b)
            guard abs(t.a - t.d) < 1e-6 * scale, abs(t.b + t.c) < 1e-6 * scale else { return nil }
            return moved(simd(at(from)), SIMD2(to.x * Float(scale), 0))
        case .sweep:
            guard t.b == 0, t.c == 0, t.a > 0, t.a == t.d else { return nil }
            return moved(simd(at(from)), to)
        default: return nil
        }
    }
}

extension Recorder {
    /// The same for what goes to the recorder without a DrawScope: Appearance's shadow rectangles, and text.
    func drawLayered(_ brush: Brush, bounds: CGRect, _ shape: (Brush) -> Void) {
        DrawScope(recorder: self, origin: .zero, size: bounds.size).drawLayered(brush, bounds: bounds, shape)
    }
}

extension DrawScope {
    /// Draws a brush that `needsLayer`: its colours over `bounds` (the drawing's coordinates, holding the whole shape) into
    /// a layer, of which only what `shape` covers is kept.
    func drawLayered(_ brush: Brush, bounds: CGRect, _ shape: (Brush) -> Void) {
        let r = recorder
        let fade = CGFloat(brush.extra?.fade ?? 1) * CGFloat(r.alphaMultiplier), filter = r.colorFilter, mode = r.blendMode
        r.blendMode = .srcOver
        defer { r.blendMode = mode }
        guard let outer = beginLayer(alpha: fade, colorFilter: nil, blendMode: mode) else {
            shape(.solid(brush.extra?.composite?.dst.start ?? brush.start))      // no layer to draw into: one colour
            return
        }
        let multiplier = r.alphaMultiplier
        r.alphaMultiplier = 1
        if let c = brush.extra?.composite {
            paint(c.dst, over: bounds)
            r.blendMode = c.mode
            paint(c.src, over: bounds)
            r.blendMode = .srcOver
        } else {
            paint(brush, over: bounds)
        }
        r.colorFilter = nil
        let mask = beginLayer(alpha: 1, colorFilter: nil, blendMode: .dstIn)
        r.blendMode = .srcOver
        shape(.solid(Color(0, 0, 0)))
        mask?()
        r.colorFilter = filter
        r.alphaMultiplier = multiplier
        outer()
    }

    /// One brush over all of `rect`.
    private func paint(_ brush: Brush, over rect: CGRect) {
        #if !(os(Android) || os(Linux))
        if let t = brush.extra?.local {
            // Turned by the recorder, over the rectangle that covers `rect` once turned.
            var b = brush
            b.changeExtra { $0.local = nil }
            let layer = rect.offsetBy(dx: origin.x, dy: origin.y).applying(t.inverted())
            let saved = recorder.transform
            recorder.transform = t.concatenating(saved)
            paint(b, over: layer.offsetBy(dx: -origin.x, dy: -origin.y))
            recorder.transform = saved
            return
        }
        if brush.kind == .image { tile(brush, over: rect); return }
        #endif
        if brush.needsLayer { drawLayered(brush, bounds: rect) { drawRect($0, topLeft: rect.origin, size: rect.size) }; return }
        drawRect(brush, topLeft: rect.origin, size: rect.size)
    }
}

#if !(os(Android) || os(Linux))
extension DrawScope {
    /// The pieces of one direction that cover `low ..< high`: what of the picture (in pixels), where it goes, and whether it
    /// is turned round.
    private static func tiles(_ mode: TileMode, _ pixels: CGFloat, _ step: CGFloat, _ start: CGFloat, _ low: CGFloat, _ high: CGFloat)
        -> [(from: CGFloat, length: CGFloat, at: CGFloat, width: CGFloat, flipped: Bool)] {
        let first = ((low - start) / step).rounded(.down), last = ((high - start) / step).rounded(.up) - 1
        switch mode {
        case .decal: return [(0, pixels, start, step, false)]
        case .clamp:      // the picture, and its outermost pixels drawn out to the edges
            var out: [(CGFloat, CGFloat, CGFloat, CGFloat, Bool)] = [(0, pixels, start, step, false)]
            if low < start { out.append((0, 1, low, start - low, false)) }
            if high > start + step { out.append((pixels - 1, 1, start + step, high - start - step, false)) }
            return out
        case .repeated, .mirror:
            guard last >= first, last - first < 1024 else { return [] }
            return (Int(first)...Int(last)).map { (0, pixels, start + CGFloat($0) * step, step, mode == .mirror && $0 & 1 != 0) }
        }
    }

    /// An image brush over `rect` (the drawing's coordinates), tile by tile.
    func tile(_ brush: Brush, over rect: CGRect) {
        guard let image = brush.image, image.width > 0, image.height > 0 else { return }
        let start = brush.absolute ? CGPoint(x: CGFloat(brush.from.x) - origin.x, y: CGFloat(brush.from.y) - origin.y) : rect.origin
        let w = CGFloat(image.width) / image.density, h = CGFloat(image.height) / image.density
        // Past the most tiles that are drawn one by one, both directions repeating alike are one quad.
        if brush.tileMode == brush.tileModeY, brush.tileMode == .repeated || brush.tileMode == .mirror,
           max(rect.width / w, rect.height / h) >= 1023 {
            let was = recorder.tileSampler
            recorder.tileSampler = brush.tileMode == .mirror ? 2 : 1
            defer { recorder.tileSampler = was }
            drawImage(image, srcOffset: CGPoint(x: (rect.minX - start.x) / w * CGFloat(image.width), y: (rect.minY - start.y) / h * CGFloat(image.height)),
                      srcSize: CGSize(width: rect.width / w * CGFloat(image.width), height: rect.height / h * CGFloat(image.height)),
                      dstOffset: rect.origin, dstSize: rect.size, alpha: CGFloat(brush.start.a))
            return
        }
        let across = DrawScope.tiles(brush.tileMode, CGFloat(image.width), w, start.x, rect.minX, rect.maxX)
        let down = DrawScope.tiles(brush.tileModeY, CGFloat(image.height), h, start.y, rect.minY, rect.maxY)
        for y in down {
            for x in across {
                let draw = { [self] in
                    drawImage(image, srcOffset: CGPoint(x: x.from, y: y.from), srcSize: CGSize(width: x.length, height: y.length),
                              dstOffset: CGPoint(x: x.at, y: y.at), dstSize: CGSize(width: x.width, height: y.width), alpha: CGFloat(brush.start.a))
                }
                if x.flipped || y.flipped {
                    scale(x.flipped ? -1 : 1, y.flipped ? -1 : 1, pivot: CGPoint(x: x.at + x.width / 2, y: y.at + y.width / 2), draw)
                } else {
                    draw()
                }
            }
        }
    }
}
#endif
#endif
