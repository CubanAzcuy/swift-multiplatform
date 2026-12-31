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

/// Compose's BlendMode, for draw calls, layers and ColorFilter.tint. A tint in a mode that is a per-pixel colour matrix
/// (srcIn, srcAtop, modulate, multiply, src, dst, dstIn) is one; another is blended over what was drawn.
public enum BlendMode: Equatable, CaseIterable {
    case clear, src, dst, srcOver, dstOver, srcIn, dstIn, srcOut, dstOut, srcAtop, dstAtop, xor, plus,
         modulate, screen, overlay, darken, lighten, colorDodge, colorBurn, hardlight, softlight,
         difference, exclusion, multiply, hue, saturation, color, luminosity
    public static let Clear = BlendMode.clear, Src = BlendMode.src, Dst = BlendMode.dst, SrcOver = BlendMode.srcOver,
        DstOver = BlendMode.dstOver, SrcIn = BlendMode.srcIn, DstIn = BlendMode.dstIn, SrcOut = BlendMode.srcOut,
        DstOut = BlendMode.dstOut, SrcAtop = BlendMode.srcAtop, DstAtop = BlendMode.dstAtop, Xor = BlendMode.xor,
        Plus = BlendMode.plus, Modulate = BlendMode.modulate, Screen = BlendMode.screen, Overlay = BlendMode.overlay,
        Darken = BlendMode.darken, Lighten = BlendMode.lighten, ColorDodge = BlendMode.colorDodge,
        ColorBurn = BlendMode.colorBurn, Hardlight = BlendMode.hardlight, Softlight = BlendMode.softlight,
        Difference = BlendMode.difference, Exclusion = BlendMode.exclusion, Multiply = BlendMode.multiply,
        Hue = BlendMode.hue, Saturation = BlendMode.saturation, Color = BlendMode.color, Luminosity = BlendMode.luminosity

    /// Before Android 10 only the PorterDuff modes (and srcOver) work.
    public func isSupported() -> Bool {
        #if os(Android) || os(Linux)
        if android_get_device_api_level() >= 29 { return true }
        switch self {
        case .clear, .src, .dst, .srcOver, .dstOver, .srcIn, .dstIn, .srcOut, .dstOut, .srcAtop, .dstAtop, .xor, .plus,
             .screen, .overlay, .darken, .lighten, .modulate: return true
        default: return false
        }
        #else
        return true
        #endif
    }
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

    public mutating func reset() { self = ColorMatrix() }
    public mutating func set(_ src: ColorMatrix) { values = src.values }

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

    public mutating func setToRotateRed(_ degrees: Float) { setToRotate(axis: 0, degrees: degrees) }
    public mutating func setToRotateGreen(_ degrees: Float) { setToRotate(axis: 1, degrees: degrees) }
    public mutating func setToRotateBlue(_ degrees: Float) { setToRotate(axis: 2, degrees: degrees) }

