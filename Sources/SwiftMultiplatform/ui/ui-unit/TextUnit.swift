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

/// Compose's TextUnit: `16.sp`, `0.5.em`, `TextUnit.Unspecified`. An sp is a point at the normal text size; text given in sp
/// follows the setting (`scaledSp`), Typography's sizes follow Dynamic Type themselves.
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
    /// An sp value at the text size setting `scale`, by the curve Compose uses (`Density.toDp(sp)`): large text grows less than small
    /// text. em and unspecified are as they are.
    package func scaledSp(_ scale: CGFloat) -> TextUnit {
        guard case .sp(let v) = self else { return self }
        return .sp(FontScaleConverterFactory.forScale(Float(scale)).map { CGFloat($0.convertSpToDp(Float(v))) } ?? v * scale)
    }
    /// An sp value multiplied by `scale`: what goes with a size Apple's own text styles scaled.
    package func timesSp(_ scale: CGFloat) -> TextUnit { if case .sp(let v) = self { return .sp(v * scale) }; return self }
    public func takeOrElse(_ other: TextUnit) -> TextUnit { isSpecified ? self : other }
    public func takeOrElse(_ block: () -> TextUnit) -> TextUnit { isSpecified ? self : block() }
    public var isUnspecified: Bool { self == .unspecified }
    public var type: TextUnitType {
        switch self { case .unspecified: return .Unspecified; case .sp: return .Sp; case .em: return .Em }
    }
    public init(_ value: CGFloat, _ type: TextUnitType) {
        switch type { case .Unspecified: self = .unspecified; case .Sp: self = .sp(value); case .Em: self = .em(value) }
    }

    private func map(_ f: (CGFloat) -> CGFloat) -> TextUnit {
        switch self {
        case .unspecified: preconditionFailure("Cannot perform operation for Unspecified type.")
        case .sp(let v): return .sp(f(v))
        case .em(let v): return .em(f(v))
        }
    }
    public static prefix func - (a: TextUnit) -> TextUnit { a.map { -$0 } }
    public static func * (a: TextUnit, k: CGFloat) -> TextUnit { a.map { $0 * k } }
    public static func * (k: CGFloat, a: TextUnit) -> TextUnit { a.map { k * $0 } }
    public static func / (a: TextUnit, k: CGFloat) -> TextUnit { a.map { $0 / k } }
    public func compareTo(_ other: TextUnit) -> Int {
        precondition(isSpecified && other.isSpecified, "Cannot perform operation for Unspecified type.")
        precondition(type == other.type, "Cannot perform operation for different types.")
        return value < other.value ? -1 : value > other.value ? 1 : 0
    }
    public static func < (a: TextUnit, b: TextUnit) -> Bool { a.compareTo(b) < 0 }
    public static func > (a: TextUnit, b: TextUnit) -> Bool { a.compareTo(b) > 0 }
    public static func <= (a: TextUnit, b: TextUnit) -> Bool { a.compareTo(b) <= 0 }
    public static func >= (a: TextUnit, b: TextUnit) -> Bool { a.compareTo(b) >= 0 }
}

/// Compose's TextUnitType.
public enum TextUnitType: Hashable { case Unspecified, Sp, Em }

public func lerp<F: BinaryFloatingPoint>(_ start: TextUnit, _ stop: TextUnit, _ fraction: F) -> TextUnit {
    precondition(start.isSpecified && stop.isSpecified && start.type == stop.type, "Cannot perform operation for Unspecified or different types.")
    return TextUnit(lerp(start.value, stop.value, fraction), start.type)
}

public extension BinaryInteger {
    var sp: TextUnit { .sp(CGFloat(Int(self))) }
    var em: TextUnit { .em(CGFloat(Int(self))) }
}
public extension BinaryFloatingPoint {
    var sp: TextUnit { .sp(CGFloat(self)) }
    var em: TextUnit { .em(CGFloat(self)) }
}
