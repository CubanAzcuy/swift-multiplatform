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

/// Compose's Color. `r`, `g`, `b` are extended sRGB whatever colour space the colour is in, which is what drawing reads; `a` is
/// straight (non-premultiplied) alpha. `red`, `green` and `blue` are in `colorSpace`, as in Compose.
/// Four Floats and one byte: 17 bytes (20 in an array), compared part by part.
public struct Color: Equatable, Hashable {
    public var r, g, b, a: Float
    /// `ColorSpace.id`; 0, sRGB, unless the colour was made in another space.
    private(set) var space: UInt8 = 0
    /// Two unspecified colours are the same, though their parts are not numbers.
    public static func == (x: Color, y: Color) -> Bool {
        if x.r.isNaN || y.r.isNaN { return x.r.isNaN && y.r.isNaN }
        return x.r == y.r && x.g == y.g && x.b == y.b && x.a == y.a && x.space == y.space
    }
    public func hash(into h: inout Hasher) {
        if r.isNaN { return h.combine(-1) }
        h.combine(r); h.combine(g); h.combine(b); h.combine(a); h.combine(space)
    }

    public init(_ r: Float, _ g: Float, _ b: Float, _ a: Float = 1) { self.r = r; self.g = g; self.b = b; self.a = a }

    /// `Color(0xFF6650A4)`: ARGB as in Compose. The top byte is the alpha, so `Color(0x6650A4)` is see-through.
    public init(_ argb: UInt32) {
        self.init(Float((argb >> 16) & 0xFF) / 255, Float((argb >> 8) & 0xFF) / 255, Float(argb & 0xFF) / 255, Float(argb >> 24) / 255)
    }

    /// `Color(red: 255, green: 128, blue: 0)` in 0...255.
    public init(red: Int, green: Int, blue: Int, alpha: Int = 255) {
        self.init(Float(red) / 255, Float(green) / 255, Float(blue) / 255, Float(alpha) / 255)
    }

    public static let white = Color(1, 1, 1)
    public static let black = Color(0, 0, 0)
    public static let clear = Color(0, 0, 0, 0)
    public static let transparent = clear
    public static let red = Color(1, 0.23, 0.19)
    public static let blue = Color(0.04, 0.52, 1)
    public static let green = Color(0.2, 0.78, 0.35)
    public static let yellow = Color(1, 0.8, 0)
    public static let gray = Color(0.56, 0.56, 0.58)
    public static let surface = Color(0.11, 0.11, 0.12)
    public static let surfaceHigh = Color(0.17, 0.17, 0.18)
    /// Compose's `Color.Unspecified` (use the default).
    public static let unspecified = Color(.nan, .nan, .nan, .nan)
    public var isSpecified: Bool { !r.isNaN }

    public var alpha: Float { a }
    public var red: Float { space == 0 ? r : components.0 }
    public var green: Float { space == 0 ? g : components.1 }
    public var blue: Float { space == 0 ? b : components.2 }

    public var colorSpace: SwiftMultiplatform.ColorSpace { ColorSpaces.all[Int(space)] }
    /// The parts in the colour's own space, when it is not sRGB.
    private var components: (Float, Float, Float) {
        let v = ColorSpaces.ExtendedSrgb.connect(colorSpace).transform(r, g, b)
        return (v[0], v[1], v[2])
    }

    /// Compose's `convert`: the same colour in `colorSpace`, clipped to what that space holds.
    public func convert(_ colorSpace: SwiftMultiplatform.ColorSpace) -> Color {
        if colorSpace.id == Int(space) { return self }
        let v = self.colorSpace.connect(colorSpace).transform(red, green, blue)
        return Color(red: v[0], green: v[1], blue: v[2], alpha: a, colorSpace: colorSpace)
    }

    public func copy(alpha: Float? = nil, red: Float? = nil, green: Float? = nil, blue: Float? = nil) -> Color {
        if space != 0 {
            if red == nil, green == nil, blue == nil {
                var same = self
                same.a = alpha ?? a
                return same
            }
            let own = components
            return Color(red: red ?? own.0, green: green ?? own.1, blue: blue ?? own.2, alpha: alpha ?? a, colorSpace: colorSpace)
        }
        return Color(red ?? r, green ?? g, blue ?? b, alpha ?? a).stored
    }

    /// Relative luminance (WCAG / Compose's `luminance()`), 0 = black, 1 = white.
    public func luminance() -> Float {
        let y: Float
        if space != 0, let rgb = colorSpace as? Rgb {      // by the curve of the colour's own space
            let f = rgb.eotf
            y = Float(0.2126 * f(Double(red)) + 0.7152 * f(Double(green)) + 0.0722 * f(Double(blue)))
        } else {
            y = 0.2126 * Self.toLinear(r) + 0.7152 * Self.toLinear(g) + 0.0722 * Self.toLinear(b)
        }
        return min(max(y, 0), 1)
    }

