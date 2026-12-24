/*
 * Copyright 2023 The Android Open Source Project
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

final class Oklab: ColorSpace {
    private static let M1 = mul3x3(
        [0.8189330101, 0.0329845436, 0.0482003018, 0.3618667424, 0.9293118715, 0.2643662691, -0.1288597137, 0.0361456387, 0.6338517070],
        chromaticAdaptation(Adaptation.Bradford.transform, Illuminant.D50.toXyz(), Illuminant.D65.toXyz()))
    private static let M2: [Float] = [0.2104542553, 1.9779984951, 0.0259040371, 0.7936177850, -2.4285922050, 0.7827717662,
                                      -0.0040720468, 0.4505937099, -0.8086757660]
    private static let InverseM1 = inverse3x3(M1)
    private static let InverseM2 = inverse3x3(M2)

    init(_ name: String, _ id: Int) { super.init(name, .Lab, id) }
    override var isWideGamut: Bool { true }
    override func getMinValue(_ component: Int) -> Float { component == 0 ? 0 : -0.5 }
    override func getMaxValue(_ component: Int) -> Float { component == 0 ? 1 : 0.5 }

    override func toXyz(_ v: [Float]) -> [Float] {
        var out = mul3x3Float3(Oklab.InverseM2, [min(max(v[0], 0), 1), min(max(v[1], -0.5), 0.5), min(max(v[2], -0.5), 0.5)])
        out = out.map { $0 * $0 * $0 }
        return mul3x3Float3(Oklab.InverseM1, out)
    }
    override func fromXyz(_ v: [Float]) -> [Float] { mul3x3Float3(Oklab.M2, mul3x3Float3(Oklab.M1, v).map { cbrt($0) }) }
}
#endif
