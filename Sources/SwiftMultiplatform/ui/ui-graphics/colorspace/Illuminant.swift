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

public enum Illuminant {
    public static let A = WhitePoint(0.44757, 0.40745)
    public static let B = WhitePoint(0.34842, 0.35161)
    public static let C = WhitePoint(0.31006, 0.31616)
    public static let D50 = WhitePoint(0.34567, 0.35850)
    public static let D55 = WhitePoint(0.33242, 0.34743)
    public static let D60 = WhitePoint(0.32168, 0.33767)
    public static let D65 = WhitePoint(0.31271, 0.32902)
    public static let D75 = WhitePoint(0.29902, 0.31485)
    public static let E = WhitePoint(0.33333, 0.33333)
    static let D50Xyz: [Float] = [0.964212, 1.0, 0.825188]
}
#endif
