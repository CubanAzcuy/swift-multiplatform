/*
 * Copyright 2020 The Android Open Source Project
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

public struct TransferParameters: Hashable {
    public var gamma, a, b, c, d, e, f: Double

    public init(_ gamma: Double, _ a: Double, _ b: Double, _ c: Double, _ d: Double, _ e: Double = 0, _ f: Double = 0) {
        precondition(![a, b, c, d, e, f, gamma].contains { $0.isNaN }, "Parameters cannot be NaN")
        if gamma != TypePQish && gamma != TypeHLGish {
            precondition(d >= 0 && d <= 1, "Parameter d must be in the range [0..1]")
            precondition(!(d == 0 && (a == 0 || gamma == 0)), "Parameter a or g is zero, the transfer function is constant")
            precondition(!(d >= 1 && c == 0), "Parameter c is zero, the transfer function is constant")
            precondition(!((a == 0 || gamma == 0) && c == 0), "Parameter a or g is zero, and c is zero, the transfer function is constant")
            precondition(c >= 0, "The transfer function must be increasing")
            precondition(a >= 0 && gamma >= 0, "The transfer function must be positive or increasing")
        }
        self.gamma = gamma; self.a = a; self.b = b; self.c = c; self.d = d; self.e = e; self.f = f
    }
    var isHLGish: Bool { gamma == TypeHLGish }
    var isPQish: Bool { gamma == TypePQish }
}

let TypePQish = -2.0
let TypeHLGish = -3.0
#endif
