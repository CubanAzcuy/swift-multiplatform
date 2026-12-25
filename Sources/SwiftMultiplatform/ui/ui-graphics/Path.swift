/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// androidx.compose.ui.graphics: Path, PathFillType, PathOperation, PathEffect, PathMeasure, Stroke.
// Geometry is a CGPath; drawing rasterizes fills/strokes into cached coverage masks (PathMasks).

public enum PathFillType: Equatable {
    case nonZero, evenOdd
    public static let NonZero = PathFillType.nonZero
    public static let EvenOdd = PathFillType.evenOdd
}

public enum PathOperation: Equatable {
    case difference, intersect, union, xor, reverseDifference
    public static let Difference = PathOperation.difference
    public static let Intersect = PathOperation.intersect
    public static let Union = PathOperation.union
    public static let Xor = PathOperation.xor
    public static let ReverseDifference = PathOperation.reverseDifference
}

/// Compose's Path. Mutating calls bump `generationID`, which keys the mask cache.
public final class Path {
    private(set) var cgPath = CGMutablePath()
    public var fillType: PathFillType = .nonZero { didSet { if fillType != oldValue { changed() } } }
    /// Compose's `Path.generationId`.
    public private(set) var generationID = 0
    private var last: CGPoint = .zero

    public init() {}
    public init(_ path: CGPath) { cgPath = path.mutableCopy() ?? CGMutablePath(); last = path.currentPoint }

    private func changed() { generationID &+= 1 }

    public var isEmpty: Bool { cgPath.isEmpty }
    public var isConvex: Bool { false }
    /// Bounds of the control points' hull (Compose's `getBounds()`).
    public func getBounds() -> CGRect { cgPath.isEmpty ? .zero : cgPath.boundingBoxOfPath }

    // Building (absolute)
    public func moveTo(_ x: CGFloat, _ y: CGFloat) { cgPath.move(to: CGPoint(x: x, y: y)); last = CGPoint(x: x, y: y); changed() }
    public func lineTo(_ x: CGFloat, _ y: CGFloat) {
        ensureStarted(); cgPath.addLine(to: CGPoint(x: x, y: y)); last = CGPoint(x: x, y: y); changed()
    }
    public func quadraticTo(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) {
        ensureStarted()
        cgPath.addQuadCurve(to: CGPoint(x: x2, y: y2), control: CGPoint(x: x1, y: y1)); last = CGPoint(x: x2, y: y2); changed()
    }
    /// Older Compose name.
    public func quadraticBezierTo(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) { quadraticTo(x1, y1, x2, y2) }
    public func cubicTo(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ x3: CGFloat, _ y3: CGFloat) {
        ensureStarted()
        cgPath.addCurve(to: CGPoint(x: x3, y: y3), control1: CGPoint(x: x1, y: y1), control2: CGPoint(x: x2, y: y2))
        last = CGPoint(x: x3, y: y3); changed()
    }

    // Building (relative to the current point)
    public func relativeMoveTo(_ dx: CGFloat, _ dy: CGFloat) { moveTo(last.x + dx, last.y + dy) }
    public func relativeLineTo(_ dx: CGFloat, _ dy: CGFloat) { lineTo(last.x + dx, last.y + dy) }
    public func relativeQuadraticTo(_ dx1: CGFloat, _ dy1: CGFloat, _ dx2: CGFloat, _ dy2: CGFloat) {
        let p = last; quadraticTo(p.x + dx1, p.y + dy1, p.x + dx2, p.y + dy2)
    }
    public func relativeCubicTo(_ dx1: CGFloat, _ dy1: CGFloat, _ dx2: CGFloat, _ dy2: CGFloat, _ dx3: CGFloat, _ dy3: CGFloat) {
        let p = last; cubicTo(p.x + dx1, p.y + dy1, p.x + dx2, p.y + dy2, p.x + dx3, p.y + dy3)
    }

