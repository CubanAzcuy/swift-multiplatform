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

public struct WhitePoint: Hashable {
    public var x: Float
    public var y: Float
    public init(_ x: Float, _ y: Float) { self.x = x; self.y = y }
    public init(_ x: Float, _ y: Float, _ z: Float) {
        let sum = x + y + z
        self.init(x / sum, y / sum)
    }
    func toXyz() -> [Float] { [x / y, 1, (1 - x - y) / y] }
}
#endif
