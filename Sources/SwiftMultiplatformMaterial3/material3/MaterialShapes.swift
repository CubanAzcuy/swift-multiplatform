/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: the shapes are converted to Swift by script, numbers unchanged. They sit in the same type as the theme's corner shapes, which has the name of the original here. With ShapeUtil.kt.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// Material 3 Expressive's shapes, each between 0 and 1 in both directions.
public extension MaterialShapes {
    static let Circle = RoundedPolygon.circle(numVertices: 10).normalized()
    static let Square = RoundedPolygon.rectangle(width: 1, height: 1, rounding: CornerRounding(radius: 0.3)).normalized()
    static let Slanted = customPolygon([P(0.926, 0.970, 0.189, 0.811), P(-0.021, 0.967, 0.187, 0.057)], reps: 2).normalized()
    static let Arch = RoundedPolygon(numVertices: 4, perVertexRounding: [CornerRounding(radius: 1.0), CornerRounding(radius: 1.0), CornerRounding(radius: 0.2), CornerRounding(radius: 0.2)]).rotated(-135).normalized()
    static let Fan = customPolygon([P(1.004, 1.000, 0.148, 0.417), P(0.000, 1.000, 0.151), P(0.000, -0.003, 0.148), P(0.978, 0.020, 0.803)], reps: 1).normalized()
    static let Arrow = customPolygon([P(0.500, 0.892, 0.313), P(-0.216, 1.050, 0.207), P(0.499, -0.160, 0.215, 1.000), P(1.225, 1.060, 0.211)], reps: 1).normalized()
    static let SemiCircle = RoundedPolygon.rectangle(width: 1.6, height: 1, perVertexRounding: [CornerRounding(radius: 0.2), CornerRounding(radius: 0.2), CornerRounding(radius: 1.0), CornerRounding(radius: 1.0)]).normalized()
    static let Oval = RoundedPolygon.circle().transformed { ($0, $1 * 0.64) }.rotated(-45).normalized()
    static let Pill = customPolygon([P(0.961, 0.039, 0.426), P(1.001, 0.428), P(1.000, 0.609, 1.000)], reps: 2, mirroring: true).normalized()
    static let Triangle = RoundedPolygon(numVertices: 3, rounding: CornerRounding(radius: 0.2)).rotated(-90).normalized()
    static let Diamond = customPolygon([P(0.500, 1.096, 0.151, 0.524), P(0.040, 0.500, 0.159)], reps: 2).normalized()
    static let ClamShell = customPolygon([P(0.171, 0.841, 0.159), P(-0.020, 0.500, 0.140), P(0.170, 0.159, 0.159)], reps: 2).normalized()
    static let Pentagon = customPolygon([P(0.500, -0.009, 0.172), P(1.030, 0.365, 0.164), P(0.828, 0.970, 0.169)], reps: 1, mirroring: true).normalized()
    static let Gem = customPolygon([P(0.499, 1.023, 0.241, 0.778), P(-0.005, 0.792, 0.208), P(0.073, 0.258, 0.228), P(0.433, -0.000, 0.491)], reps: 1, mirroring: true).normalized()
    static let Sunny = RoundedPolygon.star(numVerticesPerRadius: 8, innerRadius: 0.8, rounding: CornerRounding(radius: 0.15)).normalized()
    static let VerySunny = customPolygon([P(0.500, 1.080, 0.085), P(0.358, 0.843, 0.085)], reps: 8).normalized()
    static let Cookie4Sided = customPolygon([P(1.237, 1.236, 0.258), P(0.500, 0.918, 0.233)], reps: 4).normalized()
    static let Cookie6Sided = customPolygon([P(0.723, 0.884, 0.394), P(0.500, 1.099, 0.398)], reps: 6).normalized()
    static let Cookie7Sided = RoundedPolygon.star(numVerticesPerRadius: 7, innerRadius: 0.75, rounding: CornerRounding(radius: 0.5)).rotated(-90).normalized()
    static let Cookie9Sided = RoundedPolygon.star(numVerticesPerRadius: 9, innerRadius: 0.8, rounding: CornerRounding(radius: 0.5)).rotated(-90).normalized()
    static let Cookie12Sided = RoundedPolygon.star(numVerticesPerRadius: 12, innerRadius: 0.8, rounding: CornerRounding(radius: 0.5)).rotated(-90).normalized()
    static let Ghostish = customPolygon([P(0.500, 0, 1.000), P(1, 0, 1.000), P(1, 1.140, 0.254, 0.106), P(0.575, 0.906, 0.253)], reps: 1, mirroring: true).normalized()
    static let Clover4Leaf = customPolygon([P(0.500, 0.074), P(0.725, -0.099, 0.476)], reps: 4, mirroring: true).normalized()
    static let Clover8Leaf = customPolygon([P(0.500, 0.036), P(0.758, -0.101, 0.209)], reps: 8).normalized()
    static let Burst = customPolygon([P(0.500, -0.006, 0.006), P(0.592, 0.158, 0.006)], reps: 12).normalized()
    static let SoftBurst = customPolygon([P(0.193, 0.277, 0.053), P(0.176, 0.055, 0.053)], reps: 10).normalized()
    static let Boom = customPolygon([P(0.457, 0.296, 0.007), P(0.500, -0.051, 0.007)], reps: 15).normalized()
    static let SoftBoom = customPolygon([P(0.733, 0.454), P(0.839, 0.437, 0.532), P(0.949, 0.449, 0.439, 1.000), P(0.998, 0.478, 0.174)], reps: 16, mirroring: true).normalized()
    static let Flower = customPolygon([P(0.370, 0.187), P(0.416, 0.049, 0.381), P(0.479, 0.001, 0.095)], reps: 8, mirroring: true).normalized()
    static let Puffy = customPolygon([P(0.500, 0.053), P(0.545, -0.040, 0.405), P(0.670, -0.035, 0.426), P(0.717, 0.066, 0.574), P(0.722, 0.128), P(0.777, 0.002, 0.360), P(0.914, 0.149, 0.660), P(0.926, 0.289, 0.660), P(0.881, 0.346), P(0.940, 0.344, 0.126), P(1.003, 0.437, 0.255)], reps: 2, mirroring: true) .transformed { ($0, $1 * 0.742) }.normalized()
    static let PuffyDiamond = customPolygon([P(0.870, 0.130, 0.146), P(0.818, 0.357), P(1.000, 0.332, 0.853)], reps: 4, mirroring: true).normalized()
    static let PixelCircle = customPolygon([P(0.500, 0.000), P(0.704, 0.000), P(0.704, 0.065), P(0.843, 0.065), P(0.843, 0.148), P(0.926, 0.148), P(0.926, 0.296), P(1.000, 0.296)], reps: 2, mirroring: true).normalized()
    static let PixelTriangle = customPolygon([P(0.110, 0.500), P(0.113, 0.000), P(0.287, 0.000), P(0.287, 0.087), P(0.421, 0.087), P(0.421, 0.170), P(0.560, 0.170), P(0.560, 0.265), P(0.674, 0.265), P(0.675, 0.344), P(0.789, 0.344), P(0.789, 0.439), P(0.888, 0.439)], reps: 1, mirroring: true).normalized()
    static let Bun = customPolygon([P(0.796, 0.500), P(0.853, 0.518, 1), P(0.992, 0.631, 1), P(0.968, 1.000, 1)], reps: 2, mirroring: true).normalized()
    static let Heart = customPolygon([P(0.500, 0.268, 0.016), P(0.792, -0.066, 0.958), P(1.064, 0.276, 1.000), P(0.501, 0.946, 0.129)], reps: 1, mirroring: true).normalized()
}