    /// Arc of the oval inscribed in `rect`, angles in degrees clockwise from 3 o'clock (y down).
    public func arcTo(_ rect: CGRect, startAngleDegrees: CGFloat, sweepAngleDegrees: CGFloat, forceMoveTo: Bool) {
        let arc = Path.arcPath(rect, startAngleDegrees, sweepAngleDegrees)
        let start = arc.isEmpty ? last : Path.firstPoint(arc)
        if forceMoveTo || cgPath.isEmpty { cgPath.move(to: start) } else { cgPath.addLine(to: start) }
        var first = true
        arc.applyWithBlock { e in   // continue the current subpath: skip the arc's leading moveTo
            let pts = e.pointee.points
            defer { first = false }
            switch e.pointee.type {
            case .moveToPoint: if !first { self.cgPath.move(to: pts[0]) }
            case .addLineToPoint: self.cgPath.addLine(to: pts[0])
            case .addQuadCurveToPoint: self.cgPath.addQuadCurve(to: pts[1], control: pts[0])
            case .addCurveToPoint: self.cgPath.addCurve(to: pts[2], control1: pts[0], control2: pts[1])
            case .closeSubpath: self.cgPath.closeSubpath()
            @unknown default: break
            }
        }
        last = cgPath.currentPoint; changed()
    }
    public func arcToRad(_ rect: CGRect, startAngleRadians: CGFloat, sweepAngleRadians: CGFloat, forceMoveTo: Bool) {
        arcTo(rect, startAngleDegrees: startAngleRadians * 180 / .pi, sweepAngleDegrees: sweepAngleRadians * 180 / .pi,
              forceMoveTo: forceMoveTo)
    }

    public func close() { cgPath.closeSubpath(); last = cgPath.isEmpty ? .zero : cgPath.currentPoint; changed() }
    public func reset() { cgPath = CGMutablePath(); last = .zero; changed() }
    public func rewind() { reset() }

