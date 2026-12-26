//
// Curves are measured and cut as in Skia's SkContourMeasure (BSD-3-Clause, https://skia.org), which Android's PathMeasure
// uses: a piece of a curve is a curve again, and lengths come from the same subdivision.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's PathMeasure: lengths, points and pieces of one contour of a path at a time.
public final class PathMeasure {
    /// A line, quad or cubic: 2 to 4 points.
    private typealias Curve = [CGPoint]
    /// The path up to `distance`, which is `t` along curve `curve`.
    private struct Segment { var distance: CGFloat, curve: Int, t: CGFloat }
    private struct Contour { var curves: [Curve] = [], segments: [Segment] = [], closed = false }
    private var contours: [Contour] = [], index = 0
    /// Half a pixel.
    private var tolerance: CGFloat = 0.5

    public init() {}
    convenience init(_ path: CGPath) { self.init(); load(path, false) }

    public func setPath(_ path: Path?, forceClosed: Bool) {
        if let path { load(path.cgPath, forceClosed) } else { contours = []; index = 0 }
    }

    private func load(_ path: CGPath, _ forceClosed: Bool) {
        contours = []; index = 0; tolerance = 0.5 / PixelGrid.scale
        var c = Contour(), first = CGPoint.zero, last = CGPoint.zero
        func finish(_ closed: Bool) {
            if closed || forceClosed { c.closed = true; if !c.curves.isEmpty { add([last, first], &c) } }
            if !c.segments.isEmpty { contours.append(c) }
            c = Contour(); last = first
        }
        path.applyWithBlock { e in
            let p = e.pointee.points
            switch e.pointee.type {
            case .moveToPoint: finish(false); first = p[0]; last = first
            case .addLineToPoint: add([last, p[0]], &c); last = p[0]
            case .addQuadCurveToPoint: add([last, p[0], p[1]], &c); last = p[1]
            case .addCurveToPoint: add([last, p[0], p[1], p[2]], &c); last = p[2]
            case .closeSubpath: finish(true)
            @unknown default: break
            }
        }
        finish(false)
    }

    private func add(_ curve: Curve, _ c: inout Contour) {
        let before = c.segments.count
        divide(curve, 0, 1 << 30, c.curves.count, &c)
        if c.segments.count > before { c.curves.append(curve) }
    }
    /// Halves the curve until it is flat to half a pixel. `t` counts in 2^30ths.
    private func divide(_ p: Curve, _ t0: Int, _ t1: Int, _ curve: Int, _ c: inout Contour) {
        if p.count > 2, (t1 - t0) >> 10 != 0, bends(p) {
            let (a, b) = PathMeasure.cut(p, 0.5), half = (t0 + t1) >> 1
            divide(a, t0, half, curve, &c); divide(b, half, t1, curve, &c)
            return
        }
        let from = c.segments.last?.distance ?? 0, to = from + hypot(p[p.count - 1].x - p[0].x, p[p.count - 1].y - p[0].y)
        if to > from { c.segments.append(Segment(distance: to, curve: curve, t: t1 == 1 << 30 ? 1 : CGFloat(t1) / CGFloat(1 << 30))) }
    }
    private func bends(_ p: Curve) -> Bool {
        func off(_ q: CGPoint, _ t: CGFloat, _ e: CGPoint) -> Bool { max(abs(q.x - (p[0].x + (e.x - p[0].x) * t)), abs(q.y - (p[0].y + (e.y - p[0].y) * t))) > tolerance }
        if p.count == 3 {       // the middle of the curve against the middle of the chord
            return max(abs(p[1].x / 2 - (p[0].x + p[2].x) / 4), abs(p[1].y / 2 - (p[0].y + p[2].y) / 4)) > tolerance
        }
        return off(p[1], 1 / 3, p[3]) || off(p[2], 2 / 3, p[3])
    }
    /// The point at `t` alone, with no arrays for the halves.
    private static func point(_ p: Curve, _ t: CGFloat) -> CGPoint {
        var x = SIMD4<Double>(), y = SIMD4<Double>()
        for i in p.indices { x[i] = Double(p[i].x); y[i] = Double(p[i].y) }
        for n in stride(from: p.count - 1, to: 0, by: -1) {
            for i in 0..<n { x[i] += (x[i + 1] - x[i]) * Double(t); y[i] += (y[i + 1] - y[i]) * Double(t) }
        }
        return CGPoint(x: CGFloat(x[0]), y: CGFloat(y[0]))
    }
    /// De Casteljau: the curve before and after `t`.
    private static func cut(_ p: Curve, _ t: CGFloat) -> (Curve, Curve) {
        var row = p, a = [p[0]], b = [p[p.count - 1]]
        while row.count > 1 {
            for i in 0..<(row.count - 1) { row[i] = CGPoint(x: row[i].x + (row[i + 1].x - row[i].x) * t, y: row[i].y + (row[i + 1].y - row[i].y) * t) }
            row.removeLast(); a.append(row[0]); b.append(row[row.count - 1])
        }
        return (a, b.reversed())
    }

