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

final class Xyz: ColorSpace {
    init(_ name: String, _ id: Int) { super.init(name, .Xyz, id) }
    override var isWideGamut: Bool { true }
    override func getMinValue(_ component: Int) -> Float { -2 }
    override func getMaxValue(_ component: Int) -> Float { 2 }
    private func clamp(_ x: Float) -> Float { min(max(x, -2), 2) }
    override func toXyz(_ v: [Float]) -> [Float] { [clamp(v[0]), clamp(v[1]), clamp(v[2])] }
    override func fromXyz(_ v: [Float]) -> [Float] { [clamp(v[0]), clamp(v[1]), clamp(v[2])] }
}
#endif