    // Shapes
    // Unlike Compose, what is added without a `Direction` winds clockwise.
    public func addRect(_ rect: CGRect) { cgPath.addRect(rect); last = rect.origin; changed() }
    public func addRect(_ rect: CGRect, _ direction: Direction) {
        if direction == .clockwise { addRect(rect); return }
        cgPath.move(to: CGPoint(x: rect.minX, y: rect.minY))
        cgPath.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        cgPath.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        cgPath.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        cgPath.closeSubpath()
        last = rect.origin; changed()
    }
    public func addOval(_ oval: CGRect) { cgPath.addEllipse(in: oval); last = cgPath.currentPoint; changed() }
    public func addOval(_ oval: CGRect, _ direction: Direction) {
        if direction == .clockwise { addOval(oval); return }
        addMirrored(oval) { $0.addOval(oval) }
    }
    public func addRoundRect(_ roundRect: RoundRect, _ direction: Direction) {
        if direction == .clockwise { addRoundRect(roundRect); return }
        let r = roundRect.boundingRect       // mirrored: what is left goes right
        addMirrored(r) {
            $0.addRoundRect(r, topLeft: roundRect.topRightCornerRadius.x, topRight: roundRect.topLeftCornerRadius.x,
                            bottomRight: roundRect.bottomLeftCornerRadius.x, bottomLeft: roundRect.bottomRightCornerRadius.x)
        }
    }
    /// Adds what `build` makes, flipped left to right within `rect`, which turns it the other way round.
    private func addMirrored(_ rect: CGRect, _ build: (Path) -> Void) {
        let turned = Path()
        build(turned)
        cgPath.addPath(turned.cgPath, transform: CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: rect.minX + rect.maxX, ty: 0))
        last = cgPath.currentPoint; changed()
    }
    public func addRoundRect(_ rect: CGRect, cornerRadius: CGFloat) {
        addRoundRect(rect, topLeft: cornerRadius, topRight: cornerRadius, bottomRight: cornerRadius, bottomLeft: cornerRadius)
    }
    /// Per-corner radii (Compose's `RoundRect`).
    public func addRoundRect(_ r: CGRect, topLeft: CGFloat, topRight: CGFloat, bottomRight: CGFloat, bottomLeft: CGFloat) {
        let lim = min(r.width, r.height) / 2
        let tl = min(topLeft, lim), tr = min(topRight, lim), br = min(bottomRight, lim), bl = min(bottomLeft, lim)
        #if os(Android) || os(Linux)
        let first = cgPath.verbs.count
        defer { cgPath.markRound(from: first, r, radii: [tl, tr, br, bl]) }
        #endif
        cgPath.move(to: CGPoint(x: r.minX + tl, y: r.minY))
        cgPath.addLine(to: CGPoint(x: r.maxX - tr, y: r.minY))
        cgPath.addArc(tangent1End: CGPoint(x: r.maxX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: r.minY + tr), radius: tr)
        cgPath.addLine(to: CGPoint(x: r.maxX, y: r.maxY - br))
        cgPath.addArc(tangent1End: CGPoint(x: r.maxX, y: r.maxY), tangent2End: CGPoint(x: r.maxX - br, y: r.maxY), radius: br)
        cgPath.addLine(to: CGPoint(x: r.minX + bl, y: r.maxY))
        cgPath.addArc(tangent1End: CGPoint(x: r.minX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.maxY - bl), radius: bl)
        cgPath.addLine(to: CGPoint(x: r.minX, y: r.minY + tl))
        cgPath.addArc(tangent1End: CGPoint(x: r.minX, y: r.minY), tangent2End: CGPoint(x: r.minX + tl, y: r.minY), radius: tl)
        cgPath.closeSubpath()
        last = cgPath.currentPoint; changed()
    }
    public func addRoundRect(_ roundRect: RoundRect) {
        addRoundRect(roundRect.boundingRect, topLeft: roundRect.topLeftCornerRadius.x, topRight: roundRect.topRightCornerRadius.x,
                     bottomRight: roundRect.bottomRightCornerRadius.x, bottomLeft: roundRect.bottomLeftCornerRadius.x)
    }
    /// The outline's own path (circular corners, as `Outline.rounded` has).
    public func addOutline(_ outline: Outline) {
        switch outline {
        case .rectangle(let r): addRect(r)
        case let .rounded(r, tl, tr, br, bl): addRoundRect(r, topLeft: tl, topRight: tr, bottomRight: br, bottomLeft: bl)
        case .generic(let g): addPath(g)
        }
    }
    public func addArc(_ oval: CGRect, startAngleDegrees: CGFloat, sweepAngleDegrees: CGFloat) {
        cgPath.addPath(Path.arcPath(oval, startAngleDegrees, sweepAngleDegrees)); last = cgPath.currentPoint; changed()
    }
    public func addArcRad(_ oval: CGRect, startAngleRadians: CGFloat, sweepAngleRadians: CGFloat) {
        addArc(oval, startAngleDegrees: startAngleRadians * 180 / .pi, sweepAngleDegrees: sweepAngleRadians * 180 / .pi)
    }
    public func addPath(_ path: Path, offset: CGPoint = .zero) {
        cgPath.addPath(path.cgPath, transform: CGAffineTransform(translationX: offset.x, y: offset.y))
        last = cgPath.currentPoint; changed()
    }

    // Transforms
    public func translate(_ offset: CGPoint) { transform(CGAffineTransform(translationX: offset.x, y: offset.y)) }
    public func transform(_ t: CGAffineTransform) {
        var tt = t
        cgPath = cgPath.mutableCopy(using: &tt) ?? cgPath
        last = last.applying(t); changed()
    }

    public func copy() -> Path { let p = Path(cgPath); p.fillType = fillType; return p }

    // Boolean ops

    /// Compose's `Path.op(path1, path2, operation)`: replaces this path with the result.
    @discardableResult
    public func op(_ path1: Path, _ path2: Path, operation: PathOperation) -> Bool {
        #if os(Android) || os(Linux)
        return androidOp(path1, path2, operation)
        #else
        let a = path1.cgPath, b = path2.cgPath
        let eo = path1.fillType == .evenOdd
        let r: CGPath
        switch operation {
        case .union: r = a.union(b, using: eo ? .evenOdd : .winding)
        case .intersect: r = a.intersection(b, using: eo ? .evenOdd : .winding)
        case .difference: r = a.subtracting(b, using: eo ? .evenOdd : .winding)
        case .reverseDifference: r = b.subtracting(a, using: path2.fillType == .evenOdd ? .evenOdd : .winding)
        case .xor: r = a.symmetricDifference(b, using: eo ? .evenOdd : .winding)
        }
        cgPath = r.mutableCopy() ?? CGMutablePath()
        last = cgPath.isEmpty ? .zero : cgPath.currentPoint
        changed()
        return true
        #endif
    }

    public static func + (a: Path, b: Path) -> Path { combine(.union, a, b) }
    public static func - (a: Path, b: Path) -> Path { combine(.difference, a, b) }
    /// Compose's `or`, `and` and `xor`.
    public func or(_ other: Path) -> Path { Path.combine(.union, self, other) }
    public func and(_ other: Path) -> Path { Path.combine(.intersect, self, other) }
    public func xor(_ other: Path) -> Path { Path.combine(.xor, self, other) }

    public static func combine(_ operation: PathOperation, _ path1: Path, _ path2: Path) -> Path {
        let p = Path(); p.op(path1, path2, operation: operation); return p
    }

    /// Whether `point` is inside the filled path (fill type respected).
    public func contains(_ point: CGPoint) -> Bool { cgPath.contains(point, using: fillType == .evenOdd ? .evenOdd : .winding) }

    // Helpers

    private func ensureStarted() { if cgPath.isEmpty { cgPath.move(to: last) } }

    static func arcPath(_ rect: CGRect, _ startDeg: CGFloat, _ sweepDeg: CGFloat) -> CGMutablePath {
        let p = CGMutablePath()
        guard rect.width > 0, rect.height > 0 else { return p }
        // Unit circle arc scaled into the oval; y-down angles are clockwise, which is CG's "clockwise: false".
        let t = CGAffineTransform(translationX: rect.midX, y: rect.midY).scaledBy(x: rect.width / 2, y: rect.height / 2)
        let start = startDeg * .pi / 180, end = (startDeg + sweepDeg) * .pi / 180
        p.addArc(center: .zero, radius: 1, startAngle: start, endAngle: end, clockwise: sweepDeg < 0, transform: t)
        return p
    }

    static func firstPoint(_ p: CGPath) -> CGPoint {
        var pt = CGPoint.zero, found = false
        p.applyWithBlock { e in
            guard !found else { return }
            pt = e.pointee.points[0]; found = true
        }
        return pt
    }
}

