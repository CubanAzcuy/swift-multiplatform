/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
import simd
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// androidx.compose.ui.graphics: ColorFilter, ColorMatrix, BlendMode, FilterQuality.

/// Compose's BlendMode. Draw calls here composite with `srcOver`; ColorFilter.tint supports the modes
/// that reduce to a per-pixel color matrix (srcIn, srcAtop, modulate, multiply, src, dst, dstIn).
public enum BlendMode: Equatable, CaseIterable {
    case clear, src, dst, srcOver, dstOver, srcIn, dstIn, srcOut, dstOut, srcAtop, dstAtop, xor, plus,
         modulate, screen, overlay, darken, lighten, colorDodge, colorBurn, hardlight, softlight,
         difference, exclusion, multiply, hue, saturation, color, luminosity
    public static let SrcIn = BlendMode.srcIn
    public static let SrcOver = BlendMode.srcOver
    public static let Modulate = BlendMode.modulate
    public static let Multiply = BlendMode.multiply
}

/// Compose's ColorMatrix: 4×5 row-major, applied to unpremultiplied RGBA in 0...1. Offsets (column 5)
/// are in 0...255 as in Compose and are normalized when applied.
public struct ColorMatrix: Equatable {
    public var values: [Float]

    public init() { values = [1, 0, 0, 0, 0,  0, 1, 0, 0, 0,  0, 0, 1, 0, 0,  0, 0, 0, 1, 0] }
    public init(_ values: [Float]) {
        precondition(values.count == 20, "ColorMatrix needs 20 values")
        self.values = values
    }

    public subscript(row: Int, column: Int) -> Float {
        get { values[row * 5 + column] }
        set { values[row * 5 + column] = newValue }
    }

    func row(_ r: Int) -> SIMD4<Float> { SIMD4(values[r * 5], values[r * 5 + 1], values[r * 5 + 2], values[r * 5 + 3]) }
    var offsets: SIMD4<Float> { SIMD4(values[4], values[9], values[14], values[19]) / 255 }

    /// Saturation: 0 = grayscale, 1 = identity.
    public mutating func setToSaturation(_ sat: Float) {
        let invSat = 1 - sat
        let r = 0.213 * invSat, g = 0.715 * invSat, b = 0.072 * invSat
        values = [r + sat, g, b, 0, 0,  r, g + sat, b, 0, 0,  r, g, b + sat, 0, 0,  0, 0, 0, 1, 0]
    }

    public mutating func setToScale(redScale: Float, greenScale: Float, blueScale: Float, alphaScale: Float) {
        values = [redScale, 0, 0, 0, 0,  0, greenScale, 0, 0, 0,  0, 0, blueScale, 0, 0,  0, 0, 0, alphaScale, 0]
    }

    /// Rotation of hue around one axis (0 red, 1 green, 2 blue), degrees.
    public mutating func setToRotate(axis: Int, degrees: Float) {
        self = ColorMatrix()
        let rad = degrees * .pi / 180, c = cos(rad), s = sin(rad)
        switch axis {
        case 0: self[1, 1] = c; self[1, 2] = s; self[2, 1] = -s; self[2, 2] = c
        case 1: self[0, 0] = c; self[0, 2] = -s; self[2, 0] = s; self[2, 2] = c
        default: self[0, 0] = c; self[0, 1] = s; self[1, 0] = -s; self[1, 1] = c
        }
    }

    /// `self = self × other` (apply `other` first, then self), as Compose's `timesAssign`.
    public mutating func timesAssign(_ other: ColorMatrix) {
        var out = [Float](repeating: 0, count: 20)
        for r in 0..<4 {
            for c in 0..<5 {
                var v: Float = c == 4 ? self[r, 4] : 0
                for k in 0..<4 { v += self[r, k] * other[k, c] }
                out[r * 5 + c] = v
            }
        }
        values = out
    }

    /// Applies the matrix to one straight-alpha color.
    func apply(_ c: Color) -> Color {
        let v = SIMD4<Float>(c.r, c.g, c.b, c.a)
        let o = simd_clamp(SIMD4(simd_dot(row(0), v), simd_dot(row(1), v), simd_dot(row(2), v), simd_dot(row(3), v)) + offsets,
                           SIMD4(repeating: 0), SIMD4(repeating: 1))
        return Color(o.x, o.y, o.z, o.w)
    }
}

/// Compose's ColorFilter. Every filter is expressed as a color matrix on unpremultiplied color, which
/// the image shader applies per pixel (and solid colors get on the CPU).
public struct ColorFilter: Equatable {
    let matrix: ColorMatrix
    #if os(Android) || os(Linux)
    /// What Android's own filter for a tint needs: not every blend mode is a matrix.
    var tint: Color?, blendMode = BlendMode.srcIn
    init(matrix: ColorMatrix) { self.matrix = matrix }
    /// The colour of a plain tint (`srcIn`); nil for any other filter.
    var tintColor: Color? {
        let v = matrix.values
        for i in [0, 1, 2, 3, 5, 6, 7, 8, 10, 11, 12, 13, 15, 16, 17, 19] where v[i] != 0 { return nil }
        return Color(v[4] / 255, v[9] / 255, v[14] / 255, v[18])
    }
    #endif

