/*
 * Copyright 2018 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 *
 * Modified for SwiftMultiplatform: translated to Swift. Two spaces made from functions are equal only when they are the same one.
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public final class Rgb: ColorSpace {
    public let whitePoint: WhitePoint
    public let transferParameters: TransferParameters?
    let primaries: [Float]
    let transform: [Float]
    let inverseTransform: [Float]
    let oetfOrig: (Double) -> Double
    let eotfOrig: (Double) -> Double
    private let min: Float, max: Float
    private var wideGamut = false, srgb = false

    public var oetf: (Double) -> Double {
        let f = oetfOrig, lo = Double(min), hi = Double(max)
        return { x in Swift.min(Swift.max(f(x), lo), hi) }
    }
    public var eotf: (Double) -> Double {
        let f = eotfOrig, lo = Double(min), hi = Double(max)
        return { x in f(Swift.min(Swift.max(x, lo), hi)) }
    }

    init(_ name: String, _ primaries: [Float], _ whitePoint: WhitePoint, _ transform: [Float]?, _ oetf: @escaping (Double) -> Double,
         _ eotf: @escaping (Double) -> Double, _ min: Float, _ max: Float, _ transferParameters: TransferParameters?, _ id: Int) {
        precondition(primaries.count == 6 || primaries.count == 9,
                     "The color space's primaries must be defined as an array of 6 floats in xyY or 9 floats in XYZ")
        precondition(min < max, "Invalid range: min must be strictly < max")
        precondition(transform == nil || transform?.count == 9, "Transform must have 9 entries!")
        self.whitePoint = whitePoint; self.transferParameters = transferParameters
        oetfOrig = oetf; eotfOrig = eotf; self.min = min; self.max = max
        self.primaries = Rgb.xyPrimaries(primaries)
        self.transform = transform ?? Rgb.computeXYZMatrix(self.primaries, whitePoint)
        inverseTransform = inverse3x3(self.transform)
        super.init(name, .Rgb, id)
        wideGamut = Rgb.isWideGamut(self.primaries, min, max)
        srgb = Rgb.isSrgb(self.primaries, whitePoint, oetf, eotf, min, max, id)
    }

    private convenience init(_ name: String, _ primaries: [Float], _ whitePoint: WhitePoint, _ function: TransferParameters, _ id: Int,
                             _ transform: [Float]?) {
        self.init(name, primaries, whitePoint, transform, Rgb.generateOetf(function), Rgb.generateEotf(function), 0, 1, function, id)
    }
    convenience init(_ name: String, _ primaries: [Float], _ whitePoint: WhitePoint, _ function: TransferParameters, id: Int) {
        self.init(name, primaries, whitePoint, function, id, nil)
    }
    convenience init(_ name: String, _ primaries: [Float], _ whitePoint: WhitePoint, _ gamma: Double, _ min: Float, _ max: Float, id: Int) {
        let oetf: (Double) -> Double = gamma == 1 ? { $0 } : { pow($0 < 0 ? 0 : $0, 1 / gamma) }
        let eotf: (Double) -> Double = gamma == 1 ? { $0 } : { pow($0 < 0 ? 0 : $0, gamma) }
        self.init(name, primaries, whitePoint, nil, oetf, eotf, min, max, TransferParameters(gamma, 1, 0, 0, 0), id)
    }
    convenience init(_ colorSpace: Rgb, _ transform: [Float], _ whitePoint: WhitePoint) {
        self.init(colorSpace.name, colorSpace.primaries, whitePoint, transform, colorSpace.oetfOrig, colorSpace.eotfOrig,
                  colorSpace.min, colorSpace.max, colorSpace.transferParameters, ColorSpace.MinId)
    }

    public convenience init(_ name: String, toXYZ: [Float], oetf: @escaping (Double) -> Double, eotf: @escaping (Double) -> Double) {
        self.init(name, Rgb.computePrimaries(toXYZ), Rgb.computeWhitePoint(toXYZ), nil, oetf, eotf, 0, 1, nil, ColorSpace.MinId)
    }
    public convenience init(_ name: String, primaries: [Float], whitePoint: WhitePoint, oetf: @escaping (Double) -> Double,
                            eotf: @escaping (Double) -> Double, min: Float, max: Float) {
        self.init(name, primaries, whitePoint, nil, oetf, eotf, min, max, nil, ColorSpace.MinId)
    }
    public convenience init(_ name: String, toXYZ: [Float], function: TransferParameters) {
        self.init(name, Rgb.computePrimaries(toXYZ), Rgb.computeWhitePoint(toXYZ), function, ColorSpace.MinId, nil)
    }
    public convenience init(_ name: String, primaries: [Float], whitePoint: WhitePoint, function: TransferParameters) {
        self.init(name, primaries, whitePoint, function, ColorSpace.MinId, nil)
    }
    public convenience init(_ name: String, toXYZ: [Float], gamma: Double) {
        self.init(name, Rgb.computePrimaries(toXYZ), Rgb.computeWhitePoint(toXYZ), gamma, 0, 1, id: ColorSpace.MinId)
    }
    public convenience init(_ name: String, primaries: [Float], whitePoint: WhitePoint, gamma: Double) {
        self.init(name, primaries, whitePoint, gamma, 0, 1, id: ColorSpace.MinId)
    }

    public override var isWideGamut: Bool { wideGamut }
    public override var isSrgb: Bool { srgb }
    public func getPrimaries() -> [Float] { primaries }
    public func getTransform() -> [Float] { transform }
    public func getInverseTransform() -> [Float] { inverseTransform }
    public override func getMinValue(_ component: Int) -> Float { min }
    public override func getMaxValue(_ component: Int) -> Float { max }

    public func toLinear(_ r: Float, _ g: Float, _ b: Float) -> [Float] { toLinear([r, g, b]) }
    public func toLinear(_ v: [Float]) -> [Float] {
        if v.count < 3 { return v }
        let lo = Double(min), hi = Double(max)      // clamped here: `eotf` makes a closure at each call
        var out = v
        for i in 0..<3 { out[i] = Float(eotfOrig(Swift.min(Swift.max(Double(v[i]), lo), hi))) }
        return out
    }
    public func fromLinear(_ r: Float, _ g: Float, _ b: Float) -> [Float] { fromLinear([r, g, b]) }
    public func fromLinear(_ v: [Float]) -> [Float] {
        if v.count < 3 { return v }
        let lo = Double(min), hi = Double(max)      // clamped here: `oetf` makes a closure at each call
        var out = v
        for i in 0..<3 { out[i] = Float(Swift.min(Swift.max(oetfOrig(Double(v[i])), lo), hi)) }
        return out
    }
    public override func toXyz(_ v: [Float]) -> [Float] { v.count < 3 ? v : mul3x3Float3(transform, toLinear(v)) }
    public override func fromXyz(_ v: [Float]) -> [Float] { v.count < 3 ? v : fromLinear(mul3x3Float3(inverseTransform, v)) }

    override func equals(_ other: ColorSpace) -> Bool {
        guard super.equals(other), let rgb = other as? Rgb, rgb.min == min, rgb.max == max, whitePoint == rgb.whitePoint,
              primaries == rgb.primaries, let transferParameters else { return false }
        return transferParameters == rgb.transferParameters
    }

    private static func isSrgb(_ primaries: [Float], _ whitePoint: WhitePoint, _ oetf: (Double) -> Double, _ eotf: (Double) -> Double,
                               _ min: Float, _ max: Float, _ id: Int) -> Bool {
        if id == 0 { return true }
        if !compare(primaries, ColorSpaces.SrgbPrimaries) || !compare(whitePoint, Illuminant.D65) || min != 0 || max != 1 { return false }
        let srgb = ColorSpaces.Srgb
        var x = 0.0
        while x <= 1 {
            if !(abs(oetf(x) - srgb.oetfOrig(x)) <= 1e-3) || !(abs(eotf(x) - srgb.eotfOrig(x)) <= 1e-3) { return false }
            x += 1 / 255.0
        }
        return true
    }
    private static func isWideGamut(_ primaries: [Float], _ min: Float, _ max: Float) -> Bool {
        (area(primaries) / area(ColorSpaces.Ntsc1953Primaries) > 0.9 && contains(primaries, ColorSpaces.SrgbPrimaries)) || (min < 0 && max > 1)
    }
    private static func area(_ p: [Float]) -> Float {
        let rx = p[0], ry = p[1], gx = p[2], gy = p[3], bx = p[4], by = p[5]
        var det = rx * gy + ry * bx + gx * by
        det -= gy * bx + ry * gx + rx * by
        return abs(0.5 * det)
    }
    private static func contains(_ p1: [Float], _ p2: [Float]) -> Bool {
        let p0 = (0..<6).map { p1[$0] - p2[$0] }
        func cross(_ ax: Float, _ ay: Float, _ bx: Float, _ by: Float) -> Float { ax * by - ay * bx }
        if cross(p0[0], p0[1], p2[0] - p2[4], p2[1] - p2[5]) < 0 || cross(p2[0] - p2[2], p2[1] - p2[3], p0[0], p0[1]) < 0 { return false }
        if cross(p0[2], p0[3], p2[2] - p2[0], p2[3] - p2[1]) < 0 || cross(p2[2] - p2[4], p2[3] - p2[5], p0[2], p0[3]) < 0 { return false }
        return !(cross(p0[4], p0[5], p2[4] - p2[2], p2[5] - p2[3]) < 0 || cross(p2[4] - p2[0], p2[5] - p2[1], p0[4], p0[5]) < 0)
    }

    static func computePrimaries(_ toXYZ: [Float]) -> [Float] {
        let columns: [[Float]] = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]
        return columns.flatMap { unit -> [Float] in
            let v = mul3x3Float3(toXYZ, unit), sum = v[0] + v[1] + v[2]
            return [v[0] / sum, v[1] / sum]
        }
    }
    private static func computeWhitePoint(_ toXYZ: [Float]) -> WhitePoint {
        let w = mul3x3Float3(toXYZ, [1, 1, 1]), sum = w[0] + w[1] + w[2]
        return WhitePoint(w[0] / sum, w[1] / sum)
    }
    private static func xyPrimaries(_ p: [Float]) -> [Float] {
        if p.count != 9 { return Array(p.prefix(6)) }
        var out: [Float] = []
        for k in [0, 3, 6] {
            let sum = p[k] + p[k + 1] + p[k + 2]
            out.append(p[k] / sum); out.append(p[k + 1] / sum)
        }
        return out
    }
    private static func computeXYZMatrix(_ primaries: [Float], _ whitePoint: WhitePoint) -> [Float] {
        let rx = primaries[0], ry = primaries[1], gx = primaries[2], gy = primaries[3], bx = primaries[4], by = primaries[5]
        let wx = whitePoint.x, wy = whitePoint.y
        let oneRxRy = (1 - rx) / ry, oneGxGy = (1 - gx) / gy, oneBxBy = (1 - bx) / by, oneWxWy = (1 - wx) / wy
        let rxRy = rx / ry, gxGy = gx / gy, bxBy = bx / by, wxWy = wx / wy
        let byNumerator = (oneWxWy - oneRxRy) * (gxGy - rxRy) - (wxWy - rxRy) * (oneGxGy - oneRxRy)
        let byDenominator = (oneBxBy - oneRxRy) * (gxGy - rxRy) - (bxBy - rxRy) * (oneGxGy - oneRxRy)
        let bY = byNumerator / byDenominator
        let gY = (wxWy - rxRy - bY * (bxBy - rxRy)) / (gxGy - rxRy)
        let rY = 1 - gY - bY
        let rYRy = rY / ry, gYGy = gY / gy, bYBy = bY / by
        return [rYRy * rx, rY, rYRy * (1 - rx - ry),
                gYGy * gx, gY, gYGy * (1 - gx - gy),
                bYBy * bx, bY, bYBy * (1 - bx - by)]
    }
    private static func generateOetf(_ f: TransferParameters) -> (Double) -> Double {
        if f.isHLGish { return { ColorSpaces.transferHlgOetf(f, $0) } }
        if f.isPQish { return { ColorSpaces.transferSt2048Oetf(f, $0) } }
        if f.e == 0 && f.f == 0 { return { rcpResponse($0, f.a, f.b, f.c, f.d, f.gamma) } }
        return { rcpResponse($0, f.a, f.b, f.c, f.d, f.e, f.f, f.gamma) }
    }
    private static func generateEotf(_ f: TransferParameters) -> (Double) -> Double {
        if f.isHLGish { return { ColorSpaces.transferHlgEotf(f, $0) } }
        if f.isPQish { return { ColorSpaces.transferSt2048Eotf(f, $0) } }
        if f.e == 0 && f.f == 0 { return { response($0, f.a, f.b, f.c, f.d, f.gamma) } }
        return { response($0, f.a, f.b, f.c, f.d, f.e, f.f, f.gamma) }
    }
}
#endif
