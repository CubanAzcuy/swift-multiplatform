/*
 * Copyright 2022 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 *
 * Modified for SwiftMultiplatform: the FontScaling and Density members that Density did not have, as extensions.
 */
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import CoreGraphics
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Density {
    /// Compose's `TextUnit.toDp()`: sp × fontScale, by Android's non-linear tables there.
    func toDp(_ sp: TextUnit) -> Dp {
        precondition(sp.isSp, "Only Sp can convert to Px")
        #if os(Android)
        if let c = FontScaleConverterFactory.forScale(Float(fontScale)) { return Dp(c.convertSpToDp(Float(sp.value))) }
        #endif
        return sp.value * fontScale
    }
    func toSp(_ dp: Dp) -> TextUnit {
        #if os(Android)
        if let c = FontScaleConverterFactory.forScale(Float(fontScale)) { return .sp(CGFloat(c.convertDpToSp(Float(dp)))) }
        #endif
        return .sp(dp / fontScale)
    }
    func toPx(_ sp: TextUnit) -> CGFloat { toPx(toDp(sp)) }
    func roundToPx(_ sp: TextUnit) -> Int { toPx(sp).toPixels() }
    func toDp(_ px: Int) -> Dp { CGFloat(px) / density }
    func toRect(_ r: DpRect) -> CGRect { CGRect(left: toPx(r.left), top: toPx(r.top), right: toPx(r.right), bottom: toPx(r.bottom)) }
    func toSize(_ s: DpSize) -> CGSize { s.isSpecified ? CGSize(width: toPx(s.width), height: toPx(s.height)) : .Unspecified }
    func toDpSize(_ s: CGSize) -> DpSize { s.isSpecified ? DpSize(width: toDp(s.width), height: toDp(s.height)) : .Unspecified }
}
#endif
