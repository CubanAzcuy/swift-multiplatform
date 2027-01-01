#if canImport(UIKit) && DEBUG   // @testable needs a testable (Debug) build
import XCTest
import Metal
import simd
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// A shape the renderer draws without blending is always one `rectSplit` (Shaders.swift) draws in parts.
final class SplitRectRuleTests: XCTestCase {
    func testWhatMayHideIsAlwaysSplit() {
        var g = SplitRuleRandom(state: 0x5EED_2026_1226)
        let cases = 20_000
        var hidden = 0, split = 0
        var broken: [String] = []
        for i in 0..<cases {
            let r = g.shape(), u = g.layer()
            let hides = MetalRenderer.mayHideWhatIsUnder(u) && MetalRenderer.isLargeAndOpaque(r, u)
            let splits = shaderSplits(r, u)
            if hides { hidden += 1 }
            if splits { split += 1 }
            if hides, !splits { broken.append("case \(i): \(r) \(u)") }
        }
        XCTAssertTrue(broken.isEmpty, "\(broken.count) hide but are not split, first: \(broken.first ?? "")")
        XCTAssertGreaterThan(hidden, cases / 20, "too few hide")
        XCTAssertGreaterThan(cases - hidden, cases / 20, "too few do not hide")
        XCTAssertGreaterThan(split, cases / 20, "too few are split")
        XCTAssertGreaterThan(cases - split, cases / 20, "too few are not split")
    }

    /// The shaders and pipelines of `MC_GPU_S4` and `MC_GPU_S5`: a mistake in them would show only as an empty screen on the measuring run.
    func testTheMeasuringShadersBuild() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let lib = try device.makeLibrary(source: Shaders.source, options: Shaders.options(noClip: true))
        let with = MetalContext.makePipelines(device: device, library: lib, format: .bgra8Unorm, squareBoxes: true)
        XCTAssertNotNil(with?.box)
        let without = MetalContext.makePipelines(device: device, library: lib, format: .bgra8Unorm, squareBoxes: false)
        XCTAssertNil(without?.box)
    }

    /// The condition of `rectSplit`, line for line. Metal's `min` and `max` pass over a NaN, as `minimum` and `maximum` do.
    private func shaderSplits(_ r: RectInstance, _ u: LayerUniforms) -> Bool {
        let straight = r.m.y == 0 && r.m.z == 0 && u.matrix[0].y == 0 && u.matrix[1].x == 0
            && u.matrix[0].w == 0 && u.matrix[1].w == 0 && r.params.x <= 0 && r.params.z == 0
        guard straight else { return false }
        let px = simd_abs(SIMD2<Float>(r.m.x * u.matrix[0].x, r.m.w * u.matrix[1].y) / u.matrix[3].w)
        let edge = 1.5 / Float.maximum(Float.minimum(px.x, px.y), 1e-4)
        let a = simd_abs(r.radii)
        let largest = Float.maximum(Float.maximum(a.x, a.y), Float.maximum(a.z, a.w))
        let bend = largest * (r.params.w > 0.5 ? 1.53 : 1.0)
        let inset = Float.maximum(bend, edge) + edge
        let middle = SIMD2<Float>(r.rect.z, r.rect.w) - 2 * inset
        return Float.minimum(middle.x * px.x, middle.y * px.y) >= 8
    }
}

/// Random shapes and layers, the same on every run. Most fields are what lets a shape hide, so that both answers come often.
private struct SplitRuleRandom {
    var state: UInt64

    mutating func next() -> UInt64 { state ^= state << 13; state ^= state >> 7; state ^= state << 17; return state }
    mutating func chance(_ percent: Int) -> Bool { next() % 100 < UInt64(percent) }
    mutating func value(_ from: Float, _ to: Float) -> Float { from + (to - from) * Float(next() % 1_000_000) / 1_000_000 }