// MARK: - Stroke

/// Compose's StrokeJoin.
public enum StrokeJoin: Equatable {
    case miter, round, bevel
    public static let Miter = StrokeJoin.miter
    public static let Round = StrokeJoin.round
    public static let Bevel = StrokeJoin.bevel
}

public extension StrokeCap {
    static let Butt = StrokeCap.butt
    static let Round = StrokeCap.round
    static let Square = StrokeCap.square
}

/// Parameters of Compose's `Stroke` draw style.
public struct StrokeStyle: Equatable {
    public var width: CGFloat
    public var miter: CGFloat
    public var cap: StrokeCap
    public var join: StrokeJoin
    public var pathEffect: PathEffect?
    public init(width: CGFloat = 0, miter: CGFloat = 4, cap: StrokeCap = .butt, join: StrokeJoin = .miter,
                pathEffect: PathEffect? = nil) {
        self.width = width; self.miter = miter; self.cap = cap; self.join = join; self.pathEffect = pathEffect
    }
    /// Something else than the usual pointed joins and an unbroken line.
    var hasExtras: Bool { pathEffect != nil || join != .miter || miter != 4 }
    /// Compose's `Stroke.HairlineWidth` (0 = one device pixel).
    public static let hairlineWidth: CGFloat = 0
}