    /// Source-over composite of this color on `background` (Compose's compositeOver), in the background's colour space.
    public func compositeOver(_ background: Color) -> Color {
        let outA = a + background.a * (1 - a)
        let fg = space == background.space ? self : convert(background.colorSpace)
        let under = (background.red, background.green, background.blue)
        func ch(_ f: Float, _ bg: Float) -> Float { outA > 0 ? (f * a + bg * background.a * (1 - a)) / outA : 0 }
        let out = (ch(fg.red, under.0), ch(fg.green, under.1), ch(fg.blue, under.2))
        if background.space != 0 { return Color(red: out.0, green: out.1, blue: out.2, alpha: outA, colorSpace: background.colorSpace) }
        return outA > 0 ? Color(out.0, out.1, out.2, outA).stored : .clear
    }
    /// Compose keeps 8 bits of each part, which shows when a see-through colour is put on another.
    private var stored: Color {
        #if os(Android) || os(Linux)
        func byte(_ v: Float) -> Float { (min(max(v, 0), 1) * 255).rounded() / 255 }
        return Color(byte(r), byte(g), byte(b), byte(a))
        #else
        return self
        #endif
    }

    /// 0xAARRGGBB.
    public func toArgb() -> UInt32 {
        func byte(_ v: Float) -> UInt32 { v.isNaN ? 0 : UInt32((min(max(v, 0), 1) * 255).rounded()) }
        return byte(a) << 24 | byte(r) << 16 | byte(g) << 8 | byte(b)
    }

#if canImport(UIKit)
    /// Extended sRGB (components may be outside 0…1 for wide-gamut colours).
    public var uiColor: UIColor { UIColor(red: CGFloat(r), green: CGFloat(g), blue: CGFloat(b), alpha: CGFloat(a)) }

#endif
    // MARK: Colour spaces

    /// Compose's `ColorSpaces`. Colours are stored as extended sRGB (gamma-encoded, may exceed 0…1);
    /// the renderer draws into an extended-range drawable, so Display P3 colours keep their saturation.
    public enum ColorSpace: Equatable { case srgb, displayP3, extendedSrgb, linearSrgb }

    /// `Color(red, green, blue, alpha, colorSpace = ColorSpaces.DisplayP3)`.
    public init(red: Float, green: Float, blue: Float, alpha: Float = 1, colorSpace: ColorSpace) {
        switch colorSpace {
        case .srgb: self.init(red, green, blue, alpha)
        case .extendedSrgb:
            self.init(red, green, blue, alpha)
            space = 2
        case .linearSrgb:
            self.init(Self.fromLinearExt(red), Self.fromLinearExt(green), Self.fromLinearExt(blue), alpha)
            space = 1
        case .displayP3:
            // P3 → linear → XYZ(D65) → linear sRGB → sign-preserving sRGB transfer.
            let lr = Self.toLinearExt(red), lg = Self.toLinearExt(green), lb = Self.toLinearExt(blue)
            let sr = 1.2249401 * lr - 0.2249404 * lg + 0.0000000 * lb
            let sg = -0.0420569 * lr + 1.0420571 * lg + 0.0000000 * lb
            let sb = -0.0196376 * lr - 0.0786361 * lg + 1.0982735 * lb
            self.init(Self.fromLinearExt(sr), Self.fromLinearExt(sg), Self.fromLinearExt(sb), alpha)
            space = 7
        }
    }

#if canImport(UIKit)
    /// Converts any UIColor (P3, grayscale, extended, dynamic at current traits) to extended sRGB.
    public init(_ ui: UIColor) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        if let cs = CGColorSpace(name: CGColorSpace.extendedSRGB),
           let c = ui.cgColor.converted(to: cs, intent: .defaultIntent, options: nil),
           let comps = c.components, comps.count >= 4 {
            r = comps[0]; g = comps[1]; b = comps[2]; a = comps[3]
        } else {
            ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        }
        self.init(Float(r), Float(g), Float(b), Float(a))
    }
