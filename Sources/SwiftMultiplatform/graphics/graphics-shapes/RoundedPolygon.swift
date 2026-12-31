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
// Modified for SwiftMultiplatform: translated to Swift. Bounds are a SIMD4: left, top, right, bottom.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A shape with straight sides and rounded corners, which can turn into any other one (`Morph`).
public final class RoundedPolygon: Equatable {
    let features: [PolygonFeature]
    public let centerX, centerY: Float
    /// The outline, as curves that join up.
    public let cubics: [Cubic]
    /// Made by `toShape`, by start angle.
    package var shapes: [Int: Shape] = [:]

    init(_ features: [PolygonFeature], _ centerX: Float, _ centerY: Float) {
        self.features = features; self.centerX = centerX; self.centerY = centerY
        // The outline starts in the middle of the first corner, so that shapes line up when they morph.
        var parts = features.map(\.cubics)
        if let f = features.first, f.cubics.count == 3 {
            let (a, b) = f.cubics[1].split(0.5)
            parts[0] = [b, f.cubics[2]]; parts.append([f.cubics[0], a])
        }
        var out: [Cubic] = []
        for c in parts.joined() {
            if !c.zeroLength { out.append(c) }
            else if !out.isEmpty { out[out.count - 1].points[6] = c.anchor1X; out[out.count - 1].points[7] = c.anchor1Y }     // the next one starts there
        }
        if let first = out.first { out[out.count - 1].points[6] = first.anchor0X; out[out.count - 1].points[7] = first.anchor0Y }
        cubics = out
        var prev = out[out.count - 1]
        for c in out {
            precondition(abs(c.anchor0X - prev.anchor1X) <= PolygonDistanceEpsilon && abs(c.anchor0Y - prev.anchor1Y) <= PolygonDistanceEpsilon, "RoundedPolygon must be contiguous")
            prev = c
        }
    }
    public convenience init(numVertices: Int, radius: Float = 1, centerX: Float = 0, centerY: Float = 0, rounding: CornerRounding = .Unrounded, perVertexRounding: [CornerRounding]? = nil) {
        let v = (0..<numVertices).flatMap { i -> [Float] in
            let p = radialToCartesian(radius, PolygonPi / Float(numVertices) * 2 * Float(i)) + PolygonPoint(centerX, centerY)
            return [p.x, p.y]
        }
        self.init(vertices: v, rounding: rounding, perVertexRounding: perVertexRounding, centerX: centerX, centerY: centerY)
    }
    /// `vertices` are x, y, x, y… going clockwise. Without a centre it is the average of them.
    public convenience init(vertices: [Float], rounding: CornerRounding = .Unrounded, perVertexRounding: [CornerRounding]? = nil, centerX: Float? = nil, centerY: Float? = nil) {
        precondition(vertices.count >= 6, "Polygons must have at least 3 vertices")
        precondition(vertices.count % 2 == 0, "The vertices array should have even size")
        precondition(perVertexRounding == nil || perVertexRounding!.count * 2 == vertices.count, "perVertexRounding list should be either null or the same size as the number of vertices")
        let n = vertices.count / 2
        func at(_ i: Int) -> PolygonPoint { let k = (i + n) % n; return PolygonPoint(vertices[k * 2], vertices[k * 2 + 1]) }
        var rounded = (0..<n).map { RoundedCorner(at($0 - 1), at($0), at($0 + 1), perVertexRounding?[$0] ?? rounding) }
        // Two corners that want more of the side between them than there is share it; smoothing gives way first.
        let adjust: [(Float, Float)] = (0..<n).map { i in
            let round = rounded[i].expectedRoundCut + rounded[(i + 1) % n].expectedRoundCut, cut = rounded[i].expectedCut + rounded[(i + 1) % n].expectedCut
            let side = (at(i) - at(i + 1)).distance
            return round > side ? (side / round, 0) : cut > side ? (1, (side - round) / (cut - round)) : (1, 1)
        }
        let corners: [[Cubic]] = (0..<n).map { i in
            func allowed(_ d: Int) -> Float {
                let a = adjust[(i + n - 1 + d) % n], c = rounded[i]
                return c.expectedRoundCut * a.0 + (c.expectedCut - c.expectedRoundCut) * a.1
            }
            return rounded[i].getCubics(allowed(0), allowed(1))
        }
        var features: [PolygonFeature] = []
        for i in 0..<n {
            let convex = (at(i) - at(i - 1)).clockwise(at(i + 1) - at(i)), next = corners[(i + 1) % n].first!, last = corners[i].last!
            features.append(PolygonFeature(cubics: corners[i], corner: .init(vertex: at(i), roundedCenter: rounded[i].center, convex: convex)))
            features.append(PolygonFeature(cubics: [.straightLine(last.anchor1X, last.anchor1Y, next.anchor0X, next.anchor0Y)]))
        }
        var center = PolygonPoint(centerX ?? 0, centerY ?? 0)
        if centerX == nil || centerY == nil {
            var sum = PolygonPoint(0, 0)
            for i in 0..<n { sum += at(i) }
            center = sum / Float(vertices.count) / 2      // as in the original, though this is a quarter of the way
        }
        self.init(features, center.x, center.y)
    }