/// `style: Stroke(width: 4, cap: .round)` as in Compose.
public func Stroke(width: CGFloat = 0, miter: CGFloat = 4, cap: StrokeCap = .butt, join: StrokeJoin = .miter,
                   pathEffect: PathEffect? = nil) -> DrawStyle {
    .styled(StrokeStyle(width: width, miter: miter, cap: cap, join: join, pathEffect: pathEffect))
}
public let Fill = DrawStyle.fill

// MARK: - PathEffect

/// Compose's PathEffect: applied to the path before stroking.
public indirect enum PathEffect: Equatable {
    case dash(intervals: [CGFloat], phase: CGFloat)
    case corner(radius: CGFloat)
    case chain(outer: PathEffect, inner: PathEffect)
    case stamped(shape: StampShape, advance: CGFloat, phase: CGFloat, style: StampedPathEffectStyle)

    public static func dashPathEffect(_ intervals: [CGFloat], phase: CGFloat = 0) -> PathEffect { .dash(intervals: intervals, phase: phase) }
    public static func cornerPathEffect(_ radius: CGFloat) -> PathEffect { .corner(radius: radius) }
    public static func chainPathEffect(outer: PathEffect, inner: PathEffect) -> PathEffect { .chain(outer: outer, inner: inner) }
    public static func stampedPathEffect(shape: Path, advance: CGFloat, phase: CGFloat, style: StampedPathEffectStyle) -> PathEffect {
        .stamped(shape: StampShape(path: shape), advance: advance, phase: phase, style: style)
    }

    func apply(_ path: CGPath) -> CGPath {
        switch self {
        case let .dash(intervals, phase):
            guard !intervals.isEmpty, intervals.contains(where: { $0 > 0 }) else { return path }
            return path.copy(dashingWithPhase: phase, lengths: intervals)
        case let .corner(radius):
            return roundCorners(path, radius)
        case let .chain(outer, inner):
            return outer.apply(inner.apply(path))
        case let .stamped(shape, advance, phase, style):
            return stamp(path, shape.path.cgPath, advance, phase, style)
        }
    }
}

/// Compose's StampedPathEffectStyle.
public enum StampedPathEffectStyle: Equatable { case translate, rotate, morph }

/// Path held by identity in a stamped effect.
public struct StampShape: Equatable {
    let path: Path
    public static func == (a: StampShape, b: StampShape) -> Bool { a.path === b.path && a.path.generationID == b.path.generationID }
}

/// Rounds every polyline corner with a tangent arc (curves are flattened first).
private func roundCorners(_ path: CGPath, _ radius: CGFloat) -> CGPath {
    guard radius > 0 else { return path }
    let out = CGMutablePath()
    for sub in flatten(path) {
        var pts = sub.points
        guard pts.count >= 3 else {
            if let f = pts.first { out.move(to: f); pts.dropFirst().forEach { out.addLine(to: $0) } }
            continue
        }
        if sub.closed {
            if pts.first == pts.last { pts.removeLast() }
            let start = CGPoint(x: (pts[0].x + pts[1].x) / 2, y: (pts[0].y + pts[1].y) / 2)
            out.move(to: start)
            for i in 1...pts.count {
                out.addArc(tangent1End: pts[i % pts.count], tangent2End: pts[(i + 1) % pts.count], radius: radius)
            }
            out.closeSubpath()
        } else {
            out.move(to: pts[0])
            for i in 1..<(pts.count - 1) { out.addArc(tangent1End: pts[i], tangent2End: pts[i + 1], radius: radius) }
            out.addLine(to: pts[pts.count - 1])
        }
    }
    return out
}

