/*
 * Copyright 2018 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 *
 * Modified for SwiftMultiplatform: translated to Swift; transformToColor is left out, colours here carry no space.
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Converts components of one colour space into another.
public class Connector {
    public let source: ColorSpace
    public let destination: ColorSpace
    public let renderIntent: RenderIntent
    private let transformSource: ColorSpace
    private let transformDestination: ColorSpace
    private let matrix: [Float]?

    init(_ source: ColorSpace, _ destination: ColorSpace, _ transformSource: ColorSpace, _ transformDestination: ColorSpace,
         _ renderIntent: RenderIntent, _ matrix: [Float]?) {
        self.source = source; self.destination = destination
        self.transformSource = transformSource; self.transformDestination = transformDestination
        self.renderIntent = renderIntent; self.matrix = matrix
    }
    convenience init(_ source: ColorSpace, _ destination: ColorSpace, _ intent: RenderIntent) {
        self.init(source, destination, source.model == .Rgb ? source.adapt(Illuminant.D50) : source,
                  destination.model == .Rgb ? destination.adapt(Illuminant.D50) : destination,
                  intent, Connector.computeTransform(source, destination, intent))
    }

    public func transform(_ r: Float, _ g: Float, _ b: Float) -> [Float] { transform([r, g, b]) }
    public func transform(_ v: [Float]) -> [Float] {
        var xyz = transformSource.toXyz(v)
        if let matrix { for i in 0..<3 { xyz[i] *= matrix[i] } }
        return transformDestination.fromXyz(xyz)
    }

    /// Compose's `transformToColor`: `color`, whose parts are taken as `source`'s, as a colour of `destination`.
    public func transformToColor(_ color: Color) -> Color {
        let v = transform(color.red, color.green, color.blue)
        return Color(red: v[0], green: v[1], blue: v[2], alpha: color.a, colorSpace: destination)
    }

    private static func computeTransform(_ source: ColorSpace, _ destination: ColorSpace, _ intent: RenderIntent) -> [Float]? {
        if intent != .Absolute { return nil }
        let srcRGB = source.model == .Rgb, dstRGB = destination.model == .Rgb
        if srcRGB == dstRGB { return nil }
        let rgb = (srcRGB ? source : destination) as! Rgb
        let src = srcRGB ? rgb.whitePoint.toXyz() : Illuminant.D50Xyz
        let dst = dstRGB ? rgb.whitePoint.toXyz() : Illuminant.D50Xyz
        return [src[0] / dst[0], src[1] / dst[1], src[2] / dst[2]]
    }

    static func identity(_ source: ColorSpace) -> Connector { IdentityConnector(source) }
}

private final class IdentityConnector: Connector {
    init(_ source: ColorSpace) { super.init(source, source, source, source, .Relative, nil) }
    override func transform(_ v: [Float]) -> [Float] { v }
}

final class RgbConnector: Connector {
    private let mSource: Rgb, mDestination: Rgb
    private let mTransform: [Float]

    init(_ source: Rgb, _ destination: Rgb, _ intent: RenderIntent) {
        mSource = source; mDestination = destination
        mTransform = RgbConnector.computeTransform(source, destination, intent)
        super.init(source, destination, source, destination, intent, nil)
    }
    override func transform(_ v: [Float]) -> [Float] { mDestination.fromLinear(mul3x3Float3(mTransform, mSource.toLinear(v))) }

    private static func computeTransform(_ source: Rgb, _ destination: Rgb, _ intent: RenderIntent) -> [Float] {
        if compare(source.whitePoint, destination.whitePoint) { return mul3x3(destination.inverseTransform, source.transform) }
        var transform = source.transform, inverseTransform = destination.inverseTransform
        let srcXYZ = source.whitePoint.toXyz(), dstXYZ = destination.whitePoint.toXyz()
        if !compare(source.whitePoint, Illuminant.D50) {
            transform = mul3x3(chromaticAdaptation(Adaptation.Bradford.transform, srcXYZ, Illuminant.D50Xyz), source.transform)
        }
        if !compare(destination.whitePoint, Illuminant.D50) {
            let adaptation = chromaticAdaptation(Adaptation.Bradford.transform, dstXYZ, Illuminant.D50Xyz)
            inverseTransform = inverse3x3(mul3x3(adaptation, destination.transform))
        }
        if intent == .Absolute {
            transform = mul3x3Diag([srcXYZ[0] / dstXYZ[0], srcXYZ[1] / dstXYZ[1], srcXYZ[2] / dstXYZ[2]], transform)
        }
        return mul3x3(inverseTransform, transform)
    }
}
#endif
