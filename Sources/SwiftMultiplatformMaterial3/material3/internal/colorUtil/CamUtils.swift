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

/// Conversions between sRGB, XYZ and L*.
enum CamUtils {
    static let XYZ_TO_CAM16RGB: [[Float]] = [[0.401288, 0.650173, -0.051461], [-0.250268, 1.204414, 0.045854], [-0.002079, 0.048952, 0.953127]]
    static let WHITE_POINT_D65: [Float] = [95.047, 100.0, 108.883]
    private static let SRGB_TO_XYZ: [[Double]] = [[0.41233895, 0.35762064, 0.18051042], [0.2126, 0.7152, 0.0722], [0.01932141, 0.11916382, 0.95034478]]
    private static let XYZ_TO_SRGB: [[Double]] = [
        [3.2413774792388685, -1.5376652402851851, -0.49885366846268053],
        [-0.9691452513005321, 1.8758853451067872, 0.04156585616912061],
        [0.05562093689691305, -0.20395524564742123, 1.0571799111220335],
    ]
    static func signum(_ num: Double) -> Double { num < 0 ? -1 : num == 0 ? 0 : 1 }

    static func argbFromLstar(_ lstar: Double) -> UInt32 {
        let fy = (lstar + 16.0) / 116.0, kappa = 24389.0 / 27.0, epsilon = 216.0 / 24389.0
        let y = lstar > 8.0 ? fy * fy * fy : lstar / kappa
        let x = fy * fy * fy > epsilon ? fy * fy * fy : lstar / kappa
        let z = x, white = WHITE_POINT_D65
        return argbFromXyz(x * Double(white[0]), y * Double(white[1]), z * Double(white[2]))
    }
    private static func argbFromXyz(_ x: Double, _ y: Double, _ z: Double) -> UInt32 {
        let m = XYZ_TO_SRGB
        return argbFromLinrgbComponents(m[0][0] * x + m[0][1] * y + m[0][2] * z, m[1][0] * x + m[1][1] * y + m[1][2] * z,
                                        m[2][0] * x + m[2][1] * y + m[2][2] * z)
    }
    static func argbFromLinrgbComponents(_ r: Double, _ g: Double, _ b: Double) -> UInt32 {
        0xFF000000 | delinearized(r) << 16 | delinearized(g) << 8 | delinearized(b)
    }
    private static func delinearized(_ component: Double) -> UInt32 {
        let normalized = component / 100.0
        let d = normalized <= 0.0031308 ? normalized * 12.92 : 1.055 * pow(normalized, 1.0 / 2.4) - 0.055
        return UInt32(min(255, max(0, (d * 255.0).rounded())))
    }
    static func lstarFromInt(_ argb: UInt32) -> Float { lstarFromY(xyzFromInt(argb)[1]) }
    private static func lstarFromY(_ y: Float) -> Float {
        let p = y / 100.0
        if p <= 216.0 / 24389.0 { return (24389.0 / 27.0) * p }
        return 116 * Float(cbrt(Double(p))) - 16
    }
    static func xyzFromInt(_ argb: UInt32) -> [Float] {
        let r = Double(linearized(argb >> 16 & 255)), g = Double(linearized(argb >> 8 & 255)), b = Double(linearized(argb & 255))
        return SRGB_TO_XYZ.map { Float(r * $0[0] + g * $0[1] + b * $0[2]) }
    }
    static func yFromLstar(_ lstar: Double) -> Double {
        lstar > 8.0 ? pow((lstar + 16.0) / 116.0, 3.0) * 100.0 : lstar / (24389.0 / 27.0) * 100.0
    }
    private static func linearized(_ component: UInt32) -> Float {
        let n = Float(component) / 255.0
        return n <= 0.04045 ? n / 12.92 * 100.0 : pow((n + 0.055) / 1.055, 2.4) * 100.0
    }
}
#endif
