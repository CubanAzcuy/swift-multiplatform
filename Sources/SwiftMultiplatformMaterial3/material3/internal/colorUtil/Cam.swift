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
// Modified for SwiftMultiplatform: translated to Swift. Only what dynamic colour reaches: getInt always solves with HctSolver in the default frame.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import Foundation
#else
import SwiftMultiplatformFoundation
#endif

/// A colour in CAM16.
struct Cam {
    let hue, chroma, j: Float

    static func getInt(hue: Float, chroma: Float, lstar: Float) -> UInt32 {
        HctSolver.solveToInt(hueDegrees: Double(hue), chroma: Double(chroma), lstar: Double(lstar))
    }
    static func fromInt(_ argb: UInt32) -> Cam {
        let frame = CamFrame.Default, xyz = CamUtils.xyzFromInt(argb)
        let t3 = CamUtils.XYZ_TO_CAM16RGB.map { xyz[0] * $0[0] + xyz[1] * $0[1] + xyz[2] * $0[2] }
        let adapted: [Float] = (0..<3).map {
            let d = frame.rgbD[$0] * t3[$0]
            let af = pow(frame.fl * abs(d) / 100, 0.42)
            return (d < 0 ? -1 : d > 0 ? 1 : 0) * 400 * af / (af + 27.13)
        }
        let rA = adapted[0], gA = adapted[1], bA = adapted[2]
        let a: Float = (11 * rA - 12 * gA + bA) / 11
        let b: Float = (rA + gA - 2 * bA) / 9
        let u: Float = (20 * rA + 20 * gA + 21 * bA) / 20
        let p2: Float = (40 * rA + 20 * gA + bA) / 20
        let degrees = atan2(b, a) * 180 / Float.pi
        let hue = degrees < 0 ? degrees + 360 : degrees >= 360 ? degrees - 360 : degrees
        let j = 100 * pow(p2 * frame.nbb / frame.aw, frame.c * frame.z)
        let huePrime = hue < 20.14 ? hue + 360 : hue
        let eHue: Float = 0.25 * (cos(huePrime * Float.pi / 180 + 2) + 3.8)
        let p1: Float = 50000 / 13 * eHue * frame.nc * frame.ncb
        let t: Float = p1 * (a * a + b * b).squareRoot() / (u + 0.305)
        let alpha: Float = pow(t, 0.9) * pow(1.64 - pow(0.29, frame.n), 0.73)
        return Cam(hue: hue, chroma: alpha * (j / 100).squareRoot(), j: j)
    }
}
#endif