    public func transformed(_ f: (Float, Float) -> (Float, Float)) -> RoundedPolygon {
        let c = f(centerX, centerY)
        return RoundedPolygon(features.map { $0.transformed(f) }, c.0, c.1)
    }
    /// Moved and scaled to just fit between 0 and 1.
    public func normalized() -> RoundedPolygon {
        let b = calculateBounds(), w = b[2] - b[0], h = b[3] - b[1], side = max(w, h), dx = (side - w) / 2 - b[0], dy = (side - h) / 2 - b[1]
        return transformed { (($0 + dx) / side, ($1 + dy) / side) }
    }
    /// A box that holds the shape however it is turned around its centre.
    public func calculateMaxBounds() -> SIMD4<Float> {
        var most: Float = 0
        for c in cubics {
            let a = PolygonPoint(c.anchor0X - centerX, c.anchor0Y - centerY), m = c.pointOnCurve(0.5) - PolygonPoint(centerX, centerY)
            most = max(most, max(a.x * a.x + a.y * a.y, m.x * m.x + m.y * m.y))
        }
        let d = most.squareRoot()
        return SIMD4(centerX - d, centerY - d, centerX + d, centerY + d)
    }
    public func calculateBounds(approximate: Bool = true) -> SIMD4<Float> {
        var out = SIMD4<Float>(.greatestFiniteMagnitude, .greatestFiniteMagnitude, .leastNonzeroMagnitude, .leastNonzeroMagnitude)     // Kotlin's Float.MIN_VALUE, as in the original
        for c in cubics {
            let b = c.calculateBounds(approximate: approximate)
            out = SIMD4(min(out[0], b[0]), min(out[1], b[1]), max(out[2], b[2]), max(out[3], b[3]))
        }
        return out
    }
    public static func == (a: RoundedPolygon, b: RoundedPolygon) -> Bool { a === b || a.features == b.features }
}

/// One corner: works out how much of its sides the rounding takes, then the curves for it.
private struct RoundedCorner {
    let p0, p1, p2, d1, d2: PolygonPoint, cornerRadius, smoothing, cosAngle, sinAngle, expectedRoundCut: Float
    var center = PolygonPoint(0, 0)
    var expectedCut: Float { (1 + smoothing) * expectedRoundCut }

    init(_ p0: PolygonPoint, _ p1: PolygonPoint, _ p2: PolygonPoint, _ rounding: CornerRounding) {
        self.p0 = p0; self.p1 = p1; self.p2 = p2
        d1 = (p0 - p1).direction; d2 = (p2 - p1).direction
        cornerRadius = rounding.radius; smoothing = rounding.smoothing
        cosAngle = d1.dot(d2); sinAngle = (1 - cosAngle * cosAngle).squareRoot()
        expectedRoundCut = Double(sinAngle) > 1e-3 ? cornerRadius * (cosAngle + 1) / sinAngle : 0
    }
    mutating func getCubics(_ allowedCut0: Float, _ allowedCut1: Float) -> [Cubic] {
        let allowed = min(allowedCut0, allowedCut1)
        if expectedRoundCut < PolygonDistanceEpsilon || allowed < PolygonDistanceEpsilon || cornerRadius < PolygonDistanceEpsilon {
            center = p1
            return [.straightLine(p1.x, p1.y, p1.x, p1.y)]
        }
        let cut = min(allowed, expectedRoundCut), smooth0 = actualSmoothing(allowedCut0), smooth1 = actualSmoothing(allowedCut1)
        let r = cornerRadius * cut / expectedRoundCut
        center = p1 + ((d1 + d2) / 2).direction * (r * r + cut * cut).squareRoot()
        let i0 = p1 + d1 * cut, i2 = p1 + d2 * cut
        let f0 = flankingCurve(cut, smooth0, p1, p0, i0, i2, r), f2 = flankingCurve(cut, smooth1, p1, p2, i2, i0, r).reverse()
        return [f0, .circularArc(center.x, center.y, f0.anchor1X, f0.anchor1Y, f2.anchor0X, f2.anchor0Y), f2]
    }
    private func actualSmoothing(_ allowed: Float) -> Float {
        allowed > expectedCut ? smoothing : allowed > expectedRoundCut ? smoothing * (allowed - expectedRoundCut) / (expectedCut - expectedRoundCut) : 0
    }
    /// From the side to the circle.
    private func flankingCurve(_ cut: Float, _ smooth: Float, _ corner: PolygonPoint, _ sideStart: PolygonPoint, _ here: PolygonPoint, _ there: PolygonPoint, _ r: Float) -> Cubic {
        let side = (sideStart - corner).direction, start = corner + side * cut * (1 + smooth), middle = (here + there) / 2
        let p = PolygonPoint(polygonInterpolate(here.x, middle.x, smooth), polygonInterpolate(here.y, middle.y, smooth))
        let end = center + directionVector(p.x - center.x, p.y - center.y) * r
        let anchorEnd = lineIntersection(sideStart, side, end, (end - center).rotated90) ?? here
        return Cubic(start, (start + anchorEnd * 2) / 3, anchorEnd, end)
    }
    private func lineIntersection(_ p0: PolygonPoint, _ d0: PolygonPoint, _ p1: PolygonPoint, _ d1: PolygonPoint) -> PolygonPoint? {
        let r = d1.rotated90, den = d0.dot(r)
        if abs(den) < PolygonDistanceEpsilon { return nil }
        let num = (p1 - p0).dot(r)
        if abs(den) < PolygonDistanceEpsilon * abs(num) { return nil }
        return p0 + d0 * (num / den)
    }
}
#endif
