/*
 * Copyright 2023 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 *
 * Modified for SwiftMultiplatform: only lerp; Swift has the other helpers itself.
 */
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import CoreGraphics
#endif

/// Linearly interpolate between `start` and `stop` with `fraction` fraction between them.
@inlinable public func lerp(_ start: Float, _ stop: Float, _ fraction: Float) -> Float { (1 - fraction) * start + fraction * stop }
@inlinable public func lerp<F: BinaryFloatingPoint>(_ start: CGFloat, _ stop: CGFloat, _ fraction: F) -> CGFloat {
    let f = CGFloat(fraction)
    return (1 - f) * start + f * stop
}
@inlinable public func lerp<F: BinaryFloatingPoint>(_ start: Int, _ stop: Int, _ fraction: F) -> Int {
    start + (CGFloat(Double(stop - start) * Double(fraction))).toPixels()
}