private func stamp(_ path: CGPath, _ shape: CGPath, _ advance: CGFloat, _ phase: CGFloat,
                   _ style: StampedPathEffectStyle) -> CGPath {
    let out = CGMutablePath()
    guard advance > 0 else { return out }
    let m = PathMeasure(path)
    var d = phase.truncatingRemainder(dividingBy: advance)
    if d < 0 { d += advance }
    while d <= m.length {
        let p = m.getPosition(d), tan = m.getTangent(d)
        var t = CGAffineTransform(translationX: p.x, y: p.y)
        if style != .translate { t = t.rotated(by: atan2(tan.y, tan.x)) }
        out.addPath(shape, transform: t)
        d += advance
    }
    return out
}

// MARK: - PathMeasure

struct FlatSubpath { var points: [CGPoint]; var closed: Bool }

/// Flattens curves into polylines (≤ 0.25 pt error at typical sizes).
func flatten(_ path: CGPath, tolerance: CGFloat = 0.25) -> [FlatSubpath] {
    var subs: [FlatSubpath] = []
    var cur = FlatSubpath(points: [], closed: false)
    var p0 = CGPoint.zero
    func steps(_ chord: CGFloat) -> Int { max(2, min(256, Int((chord / max(tolerance, 0.01)).squareRoot() * 2))) }
    path.applyWithBlock { e in
        let pts = e.pointee.points
        switch e.pointee.type {
        case .moveToPoint:
            if cur.points.count > 0 { subs.append(cur) }
            cur = FlatSubpath(points: [pts[0]], closed: false); p0 = pts[0]
        case .addLineToPoint:
            if cur.points.isEmpty { cur.points.append(p0) }
            cur.points.append(pts[0]); p0 = pts[0]
        case .addQuadCurveToPoint:
            if cur.points.isEmpty { cur.points.append(p0) }
            let c = pts[0], e2 = pts[1]
            let n = steps(hypot(c.x - p0.x, c.y - p0.y) + hypot(e2.x - c.x, e2.y - c.y))
            for i in 1...n {
                let t = CGFloat(i) / CGFloat(n), u = 1 - t
                cur.points.append(CGPoint(x: u * u * p0.x + 2 * u * t * c.x + t * t * e2.x,
                                          y: u * u * p0.y + 2 * u * t * c.y + t * t * e2.y))
            }
            p0 = e2
        case .addCurveToPoint:
            if cur.points.isEmpty { cur.points.append(p0) }
            let c1 = pts[0], c2 = pts[1], e2 = pts[2]
            let n = steps(hypot(c1.x - p0.x, c1.y - p0.y) + hypot(c2.x - c1.x, c2.y - c1.y) + hypot(e2.x - c2.x, e2.y - c2.y))
            for i in 1...n {
                let t = CGFloat(i) / CGFloat(n), u = 1 - t
                let a = u * u * u, b = 3 * u * u * t, cc = 3 * u * t * t, d = t * t * t
                cur.points.append(CGPoint(x: a * p0.x + b * c1.x + cc * c2.x + d * e2.x,
                                          y: a * p0.y + b * c1.y + cc * c2.y + d * e2.y))
            }
            p0 = e2
        case .closeSubpath:
            if let f = cur.points.first {
                if cur.points.last != f { cur.points.append(f) }
                cur.closed = true
                subs.append(cur)
                cur = FlatSubpath(points: [], closed: false)
                p0 = f
            }
        @unknown default: break
        }
    }
    if cur.points.count > 0 { subs.append(cur) }
    return subs
}