    /// `ColorFilter.tint(color, blendMode)`. srcIn (default) replaces color and keeps shape alpha.
    public static func tint(_ color: Color, blendMode: BlendMode = .srcIn) -> ColorFilter {
        #if os(Android) || os(Linux)
        var f = matrixTint(color, blendMode: blendMode); f.tint = color; f.blendMode = blendMode
        return f
        #else
        return matrixTint(color, blendMode: blendMode)
        #endif
    }
    private static func matrixTint(_ color: Color, blendMode: BlendMode) -> ColorFilter {
        let r = color.r, g = color.g, b = color.b, a = color.a
        switch blendMode {
        case .src:
            return ColorFilter(matrix: ColorMatrix([0, 0, 0, 0, r * 255,  0, 0, 0, 0, g * 255,  0, 0, 0, 0, b * 255,  0, 0, 0, 0, a * 255]))
        case .dst:
            return ColorFilter(matrix: ColorMatrix())
        case .dstIn:
            return ColorFilter(matrix: ColorMatrix([1, 0, 0, 0, 0,  0, 1, 0, 0, 0,  0, 0, 1, 0, 0,  0, 0, 0, a, 0]))
        case .modulate, .multiply:
            return ColorFilter(matrix: ColorMatrix([r, 0, 0, 0, 0,  0, g, 0, 0, 0,  0, 0, b, 0, 0,  0, 0, 0, a, 0]))
        case .srcAtop:
            // tint over the source, inside its alpha: rgb = mix(src, tint, a), alpha unchanged.
            let k = 1 - a
            return ColorFilter(matrix: ColorMatrix([k, 0, 0, 0, r * a * 255,  0, k, 0, 0, g * a * 255,
                                                    0, 0, k, 0, b * a * 255,  0, 0, 0, 1, 0]))
        default:   // srcIn and modes without a matrix form
            return ColorFilter(matrix: ColorMatrix([0, 0, 0, 0, r * 255,  0, 0, 0, 0, g * 255,  0, 0, 0, 0, b * 255,  0, 0, 0, a, 0]))
        }
    }

    public static func colorMatrix(_ m: ColorMatrix) -> ColorFilter { ColorFilter(matrix: m) }

    /// `ColorFilter.lighting(multiply, add)`: rgb × multiply + add, alpha unchanged.
    public static func lighting(multiply: Color, add: Color) -> ColorFilter {
        ColorFilter(matrix: ColorMatrix([multiply.r, 0, 0, 0, add.r * 255,  0, multiply.g, 0, 0, add.g * 255,
                                         0, 0, multiply.b, 0, add.b * 255,  0, 0, 0, 1, 0]))
    }

    func apply(_ c: Color) -> Color { matrix.apply(c) }

    /// This filter on what is drawn inside a layer that has the filter `outer`.
    func inside(_ outer: ColorFilter?) -> ColorFilter {
        guard var m = outer?.matrix else { return self }
        m.timesAssign(matrix); return ColorFilter(matrix: m)
    }
}

/// Compose's FilterQuality: none samples nearest; the others sample linearly with mipmaps.
public enum FilterQuality: Equatable {
    case none, low, medium, high
    public static let None = FilterQuality.none
    public static let Low = FilterQuality.low
    public static let Medium = FilterQuality.medium
    public static let High = FilterQuality.high
}
#endif

#if canImport(UIKit) || os(Android) || os(Linux)
extension BlendMode {
    /// Shader/pipeline code: 0 is srcOver (the default, so zeroed uniforms mean "normal").
    /// 1...14 are exact with fixed-function blending; 15...28 need framebuffer fetch.
    var gpuCode: Int {
        switch self {
        case .srcOver: return 0
        case .clear: return 1
        case .src: return 2
        case .dst: return 3
        case .dstOver: return 4
        case .srcIn: return 5
        case .dstIn: return 6
        case .srcOut: return 7
        case .dstOut: return 8
        case .srcAtop: return 9
        case .dstAtop: return 10
        case .xor: return 11
        case .plus: return 12
        case .modulate: return 13
        case .screen: return 14
        case .overlay: return 15
        case .darken: return 16
        case .lighten: return 17
        case .colorDodge: return 18
        case .colorBurn: return 19
        case .hardlight: return 20
        case .softlight: return 21
        case .difference: return 22
        case .exclusion: return 23
        case .multiply: return 24
        case .hue: return 25
        case .saturation: return 26
        case .color: return 27
        case .luminosity: return 28
        }
    }
}
#endif