#endif

    /// True when the colour lies outside the sRGB gamut (only visible with a wide-colour drawable).
    public var isWideGamut: Bool { [r, g, b].contains { $0 < -1e-4 || $0 > 1 + 1e-4 } }

    static func toLinearExt(_ c: Float) -> Float { c < 0 ? -toLinear(-c) : toLinear(c) }
    static func fromLinearExt(_ c: Float) -> Float { c < 0 ? -fromLinear(-c) : fromLinear(c) }

    // MARK: Oklab (used for interpolation, like Compose)

    static func toLinear(_ c: Float) -> Float { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
    static func fromLinear(_ c: Float) -> Float { c <= 0.0031308 ? c * 12.92 : 1.055 * pow(c, 1 / 2.4) - 0.055 }

    func toOklab() -> (Float, Float, Float) {
        let lr = Self.toLinearExt(r), lg = Self.toLinearExt(g), lb = Self.toLinearExt(b)
        let l = cbrt(0.4122214708 * lr + 0.5363325363 * lg + 0.0514459929 * lb)
        let m = cbrt(0.2119034982 * lr + 0.6806995451 * lg + 0.1073969566 * lb)
        let s = cbrt(0.0883024619 * lr + 0.2817188376 * lg + 0.6299787005 * lb)
        return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
                1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
                0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)
    }

    /// These parts, read as being in `colorSpace`.
    func tagged(_ colorSpace: SwiftMultiplatform.ColorSpace) -> Color { var c = self; c.space = UInt8(colorSpace.id); return c }

    static func fromOklab(l L: Float, a A: Float, b B: Float, alpha: Float, clamped: Bool = true) -> Color {
        let l = pow(L + 0.3963377774 * A + 0.2158037573 * B, 3)
        let m = pow(L - 0.1055613458 * A - 0.0638541728 * B, 3)
        let s = pow(L - 0.0894841775 * A - 1.2914855480 * B, 3)
        func c(_ v: Float) -> Float { clamped ? min(max(fromLinear(v), 0), 1) : fromLinearExt(v) }
        return Color(c(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
                     c(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
                     c(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s),
                     alpha)
    }
}

/// Interpolates in Oklab (Compose's `lerp(Color, Color, fraction)`).
public func lerp(_ start: Color, _ stop: Color, _ fraction: Float) -> Color {
    // Unspecified is transparent black in Compose.
    let start = start.isSpecified ? start : .clear, stop = stop.isSpecified ? stop : .clear
    let a = start.toOklab(), b = stop.toOklab()
    let f = min(max(fraction, 0), 1)
    let alpha = start.a + (stop.a - start.a) * f
    // The result is in `stop`'s colour space, and clipped to that space rather than to sRGB.
    if stop.space != 0 {
        return Color.fromOklab(l: a.0 + (b.0 - a.0) * f, a: a.1 + (b.1 - a.1) * f, b: a.2 + (b.2 - a.2) * f, alpha: alpha, clamped: false)
            .tagged(ColorSpaces.ExtendedSrgb).convert(stop.colorSpace)
    }
    return Color.fromOklab(l: a.0 + (b.0 - a.0) * f, a: a.1 + (b.1 - a.1) * f, b: a.2 + (b.2 - a.2) * f, alpha: alpha)
}

public extension Color {
    // Compose's named colours. The lowercase `red`, `blue`, `green`, `yellow` and `gray` above are ours: iOS's system colours.
    static let Black = Color(0xFF000000), DarkGray = Color(0xFF444444), Gray = Color(0xFF888888), LightGray = Color(0xFFCCCCCC)
    static let White = Color(0xFFFFFFFF), Red = Color(0xFFFF0000), Green = Color(0xFF00FF00), Blue = Color(0xFF0000FF)
    static let Yellow = Color(0xFFFFFF00), Cyan = Color(0xFF00FFFF), Magenta = Color(0xFFFF00FF)
    static let Transparent = Color(0x00000000), Unspecified = unspecified

    /// Android's `ColorLong` of an sRGB colour.
    func toColorLong() -> Int64 { Int64(bitPattern: UInt64(toArgb()) << 32) }
    static func fromColorLong(_ colorLong: Int64) -> Color {
        Color(UInt32(truncatingIfNeeded: UInt64(bitPattern: colorLong) >> 32))
    }
    func takeOrElse(_ block: () -> Color) -> Color { r.isNaN ? block() : self }

    /// `hue` in degrees, the others 0...1.
    static func hsv(_ hue: Float, _ saturation: Float, _ value: Float, alpha: Float = 1) -> Color {
        precondition((0...360).contains(hue) && (0...1).contains(saturation) && (0...1).contains(value), "HSV must be in range")
        func component(_ n: Int) -> Float {
            let k = (Float(n) + hue / 60).truncatingRemainder(dividingBy: 6)
            return value - value * saturation * max(0, min(k, 4 - k, 1))
        }
        return Color(component(5), component(3), component(1), alpha)
    }
    static func hsl(_ hue: Float, _ saturation: Float, _ lightness: Float, alpha: Float = 1) -> Color {
        precondition((0...360).contains(hue) && (0...1).contains(saturation) && (0...1).contains(lightness), "HSL must be in range")
        func component(_ n: Int) -> Float {
            let k = (Float(n) + hue / 30).truncatingRemainder(dividingBy: 12)
            return lightness - saturation * min(lightness, 1 - lightness) * max(-1, min(k - 3, 9 - k, 1))
        }
        return Color(component(0), component(8), component(4), alpha)
    }
}
#endif

#if canImport(UIKit) || os(Android) || os(Linux)
extension Optional where Wrapped == Color {
    /// Compose's `takeOrElse`: an unspecified colour is none.
    package var specified: Color? { flatMap { $0.isSpecified ? $0 : nil } }
}
#endif
