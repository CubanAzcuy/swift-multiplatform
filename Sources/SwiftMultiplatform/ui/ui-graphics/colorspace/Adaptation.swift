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

/// Chromatic adaptation matrices.
public struct Adaptation: CustomStringConvertible {
    let transform: [Float]
    public let description: String

    public static let Bradford = Adaptation(transform: [0.8951, -0.7502, 0.0389, 0.2664, 1.7135, -0.0685, -0.1614, 0.0367, 1.0296],
                                            description: "Bradford")
    public static let VonKries = Adaptation(transform: [0.40024, -0.22630, 0, 0.70760, 1.16532, 0, -0.08081, 0.04570, 0.91822],
                                            description: "VonKries")
    public static let Ciecat02 = Adaptation(transform: [0.7328, -0.7036, 0.0030, 0.4296, 1.6975, 0.0136, -0.1624, 0.0061, 0.9834],
                                            description: "Ciecat02")
}
#endif