    private var contour: Contour? { index < contours.count ? contours[index] : nil }
    /// Length of the current contour.
    public var length: CGFloat { contour?.segments.last?.distance ?? 0 }
    public var isClosed: Bool { contour?.closed ?? false }
    /// Moves to the next contour; false when there is none.
    @discardableResult
    public func nextContour() -> Bool {
        guard index + 1 < contours.count else { return false }
        index += 1; return true
    }

    /// The curve at `distance` and how far along it that is.
    private func locate(_ distance: CGFloat, _ c: Contour) -> (curve: Int, t: CGFloat) {
        let s = c.segments
        var lo = 0, hi = s.count - 1
        while lo < hi { let mid = (lo + hi) / 2; if s[mid].distance < distance { lo = mid + 1 } else { hi = mid } }
        let before = lo > 0 ? s[lo - 1].distance : 0, t = lo > 0 && s[lo - 1].curve == s[lo].curve ? s[lo - 1].t : 0
        return (s[lo].curve, t + (s[lo].t - t) * (distance - before) / (s[lo].distance - before))
    }

    public func getPosition(_ distance: CGFloat) -> CGPoint {
        guard let c = contour, !distance.isNaN else { return CGPoint(x: CGFloat.nan, y: CGFloat.nan) }
        let at = locate(min(max(0, distance), length), c)
        return PathMeasure.point(c.curves[at.curve], at.t)
    }

    /// Unit tangent at `distance`.
    public func getTangent(_ distance: CGFloat) -> CGPoint {
        guard let c = contour, !distance.isNaN else { return CGPoint(x: CGFloat.nan, y: CGFloat.nan) }
        let at = locate(min(max(0, distance), length), c), p = c.curves[at.curve], (a, b) = PathMeasure.cut(p, at.t)
        // Along the control points at the cut; at an end where they coincide, along the next ones.
        for (from, to) in [(b[0], b[1]), (a[a.count - 2], a[a.count - 1]), (p[0], p[p.count - 1])] {
            let l = hypot(to.x - from.x, to.y - from.y)
            if l > 1e-9 { return CGPoint(x: (to.x - from.x) / l, y: (to.y - from.y) / l) }
        }
        return .zero
    }

    /// Appends the piece between `startDistance` and `stopDistance` to `destination`.
    @discardableResult
    public func getSegment(_ startDistance: CGFloat, _ stopDistance: CGFloat, _ destination: Path, startWithMoveTo: Bool = true) -> Bool {
        let a = max(0, startDistance), b = min(length, stopDistance)
        guard a <= b, let c = contour else { return false }
        let from = locate(a, c), to = locate(b, c)
        var last = PathMeasure.point(c.curves[from.curve], from.t)
        if startWithMoveTo || destination.isEmpty { destination.moveTo(last.x, last.y) }
        func piece(_ i: Int, _ t0: CGFloat, _ t1: CGFloat) {
            guard t0 != t1 else { destination.lineTo(last.x, last.y); return }      // nothing but its caps
            var p = c.curves[i]
            if t0 > 0 { p = PathMeasure.cut(p, t0).1 }
            if t1 < 1 { p = PathMeasure.cut(p, (t1 - t0) / (1 - t0)).0 }
            last = p[p.count - 1]
            switch p.count {
            case 2: destination.lineTo(p[1].x, p[1].y)
            case 3: destination.quadraticTo(p[1].x, p[1].y, p[2].x, p[2].y)
            default: destination.cubicTo(p[1].x, p[1].y, p[2].x, p[2].y, p[3].x, p[3].y)
            }
        }
        if from.curve == to.curve { piece(from.curve, from.t, to.t); return true }
        piece(from.curve, from.t, 1)
        for i in (from.curve + 1)..<to.curve { piece(i, 0, 1) }
        piece(to.curve, 0, to.t)
        return true
    }
}
#endif
