/*
 * Copyright 2018 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 *
 * Modified for SwiftMultiplatform: translated to Swift. Colours here are extended sRGB, so nothing returns a Color in another space.
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's `ColorSpace`. `Color.ColorSpace` is the short list `Color(..., colorSpace: .displayP3)` takes.
public class ColorSpace: Hashable, CustomStringConvertible {
    public let name: String
    public let model: ColorModel
    let id: Int
    static let MinId = -1, MaxId = 63

    init(_ name: String, _ model: ColorModel, _ id: Int) {
        precondition(!name.isEmpty, "The name of a color space cannot be null and must contain at least 1 character")
        precondition(id >= Self.MinId && id <= Self.MaxId, "The id must be between -1 and 63")
        self.name = name; self.model = model; self.id = id
    }

    public var componentCount: Int { model.componentCount }
    public var isWideGamut: Bool { fatalError("abstract") }
    public var isSrgb: Bool { false }
    public func getMinValue(_ component: Int) -> Float { fatalError("abstract") }
    public func getMaxValue(_ component: Int) -> Float { fatalError("abstract") }

    public func toXyz(_ r: Float, _ g: Float, _ b: Float) -> [Float] { toXyz([r, g, b]) }
    public func toXyz(_ v: [Float]) -> [Float] { fatalError("abstract") }
    public func fromXyz(_ x: Float, _ y: Float, _ z: Float) -> [Float] { fromXyz([x, y, z]) }
    public func fromXyz(_ v: [Float]) -> [Float] { fatalError("abstract") }

    public var description: String { "\(name) (id=\(id), model=\(model))" }
    func equals(_ other: ColorSpace) -> Bool { type(of: self) == type(of: other) && id == other.id && name == other.name && model == other.model }
    public static func == (a: ColorSpace, b: ColorSpace) -> Bool { a === b || a.equals(b) }
    public func hash(into hasher: inout Hasher) { hasher.combine(name); hasher.combine(model); hasher.combine(id) }

    public func connect(_ destination: ColorSpace = ColorSpaces.Srgb, _ intent: RenderIntent = .Perceptual) -> Connector {
        if (id | destination.id) < 0 { return createConnector(self, destination, intent) }
        let key = id | (destination.id << 6) | (intent.value << 12)
        connectorLock.lock(); defer { connectorLock.unlock() }
        if let c = connectors[key] { return c }
        let c = createConnector(self, destination, intent)
        connectors[key] = c
        return c
    }

    public func adapt(_ whitePoint: WhitePoint, _ adaptation: Adaptation = .Bradford) -> ColorSpace {
        guard let rgb = self as? Rgb, !compare(rgb.whitePoint, whitePoint) else { return self }
        let adaptationTransform = chromaticAdaptation(adaptation.transform, rgb.whitePoint.toXyz(), whitePoint.toXyz())
        return Rgb(rgb, mul3x3(adaptationTransform, rgb.transform), whitePoint)
    }
}

private let connectorLock = NSLock()
nonisolated(unsafe) private var connectors: [Int: Connector] = [:]

private func createConnector(_ source: ColorSpace, _ destination: ColorSpace, _ intent: RenderIntent) -> Connector {
    if source === destination { return Connector.identity(source) }
    if let s = source as? Rgb, let d = destination as? Rgb { return RgbConnector(s, d, intent) }
    return Connector(source, destination, intent)
}

func rcpResponse(_ x: Double, _ a: Double, _ b: Double, _ c: Double, _ d: Double, _ g: Double) -> Double {
    x >= d * c ? (pow(x, 1 / g) - b) / a : x / c
}
func response(_ x: Double, _ a: Double, _ b: Double, _ c: Double, _ d: Double, _ g: Double) -> Double {
    x >= d ? pow(a * x + b, g) : c * x
}
func rcpResponse(_ x: Double, _ a: Double, _ b: Double, _ c: Double, _ d: Double, _ e: Double, _ f: Double, _ g: Double) -> Double {
    x >= d * c ? (pow(x - e, 1 / g) - b) / a : (x - f) / c
}
func response(_ x: Double, _ a: Double, _ b: Double, _ c: Double, _ d: Double, _ e: Double, _ f: Double, _ g: Double) -> Double {
    x >= d ? pow(a * x + b, g) + e : c * x + f
}
func absRcpResponse(_ x: Double, _ a: Double, _ b: Double, _ c: Double, _ d: Double, _ g: Double) -> Double {
    x.sign == .minus
        ? -rcpResponse(abs(x), a, b, c, d, g) : rcpResponse(abs(x), a, b, c, d, g)
}
func absResponse(_ x: Double, _ a: Double, _ b: Double, _ c: Double, _ d: Double, _ g: Double) -> Double {
    x.sign == .minus ? -response(abs(x), a, b, c, d, g) : response(abs(x), a, b, c, d, g)
}

func compare(_ a: TransferParameters, _ b: TransferParameters?) -> Bool {
    guard let b else { return false }
    return abs(a.a - b.a) < 1e-3 && abs(a.b - b.b) < 1e-3 && abs(a.c - b.c) < 1e-3 && abs(a.d - b.d) < 2e-3
        && abs(a.e - b.e) < 1e-3 && abs(a.f - b.f) < 1e-3 && abs(a.gamma - b.gamma) < 1e-3
}
func compare(_ a: WhitePoint, _ b: WhitePoint) -> Bool { abs(a.x - b.x) < 1e-3 && abs(a.y - b.y) < 1e-3 }
func compare(_ a: [Float], _ b: [Float]) -> Bool { a.indices.allSatisfy { a[$0] == b[$0] || !(abs(a[$0] - b[$0]) > 1e-3) } }

// 3x3 matrices are column by column.
func inverse3x3(_ m: [Float]) -> [Float] {
    let a = m[0], b = m[3], c = m[6], d = m[1], e = m[4], f = m[7], g = m[2], h = m[5], i = m[8]
    let xA = e * i - f * h, xB = f * g - d * i, xC = d * h - e * g
    let det = a * xA + b * xB + c * xC
    return [xA / det, xB / det, xC / det,
            (c * h - b * i) / det, (a * i - c * g) / det, (b * g - a * h) / det,
            (b * f - c * e) / det, (c * d - a * f) / det, (a * e - b * d) / det]
}
func mul3x3(_ l: [Float], _ r: [Float]) -> [Float] {
    var out = [Float](repeating: 0, count: 9)
    for column in 0..<3 {
        for row in 0..<3 {
            let k = column * 3
            out[k + row] = l[row] * r[k] + l[row + 3] * r[k + 1] + l[row + 6] * r[k + 2]
        }
    }
    return out
}
func mul3x3Float3(_ l: [Float], _ v: [Float]) -> [Float] {
    var out = v
    for row in 0..<3 { out[row] = l[row] * v[0] + l[row + 3] * v[1] + l[row + 6] * v[2] }
    return out
}
func mul3x3Diag(_ l: [Float], _ r: [Float]) -> [Float] {
    [l[0] * r[0], l[1] * r[1], l[2] * r[2], l[0] * r[3], l[1] * r[4], l[2] * r[5], l[0] * r[6], l[1] * r[7], l[2] * r[8]]
}
func chromaticAdaptation(_ matrix: [Float], _ srcWhitePoint: [Float], _ dstWhitePoint: [Float]) -> [Float] {
    let src = mul3x3Float3(matrix, srcWhitePoint), dst = mul3x3Float3(matrix, dstWhitePoint)
    let lms = [dst[0] / src[0], dst[1] / src[1], dst[2] / src[2]]
    return mul3x3(inverse3x3(matrix), mul3x3Diag(lms, matrix))
}
#endif
