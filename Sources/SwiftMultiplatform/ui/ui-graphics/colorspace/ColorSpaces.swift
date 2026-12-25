/*
 * Copyright 2018 The Android Open Source Project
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

public enum ColorSpaces {
    static let SrgbPrimaries: [Float] = [0.640, 0.330, 0.300, 0.600, 0.150, 0.060]
    static let Ntsc1953Primaries: [Float] = [0.67, 0.33, 0.21, 0.71, 0.14, 0.08]
    static let Bt2020Primaries: [Float] = [0.708, 0.292, 0.170, 0.797, 0.131, 0.046]
    static let SrgbTransferParameters = TransferParameters(2.4, 1 / 1.055, 0.055 / 1.055, 1 / 12.92, 0.04045)
    private static let NoneTransferParameters = TransferParameters(2.2, 1 / 1.055, 0.055 / 1.055, 1 / 12.92, 0.04045)
    static let Bt2020HlgTransferParameters = TransferParameters(TypeHLGish, 2.0, 2.0, 1 / 0.17883277, 0.28466892, 0.55991073, -0.685490157)
    static let Bt2020PqTransferParameters = TransferParameters(TypePQish, -1.555223, 1.860454, 32 / 2523.0, 2413 / 128.0, -2392 / 128.0, 8192 / 1305.0)

    public static let Srgb = Rgb("sRGB IEC61966-2.1", SrgbPrimaries, Illuminant.D65, SrgbTransferParameters, id: 0)
    public static let LinearSrgb = Rgb("sRGB IEC61966-2.1 (Linear)", SrgbPrimaries, Illuminant.D65, 1.0, 0, 1, id: 1)
    public static let ExtendedSrgb = Rgb("scRGB-nl IEC 61966-2-2:2003", SrgbPrimaries, Illuminant.D65, nil,
                                        { absRcpResponse($0, 1 / 1.055, 0.055 / 1.055, 1 / 12.92, 0.04045, 2.4) },
                                        { absResponse($0, 1 / 1.055, 0.055 / 1.055, 1 / 12.92, 0.04045, 2.4) },
                                        -0.799, 2.399, SrgbTransferParameters, 2)
    public static let LinearExtendedSrgb = Rgb("scRGB IEC 61966-2-2:2003", SrgbPrimaries, Illuminant.D65, 1.0, -0.5, 7.499, id: 3)
    public static let Bt709 = Rgb("Rec. ITU-R BT.709-5", [0.640, 0.330, 0.300, 0.600, 0.150, 0.060], Illuminant.D65, TransferParameters(1 / 0.45, 1 / 1.099, 0.099 / 1.099, 1 / 4.5, 0.081), id: 4)
    public static let Bt2020 = Rgb("Rec. ITU-R BT.2020-1", Bt2020Primaries, Illuminant.D65, TransferParameters(1 / 0.45, 1 / 1.0993, 0.0993 / 1.0993, 1 / 4.5, 0.08145), id: 5)
    public static let DciP3 = Rgb("SMPTE RP 431-2-2007 DCI (P3)", [0.680, 0.320, 0.265, 0.690, 0.150, 0.060], WhitePoint(0.314, 0.351), 2.6, 0, 1, id: 6)
    public static let DisplayP3 = Rgb("Display P3", [0.680, 0.320, 0.265, 0.690, 0.150, 0.060], Illuminant.D65, SrgbTransferParameters, id: 7)
    public static let Ntsc1953 = Rgb("NTSC (1953)", Ntsc1953Primaries, Illuminant.C, TransferParameters(1 / 0.45, 1 / 1.099, 0.099 / 1.099, 1 / 4.5, 0.081), id: 8)
    public static let SmpteC = Rgb("SMPTE-C RGB", [0.630, 0.340, 0.310, 0.595, 0.155, 0.070], Illuminant.D65, TransferParameters(1 / 0.45, 1 / 1.099, 0.099 / 1.099, 1 / 4.5, 0.081), id: 9)
    public static let AdobeRgb = Rgb("Adobe RGB (1998)", [0.64, 0.33, 0.21, 0.71, 0.15, 0.06], Illuminant.D65, 2.2, 0, 1, id: 10)
    public static let ProPhotoRgb = Rgb("ROMM RGB ISO 22028-2:2013", [0.7347, 0.2653, 0.1596, 0.8404, 0.0366, 0.0001], Illuminant.D50, TransferParameters(1.8, 1.0, 0.0, 1 / 16.0, 0.031248), id: 11)
    public static let Aces = Rgb("SMPTE ST 2065-1:2012 ACES", [0.73470, 0.26530, 0.0, 1.0, 0.00010, -0.0770], Illuminant.D60, 1.0, -65504, 65504, id: 12)
    public static let Acescg = Rgb("Academy S-2014-004 ACEScg", [0.713, 0.293, 0.165, 0.830, 0.128, 0.044], Illuminant.D60, 1.0, -65504, 65504, id: 13)
    public static let CieXyz: ColorSpace = Xyz("Generic XYZ", 14)
    public static let CieLab: ColorSpace = Lab("Generic L*a*b*", 15)
    static let Unspecified = Rgb("None", SrgbPrimaries, Illuminant.D65, NoneTransferParameters, id: 16)
    public static let Bt2020Hlg = Rgb("Hybrid Log Gamma encoding", Bt2020Primaries, Illuminant.D65, nil,
                                     { transferHlgOetf(Bt2020HlgTransferParameters, $0) },
                                     { transferHlgEotf(Bt2020HlgTransferParameters, $0) }, 0, 1, Bt2020HlgTransferParameters, 17)
    public static let Bt2020Pq = Rgb("Perceptual Quantizer encoding", Bt2020Primaries, Illuminant.D65, nil,
                                    { transferSt2048Oetf(Bt2020PqTransferParameters, $0) },
                                    { transferSt2048Eotf(Bt2020PqTransferParameters, $0) }, 0, 1, Bt2020PqTransferParameters, 18)
    public static let Oklab: ColorSpace = SwiftMultiplatform.Oklab("Oklab", 19)

    public static func match(_ toXYZD50: [Float], _ function: TransferParameters) -> ColorSpace? {
        for case let colorSpace as Rgb in all {
            let rgb = colorSpace.adapt(Illuminant.D50) as! Rgb
            if compare(toXYZD50, rgb.transform), let p = rgb.transferParameters, compare(function, p) { return colorSpace }
        }
        return nil
    }

    /// Each at the index of its id.
    static let all: [ColorSpace] = [Srgb, LinearSrgb, ExtendedSrgb, LinearExtendedSrgb, Bt709, Bt2020, DciP3, DisplayP3, Ntsc1953, SmpteC,
                                    AdobeRgb, ProPhotoRgb, Aces, Acescg, CieXyz, CieLab, Unspecified, Bt2020Hlg, Bt2020Pq, Oklab]

    static func transferHlgOetf(_ p: TransferParameters, _ x: Double) -> Double {
        let sign = x < 0 ? -1.0 : 1.0
        let R = 1 / p.a, G = 1 / p.b, a = 1 / p.c, b = p.d, c = p.e, K = p.f + 1
        let absX = x * sign / K
        return sign * (absX <= 1 ? R * pow(absX, G) : a * log(absX - b) + c)
    }
    static func transferHlgEotf(_ p: TransferParameters, _ x: Double) -> Double {
        let sign = x < 0 ? -1.0 : 1.0, absX = x * sign
        let R = p.a, G = p.b, a = p.c, b = p.d, c = p.e, K = p.f + 1
        return K * sign * (absX * R <= 1 ? pow(absX * R, G) : exp((absX - c) * a) + b)
    }
    static func transferSt2048Oetf(_ p: TransferParameters, _ x: Double) -> Double {
        let sign = x < 0 ? -1.0 : 1.0, absX = x * sign
        let a = -p.a, b = p.d, c = 1 / p.f, d = p.b, e = -p.e, f = 1 / p.c
        let tmp = max(a + b * pow(absX, c), 0)
        return sign * pow(tmp / (d + e * pow(absX, c)), f)
    }
    static func transferSt2048Eotf(_ pq: TransferParameters, _ x: Double) -> Double {
        let sign = x < 0 ? -1.0 : 1.0, absX = x * sign
        let tmp = max(pq.a + pq.b * pow(absX, pq.c), 0)
        return sign * pow(tmp / (pq.d + pq.e * pow(absX, pq.c)), pq.f)
    }
}

public extension Color {
    /// `Color(red, green, blue, alpha, colorSpace)` for any space of three parts: each part is held to the space's range. Drawn as
    /// extended sRGB.
    init(red: Float, green: Float, blue: Float, alpha: Float = 1, colorSpace: SwiftMultiplatform.ColorSpace) {
        precondition(colorSpace.componentCount == 3, "Color only works with ColorSpaces with 3 components")
        precondition(colorSpace.id >= 0, "Unknown color space, please use a color space in ColorSpaces")
        func held(_ v: Float, _ i: Int) -> Float { min(max(v, colorSpace.getMinValue(i)), colorSpace.getMaxValue(i)) }
        let r = held(red, 0), g = held(green, 1), b = held(blue, 2)
        if colorSpace.id == 0 || colorSpace.id == 2 {
            self.init(r, g, b, max(0, min(1, alpha)))
        } else {
            let v = colorSpace.connect(ColorSpaces.ExtendedSrgb).transform(r, g, b)
            self.init(v[0], v[1], v[2], max(0, min(1, alpha)))
        }
        self = tagged(colorSpace)
    }
}
#endif
