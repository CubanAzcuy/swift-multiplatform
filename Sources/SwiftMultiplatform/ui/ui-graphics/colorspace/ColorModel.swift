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

public struct ColorModel: Hashable, CustomStringConvertible {
    public let componentCount: Int
    private let id: Int
    private init(_ componentCount: Int, _ id: Int) { self.componentCount = componentCount; self.id = id }

    public static let Rgb = ColorModel(3, 0), Xyz = ColorModel(3, 1), Lab = ColorModel(3, 2), Cmyk = ColorModel(4, 3)
    public var description: String { ["Rgb", "Xyz", "Lab", "Cmyk"][id] }
}
#endif
