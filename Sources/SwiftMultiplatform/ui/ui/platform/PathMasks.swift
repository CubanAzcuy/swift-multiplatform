#if canImport(UIKit)
import UIKit
import Metal

/// Coverage masks for paths: CoreGraphics rasterizes the fill (or stroked outline) at device scale into
/// an R8 texture, drawn as a tinted quad. Masks are cached by geometry, style and scale (LRU, byte
/// budget), so a re-recorded layer with the same path reuses its mask. Rasterizing on the CPU keeps every
/// fill rule, cap, join, miter and path effect exact; the GPU only samples.
final class PathMasks {
    static let shared = PathMasks()

    struct Mask { let texture: MTLTexture; let rect: CGRect }

    private struct Key: Hashable {
        let geometry: Int
        let evenOdd: Bool
        let stroke: StrokeStyle?
        let scaleQ: Int
    }
    private struct Entry { let mask: Mask; let bytes: Int; var tick: UInt64 }
    private var entries: [Key: Entry] = [:]
    private var bytes = 0
    private var tick: UInt64 = 0
    var budgetBytes = 48 << 20
    private let gray = CGColorSpaceCreateDeviceGray()

    /// Mask of `path` filled (stroke nil) or stroked, rasterized for `scale` device pixels per point.
    func mask(_ path: CGPath, evenOdd: Bool, stroke: StrokeStyle?, scale: CGFloat, device: MTLDevice) -> Mask? {
        tick &+= 1
        let s = max(0.25, min(scale, 16))
        let key = Key(geometry: PathMasks.hash(path), evenOdd: evenOdd, stroke: stroke, scaleQ: Int((s * 8).rounded()))
        if var e = entries[key] { e.tick = tick; entries[key] = e; return e.mask }

        var shape = path
        var fillEvenOdd = evenOdd
        if let st = stroke {
            if let fx = st.pathEffect { shape = fx.apply(shape) }
            // Width 0 is a hairline: one device pixel.
            let w = st.width > 0 ? st.width : 1 / s
            shape = shape.copy(strokingWithWidth: w, lineCap: st.cap.cg, lineJoin: st.join.cg, miterLimit: st.miter)
            fillEvenOdd = false
        }
        guard !shape.isEmpty else { return nil }
        let b = shape.boundingBoxOfPath
        guard b.width.isFinite, b.height.isFinite, b.width > 0 || b.height > 0 else { return nil }

        // Pixel-aligned bounds with a 1px border for antialiasing; huge masks are rasterized coarser.
        var rs = s
        let maxSide: CGFloat = 4096
        if max(b.width, b.height) * rs > maxSide - 4 { rs = (maxSide - 4) / max(b.width, b.height) }
        let px0 = floor(b.minX * rs) - 1, py0 = floor(b.minY * rs) - 1
        let px1 = ceil(b.maxX * rs) + 1, py1 = ceil(b.maxY * rs) + 1
        let w = Int(px1 - px0), h = Int(py1 - py0)
        guard w > 0, h > 0 else { return nil }

        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                  space: gray, bitmapInfo: CGImageAlphaInfo.none.rawValue),
              let data = ctx.data else { return nil }
        ctx.setShouldAntialias(true)
        // y-down: memory row 0 is the top of the mask (path y = py0 / rs).
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)
        ctx.translateBy(x: -px0, y: -py0)
        ctx.scaleBy(x: rs, y: rs)
        ctx.addPath(shape)
        ctx.setFillColor(gray: 1, alpha: 1)
        ctx.fillPath(using: fillEvenOdd ? .evenOdd : .winding)

        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: w, height: h, mipmapped: false)
        d.usage = .shaderRead
        d.storageMode = .shared
        guard let tex = device.makeTexture(descriptor: d) else { return nil }
        tex.label = "PathMask"
        tex.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: data, bytesPerRow: ctx.bytesPerRow)

        let mask = Mask(texture: tex, rect: CGRect(x: px0 / rs, y: py0 / rs, width: CGFloat(w) / rs, height: CGFloat(h) / rs))
        entries[key] = Entry(mask: mask, bytes: w * h, tick: tick)
        bytes += w * h
        evict()
        return mask
    }

    private func evict() {
        guard bytes > budgetBytes else { return }
        // Down to three quarters, so that an animated path doesn't sort every entry again at each miss.
        for (k, e) in entries.sorted(by: { $0.value.tick < $1.value.tick }) where bytes > budgetBytes / 4 * 3 {
            bytes -= e.bytes
            entries[k] = nil
        }
    }

    func trimMemory() { entries.removeAll(); bytes = 0 }

    /// Geometry hash: every element type and point.
    static func hash(_ path: CGPath) -> Int {
        var h = Hasher()
        path.applyWithBlock { e in
            let el = e.pointee
            h.combine(el.type.rawValue)
            let n: Int
            switch el.type {
            case .moveToPoint, .addLineToPoint: n = 1
            case .addQuadCurveToPoint: n = 2
            case .addCurveToPoint: n = 3
            default: n = 0
            }
            for i in 0..<n { h.combine(el.points[i].x); h.combine(el.points[i].y) }
        }
        return h.finalize()
    }
}

extension StrokeStyle: Hashable {
    public func hash(into h: inout Hasher) {
        h.combine(width); h.combine(miter); h.combine(cap); h.combine(join)
        if let fx = pathEffect { h.combine(String(describing: fx)) }
    }
}

extension StrokeCap {
    var cg: CGLineCap { switch self { case .butt: return .butt; case .round: return .round; case .square: return .square } }
}

extension StrokeJoin {
    var cg: CGLineJoin { switch self { case .miter: return .miter; case .round: return .round; case .bevel: return .bevel } }
}
#endif
