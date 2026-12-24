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

public struct RenderIntent: Hashable, CustomStringConvertible {
    let value: Int
    public static let Perceptual = RenderIntent(value: 0), Relative = RenderIntent(value: 1)
    public static let Saturation = RenderIntent(value: 2), Absolute = RenderIntent(value: 3)
    public var description: String { ["Perceptual", "Relative", "Saturation", "Absolute"][value] }
}
#endif
