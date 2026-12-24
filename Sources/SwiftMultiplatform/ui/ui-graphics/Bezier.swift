/*
 * Copyright 2022 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 *
 * Modified for SwiftMultiplatform: translated to Swift.
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

private let Tau = Double.pi * 2
private let Epsilon = 1e-7
private let FloatEpsilon: Float = 1.05e-6

private func evaluateX(_ segment: PathSegment, _ t: Float) -> Float {
    let p = segment.points
    switch segment.type {
    case .move: return p[0]
    case .line: return evaluateLine(p[0], p[2], t)
    case .quadratic: return evaluateQuadratic(p[0], p[2], p[4], t)
    case .cubic: return evaluateCubic(p[0], p[2], p[4], p[6], t)
    default: return .nan
    }
}
public func evaluateY(_ segment: PathSegment, _ t: Float) -> Float {
    let p = segment.points
    switch segment.type {
    case .move: return p[1]
    case .line: return evaluateLine(p[1], p[3], t)
    case .quadratic: return evaluateQuadratic(p[1], p[3], p[5], t)
    case .cubic: return evaluateCubic(p[1], p[3], p[5], p[7], t)
    default: return .nan
    }
}
private func evaluateLine(_ p0: Float, _ p1: Float, _ t: Float) -> Float { (p1 - p0) * t + p0 }
private func evaluateQuadratic(_ p0: Float, _ p1: Float, _ p2: Float, _ t: Float) -> Float {
    let by = 2 * (p1 - p0), ay = p2 - 2 * p1 + p0
    return (ay * t + by) * t + p0
}
private func evaluateCubic(_ p0: Float, _ p1: Float, _ p2: Float, _ p3: Float, _ t: Float) -> Float {
    let a = p3 + 3 * (p1 - p2) - p0, b = 3 * (p2 - 2 * p1 + p0), c = 3 * (p1 - p0)
    return ((a * t + b) * t + c) * t + p0
}
/// A cubic from 0 to 1 with control values `p1` and `p2`.
public func evaluateCubic(_ p1: Float, _ p2: Float, _ t: Float) -> Float {
    let a = 1 / 3 + (p1 - p2), b = p2 - 2 * p1, c = p1
    return 3 * ((a * t + b) * t + c) * t
}

/// Where a segment's x first is `fraction`, or NaN.
public func findFirstRoot(_ segment: PathSegment, _ fraction: Float) -> Float {
    let p = segment.points
    switch segment.type {
    case .line: return clampValidRootInUnitRange(-(p[0] - fraction) / ((p[2] - fraction) - (p[0] - fraction)))
    case .quadratic: return findFirstQuadraticRoot(p[0] - fraction, p[2] - fraction, p[4] - fraction)
    case .cubic: return findFirstCubicRoot(p[0] - fraction, p[2] - fraction, p[4] - fraction, p[6] - fraction)
    default: return .nan
    }
}
private func findFirstQuadraticRoot(_ p0: Float, _ p1: Float, _ p2: Float) -> Float {
    let a = Double(p0), b = Double(p1), c = Double(p2)
    let d = a - 2 * b + c
    if d != 0 {
        let v1 = -(b * b - a * c).squareRoot(), v2 = -a + b
        let root = clampValidRootInUnitRange(Float(-(v1 + v2) / d))
        if !root.isNaN { return root }
        return clampValidRootInUnitRange(Float((v1 - v2) / d))
    } else if b != c {
        return clampValidRootInUnitRange(Float((2 * b - c) / (2 * b - 2 * c)))
    }
    return .nan
}
public func findFirstCubicRoot(_ p0: Float, _ p1: Float, _ p2: Float, _ p3: Float) -> Float {
    let x0 = Double(p0), x1 = Double(p1), x2 = Double(p2), x3 = Double(p3)
    var a = 3 * (x0 - 2 * x1 + x2)
    var b = 3 * (x1 - x0)
    var c = x0
    let d = -x0 + 3 * (x1 - x2) + x3
    if abs(d) < Epsilon {
        if abs(a) < Epsilon {
            if abs(b) < Epsilon { return .nan }
            return clampValidRootInUnitRange(Float(-c / b))
        }
        let q = (b * b - 4 * a * c).squareRoot(), a2 = 2 * a
        let root = clampValidRootInUnitRange(Float((q - b) / a2))
        if !root.isNaN { return root }
        return clampValidRootInUnitRange(Float((-b - q) / a2))
    }
    a /= d; b /= d; c /= d
    let o3 = (3 * b - a * a) / 9
    let q2 = (2 * a * a * a - 9 * a * b + 27 * c) / 54
    let discriminant = q2 * q2 + o3 * o3 * o3
    let a3 = a / 3
    if discriminant < 0 {
        let r = (-(o3 * o3 * o3)).squareRoot()
        let phi = acos(min(max(-q2 / r, -1), 1))
        let t1 = Double(2 * cbrt(Float(r)))
        var root = clampValidRootInUnitRange(Float(t1 * cos(phi / 3) - a3))
        if !root.isNaN { return root }
        root = clampValidRootInUnitRange(Float(t1 * cos((phi + Tau) / 3) - a3))
        if !root.isNaN { return root }
        return clampValidRootInUnitRange(Float(t1 * cos((phi + 2 * Tau) / 3) - a3))
    } else if discriminant == 0 {
        let u1 = -cbrt(Float(q2))
        let root = clampValidRootInUnitRange(2 * u1 - Float(a3))
        if !root.isNaN { return root }
        return clampValidRootInUnitRange(-u1 - Float(a3))
    }
    let sd = discriminant.squareRoot()
    let u1 = cbrt(Float(-q2 + sd)), v1 = cbrt(Float(q2 + sd))
    return clampValidRootInUnitRange(Float(Double(u1 - v1) - a3))
}

private func findLineRoot(_ p0: Float, _ p1: Float, _ roots: inout [Float], _ index: Int = 0) -> Int {
    writeValidRootInUnitRange(-p0 / (p1 - p0), &roots, index)
}
private func findQuadraticRoots(_ p0: Float, _ p1: Float, _ p2: Float, _ roots: inout [Float], _ index: Int = 0) -> Int {
    let a = Double(p0), b = Double(p1), c = Double(p2)
    let d = a - 2 * b + c
    var count = 0
    if d != 0 {
        let v1 = -(b * b - a * c).squareRoot(), v2 = -a + b
        count += writeValidRootInUnitRange(Float(-(v1 + v2) / d), &roots, index)
        count += writeValidRootInUnitRange(Float((v1 - v2) / d), &roots, index + count)
        if count > 1 {
            if roots[index] > roots[index + 1] { roots.swapAt(index, index + 1) }
            else if roots[index] == roots[index + 1] { count -= 1 }
        }
    } else if b != c {
        count += writeValidRootInUnitRange(Float((2 * b - c) / (2 * b - 2 * c)), &roots, index)
    }
    return count
}
private func findDerivativeRoots(_ segment: PathSegment, _ horizontal: Bool, _ roots: inout [Float], _ index: Int) -> Int {
    let o = horizontal ? 0 : 1, p = segment.points
    switch segment.type {
    case .quadratic:
        return findLineRoot(2 * (p[o + 2] - p[o]), 2 * (p[o + 4] - p[o + 2]), &roots, index)
    case .cubic:
        let d0 = 3 * (p[o + 2] - p[o]), d1 = 3 * (p[o + 4] - p[o + 2]), d2 = 3 * (p[o + 6] - p[o + 4])
        let count = findQuadraticRoots(d0, d1, d2, &roots, index)
        return count + findLineRoot(2 * (d1 - d0), 2 * (d2 - d1), &roots, index + count)
    default: return 0
    }
}
/// `roots` is scratch space of at least `index + 5`.
public func computeHorizontalBounds(_ segment: PathSegment, _ roots: inout [Float], _ index: Int = 0) -> (Float, Float) {
    let count = findDerivativeRoots(segment, true, &roots, index)
    let start = segment.points[0], end = segment.points[segment.points.count - 2]
    var lo = min(start, end), hi = max(start, end)
    for i in 0..<count {
        let x = evaluateX(segment, roots[i])
        lo = min(lo, x); hi = max(hi, x)
    }
    return (lo, hi)
}
func computeVerticalBounds(_ segment: PathSegment, _ roots: inout [Float], _ index: Int = 0) -> (Float, Float) {
    let count = findDerivativeRoots(segment, false, &roots, index)
    let start = segment.points[1], end = segment.points[segment.points.count - 1]
    var lo = min(start, end), hi = max(start, end)
    for i in 0..<count {
        let y = evaluateY(segment, roots[i])
        lo = min(lo, y); hi = max(hi, y)
    }
    return (lo, hi)
}
public func computeCubicVerticalBounds(_ p0y: Float, _ p1y: Float, _ p2y: Float, _ p3y: Float, _ roots: inout [Float],
                                       _ index: Int = 0) -> (Float, Float) {
    let d0 = 3 * (p1y - p0y), d1 = 3 * (p2y - p1y), d2 = 3 * (p3y - p2y)
    var count = findQuadraticRoots(d0, d1, d2, &roots, index)
    count += findLineRoot(2 * (d1 - d0), 2 * (d2 - d1), &roots, index + count)
    var lo = min(p0y, p3y), hi = max(p0y, p3y)
    for i in 0..<count {
        let y = evaluateCubic(p0y, p1y, p2y, p3y, roots[i])
        lo = min(lo, y); hi = max(hi, y)
    }
    return (lo, hi)
}

private func clampValidRootInUnitRange(_ r: Float) -> Float {
    let s = min(max(r, 0), 1)
    return abs(s - r) > FloatEpsilon ? .nan : s
}
private func writeValidRootInUnitRange(_ r: Float, _ roots: inout [Float], _ index: Int) -> Int {
    let v = clampValidRootInUnitRange(r)
    roots[index] = v
    return v.isNaN ? 0 : 1
}

// MARK: - Winding (how often a ray to the left of a point crosses a segment)

func lineWinding(_ points: [Float], _ x: Float, _ y: Float) -> Int {
    if points.count < 4 { return 0 }
    let x0 = points[0], x1 = points[2]
    var y0 = points[1], y1 = points[3]
    let yo = y0, dy = y1 - y0
    var direction = 1
    if y0 > y1 { y0 = y1; y1 = yo; direction = -1 }
    if y < y0 || y >= y1 { return 0 }
    let cross = (x1 - x0) * (y - yo) - dy * (x - x0)
    if cross == 0 || (cross > 0 ? 1 : -1) == direction { return 0 }
    return direction
}

private func isQuadraticMonotonic(_ y0: Float, _ y1: Float, _ y2: Float) -> Bool {
    func sign(_ v: Float) -> Float { v > 0 ? 1 : v < 0 ? -1 : 0 }
    return sign(y0 - y1) + sign(y1 - y2) != 0
}

/// `quadratics` needs 10 places, `roots` 2.
func quadraticWinding(_ points: [Float], _ x: Float, _ y: Float, _ quadratics: inout [Float], _ roots: inout [Float]) -> Int {
    if isQuadraticMonotonic(points[1], points[3], points[5]) { return monotonicQuadraticWinding(points, 0, x, y, &roots) }
    let rootCount = quadraticToMonotonicQuadratics(points, &quadratics)
    var winding = monotonicQuadraticWinding(quadratics, 0, x, y, &roots)
    if rootCount > 0 { winding += monotonicQuadraticWinding(quadratics, 4, x, y, &roots) }
    return winding
}
private func monotonicQuadraticWinding(_ points: [Float], _ offset: Int, _ x: Float, _ y: Float, _ roots: inout [Float]) -> Int {
    var y0 = points[offset + 1], y2 = points[offset + 5]
    var direction = 1
    if y0 > y2 { swap(&y0, &y2); direction = -1 }
    if y < y0 || y >= y2 { return 0 }
    y0 = points[offset + 1]
    let y1 = points[offset + 3]
    y2 = points[offset + 5]
    let rootCount = findQuadraticRoots(y0 - 2 * y1 + y2, 2 * (y1 - y0), y0 - y, &roots)
    let xt = rootCount == 0 ? points[(1 - direction) * 2] : evaluateQuadratic(points[0], points[2], points[4], roots[0])
    if abs(xt - x) < FloatEpsilon && (x != points[4] || y != y2) { return 0 }
    return xt < x ? direction : 0
}
private func quadraticToMonotonicQuadratics(_ q: [Float], _ dst: inout [Float]) -> Int {
    let y0 = q[1], y2 = q[5]
    var y1 = q[3]
    if !isQuadraticMonotonic(y0, y1, y2) {
        let t = unitDivide(y0 - y1, y0 - y1 - y1 + y2)
        if !t.isNaN { splitQuadraticAt(q, &dst, t); return 1 }
        y1 = abs(y0 - y1) < abs(y1 - y2) ? y0 : y2
    }
    dst.replaceSubrange(0..<6, with: q[0..<6])
    dst[3] = y1
    return 0
}
private func splitQuadraticAt(_ s: [Float], _ dst: inout [Float], _ t: Float) {
    func mix(_ a: Float, _ b: Float) -> Float { (1 - t) * a + t * b }
    let abx = mix(s[0], s[2]), aby = mix(s[1], s[3]), bcx = mix(s[2], s[4]), bcy = mix(s[3], s[5])
    dst.replaceSubrange(0..<10, with: [s[0], s[1], abx, aby, mix(abx, bcx), mix(aby, bcy), bcx, bcy, s[4], s[5]])
}
private func unitDivide(_ x: Float, _ y: Float) -> Float {
    var n = x, d = y
    if n < 0 { n = -n; d = -d }
    if d == 0 || n == 0 || n >= d { return .nan }
    let r = n / d
    return r == 0 ? .nan : r
}

/// `cubics` needs 20 places, `roots` 2.
func cubicWinding(_ points: [Float], _ x: Float, _ y: Float, _ cubics: inout [Float], _ roots: inout [Float]) -> Int {
    let splits = cubicToMonotonicCubics(points, &cubics, &roots)
    var winding = 0
    for i in 0...splits { winding += monotonicCubicWinding(cubics, i * 3 * 2, x, y) }
    return winding
}
private func monotonicCubicWinding(_ points: [Float], _ offset: Int, _ x: Float, _ y: Float) -> Int {
    var y0 = points[offset + 1], y3 = points[offset + 7]
    var direction = 1
    if y0 > y3 { swap(&y0, &y3); direction = -1 }
    if y < y0 || y >= y3 { return 0 }
    let x0 = points[offset], x1 = points[offset + 2], x2 = points[offset + 4], x3 = points[offset + 6]
    if x < min(x0, x1, x2, x3) { return 0 }
    if x > max(x0, x1, x2, x3) { return direction }
    y0 = points[offset + 1]
    let y1 = points[offset + 3], y2 = points[offset + 5]
    y3 = points[offset + 7]
    let root = findFirstCubicRoot(y0 - y, y1 - y, y2 - y, y3 - y)
    if root.isNaN { return 0 }
    let xt = evaluateCubic(x0, x1, x2, x3, root)
    if abs(xt - x) < FloatEpsilon && (x != x3 || y != y3) { return 0 }
    return xt < x ? direction : 0
}
private func cubicToMonotonicCubics(_ cubic: [Float], _ dst: inout [Float], _ roots: inout [Float]) -> Int {
    let a = cubic[1], b = cubic[3], c = cubic[5], d = cubic[7]
    let rootCount = findQuadraticRoots(d - a + 3 * (b - c), 2 * (a - b - b - c), b - a, &roots)
    dst.replaceSubrange(0..<8, with: cubic[0..<8])
    var lastT: Float = 0
    for i in 0..<rootCount {
        let t = min(max((roots[i] - lastT) / (1 - lastT), 0), 1)
        lastT = t
        splitCubicAt(&dst, i * 6, t)
    }
    return rootCount
}
/// Splits the cubic at `offset` in two, in place.
private func splitCubicAt(_ p: inout [Float], _ offset: Int, _ t: Float) {
    if t >= 1 {
        for k in stride(from: offset + 8, to: offset + 14, by: 2) { p[k] = p[offset + 6]; p[k + 1] = p[offset + 7] }
        return
    }
    func mix(_ a: Float, _ b: Float) -> Float { (1 - t) * a + t * b }
    let p0x = p[offset], p0y = p[offset + 1], p1x = p[offset + 2], p1y = p[offset + 3]
    let p2x = p[offset + 4], p2y = p[offset + 5], p3x = p[offset + 6], p3y = p[offset + 7]
    let abx = mix(p0x, p1x), aby = mix(p0y, p1y), bcx = mix(p1x, p2x), bcy = mix(p1y, p2y)
    let cdx = mix(p2x, p3x), cdy = mix(p2y, p3y)
    let abcx = mix(abx, bcx), abcy = mix(aby, bcy), bcdx = mix(bcx, cdx), bcdy = mix(bcy, cdy)
    p.replaceSubrange(offset..<(offset + 14), with: [p0x, p0y, abx, aby, abcx, abcy, mix(abcx, bcdx), mix(abcy, bcdy),
                                                     bcdx, bcdy, cdx, cdy, p3x, p3y])
}
#endif