    public mutating func convertRgbToYuv() {
        values = [0.299, 0.587, 0.114, 0, 0,  -0.16874, -0.33126, 0.5, 0, 0,  0.5, -0.41869, -0.08131, 0, 0,  0, 0, 0, 1, 0]
    }
    public mutating func convertYuvToRgb() {
        values = [1, 0, 1.402, 0, 0,  1, -0.34414, -0.71414, 0, 0,  1, 1.772, 0, 0, 0,  0, 0, 0, 1, 0]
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
    package let matrix: ColorMatrix
    /// What a tint needs besides the matrix: not every blend mode is one.
    var tint: Color?, blendMode = BlendMode.srcIn
    init(matrix: ColorMatrix) { self.matrix = matrix }
    #if os(Android) || os(Linux)
    /// The colour of a plain tint (`srcIn`); nil for any other filter.
    var tintColor: Color? {
        let v = matrix.values
        for i in [0, 1, 2, 3, 5, 6, 7, 8, 10, 11, 12, 13, 15, 16, 17, 19] where v[i] != 0 { return nil }
        return Color(v[4] / 255, v[9] / 255, v[14] / 255, v[18])
    }
    #endif

    /// `ColorFilter.tint(color, blendMode)`. srcIn (default) replaces color and keeps shape alpha.
    public static func tint(_ color: Color, blendMode: BlendMode = .srcIn) -> ColorFilter {
        var f = matrixTint(color, blendMode: blendMode); f.tint = color; f.blendMode = blendMode
        return f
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

    /// The colour matrix of a `colorMatrix` filter.
    public func copyColorMatrix(_ targetColorMatrix: ColorMatrix = ColorMatrix()) -> ColorMatrix {
        var m = targetColorMatrix; m.set(matrix); return m
    }

    /// One plain colour through the filter: a tint blends it as its mode says, also where no matrix can.
    func apply(_ c: Color) -> Color {
        if let tint, let mixed = blendMode.mix(tint, c) { return mixed }
        return matrix.apply(c)
    }

    /// This filter on what is drawn inside a layer that has the filter `outer`. Two matrices are one; a tint that no matrix
    /// can say stays as the inner filter has it.
    func inside(_ outer: ColorFilter?) -> ColorFilter {
        guard let outer, tint == nil || blendMode.isMatrixTint, outer.tint == nil || outer.blendMode.isMatrixTint else { return self }
        var m = outer.matrix; m.timesAssign(matrix); return ColorFilter(matrix: m)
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
// Inside BlendMode, `Color` is the mode of that name.
private typealias RGBA = Color

extension BlendMode {
    /// A tint in this mode is a colour matrix, which the picture's own shader applies.
    var isMatrixTint: Bool {
        switch self {
        case .src, .dst, .srcIn, .dstIn, .srcAtop, .modulate: return true
        default: return false
        }
    }

    /// `src` over `dst` in this mode, for the modes that are no colour matrix; nil for the others.
    fileprivate func mix(_ src: RGBA, _ dst: RGBA) -> RGBA? {
        let sa = src.a, da = dst.a
        func porterDuff(_ fs: Float, _ fd: Float) -> RGBA {
            let a = min(1, sa * fs + da * fd)
            guard a > 0 else { return RGBA(0, 0, 0, 0) }
            func c(_ s: Float, _ d: Float) -> Float { min(1, (s * sa * fs + d * da * fd) / a) }
            return RGBA(c(src.r, dst.r), c(src.g, dst.g), c(src.b, dst.b), a)
        }
        func separable(_ b: (Float, Float) -> Float) -> RGBA {
            let a = sa + da * (1 - sa)
            guard a > 0 else { return RGBA(0, 0, 0, 0) }
            func c(_ s: Float, _ d: Float) -> Float { min(1, max(0, (s * sa * (1 - da) + d * da * (1 - sa) + sa * da * b(s, d)) / a)) }
            return RGBA(c(src.r, dst.r), c(src.g, dst.g), c(src.b, dst.b), a)
        }
        func hardLight(_ s: Float, _ d: Float) -> Float { s <= 0.5 ? 2 * s * d : 1 - 2 * (1 - s) * (1 - d) }
        switch self {
        case .clear: return porterDuff(0, 0)
        case .srcOver: return porterDuff(1, 1 - sa)
        case .dstOver: return porterDuff(1 - da, 1)
        case .srcOut: return porterDuff(1 - da, 0)
        case .dstOut: return porterDuff(0, 1 - sa)
        case .dstAtop: return porterDuff(1 - da, sa)
        case .xor: return porterDuff(1 - da, 1 - sa)
        case .plus: return porterDuff(1, 1)
        case .multiply: return separable { $0 * $1 }
        case .screen: return separable { $0 + $1 - $0 * $1 }
        case .darken: return separable { min($0, $1) }
        case .lighten: return separable { max($0, $1) }
        case .overlay: return separable { hardLight($1, $0) }
        case .hardlight: return separable(hardLight)
        case .colorDodge: return separable { s, d in d == 0 ? 0 : s >= 1 ? 1 : min(1, d / (1 - s)) }
        case .colorBurn: return separable { s, d in d >= 1 ? 1 : s <= 0 ? 0 : 1 - min(1, (1 - d) / s) }
        case .softlight: return separable { s, d in
            s <= 0.5 ? d - (1 - 2 * s) * d * (1 - d)
                : d + (2 * s - 1) * ((d <= 0.25 ? ((16 * d - 12) * d + 4) * d : d.squareRoot()) - d) }
        case .difference: return separable { abs($0 - $1) }
        case .exclusion: return separable { $0 + $1 - 2 * $0 * $1 }
        // The modes that mix hue, saturation and brightness (W3C compositing, as Skia).
        case .hue: return whole { s, d in lit(saturated(s, saturation(d)), brightness(d)) }
        case .saturation: return whole { s, d in lit(saturated(d, saturation(s)), brightness(d)) }
        case .color: return whole { s, d in lit(s, brightness(d)) }
        case .luminosity: return whole { s, d in lit(d, brightness(s)) }
        default: return nil
        }
        func brightness(_ c: SIMD3<Float>) -> Float { 0.3 * c.x + 0.59 * c.y + 0.11 * c.z }
        func saturation(_ c: SIMD3<Float>) -> Float { c.max() - c.min() }
        func lit(_ c: SIMD3<Float>, _ l: Float) -> SIMD3<Float> {
            var v = c + SIMD3(repeating: l - brightness(c))
            let now = brightness(v), low = v.min(), high = v.max()
            if low < 0 { v = SIMD3(repeating: now) + (v - SIMD3(repeating: now)) * (now / (now - low)) }
            if high > 1 { v = SIMD3(repeating: now) + (v - SIMD3(repeating: now)) * ((1 - now) / (high - now)) }
            return v
        }
        func saturated(_ c: SIMD3<Float>, _ s: Float) -> SIMD3<Float> {
            let low = c.min(), high = c.max()
            return high > low ? (c - SIMD3(repeating: low)) * (s / (high - low)) : .zero
        }
        func whole(_ b: (SIMD3<Float>, SIMD3<Float>) -> SIMD3<Float>) -> RGBA {
            let a = sa + da * (1 - sa)
            guard a > 0 else { return RGBA(0, 0, 0, 0) }
            let s = SIMD3<Float>(src.r, src.g, src.b), d = SIMD3<Float>(dst.r, dst.g, dst.b)
            var c = s * (sa * (1 - da)) + d * (da * (1 - sa))
            c += b(s, d) * (sa * da)
            c /= a
            return RGBA(min(1, max(0, c.x)), min(1, max(0, c.y)), min(1, max(0, c.z)), a)
        }
    }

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