public extension Morph {
    /// The outline `progress` of the way from one polygon to the other.
    func toPath(progress: Float, path: Path = Path(), startAngle: Int = 0) -> Path {
        toPath(progress, path, startAngle: Float(startAngle))
        return path
    }
}

/// Holds the polygon: an address alone could be another one's later.
private struct PolygonKey: Hashable {
    let polygon: RoundedPolygon
    static func == (a: Self, b: Self) -> Bool { a.polygon == b.polygon }
    func hash(into hasher: inout Hasher) { hasher.combine(polygon.cubics.count) }
}

public extension RoundedPolygon {
    /// The polygon's outline, starting at `startAngle`; one path, remembered.
    func toPath(startAngle: Int = 0, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Path {
        let path = remember(file: file, line: line, column: column) { Path() }
        return remember(PolygonKey(polygon: self), startAngle, file: file, line: line, column: column) {
            toPath(path, startAngle: Float(startAngle), repeatPath: false, closePath: true)
            return path
        }
    }
    /// The polygon as a shape to clip or draw with.
    func toShape(startAngle: Int = 0) -> Shape {
        if let s = shapes[startAngle] { return s }     // the same shape each time, so that nothing thinks it changed
        let curves = cubics.rotatedToStart(startAngle, centerX, centerY), s = GenericShape { path, size, _ in path.addCubics(curves, size, 1) }
        shapes[startAngle] = s
        return s
    }
    internal func rotated(_ degrees: Float) -> RoundedPolygon {
        let a = Double(degrees) * .pi / 180, c = Float(cos(a)), s = Float(sin(a))
        return transformed { ($0 * c - $1 * s, $0 * s + $1 * c) }
    }
}

extension [Cubic] {
    /// Turned so that the outline starts at this angle.
    func rotatedToStart(_ startAngle: Int, _ pivotX: Float, _ pivotY: Float) -> [Cubic] {
        guard startAngle != 0, let f = first else { return self }
        let a = -atan2(Double(f.anchor0Y - pivotY), Double(f.anchor0X - pivotX)) + Double(startAngle) * .pi / 180, c = Float(cos(a)), s = Float(sin(a))
        return map { $0.transformed { ($0 * c - $1 * s, $0 * s + $1 * c) } }
    }
}
extension Path {
    /// The curves scaled to `size` times `scale`, in the middle of it. The middle is that of the control points, as Android's getBounds.
    func addCubics(_ cubics: [Cubic], _ size: CGSize, _ scale: CGFloat) {
        guard let first = cubics.first else { return }
        var b = first.calculateBounds(approximate: true)
        for c in cubics { let d = c.calculateBounds(approximate: true); b = SIMD4(min(b[0], d[0]), min(b[1], d[1]), max(b[2], d[2]), max(b[3], d[3])) }
        // In pixels and with Android's Float, so that every point is rounded as there.
        let px = PixelGrid.scale, sx = Float(size.width * px * scale), sy = Float(size.height * px * scale)
        let dx = Float(size.width * px) / 2 - (b[0] * sx + b[2] * sx) / 2, dy = Float(size.height * px) / 2 - (b[1] * sy + b[3] * sy) / 2
        func x(_ v: Float) -> CGFloat { CGFloat(v * sx + dx) / px }
        func y(_ v: Float) -> CGFloat { CGFloat(v * sy + dy) / px }
        moveTo(x(first.anchor0X), y(first.anchor0Y))
        for c in cubics { cubicTo(x(c.control0X), y(c.control0Y), x(c.control1X), y(c.control1Y), x(c.anchor1X), y(c.anchor1Y)) }
        close()
    }
}

private struct P {
    let o: PolygonPoint, r: CornerRounding
    init(_ x: Float, _ y: Float, _ radius: Float = 0, _ smoothing: Float = 0) { o = PolygonPoint(x, y); r = CornerRounding(radius: radius, smoothing: smoothing) }
    init(_ o: PolygonPoint, _ r: CornerRounding) { self.o = o; self.r = r }
}
private func toRadians(_ d: Float) -> Float { d / 360 * 2 * PolygonPi }
private func doRepeat(_ points: [P], _ reps: Int, _ center: PolygonPoint, _ mirroring: Bool) -> [P] {
    func turned(_ a: Float) -> PolygonPoint { PolygonPoint(Float(cos(Double(a))), Float(sin(Double(a)))) }
    guard mirroring else {
        return (0..<points.count * reps).map { i in
            let p = points[i % points.count], t = turned(toRadians(Float(i / points.count) * 360 / Float(reps))), off = p.o - center
            return P(PolygonPoint(off.x * t.x - off.y * t.y, off.x * t.y + off.y * t.x) + center, p.r)
        }
    }
    let angles = points.map { p -> Float in let o = p.o - center; return Float(atan2(Double(o.y), Double(o.x))) * 180 / PolygonPi }
    let distances = points.map { ($0.o - center).distance }, section = 360 / Float(reps * 2)
    var out: [P] = []
    for rep in 0..<reps * 2 {
        for index in points.indices {
            let even = rep % 2 == 0, i = even ? index : points.count - 1 - index
            if i > 0 || even {
                let a = toRadians(section * Float(rep) + (even ? angles[i] : section - angles[i] + 2 * angles[0]))
                out.append(P(turned(a) * distances[i] + center, points[i].r))
            }
        }
    }
    return out
}
private func customPolygon(_ pnr: [P], reps: Int, mirroring: Bool = false) -> RoundedPolygon {
    let center = PolygonPoint(0.5, 0.5), points = doRepeat(pnr, reps, center, mirroring)
    return RoundedPolygon(vertices: points.flatMap { [$0.o.x, $0.o.y] }, perVertexRounding: points.map(\.r), centerX: center.x, centerY: center.y)
}
#endif
