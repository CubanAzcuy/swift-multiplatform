/*
 * Copyright 2026 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import simd
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Cuts every patch into triangles on the processor and hands them to `drawTriangles`.
class BaseMeshGradientRenderer {
    private var indexBuffer: [Int16] = []
    private var lastU = -1, lastV = -1
    private var bernstein: [Float] = [], catmullRom: [Float] = []
    // Kept from draw to draw, as Compose does: an animated mesh is drawn every frame.
    private var vertexPositions: [Float] = [], vertexColors: [Int32] = []
    private var rowPoints: [SIMD2<Float>] = [], rowColors: [SIMD4<Float>] = []
    private var control = [SIMD2<Float>](repeating: .zero, count: 16)
    private var patchColors = [Color](repeating: .clear, count: 16), oklabColors = [SIMD4<Float>](repeating: .zero, count: 16)

    func drawTriangles(_ scope: DrawScope, _ positions: [Float], _ colors: [Int32], _ indices: [Int16]) {
        fatalError("abstract")
    }

    func draw(_ scope: DrawScope, _ config: MeshGradientConfig) {
        let rows = config.rows, columns = config.columns
        let size = scope.size
        guard size.width > 0, size.height > 0 else { return }
        let px = CGSize(width: size.width * scope.density, height: size.height * scope.density)
        let (u, v) = calculateMeshGradientSubdivisions(rows, columns, config.positions, px)
        if indexBuffer.isEmpty || lastU != u || lastV != v {
            buildIndexBuffer(u, v)
            precomputeBasisArrays(v)
            (lastU, lastV) = (u, v)
            vertexPositions = [Float](repeating: 0, count: u * v * 2)
            vertexColors = [Int32](repeating: 0, count: u * v)
            rowPoints = [SIMD2<Float>](repeating: .zero, count: 4 * u)
            rowColors = [SIMD4<Float>](repeating: .zero, count: 4 * u)
        }
        for patch in 0..<rows * columns {
            let patchRow = patch / columns, patchColumn = patch % columns
            controlPoints(config, patchRow, patchColumn, size)
            for i in 0..<4 {
                for j in 0..<4 {
                    let row = min(max(patchRow - 1 + i, 0), rows), col = min(max(patchColumn - 1 + j, 0), columns)
                    patchColors[i * 4 + j] = config.colors[meshGradientPointIndex(row, col, columns)]
                }
            }
            computeBezierSurfacePoints(u, v, &vertexPositions)
            if config.hasBicubicColor { computeCatmullRomSurfaceColors(u, v, &vertexColors) }
            else { computeBilinearSurfaceColors(u, v, &vertexColors) }
            drawTriangles(scope, vertexPositions, vertexColors, indexBuffer)
        }
    }

    /// The 4 × 4 control points of the patch, row by row.
    private func controlPoints(_ config: MeshGradientConfig, _ row: Int, _ column: Int, _ size: CGSize) {
        let columns = config.columns
        let i0 = meshGradientPointIndex(row, column, columns), i1 = meshGradientPointIndex(row, column + 1, columns)
        let i2 = meshGradientPointIndex(row + 1, column, columns), i3 = meshGradientPointIndex(row + 1, column + 1, columns)
        let w = Float(size.width), h = Float(size.height)
        control[0] = point(config.positions, i0, w, h); control[3] = point(config.positions, i1, w, h)
        control[12] = point(config.positions, i2, w, h); control[15] = point(config.positions, i3, w, h)
        control[1] = control[0] + point(config.rightBezierOffsets, i0, w, h); control[2] = control[3] + point(config.leftBezierOffsets, i1, w, h)
        control[13] = control[12] + point(config.rightBezierOffsets, i2, w, h); control[14] = control[15] + point(config.leftBezierOffsets, i3, w, h)
        control[4] = control[0] + point(config.bottomBezierOffsets, i0, w, h); control[8] = control[12] + point(config.topBezierOffsets, i2, w, h)
        control[7] = control[3] + point(config.bottomBezierOffsets, i1, w, h); control[11] = control[15] + point(config.topBezierOffsets, i3, w, h)
        control[5] = control[1] + control[4] - control[0]
        control[6] = control[2] + control[7] - control[3]
        control[9] = control[8] + control[13] - control[12]
        control[10] = control[11] + control[14] - control[15]
    }

    private func point(_ a: [Float], _ i: Int, _ w: Float, _ h: Float) -> SIMD2<Float> { SIMD2(a[2 * i] * w, a[2 * i + 1] * h) }

    private func computeBezierSurfacePoints(_ u: Int, _ v: Int, _ out: inout [Float]) {
        let step = 1 / Float(u - 1), step2 = step * step, step3 = step2 * step
        for row in 0..<4 {
            let a = control[row * 4], b = control[row * 4 + 1], d = control[row * 4 + 2], e = control[row * 4 + 3]
            let cubicPart1 = -a + 3 * b
            let cubicPart2 = e - 3 * d
            let cubic = (cubicPart1 + cubicPart2) * step3
            let quadraticPart = 3 * a - 6 * b
            let quadratic = (quadraticPart + 3 * d) * step2
            let linear = (3 * b - 3 * a) * step
            var diff1 = cubic + quadratic + linear
            var diff2 = 6 * cubic + 2 * quadratic
            let diff3 = 6 * cubic
            var current = a
            rowPoints[row * u] = current
            for i in 1..<u {
                current += diff1
                diff1 += diff2
                diff2 += diff3
                rowPoints[row * u + i] = current
            }
        }
        for vi in 0..<v {
            let w0 = bernstein[vi * 4], w1 = bernstein[vi * 4 + 1], w2 = bernstein[vi * 4 + 2], w3 = bernstein[vi * 4 + 3]
            for ui in 0..<u {
                let p01 = w0 * rowPoints[ui] + w1 * rowPoints[u + ui]
                let p23 = w2 * rowPoints[2 * u + ui] + w3 * rowPoints[3 * u + ui]
                let p = p01 + p23
                out[(ui * v + vi) * 2] = p.x
                out[(ui * v + vi) * 2 + 1] = p.y
            }
        }
    }

    private static func oklab(_ c: Color) -> SIMD4<Float> { let l = c.toOklab(); return SIMD4(l.0, l.1, l.2, c.a) }
    private static func argb(_ c: SIMD4<Float>) -> Int32 {
        Vertices.argb(Color.fromOklab(l: c.x, a: c.y, b: c.z, alpha: min(max(c.w, 0), 1)))
    }

    private func computeCatmullRomSurfaceColors(_ u: Int, _ v: Int, _ out: inout [Int32]) {
        for i in 0..<16 { oklabColors[i] = Self.oklab(patchColors[i]) }
        let low = SIMD4<Float>(0, -0.5, -0.5, 0), high = SIMD4<Float>(1, 0.5, 0.5, 1)    // Oklab's range
        let step = 1 / Float(u - 1), step2 = step * step, step3 = step2 * step
        for row in 0..<4 {
            let a = oklabColors[row * 4], b = oklabColors[row * 4 + 1], c = oklabColors[row * 4 + 2], d = oklabColors[row * 4 + 3]
            let cubicPart1 = -a + 3 * b
            let cubicPart2 = d - 3 * c
            let cubic = 0.5 * (cubicPart1 + cubicPart2) * step3
            let quadraticPart1 = 2 * a - 5 * b
            let quadraticPart2 = 4 * c - d
            let quadratic = 0.5 * (quadraticPart1 + quadraticPart2) * step2
            let linear = 0.5 * (c - a) * step
            var diff1 = cubic + quadratic + linear
            var diff2 = 6 * cubic + 2 * quadratic
            let diff3 = 6 * cubic
            var current = b
            rowColors[row * u] = simd_clamp(current, low, high)
            for i in 1..<u {
                current += diff1
                diff1 += diff2
                diff2 += diff3
                rowColors[row * u + i] = simd_clamp(current, low, high)
            }
        }
        for ui in 0..<u {
            for vi in 0..<v {
                let w0 = catmullRom[vi * 4], w1 = catmullRom[vi * 4 + 1], w2 = catmullRom[vi * 4 + 2], w3 = catmullRom[vi * 4 + 3]
                let c01 = w0 * rowColors[ui] + w1 * rowColors[u + ui]
                let c23 = w2 * rowColors[2 * u + ui] + w3 * rowColors[3 * u + ui]
                out[ui * v + vi] = Self.argb(simd_clamp(c01 + c23, low, high))      // the blend of four rows can overshoot again
            }
        }
    }

    /// Between the patch's own four corners.
    private func computeBilinearSurfaceColors(_ u: Int, _ v: Int, _ out: inout [Int32]) {
        for ui in 0..<u {
            let x = Float(ui) / Float(u - 1)
            let top = lerp(patchColors[5], patchColors[6], x), bottom = lerp(patchColors[9], patchColors[10], x)
            for vi in 0..<v { out[ui * v + vi] = Vertices.argb(lerp(top, bottom, Float(vi) / Float(v - 1))) }
        }
    }

    private func buildIndexBuffer(_ u: Int, _ v: Int) {
        indexBuffer = []
        indexBuffer.reserveCapacity((u - 1) * (v - 1) * 6)
        for i in 0..<u - 1 {
            for j in 0..<v - 1 {
                let topLeft = Int16(i * v + j), bottomLeft = Int16(i * v + j + 1)
                let topRight = Int16((i + 1) * v + j), bottomRight = Int16((i + 1) * v + j + 1)
                indexBuffer += [topLeft, topRight, bottomRight, topLeft, bottomRight, bottomLeft]
            }
        }
    }

    private func precomputeBasisArrays(_ v: Int) {
        bernstein = []; catmullRom = []
        for i in 0..<v {
            let t = Float(i) / Float(v - 1), t2 = t * t, t3 = t2 * t
            bernstein.append(1 - 3 * t + 3 * t2 - t3)
            bernstein.append(3 * t - 6 * t2 + 3 * t3)
            bernstein.append(3 * t2 - 3 * t3)
            bernstein.append(t3)
            catmullRom.append(0.5 * (2 * t2 - t3 - t))
            catmullRom.append(0.5 * (3 * t3 - 5 * t2 + 2))
            catmullRom.append(0.5 * (4 * t2 - 3 * t3 + t))
            catmullRom.append(0.5 * (t3 - t2))
        }
    }
}
#endif
