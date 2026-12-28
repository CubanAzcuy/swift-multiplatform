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
    /// The round rect this path was made of by `Outline.Rounded`: oval corners have no other place in an `Outline`.
    private(set) var outlineRoundRect: RoundRect?

    public init() {}
    public init(_ path: CGPath) { cgPath = path.mutableCopy() ?? CGMutablePath(); last = path.currentPoint }

    private func changed() { generationID &+= 1; outlineRoundRect = nil }
    convenience init(outline roundRect: RoundRect) {
        self.init()
        addRoundRect(roundRect)
        outlineRoundRect = roundRect
    }

    public var isEmpty: Bool { cgPath.isEmpty }
    /// Bounds of the control points' hull (Compose's `getBounds()`).
    public func getBounds() -> CGRect { cgPath.isEmpty ? .zero : cgPath.boundingBox }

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
        // As Android's: the sweep is taken mod 360 here (`addArc` draws full circles).
        let arc = Path.arcPath(rect, startAngleDegrees, sweepAngleDegrees.truncatingRemainder(dividingBy: 360))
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
    // Without a `Direction`: counterclockwise, as Compose.
    public func addRect(_ rect: CGRect) {
        addRect(rect, .counterClockwise)
    }
    public func addRect(_ rect: CGRect, _ direction: Direction) {
        if direction == .clockwise { cgPath.addRect(rect) } else {
            cgPath.move(to: CGPoint(x: rect.minX, y: rect.minY))
            cgPath.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            cgPath.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            cgPath.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            cgPath.closeSubpath()
        }
        last = rect.origin; changed()
    }
    public func addOval(_ oval: CGRect) {
        addOval(oval, .counterClockwise)
    }
    /// Either way round it starts at 3 o'clock.
    public func addOval(_ oval: CGRect, _ direction: Direction) {
        if direction == .clockwise { cgPath.addEllipse(in: oval) } else {
            let turned = CGMutablePath()
            turned.addEllipse(in: oval)
            cgPath.addPath(turned, transform: CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: oval.minY + oval.maxY))
        }
        last = cgPath.currentPoint; changed()
    }
    public func addRoundRect(_ roundRect: RoundRect, _ direction: Direction) {
        let r = roundRect.boundingRect
        let radii = [roundRect.topLeftCornerRadius, roundRect.topRightCornerRadius,
                     roundRect.bottomRightCornerRadius, roundRect.bottomLeftCornerRadius]
        if radii.allSatisfy({ $0.x == $0.y }) {
            addCircularRoundRect(r, radii.map { $0.x }, direction)
        } else {
            addEllipticalRoundRect(r, radii.map { CGSize(width: max(0, $0.x), height: max(0, $0.y)) }, direction)
        }
    }
    /// Skia's: when two radii don't fit on a side, all radii shrink by the same factor.
    private static func fit(_ r: CGRect, _ c: [CGSize]) -> CGFloat {
        var f: CGFloat = 1
        for (sum, side) in [(c[0].width + c[1].width, r.width), (c[3].width + c[2].width, r.width),
                            (c[0].height + c[3].height, r.height), (c[1].height + c[2].height, r.height)] where sum > side && sum > 0 {
            f = min(f, side / sum)
        }
        return f
    }
    private func addEllipticalRoundRect(_ r: CGRect, _ radii: [CGSize], _ direction: Direction) {
        let f = Path.fit(r, radii), c = radii.map { CGSize(width: $0.width * f, height: $0.height * f) }
        let k: CGFloat = 0.5522847498       // a quarter of an oval as one cubic
        // Each corner: where it starts, its point, and where it ends, going clockwise from the top left's end.
        let turns: [(CGPoint, CGPoint, CGPoint)] = [
            (CGPoint(x: r.maxX - c[1].width, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.minY + c[1].height)),
            (CGPoint(x: r.maxX, y: r.maxY - c[2].height), CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.maxX - c[2].width, y: r.maxY)),
            (CGPoint(x: r.minX + c[3].width, y: r.maxY), CGPoint(x: r.minX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY - c[3].height)),
            (CGPoint(x: r.minX, y: r.minY + c[0].height), CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.minX + c[0].width, y: r.minY)),
        ]
        func toward(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k) }
        // As Skia (SkPath::addRRect): along the left side first, upwards when clockwise, downwards when not.
        if direction == .clockwise {
            cgPath.move(to: turns[2].2)
            for i in [3, 0, 1, 2] {
                let t = turns[i]
                cgPath.addLine(to: t.0)
                cgPath.addCurve(to: t.2, control1: toward(t.0, t.1), control2: toward(t.2, t.1))
            }
        } else {
            cgPath.move(to: turns[3].0)
            for i in [2, 1, 0, 3] {
                let t = turns[i]
                cgPath.addLine(to: t.2)
                cgPath.addCurve(to: t.0, control1: toward(t.2, t.1), control2: toward(t.0, t.1))
            }
        }
        cgPath.closeSubpath()
        last = cgPath.currentPoint; changed()
    }
    public func addRoundRect(_ rect: CGRect, cornerRadius: CGFloat) {
        addRoundRect(rect, topLeft: cornerRadius, topRight: cornerRadius, bottomRight: cornerRadius, bottomLeft: cornerRadius)
    }
    /// Per-corner radii (Compose's `RoundRect`).
    public func addRoundRect(_ r: CGRect, topLeft: CGFloat, topRight: CGFloat, bottomRight: CGFloat, bottomLeft: CGFloat) {
        addCircularRoundRect(r, [topLeft, topRight, bottomRight, bottomLeft], .counterClockwise)
    }
    /// `radii`: top left, top right, bottom right, bottom left.
    private func addCircularRoundRect(_ r: CGRect, _ radii: [CGFloat], _ direction: Direction) {
        let f = Path.fit(r, radii.map { CGSize(width: max(0, $0), height: max(0, $0)) })
        let c = radii.map { max(0, $0) * f }
        if direction == .clockwise {
            Path.circularVerbs(cgPath, r, c[0], c[1], c[2], c[3])
        } else {
            let turned = CGMutablePath()
            Path.circularVerbs(turned, r, c[3], c[2], c[1], c[0])       // turned over: what is at the top goes to the bottom
            #if os(Android) || os(Linux)
            let first = cgPath.verbs.count
            #endif
            cgPath.addPath(turned, transform: CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: r.minY + r.maxY))
            #if os(Android) || os(Linux)
            cgPath.markRound(from: first, r, radii: c)      // drawn by android.graphics.Path, counterclockwise
            #endif
        }
        last = cgPath.currentPoint; changed()
    }
    /// Clockwise from the lower end of the left side, as Skia's (SkPath::addRRect): a dash or a trim begins there.
    private static func circularVerbs(_ cgPath: CGMutablePath, _ r: CGRect, _ tl: CGFloat, _ tr: CGFloat, _ br: CGFloat, _ bl: CGFloat) {
        cgPath.move(to: CGPoint(x: r.minX, y: r.maxY - bl))
        cgPath.addLine(to: CGPoint(x: r.minX, y: r.minY + tl))
        cgPath.addArc(tangent1End: CGPoint(x: r.minX, y: r.minY), tangent2End: CGPoint(x: r.minX + tl, y: r.minY), radius: tl)
        cgPath.addLine(to: CGPoint(x: r.maxX - tr, y: r.minY))
        cgPath.addArc(tangent1End: CGPoint(x: r.maxX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: r.minY + tr), radius: tr)
        cgPath.addLine(to: CGPoint(x: r.maxX, y: r.maxY - br))
        cgPath.addArc(tangent1End: CGPoint(x: r.maxX, y: r.maxY), tangent2End: CGPoint(x: r.maxX - br, y: r.maxY), radius: br)
        cgPath.addLine(to: CGPoint(x: r.minX + bl, y: r.maxY))
        cgPath.addArc(tangent1End: CGPoint(x: r.minX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.maxY - bl), radius: bl)
        cgPath.closeSubpath()
    }
    public func addRoundRect(_ roundRect: RoundRect) {
        addRoundRect(roundRect, .counterClockwise)
    }
    /// The outline's own path (circular corners, as `Outline.rounded` has).
    public func addOutline(_ outline: Outline) {
        switch outline {
        case .rectangle(let r): addRect(r)
        case .rounded(_, _, _, _, _, let oval?): addPath(oval.path)
        case let .rounded(r, tl, tr, br, bl, _): addRoundRect(r, topLeft: tl, topRight: tr, bottomRight: br, bottomLeft: bl)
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

    /// The corners of a shadow of this path: a round rect with oval corners casts it with the circle of each corner's area
    /// (the blur hides the rest); any other path casts its bounds.
    var ovalShadowRadii: SIMD4<Float> {
        guard let r = outlineRoundRect else { return .zero }
        func circle(_ c: CornerRadius) -> Float { Float((c.x * c.y).squareRoot()) }
        return SIMD4(circle(r.topLeftCornerRadius), circle(r.topRightCornerRadius), circle(r.bottomRightCornerRadius), circle(r.bottomLeftCornerRadius))
    }
    public func copy() -> Path { let p = Path(cgPath); p.fillType = fillType; return p }
    /// The path as it is now, for what is kept while this one is filled again.
    func snapshot() -> CGPath { let p = CGMutablePath(); p.addPath(cgPath); return p }

    // Boolean ops

    /// Compose's `Path.op(path1, path2, operation)`: replaces this path with the result.
    @discardableResult
    public func op(_ path1: Path, _ path2: Path, operation: PathOperation) -> Bool {
        #if os(Android) || os(Linux)
        return androidOp(path1, path2, operation)
        #else
        // Each by its own fill rule first: CoreGraphics reads both by the one given to the operation.
        let a = path1.cgPath.normalized(using: path1.fillType == .evenOdd ? .evenOdd : .winding)
        let b = path2.cgPath.normalized(using: path2.fillType == .evenOdd ? .evenOdd : .winding)
        let r: CGPath
        switch operation {
        case .union: r = a.union(b, using: .evenOdd)
        case .intersect: r = a.intersection(b, using: .evenOdd)
        case .difference: r = a.subtracting(b, using: .evenOdd)
        case .reverseDifference: r = b.subtracting(a, using: .evenOdd)
        case .xor: r = a.symmetricDifference(b, using: .evenOdd)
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

    #if canImport(UIKit)
    /// The path as the effect leaves it. Android and Linux give the effect to the platform's paint instead.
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
    #endif
}

/// Compose's StampedPathEffectStyle.
public enum StampedPathEffectStyle: Equatable { case translate, rotate, morph }

/// Path held by identity in a stamped effect.
public struct StampShape: Equatable {
    let path: Path
    public static func == (a: StampShape, b: StampShape) -> Bool { a.path === b.path && a.path.generationID == b.path.generationID }
}

/// Skia's corner path effect: each corner is cut back `radius` along both sides, at most half a side, and joined by a
/// quadratic through the corner (curves are flattened first).
private func roundCorners(_ path: CGPath, _ radius: CGFloat) -> CGPath {
    guard radius > 0 else { return path }
    let out = CGMutablePath()
    for sub in flatten(path) {
        var pts = sub.points
        if sub.closed, pts.first == pts.last { pts.removeLast() }
        guard pts.count >= 3 else {
            if let f = pts.first { out.move(to: f); pts.dropFirst().forEach { out.addLine(to: $0) } }
            continue
        }
        if sub.closed {
            out.move(to: toward(pts[0], pts[1], radius))
            for i in 1...pts.count {
                let c = pts[i % pts.count]
                out.addLine(to: toward(c, pts[(i - 1) % pts.count], radius))
                out.addQuadCurve(to: toward(c, pts[(i + 1) % pts.count], radius), control: c)
            }
            out.closeSubpath()
        } else {
            out.move(to: pts[0])
            for i in 1..<(pts.count - 1) {
                out.addLine(to: toward(pts[i], pts[i - 1], radius))
                out.addQuadCurve(to: toward(pts[i], pts[i + 1], radius), control: pts[i])
            }
            out.addLine(to: pts[pts.count - 1])
        }
    }
    return out
}

/// The point `radius` from `a` on the way to `b`, no further than half the way.
private func toward(_ a: CGPoint, _ b: CGPoint, _ radius: CGFloat) -> CGPoint {
    let d = hypot(b.x - a.x, b.y - a.y)
    let k = d > 0 ? min(radius / d, 0.5) : 0
    return CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k)
}

private func stamp(_ path: CGPath, _ shape: CGPath, _ advance: CGFloat, _ phase: CGFloat,
                   _ style: StampedPathEffectStyle) -> CGPath {
    let out = CGMutablePath()
    guard advance > 0 else { return out }
    let m = PathMeasure(path)
    // Skia's 1D path effect: a positive phase moves the stamps back along the path.
    var first = phase < 0 ? (-phase).truncatingRemainder(dividingBy: advance) : advance - phase.truncatingRemainder(dividingBy: advance)
    if first >= advance { first = 0 }
    repeat {        // every contour, as on Android
        var d = first
        while d <= m.length {
            if style == .morph { morph(shape, along: m, from: d, into: out) } else {
                let p = m.getPosition(d), tan = m.getTangent(d)
                var t = CGAffineTransform(translationX: p.x, y: p.y)
                if style != .translate { t = t.rotated(by: atan2(tan.y, tan.x)) }
                out.addPath(shape, transform: t)
            }
            d += advance
        }
    } while m.nextContour()
    return out
}

/// Skia's `morphpath`: `shape` bent along the path, x along it from `distance` and y away from it. A line bends too,
/// as a quadratic through its middle.
private func morph(_ shape: CGPath, along m: PathMeasure, from distance: CGFloat, into out: CGMutablePath) {
    func bent(_ p: CGPoint) -> CGPoint {
        let at = m.getPosition(distance + p.x), tan = m.getTangent(distance + p.x)
        return CGPoint(x: at.x - tan.y * p.y, y: at.y + tan.x * p.y)
    }
    var last = CGPoint.zero, first = CGPoint.zero
    func line(_ to: CGPoint) {
        out.addQuadCurve(to: bent(to), control: bent(CGPoint(x: (last.x + to.x) / 2, y: (last.y + to.y) / 2)))
        last = to
    }
    shape.applyWithBlock { e in
        let p = e.pointee.points
        switch e.pointee.type {
        case .moveToPoint: out.move(to: bent(p[0])); last = p[0]; first = p[0]
        case .addLineToPoint: line(p[0])
        case .addQuadCurveToPoint: out.addQuadCurve(to: bent(p[1]), control: bent(p[0])); last = p[1]
        case .addCurveToPoint: out.addCurve(to: bent(p[2]), control1: bent(p[0]), control2: bent(p[1])); last = p[2]
        case .closeSubpath:
            if last != first { line(first) }
            out.closeSubpath()
        @unknown default: break
        }
    }
}

// MARK: - PathMeasure

struct FlatSubpath { var points: [CGPoint]; var closed: Bool }

/// Flattens curves into polylines (≤ 0.25 pt error at typical sizes).
func flatten(_ path: CGPath, tolerance: CGFloat = 0.25) -> [FlatSubpath] {
    var subs: [FlatSubpath] = []
    var cur = FlatSubpath(points: [], closed: false)
    var p0 = CGPoint.zero
    // A NaN or infinite point must not trap the conversion.
    func steps(_ chord: CGFloat) -> Int { let n = (chord / max(tolerance, 0.01)).squareRoot() * 2; return n.isFinite ? max(2, Int(min(n, 256))) : 2 }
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

#endif
