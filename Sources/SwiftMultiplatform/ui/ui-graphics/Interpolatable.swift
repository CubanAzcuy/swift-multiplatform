/*
 * Copyright 2025 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 *
 * Modified for SwiftMultiplatform: translated to Swift; values are compared as AnyHashable.
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A value that knows how to move towards another one.
public protocol Interpolatable {
    /// Nil when `other` is something it cannot move towards.
    func lerp(_ other: Any?, _ t: Float) -> Any?
}

public enum Interpolation {
    /// Compose's `Interpolatable.lerp(a, b, t)`: asks either side, and switches half way when neither can.
    public static func lerp(_ a: Any?, _ b: Any?, _ t: Float) -> Any? {
        let half = t < 0.5 ? a : b
        if let x = a as? AnyHashable, let y = b as? AnyHashable, x == y { return half }
        var result = (a as? Interpolatable)?.lerp(b, t)
        if result == nil { result = (b as? Interpolatable)?.lerp(a, 1 - t) }
        return result ?? half
    }
}
#endif
