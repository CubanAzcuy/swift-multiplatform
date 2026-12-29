// SPDX-License-Identifier: Apache-2.0
// The strength of a progressive blur from a brush the blur's shader can't read by itself: two brushes in one, or one turned askew.
// It becomes a small picture of its alpha. Android and Linux give the brush to the shader as it is.
#if canImport(UIKit)
import UIKit

struct BrushAlpha {
    /// The longer side of the picture, in pixels. It is read with smoothing, as a blur's strength changes slowly.
    private static let side: CGFloat = 128
    private let brush: Brush, size: CGSize
    private let undo: CGAffineTransform?
    private let parts: [BrushAlpha]
    private var pixels: [UInt32] = []

    /// `brush` as placed in an area of `size` that starts at zero.
    private init(_ brush: Brush, _ size: CGSize) {
        self.brush = brush; self.size = size
        undo = brush.extra?.local?.inverted()
        parts = brush.extra?.composite.map { [BrushAlpha($0.dst, size), BrushAlpha($0.src, size)] } ?? []
        if brush.kind == .image, let i = brush.image {
            pixels = [UInt32](repeating: 0, count: i.width * i.height)
            i.readPixels(&pixels)
        }
    }

    /// A picture whose alpha is the brush's, or the brush itself where the shader reads it. An app's own shader inside a composite counts as opaque.
    static func readable(_ brush: Brush, _ size: CGSize) -> Brush {
        let placed = brush.placed(in: CGRect(origin: .zero, size: size))
        guard placed.kind == .composite || placed.extra?.local != nil && placed.kind != .shader, size.width > 0, size.height > 0 else { return brush }
        let scale = side / max(size.width, size.height), w = max(1, Int((size.width * scale).rounded(.up))), h = max(1, Int((size.height * scale).rounded(.up)))
        let from = BrushAlpha(placed, size)
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        for y in 0 ..< h { for x in 0 ..< w {
            bytes[(y * w + x) * 4 + 3] = UInt8((min(max(from.at(CGPoint(x: (CGFloat(x) + 0.5) / scale, y: (CGFloat(y) + 0.5) / scale)), 0), 1) * 255).rounded())
        } }
        guard let data = CGDataProvider(data: Data(bytes) as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB),
              let made = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: space,
                                 bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: data, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { return brush }
        return ImageShader(ImageBitmap(cgImage: made, density: scale))
    }

    private func at(_ point: CGPoint) -> Float {
        let p = undo.map { point.applying($0) } ?? point
        if let e = brush.extra, let mode = e.composite?.mode { return e.fade * Self.blend(mode, src: parts[1].at(p), dst: parts[0].at(p)) }
        let full = brush.absolute ? CGSize(width: 1, height: 1) : size
        let from = CGPoint(x: CGFloat(brush.from.x) * full.width, y: CGFloat(brush.from.y) * full.height)
        let dx = p.x - from.x, dy = p.y - from.y
        switch brush.kind {
        case .linear:
            let ax = CGFloat(brush.to.x) * full.width - from.x, ay = CGFloat(brush.to.y) * full.height - from.y, length = ax * ax + ay * ay
            return strength(length > 0 ? Float((dx * ax + dy * ay) / length) : 1)
        case .radial:
            let radius = brush.to.x > 0 ? CGFloat(brush.to.x) : min(size.width, size.height) / 2
            return strength(Float((dx * dx + dy * dy).squareRoot() / max(radius, 0.01)))
        case .sweep:
            let turn = atan2(dy, dx) / (2 * .pi)
            return strength(Float(turn < 0 ? turn + 1 : turn))
        case .image:
            guard let i = brush.image, let x = Self.place(Int(((p.x - (brush.absolute ? from.x : 0)) * i.density).rounded(.down)), i.width, brush.tileMode),
                  let y = Self.place(Int(((p.y - (brush.absolute ? from.y : 0)) * i.density).rounded(.down)), i.height, brush.tileModeY) else { return 0 }
            return Float(pixels[y * i.width + x] >> 24) / 255
        case .solid: return brush.start.a
        default: return 1
        }
    }
    private func strength(_ along: Float) -> Float {
        var t = along
        switch brush.tileMode {
        case .repeated: t -= t.rounded(.down)
        case .mirror: let r = t * 0.5; t = 1 - abs((r - r.rounded(.down)) * 2 - 1)
        case .decal: if t < 0 || t > 1 { return 0 }
        default: break
        }
        guard let stops = brush.stops, let first = stops.first else { return brush.start.a + (brush.end.a - brush.start.a) * min(max(t, 0), 1) }
        var last = first
        for s in stops {
            if t <= s.offset { return s.offset > last.offset ? last.color.a + (s.color.a - last.color.a) * max(0, (t - last.offset) / (s.offset - last.offset)) : s.color.a }
            last = s
        }
        return last.color.a
    }
    private static func place(_ i: Int, _ n: Int, _ tile: TileMode) -> Int? {
        if i >= 0, i < n { return i }
        let around = ((i % (2 * n)) + 2 * n) % (2 * n)
        switch tile {
        case .repeated: return around % n
        case .mirror: return around < n ? around : 2 * n - 1 - around
        case .decal: return nil
        default: return min(max(i, 0), n - 1)
        }
    }
    /// What a blend mode makes of two alphas.
    private static func blend(_ mode: BlendMode, src s: Float, dst d: Float) -> Float {
        switch mode {
        case .clear: 0
        case .src, .dstAtop: s
        case .dst, .srcAtop: d
        case .srcIn, .dstIn, .modulate: s * d
        case .srcOut: s * (1 - d)
        case .dstOut: d * (1 - s)
        case .xor: s + d - 2 * s * d
        case .plus: min(1, s + d)
        default: s + d - s * d
        }
    }
}
#endif
