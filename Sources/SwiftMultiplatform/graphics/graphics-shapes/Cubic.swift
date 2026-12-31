/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift: a value with its eight numbers in a SIMD8, so the mutable version isn't needed.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A cubic Bézier curve: two ends and two control points.
public struct Cubic: Equatable {
    var points: SIMD8<Float>
    init(_ p: SIMD8<Float>) { points = p }
    public init(_ anchor0X: Float, _ anchor0Y: Float, _ control0X: Float, _ control0Y: Float, _ control1X: Float, _ control1Y: Float, _ anchor1X: Float, _ anchor1Y: Float) {
        points = SIMD8(anchor0X, anchor0Y, control0X, control0Y, control1X, control1Y, anchor1X, anchor1Y)
    }
    init(_ anchor0: PolygonPoint, _ control0: PolygonPoint, _ control1: PolygonPoint, _ anchor1: PolygonPoint) {
        points = SIMD8(anchor0.x, anchor0.y, control0.x, control0.y, control1.x, control1.y, anchor1.x, anchor1.y)
    }
    public var anchor0X: Float { points[0] }
    public var anchor0Y: Float { points[1] }
    public var control0X: Float { points[2] }
    public var control0Y: Float { points[3] }
    public var control1X: Float { points[4] }
    public var control1Y: Float { points[5] }
    public var anchor1X: Float { points[6] }
    public var anchor1Y: Float { points[7] }

    func pointOnCurve(_ t: Float) -> PolygonPoint {
        let u = 1 - t, a = u * u * u, b = 3 * t * u * u, c = 3 * t * t * u, d = t * t * t
        return PolygonPoint(anchor0X * a + control0X * b + control1X * c + anchor1X * d, anchor0Y * a + control0Y * b + control1Y * c + anchor1Y * d)
    }
    var zeroLength: Bool { abs(anchor0X - anchor1X) < PolygonDistanceEpsilon && abs(anchor0Y - anchor1Y) < PolygonDistanceEpsilon }

    /// Left, top, right, bottom. Approximate: the box around the control points too.
    package func calculateBounds(approximate: Bool = false) -> SIMD4<Float> {
        if zeroLength { return SIMD4(anchor0X, anchor0Y, anchor0X, anchor0Y) }
        func range(_ k: Int) -> (Float, Float) {
            let a0 = points[k], c0 = points[k + 2], c1 = points[k + 4], a1 = points[k + 6]
            var lo = min(a0, a1), hi = max(a0, a1)
            if approximate { return (min(lo, min(c0, c1)), max(hi, max(c0, c1))) }
            func take(_ t: Float) { if t >= 0, t <= 1 { let v = pointOnCurve(t)[k]; if v < lo { lo = v }; if v > hi { hi = v } } }
            // Where the curve's derivative is zero.
            let a = -a0 + 3 * c0 - 3 * c1 + a1, b = 2 * a0 - 4 * c0 + 2 * c1, c = -a0 + c0
            if abs(a) < PolygonDistanceEpsilon { if b != 0 { take(2 * c / (-2 * b)) } }
            else {
                let s = b * b - 4 * a * c
                if s >= 0 { take((-b + s.squareRoot()) / (2 * a)); take((-b - s.squareRoot()) / (2 * a)) }
            }
            return (lo, hi)
        }
        let x = range(0), y = range(1)
        return SIMD4(x.0, y.0, x.1, y.1)
    }

    /// Two curves that together look like this one.
    public func split(_ t: Float) -> (Cubic, Cubic) {
        let u = 1 - t, p = pointOnCurve(t)
        return (Cubic(anchor0X, anchor0Y, anchor0X * u + control0X * t, anchor0Y * u + control0Y * t,
                      anchor0X * (u * u) + control0X * (2 * u * t) + control1X * (t * t), anchor0Y * (u * u) + control0Y * (2 * u * t) + control1Y * (t * t), p.x, p.y),
                Cubic(p.x, p.y, control0X * (u * u) + control1X * (2 * u * t) + anchor1X * (t * t), control0Y * (u * u) + control1Y * (2 * u * t) + anchor1Y * (t * t),
                      control1X * u + anchor1X * t, control1Y * u + anchor1Y * t, anchor1X, anchor1Y))
    }
    public func reverse() -> Cubic { Cubic(anchor1X, anchor1Y, control1X, control1Y, control0X, control0Y, anchor0X, anchor0Y) }
    public func transformed(_ f: (Float, Float) -> (Float, Float)) -> Cubic {
        let a = f(anchor0X, anchor0Y), b = f(control0X, control0Y), c = f(control1X, control1Y), d = f(anchor1X, anchor1Y)
        return Cubic(a.0, a.1, b.0, b.1, c.0, c.1, d.0, d.1)
    }
    static func interpolate(_ a: Cubic, _ b: Cubic, _ f: Float) -> Cubic { Cubic((1 - f) * a.points + f * b.points) }

    public static func straightLine(_ x0: Float, _ y0: Float, _ x1: Float, _ y1: Float) -> Cubic {
        let a: Float = 1 / 3, b: Float = 2 / 3
        return Cubic(x0, y0, polygonInterpolate(x0, x1, a), polygonInterpolate(y0, y1, a), polygonInterpolate(x0, x1, b), polygonInterpolate(y0, y1, b), x1, y1)
    }
    /// Close to a circle's arc from one point to the other; for less than half a circle.
    public static func circularArc(_ centerX: Float, _ centerY: Float, _ x0: Float, _ y0: Float, _ x1: Float, _ y1: Float) -> Cubic {
        let p0 = directionVector(x0 - centerX, y0 - centerY), p1 = directionVector(x1 - centerX, y1 - centerY)
        let r0 = p0.rotated90, r1 = p1.rotated90, clockwise = r0.dot(PolygonPoint(x1 - centerX, y1 - centerY)) >= 0, cosa = p0.dot(p1)
        if cosa > 0.999 { return straightLine(x0, y0, x1, y1) }
        let bend: Float = ((2 * (1 - cosa)).squareRoot() - (1 - cosa * cosa).squareRoot()) / (1 - cosa)
        let k: Float = polygonDistance(x0 - centerX, y0 - centerY) * 4 / 3 * bend * (clockwise ? 1 : -1)
        return Cubic(x0, y0, x0 + r0.x * k, y0 + r0.y * k, x1 - r1.x * k, y1 - r1.y * k, x1, y1)
    }
}
#endif