    mutating func scale() -> Float {
        let sign: Float = chance(25) ? -1 : 1
        if chance(2) { return 0 }
        if chance(1) { return chance(50) ? .nan : .infinity }
        if chance(5) { return sign * value(0.00001, 0.01) }
        if chance(5) { return sign * value(100, 100_000) }
        if chance(10) { return sign * value(0.01, 0.5) }
        return sign * value(0.5, 4)
    }
    mutating func side() -> Float {
        if chance(3) { return 0 }
        if chance(1) { return chance(50) ? .nan : .infinity }
        if chance(5) { return value(-100, 0) }
        if chance(15) { return value(0, 40) }
        if chance(5) { return value(1000, 1_000_000) }
        return value(40, 1000)
    }
    /// None, one for all, four of their own, cut (negative), past half the box, or not a number.
    mutating func radii() -> SIMD4<Float> {
        switch next() % 20 {
        case 0..<6: return .zero
        case 6..<10: return SIMD4(repeating: value(0, 40))
        case 10..<13: return SIMD4(value(0, 60), value(0, 60), value(0, 60), value(0, 60))
        case 13..<16: return -SIMD4(value(0, 60), value(0, 60), value(0, 60), value(0, 60))
        case 16..<18: return SIMD4(value(-30, 30), value(-30, 30), value(-30, 30), value(-30, 30))
        case 18: return SIMD4(repeating: value(100, 2000))
        default: return SIMD4(chance(50) ? .nan : value(0, 40), value(0, 40), chance(50) ? .nan : value(0, 40), value(0, 40))
        }
    }

    mutating func shape() -> RectInstance {
        let rect = SIMD4<Float>(value(-500, 500), value(-500, 500), side(), side())
        let color = SIMD4<Float>(value(0, 1), value(0, 1), value(0, 1), chance(5) ? value(0, 1) : 1)
        let stroke: Float = chance(5) ? value(0.5, 20) : chance(5) ? -value(0, 5) : 0
        let soft: Float = chance(4) ? value(-30, 30) : 0
        let params = SIMD4<Float>(stroke, chance(4) ? 1 : 0, soft, chance(30) ? 1 : 0)
        let m = SIMD4<Float>(scale(), chance(3) ? value(-1, 1) : 0, chance(3) ? value(-1, 1) : 0, scale())
        let t = SIMD4<Float>(value(-2000, 2000), value(-2000, 2000), 0, 0)
        var r = RectInstance(rect: rect, color: color, color2: color, gradient: .zero, radii: radii(), params: params, m: m, t: t)
        if chance(4) { r.clip = SIMD4(0, 0, value(0, 500), value(0, 500)) }
        return r
    }

    mutating func layer() -> LayerUniforms {
        var matrix = matrix_identity_float4x4
        matrix.columns.0.x = scale()
        matrix.columns.1.y = scale()
        if chance(3) { matrix.columns.0.y = value(-1, 1) }
        if chance(3) { matrix.columns.1.x = value(-1, 1) }
        if chance(2) { matrix.columns.0.w = value(-0.01, 0.01) }
        if chance(2) { matrix.columns.1.w = value(-0.01, 0.01) }
        matrix.columns.3.x = value(-3000, 3000)
        matrix.columns.3.y = value(-3000, 3000)
        if chance(8) { matrix.columns.3.w = value(-2, 4) }
        // A clip far larger than any usual shape, or a small one that cuts it.
        let clip = chance(70) ? SIMD4<Float>(-10_000_000, -10_000_000, 20_000_000, 20_000_000)
                              : SIMD4<Float>(value(-500, 500), value(-500, 500), value(0, 1000), value(0, 1000))
        let round = chance(10) ? SIMD4<Float>(repeating: value(0, 30)) : .zero
        let params = SIMD4<Float>(chance(4) ? value(0, 1) : 1, chance(25) ? 1 : 0, 0, 0)
        var u = LayerUniforms(matrix: matrix, clipRect: clip, clipRadii: round, params: params,
                              viewport: SIMD4(1170, 2532, chance(3) ? Float(next() % 28 + 1) : 0, 0))
        if chance(3) { u.aa0.w = 1 }
        return u
    }
}
#endif
