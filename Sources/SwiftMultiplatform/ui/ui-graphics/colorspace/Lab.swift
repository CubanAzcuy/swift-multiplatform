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

final class Lab: ColorSpace {
    private static let A: Float = 216.0 / 24389.0, B: Float = 841.0 / 108.0, C: Float = 4.0 / 29.0, D: Float = 6.0 / 29.0

    init(_ name: String, _ id: Int) { super.init(name, .Lab, id) }
    override var isWideGamut: Bool { true }
    override func getMinValue(_ component: Int) -> Float { component == 0 ? 0 : -128 }
    override func getMaxValue(_ component: Int) -> Float { component == 0 ? 100 : 128 }

    override func toXyz(_ v: [Float]) -> [Float] {
        let l = min(max(v[0], 0), 100), a = min(max(v[1], -128), 128), b = min(max(v[2], -128), 128)
        let fy = (l + 16) / 116, fx = fy + a * 0.002, fz = fy - b * 0.005
        func f(_ t: Float) -> Float { t > Lab.D ? t * t * t : (1 / Lab.B) * (t - Lab.C) }
        return [f(fx) * Illuminant.D50Xyz[0], f(fy) * Illuminant.D50Xyz[1], f(fz) * Illuminant.D50Xyz[2]]
    }
    override func fromXyz(_ v: [Float]) -> [Float] {
        func f(_ t: Float) -> Float { t > Lab.A ? cbrt(t) : Lab.B * t + Lab.C }
        let fx = f(v[0] / Illuminant.D50Xyz[0]), fy = f(v[1] / Illuminant.D50Xyz[1]), fz = f(v[2] / Illuminant.D50Xyz[2])
        return [min(max(116 * fy - 16, 0), 100), min(max(500 * (fx - fy), -128), 128), min(max(200 * (fy - fz), -128), 128)]
    }
}
#endif
