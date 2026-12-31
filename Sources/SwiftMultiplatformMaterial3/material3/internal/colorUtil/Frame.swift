/*
 * Copyright 2023 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import Foundation
#else
import SwiftMultiplatformFoundation
#endif

/// CAM16's viewing conditions.
struct CamFrame {
    let n, aw, nbb, ncb, c, nc: Float
    let rgbD: [Float]
    let fl, flRoot, z: Float

    static let Default = make(whitepoint: CamUtils.WHITE_POINT_D65, adaptingLuminance: Float(200.0 / Double.pi * CamUtils.yFromLstar(50.0) / 100.0),
                              backgroundLstar: 50, surround: 2, discountingIlluminant: false)

    static func make(whitepoint: [Float], adaptingLuminance: Float, backgroundLstar: Float, surround: Float, discountingIlluminant: Bool) -> CamFrame {
        let white = CamUtils.XYZ_TO_CAM16RGB.map { whitepoint[0] * $0[0] + whitepoint[1] * $0[1] + whitepoint[2] * $0[2] }
        let f: Float = 0.8 + surround / 10.0
        let c: Float = f >= 0.9 ? lerp(0.59, 0.69, (f - 0.9) * 10) : lerp(0.525, 0.59, (f - 0.8) * 10)
        var d: Float = discountingIlluminant ? 1 : f * (1 - (1 / 3.6) * Float(exp(Double((-adaptingLuminance - 42) / 92))))
        d = min(1, max(0, d))
        let rgbD = white.map { d * (100 / $0) + 1 - d }
        let k: Float = 1 / (5 * adaptingLuminance + 1)
        let k4 = k * k * k * k, k4F = 1 - k4
        let fl = k4 * adaptingLuminance + 0.1 * k4F * k4F * Float(cbrt(5.0 * Double(adaptingLuminance)))
        let n = Float(CamUtils.yFromLstar(Double(backgroundLstar))) / whitepoint[1]
        let z = 1.48 + n.squareRoot()
        let nbb = 0.725 / pow(n, 0.2)
        let factors = (0..<3).map { pow(fl * rgbD[$0] * white[$0] / 100, 0.42) }
        let rgbA = factors.map { 400 * $0 / ($0 + 27.13) }
        let aw = (2 * rgbA[0] + rgbA[1] + 0.05 * rgbA[2]) * nbb
        return CamFrame(n: n, aw: aw, nbb: nbb, ncb: nbb, c: c, nc: f, rgbD: rgbD, fl: fl, flRoot: pow(fl, 0.25), z: z)
    }
    private static func lerp(_ start: Float, _ stop: Float, _ amount: Float) -> Float { (1 - amount) * start + amount * stop }
}
#endif