#if !(os(Android) || os(Linux))     // there: PathMeasure.android.swift
/// Compose's PathMeasure over the first contour (`nextContour()` advances), or all contours joined
/// when constructed with `forceClosed` false and `allContours`.
public final class PathMeasure {
    private var contours: [FlatSubpath] = []
    private var index = 0
    private var cumulative: [CGFloat] = []

    public init() {}
    convenience init(_ path: CGPath) {
        self.init()
        contours = flatten(path).filter(Self.hasLength)
        index = 0
        build()
    }

    /// Compose's `setPath(path, forceClosed)`.
    public func setPath(_ path: Path?, forceClosed: Bool) {
        // As Skia, a contour without length (a stray moveTo) is passed over.
        contours = path.map { flatten($0.cgPath).filter(Self.hasLength) } ?? []
        if forceClosed {
            for i in contours.indices where !contours[i].closed {
                if let f = contours[i].points.first { contours[i].points.append(f); contours[i].closed = true }
            }
        }
        index = 0
        build()
    }

    private static func hasLength(_ contour: FlatSubpath) -> Bool { contour.points.contains { $0 != contour.points.first } }

    private func build() {
        cumulative = [0]
        guard index < contours.count else { cumulative = []; return }
        let pts = contours[index].points
        var total: CGFloat = 0
        for i in 1..<max(1, pts.count) {
            total += hypot(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y)
            cumulative.append(total)
        }
    }

    /// Length of the current contour.
    public var length: CGFloat { cumulative.last ?? 0 }
    public var isClosed: Bool { index < contours.count && contours[index].closed }

    /// Moves to the next contour; false when there is none.
    @discardableResult
    public func nextContour() -> Bool {
        guard index + 1 < contours.count else { return false }
        index += 1; build(); return true
    }

    private func locate(_ distance: CGFloat) -> (Int, CGFloat)? {
        guard index < contours.count, cumulative.count > 1 else { return nil }
        let d = min(max(0, distance), length)
        var lo = 0, hi = cumulative.count - 1
        while lo + 1 < hi { let mid = (lo + hi) / 2; if cumulative[mid] <= d { lo = mid } else { hi = mid } }
        let seg = cumulative[hi] - cumulative[lo]
        return (lo, seg > 0 ? (d - cumulative[lo]) / seg : 0)
    }

    public func getPosition(_ distance: CGFloat) -> CGPoint {
        guard let (i, t) = locate(distance) else { return CGPoint(x: CGFloat.nan, y: CGFloat.nan) }
        let p = contours[index].points
        return CGPoint(x: p[i].x + (p[i + 1].x - p[i].x) * t, y: p[i].y + (p[i + 1].y - p[i].y) * t)
    }

    /// Unit tangent at `distance`.
    public func getTangent(_ distance: CGFloat) -> CGPoint {
        guard let (i, _) = locate(distance) else { return CGPoint(x: CGFloat.nan, y: CGFloat.nan) }
        let p = contours[index].points
        let dx = p[i + 1].x - p[i].x, dy = p[i + 1].y - p[i].y
        let l = max(hypot(dx, dy), 1e-9)
        return CGPoint(x: dx / l, y: dy / l)
    }

    /// Appends the piece between `startDistance` and `stopDistance` to `destination`.
    @discardableResult
    public func getSegment(_ startDistance: CGFloat, _ stopDistance: CGFloat, _ destination: Path,
                           startWithMoveTo: Bool = true) -> Bool {
        let a = max(0, startDistance), b = min(length, stopDistance)
        guard a < b, let (i0, _) = locate(a), let (i1, _) = locate(b) else { return false }
        let s = getPosition(a), e = getPosition(b)
        if startWithMoveTo || destination.isEmpty { destination.moveTo(s.x, s.y) } else { destination.lineTo(s.x, s.y) }
        let p = contours[index].points
        if i1 > i0 { for k in (i0 + 1)...i1 { destination.lineTo(p[k].x, p[k].y) } }
        destination.lineTo(e.x, e.y)
        return true
    }
}
#endif
#endif
