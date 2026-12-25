#if canImport(UIKit)
import Metal
import simd

/// Decides which lenses can read their backdrop at the same time.
///
/// A lens reads what is drawn under it, so the main pass must stop first, and on a phone or tablet GPU every stop stores
/// and reloads the whole target. Drawing in plain order stops once per lens on a page of cards with glass on each.
/// Most of those lenses don't touch one another, so everything gets the earliest pass it can be in:
/// a lens comes one pass after whatever it reads; anything drawn over (or read by) a lens stays with it or later.
/// Things that overlap keep their order, so the picture is the same.
struct GlassPasses {
    struct Item {
        /// Where it paints, target pixels (never smaller than what it paints).
        var box: CGRect
        /// A lens: the area it reads.
        var reads: CGRect?
    }

    /// The pass of each item: 0 before the first stop, n after the nth. Lenses are always in 1 or later.
    static func assign(_ items: [Item]) -> [Int] {
        // With very many commands one rect per pass is compared instead of each: more passes at worst, never a wrong picture.
        let coarse = items.count > 1200
        var painted: [[CGRect]] = [], read: [[CGRect]] = []
        func add(_ r: CGRect, _ level: Int, _ to: inout [[CGRect]]) {
            while to.count <= level { to.append([]) }
            if coarse, let old = to[level].first { to[level][0] = old.union(r) } else { to[level].append(r) }
        }
        func highest(_ r: CGRect, _ lists: [[CGRect]]) -> Int? {
            lists.indices.reversed().first { lists[$0].contains { $0.intersects(r) } }
        }
        return items.map { item in
            guard !item.box.isEmpty else { return item.reads == nil ? 0 : 1 }
            var level = max(highest(item.box, painted) ?? 0, highest(item.box, read) ?? 0)
            if let reads = item.reads {
                level = max(level, 1, (highest(reads, painted) ?? 0) + 1)
                add(reads, level, &read)
            }
            add(item.box, level, &painted)
            return level
        }
    }

    /// Bounds of what a command paints, inside its scissor: from the recorded instances, because the scissor is often the whole page.
    static func box(_ command: DrawCommand) -> CGRect {
        func rect(_ s: MTLScissorRect) -> CGRect { CGRect(x: s.x, y: s.y, width: s.width, height: s.height) }
        func bounds<T>(_ u: LayerUniforms, _ buffer: MTLBuffer, _ range: Range<Int>, _ s: MTLScissorRect,
                       _ quad: (T) -> (rect: SIMD4<Float>, grow: Float, m: SIMD4<Float>, t: SIMD4<Float>)) -> CGRect {
            let sc = rect(s), w = u.matrix
            guard !sc.isEmpty, range.count <= 512, w.columns.0.w == 0, w.columns.1.w == 0, w.columns.3.w == 1 else { return sc }
            let p = buffer.contents().assumingMemoryBound(to: T.self)
            var lo = SIMD2<Float>(repeating: .infinity), hi = -lo
            for i in range {
                let q = quad(p[i])
                let a = SIMD2(q.rect.x - q.grow, q.rect.y - q.grow), b = SIMD2(q.rect.x + q.rect.z + q.grow, q.rect.y + q.rect.w + q.grow)
                for c in [a, SIMD2(b.x, a.y), SIMD2(a.x, b.y), b] {
                    let l = SIMD2(q.m.x * c.x + q.m.z * c.y + q.t.x, q.m.y * c.x + q.m.w * c.y + q.t.y)
                    let o = w * SIMD4(l.x, l.y, 0, 1)
                    lo = simd_min(lo, SIMD2(o.x, o.y)); hi = simd_max(hi, SIMD2(o.x, o.y))
                }
            }
            guard lo.x <= hi.x, lo.y <= hi.y else { return sc }
            return CGRect(x: CGFloat(lo.x) - 1, y: CGFloat(lo.y) - 1, width: CGFloat(hi.x - lo.x) + 2, height: CGFloat(hi.y - lo.y) + 2).intersection(sc)
        }
        func corners(_ u: LayerUniforms, _ q: SIMD4<Float>, _ s: MTLScissorRect) -> CGRect {
            let w = u.matrix, sc = rect(s)
            guard !sc.isEmpty, w.columns.0.w == 0, w.columns.1.w == 0, w.columns.3.w == 1 else { return sc }
            var r = CGRect.null
            for (x, y) in [(q.x, q.y), (q.x + q.z, q.y), (q.x, q.y + q.w), (q.x + q.z, q.y + q.w)] {
                let o = w * SIMD4(x, y, 0, 1)
                r = r.union(CGRect(x: CGFloat(o.x) - 1, y: CGFloat(o.y) - 1, width: 2, height: 2))
            }
            return r.intersection(sc)
        }
        switch command {
        case let .rects(u, b, r, s): return bounds(u, b, r, s) { (i: RectInstance) in (i.rect, i.params.z, i.m, i.t) }
        case let .glyphs(u, b, r, _, s): return bounds(u, b, r, s) { (i: GlyphInstance) in (i.rect, 0, i.m, i.t) }
        case let .images(u, b, r, _, s): return bounds(u, b, r, s) { (i: ImageInstance) in (i.rect, 0, i.m, i.t) }
        case let .mesh(_, _, s): return rect(s)
        case let .composite(u, _, q, s, _), let .shadow(u, q, _, s): return corners(u, q, s)
        case let .stencilClip(_, _, _, s, _): return rect(s)
        case let .glass(g, s):
            return g.paintedPx.insetBy(dx: -1, dy: -1).intersection(rect(s))
        }
    }
}
#endif
