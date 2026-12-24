/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import CoreGraphics
#endif

/// Compose's TextUnit: `16.sp`, `0.5.em`, `TextUnit.Unspecified`. sp are points (Dynamic Type is
/// applied by the typography, as iOS does, not by a font scale on sp).
public enum TextUnit: Hashable {
    case unspecified
    case sp(CGFloat)
    case em(CGFloat)

    public static let Unspecified = TextUnit.unspecified
    public var isSpecified: Bool { self != .unspecified }
    public var isSp: Bool { if case .sp = self { return true }; return false }
    public var isEm: Bool { if case .em = self { return true }; return false }
    public var value: CGFloat {
        switch self { case .unspecified: return .nan; case .sp(let v), .em(let v): return v }
    }
    /// Points for a font of `fontSize` points (em multiplies it).
    public func toPoints(fontSize: CGFloat) -> CGFloat? {
        switch self { case .unspecified: return nil; case .sp(let v): return v; case .em(let v): return v * fontSize }
    }
    public func takeOrElse(_ other: TextUnit) -> TextUnit { isSpecified ? self : other }
}

public extension BinaryInteger {
    var sp: TextUnit { .sp(CGFloat(Int(self))) }
    var em: TextUnit { .em(CGFloat(Int(self))) }
}
public extension BinaryFloatingPoint {
    var sp: TextUnit { .sp(CGFloat(self)) }
    var em: TextUnit { .em(CGFloat(self)) }
}
