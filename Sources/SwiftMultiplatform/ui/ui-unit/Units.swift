/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import CoreGraphics
import Foundation
#endif

// androidx.compose.ui.unit + ui.geometry names. iOS points are Compose's dp, so `Dp` is CGFloat and
// every API taking points accepts `16.dp`. Integer pixel types and Compose geometry helpers are real
// types or extensions with Compose's member names.

/// Compose's Dp: iOS points.
public typealias Dp = CGFloat

public extension BinaryInteger {
    var dp: Dp { Dp(Int(self)) }
}
public extension BinaryFloatingPoint {
    var dp: Dp { Dp(self) }
}
public extension CGFloat {
    static let Hairline: Dp = 0
    static let Unspecified: Dp = .nan
    static let Infinity: Dp = .infinity
    var isSpecified: Bool { !isNaN }
    var isUnspecified: Bool { isNaN }
    func takeOrElse(_ block: () -> Dp) -> Dp { isNaN ? block() : self }
    func coerceAtLeast(_ v: CGFloat) -> CGFloat { Swift.max(self, v) }
    func coerceAtMost(_ v: CGFloat) -> CGFloat { Swift.min(self, v) }
    func coerceIn(_ a: CGFloat, _ b: CGFloat) -> CGFloat { Swift.min(Swift.max(self, a), b) }
}

/// Compose's DpSize / DpOffset: CGSize / CGPoint in points.
public typealias DpSize = CGSize
public typealias DpOffset = CGPoint

/// Compose's DpRect.
public struct DpRect: Hashable {
    public var left, top, right, bottom: Dp
    public init(left: Dp, top: Dp, right: Dp, bottom: Dp) { self.left = left; self.top = top; self.right = right; self.bottom = bottom }
    public init(origin: DpOffset, size: DpSize) { self.init(left: origin.x, top: origin.y, right: origin.x + size.width, bottom: origin.y + size.height) }
    public var width: Dp { right - left }
    public var height: Dp { bottom - top }
    public var size: DpSize { DpSize(width: width, height: height) }
}

/// Compose's IntSize (pixels).
public struct IntSize: Hashable, CustomStringConvertible {
    public var width: Int, height: Int
    public init(_ width: Int, _ height: Int) { self.width = width; self.height = height }
    public init(width: Int, height: Int) { self.init(width, height) }
    public static let Zero = IntSize(0, 0)
    public func component1() -> Int { width }
    public func component2() -> Int { height }
    public var center: IntOffset { IntOffset(width >> 1, height >> 1) }
    public func toSize() -> CGSize { CGSize(width: width, height: height) }
    public func toIntRect() -> IntRect { IntRect(offset: .Zero, size: self) }
    public static func * (k: Int, s: IntSize) -> IntSize { s * k }
    public static func * (s: IntSize, k: Int) -> IntSize { IntSize(s.width * k, s.height * k) }
    public static func / (s: IntSize, k: Int) -> IntSize { IntSize(s.width / k, s.height / k) }
    public var description: String { "\(width) x \(height)" }
}

/// Compose's IntOffset (pixels).
public struct IntOffset: Hashable, CustomStringConvertible {
    public var x: Int, y: Int
    public init(_ x: Int, _ y: Int) { self.x = x; self.y = y }
    public init(x: Int, y: Int) { self.init(x, y) }
    public static let Zero = IntOffset(0, 0)
    public static func + (a: IntOffset, b: IntOffset) -> IntOffset { IntOffset(a.x + b.x, a.y + b.y) }
    public static func - (a: IntOffset, b: IntOffset) -> IntOffset { IntOffset(a.x - b.x, a.y - b.y) }
    public static prefix func - (a: IntOffset) -> IntOffset { IntOffset(-a.x, -a.y) }
    public func toOffset() -> CGPoint { CGPoint(x: x, y: y) }
    public static let Max = IntOffset(Int(Int32.max), Int(Int32.max))
    public func copy(x: Int? = nil, y: Int? = nil) -> IntOffset { IntOffset(x ?? self.x, y ?? self.y) }
    public static func * (a: IntOffset, k: CGFloat) -> IntOffset { IntOffset((CGFloat(a.x) * k).toPixels(), (CGFloat(a.y) * k).toPixels()) }
    public static func / (a: IntOffset, k: CGFloat) -> IntOffset { IntOffset((CGFloat(a.x) / k).toPixels(), (CGFloat(a.y) / k).toPixels()) }
    public static func % (a: IntOffset, k: Int) -> IntOffset { IntOffset(a.x % k, a.y % k) }
    public static func + (a: CGPoint, b: IntOffset) -> CGPoint { CGPoint(x: a.x + CGFloat(b.x), y: a.y + CGFloat(b.y)) }
    public static func - (a: CGPoint, b: IntOffset) -> CGPoint { CGPoint(x: a.x - CGFloat(b.x), y: a.y - CGFloat(b.y)) }
    public static func + (a: IntOffset, b: CGPoint) -> CGPoint { CGPoint(x: CGFloat(a.x) + b.x, y: CGFloat(a.y) + b.y) }
    public static func - (a: IntOffset, b: CGPoint) -> CGPoint { CGPoint(x: CGFloat(a.x) - b.x, y: CGFloat(a.y) - b.y) }
    public var description: String { "(\(x), \(y))" }
}

/// Compose's IntRect.
public struct IntRect: Hashable {
    public var left, top, right, bottom: Int
    public init(left: Int, top: Int, right: Int, bottom: Int) { self.left = left; self.top = top; self.right = right; self.bottom = bottom }
    public init(offset: IntOffset, size: IntSize) { self.init(left: offset.x, top: offset.y, right: offset.x + size.width, bottom: offset.y + size.height) }
    public static let Zero = IntRect(left: 0, top: 0, right: 0, bottom: 0)
    public var width: Int { right - left }
    public var height: Int { bottom - top }
    public var size: IntSize { IntSize(width, height) }
    public var topLeft: IntOffset { IntOffset(left, top) }
    public var center: IntOffset { IntOffset(left + width / 2, top + height / 2) }
    public var topCenter: IntOffset { IntOffset(left + width / 2, top) }
    public var topRight: IntOffset { IntOffset(right, top) }
    public var centerLeft: IntOffset { IntOffset(left, top + height / 2) }
    public var centerRight: IntOffset { IntOffset(right, top + height / 2) }
    public var bottomLeft: IntOffset { IntOffset(left, bottom) }
    public var bottomCenter: IntOffset { IntOffset(left + width / 2, bottom) }
    public var bottomRight: IntOffset { IntOffset(right, bottom) }
    public var minDimension: Int { Swift.min(abs(width), abs(height)) }
    public var maxDimension: Int { Swift.max(abs(width), abs(height)) }
    public init(topLeft: IntOffset, bottomRight: IntOffset) { self.init(left: topLeft.x, top: topLeft.y, right: bottomRight.x, bottom: bottomRight.y) }
    public init(center: IntOffset, radius: Int) { self.init(left: center.x - radius, top: center.y - radius, right: center.x + radius, bottom: center.y + radius) }
    public var isEmpty: Bool { left >= right || top >= bottom }
    public func contains(_ o: IntOffset) -> Bool { o.x >= left && o.x < right && o.y >= top && o.y < bottom }
    public func translate(_ o: IntOffset) -> IntRect { translate(o.x, o.y) }
    public func translate(_ dx: Int, _ dy: Int) -> IntRect { IntRect(left: left + dx, top: top + dy, right: right + dx, bottom: bottom + dy) }
    public func inflate(_ d: Int) -> IntRect { IntRect(left: left - d, top: top - d, right: right + d, bottom: bottom + d) }
    public func deflate(_ d: Int) -> IntRect { inflate(-d) }
    public func overlaps(_ o: IntRect) -> Bool { !(right <= o.left || o.right <= left || bottom <= o.top || o.bottom <= top) }
    public func intersect(_ o: IntRect) -> IntRect {
        IntRect(left: max(left, o.left), top: max(top, o.top), right: min(right, o.right), bottom: min(bottom, o.bottom))
    }
    public func toRect() -> CGRect { CGRect(x: left, y: top, width: width, height: height) }
}

extension CGFloat {
    /// Kotlin's fastRoundToInt: the nearest Int32 (halves go up), 0 for what is no number, never an error.
    @usableFromInline func toPixels() -> Int { isNaN ? 0 : Int(Swift.max(-2147483648, Swift.min(2147483647, (self + 0.5).rounded(.down)))) }
}

public extension CGSize {
    func round() -> IntSize { IntSize(width.toPixels(), height.toPixels()) }
    func roundToIntSize() -> IntSize { round() }
    /// Cuts the fraction off, as Kotlin's toInt.
    func toIntSize() -> IntSize {
        func cut(_ v: CGFloat) -> Int { v.isNaN ? 0 : Int(Swift.max(-2147483648, Swift.min(2147483647, v))) }
        return IntSize(cut(width), cut(height))
    }
}
public extension CGPoint {
    func round() -> IntOffset { IntOffset(x.toPixels(), y.toPixels()) }
}

// MARK: - Geometry (androidx.compose.ui.geometry)

/// Compose's Offset / Size / Rect: CGPoint / CGSize / CGRect with Compose's members.
public typealias Offset = CGPoint
public typealias Rect = CGRect

public extension CGPoint {
    static let Zero = CGPoint.zero
    static let Infinite = CGPoint(x: CGFloat.infinity, y: .infinity)
    static let Unspecified = CGPoint(x: CGFloat.nan, y: .nan)
    /// False only for `Unspecified`, where both are NaN.
    var isSpecified: Bool { !(x.isNaN && y.isNaN) }
    var isUnspecified: Bool { x.isNaN && y.isNaN }
    func takeOrElse(_ block: () -> CGPoint) -> CGPoint { isSpecified ? self : block() }
    func component1() -> CGFloat { x }
    func component2() -> CGFloat { y }
    static func % (a: CGPoint, k: CGFloat) -> CGPoint { CGPoint(x: a.x.truncatingRemainder(dividingBy: k), y: a.y.truncatingRemainder(dividingBy: k)) }
    var isFinite: Bool { x.isFinite && y.isFinite }
    func isValid() -> Bool { !x.isNaN && !y.isNaN }
    func getDistance() -> CGFloat { (x * x + y * y).squareRoot() }
    func getDistanceSquared() -> CGFloat { x * x + y * y }
    func copy(x: CGFloat? = nil, y: CGFloat? = nil) -> CGPoint { CGPoint(x: x ?? self.x, y: y ?? self.y) }
    static func + (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x + b.x, y: a.y + b.y) }
    static func - (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x - b.x, y: a.y - b.y) }
    static prefix func - (a: CGPoint) -> CGPoint { CGPoint(x: -a.x, y: -a.y) }
    static func * (a: CGPoint, k: CGFloat) -> CGPoint { CGPoint(x: a.x * k, y: a.y * k) }
    static func / (a: CGPoint, k: CGFloat) -> CGPoint { CGPoint(x: a.x / k, y: a.y / k) }
}

public extension CGSize {
    static let Zero = CGSize.zero
    static let Unspecified = CGSize(width: CGFloat.nan, height: .nan)
    var minDimension: CGFloat { Swift.min(abs(width), abs(height)) }
    var maxDimension: CGFloat { Swift.max(abs(width), abs(height)) }
    var center: CGPoint { CGPoint(x: width / 2, y: height / 2) }
    func isEmpty() -> Bool { !(width > 0 && height > 0) }
    var isSpecified: Bool { !(width.isNaN && height.isNaN) }
    var isUnspecified: Bool { width.isNaN && height.isNaN }
    func takeOrElse(_ block: () -> CGSize) -> CGSize { isSpecified ? self : block() }
    func copy(width: CGFloat? = nil, height: CGFloat? = nil) -> CGSize { CGSize(width: width ?? self.width, height: height ?? self.height) }
    func component1() -> CGFloat { width }
    func component2() -> CGFloat { height }
    static func * (k: CGFloat, s: CGSize) -> CGSize { s * k }
    static func + (a: CGSize, b: CGSize) -> CGSize { CGSize(width: a.width + b.width, height: a.height + b.height) }
    static func - (a: CGSize, b: CGSize) -> CGSize { CGSize(width: a.width - b.width, height: a.height - b.height) }
    func toRect() -> CGRect { CGRect(origin: .zero, size: self) }
    static func * (s: CGSize, k: CGFloat) -> CGSize { CGSize(width: s.width * k, height: s.height * k) }
    static func / (s: CGSize, k: CGFloat) -> CGSize { CGSize(width: s.width / k, height: s.height / k) }
}

public extension CGRect {
    init(left: CGFloat, top: CGFloat, right: CGFloat, bottom: CGFloat) {
        // Edges that cross make an empty rectangle, as Compose's: CGRect would turn a negative size round.
        self.init(x: left, y: top, width: Swift.max(0, right - left), height: Swift.max(0, bottom - top))
    }
    init(offset: CGPoint, size: CGSize) { self.init(origin: offset, size: size) }
    init(topLeft: CGPoint, bottomRight: CGPoint) { self.init(left: topLeft.x, top: topLeft.y, right: bottomRight.x, bottom: bottomRight.y) }
    init(center: CGPoint, radius: CGFloat) { self.init(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2) }
    static let Zero = CGRect.zero
    var left: CGFloat { minX }
    var top: CGFloat { minY }
    var right: CGFloat { maxX }
    var bottom: CGFloat { maxY }
    var topLeft: CGPoint { CGPoint(x: minX, y: minY) }
    var topCenter: CGPoint { CGPoint(x: midX, y: minY) }
    var topRight: CGPoint { CGPoint(x: maxX, y: minY) }
    var centerLeft: CGPoint { CGPoint(x: minX, y: midY) }
    var center: CGPoint { CGPoint(x: midX, y: midY) }
    var centerRight: CGPoint { CGPoint(x: maxX, y: midY) }
    var bottomLeft: CGPoint { CGPoint(x: minX, y: maxY) }
    var bottomCenter: CGPoint { CGPoint(x: midX, y: maxY) }
    var bottomRight: CGPoint { CGPoint(x: maxX, y: maxY) }
    var minDimension: CGFloat { Swift.min(width, height) }
    var maxDimension: CGFloat { Swift.max(width, height) }
    func translate(_ o: CGPoint) -> CGRect { offsetBy(dx: o.x, dy: o.y) }
    func translate(_ dx: CGFloat, _ dy: CGFloat) -> CGRect { offsetBy(dx: dx, dy: dy) }
    // CGRect turns a rectangle with right < left around, so what Compose leaves inverted (and empty) is given no width here.
    func inflate(_ d: CGFloat) -> CGRect { CGRect(x: left - d, y: top - d, width: Swift.max(0, width + d * 2), height: Swift.max(0, height + d * 2)) }
    func deflate(_ d: CGFloat) -> CGRect { inflate(-d) }
    func intersect(_ o: CGRect) -> CGRect { intersect(o.left, o.top, o.right, o.bottom) }
    func intersect(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat) -> CGRect {
        let x = Swift.max(left, l), y = Swift.max(top, t)
        return CGRect(x: x, y: y, width: Swift.max(0, Swift.min(right, r) - x), height: Swift.max(0, Swift.min(bottom, b) - y))
    }
    var isFinite: Bool { left.isFinite && top.isFinite && right.isFinite && bottom.isFinite }
    func overlaps(_ o: CGRect) -> Bool { left < o.right && o.left < right && top < o.bottom && o.top < bottom }
}

/// Compose's CornerRadius (elliptical).
public struct CornerRadius: Hashable {
    public var x: CGFloat, y: CGFloat
    public init(_ x: CGFloat, _ y: CGFloat? = nil) { self.x = x; self.y = y ?? x }
    public static let Zero = CornerRadius(0)
    public func copy(x: CGFloat? = nil, y: CGFloat? = nil) -> CornerRadius { CornerRadius(x ?? self.x, y ?? self.y) }
    /// True where either radius is zero.
    public func isZero() -> Bool { x == 0 || y == 0 }
    public func isCircular() -> Bool { x == y }
    public func component1() -> CGFloat { x }
    public func component2() -> CGFloat { y }
    public static prefix func - (a: CornerRadius) -> CornerRadius { CornerRadius(-a.x, -a.y) }
    public static func + (a: CornerRadius, b: CornerRadius) -> CornerRadius { CornerRadius(a.x + b.x, a.y + b.y) }
    public static func - (a: CornerRadius, b: CornerRadius) -> CornerRadius { CornerRadius(a.x - b.x, a.y - b.y) }
    public static func * (a: CornerRadius, k: CGFloat) -> CornerRadius { CornerRadius(a.x * k, a.y * k) }
    public static func / (a: CornerRadius, k: CGFloat) -> CornerRadius { CornerRadius(a.x / k, a.y / k) }
}

/// Compose's RoundRect.
public struct RoundRect: Hashable {
    public var left, top, right, bottom: CGFloat
    public var topLeftCornerRadius, topRightCornerRadius, bottomRightCornerRadius, bottomLeftCornerRadius: CornerRadius
    public init(left: CGFloat, top: CGFloat, right: CGFloat, bottom: CGFloat,
                topLeftCornerRadius: CornerRadius = .Zero, topRightCornerRadius: CornerRadius = .Zero,
                bottomRightCornerRadius: CornerRadius = .Zero, bottomLeftCornerRadius: CornerRadius = .Zero) {
        self.left = left; self.top = top; self.right = right; self.bottom = bottom
        self.topLeftCornerRadius = topLeftCornerRadius; self.topRightCornerRadius = topRightCornerRadius
        self.bottomRightCornerRadius = bottomRightCornerRadius; self.bottomLeftCornerRadius = bottomLeftCornerRadius
    }
    public init(rect: CGRect, cornerRadius: CornerRadius) {
        self.init(left: rect.minX, top: rect.minY, right: rect.maxX, bottom: rect.maxY, topLeftCornerRadius: cornerRadius,
                  topRightCornerRadius: cornerRadius, bottomRightCornerRadius: cornerRadius, bottomLeftCornerRadius: cornerRadius)
    }
    public init(left: CGFloat, top: CGFloat, right: CGFloat, bottom: CGFloat, radiusX: CGFloat, radiusY: CGFloat) {
        self.init(rect: left, top, right, bottom, CornerRadius(radiusX, radiusY))
    }
    public init(left: CGFloat, top: CGFloat, right: CGFloat, bottom: CGFloat, cornerRadius: CornerRadius) {
        self.init(rect: left, top, right, bottom, cornerRadius)
    }
    private init(rect left: CGFloat, _ top: CGFloat, _ right: CGFloat, _ bottom: CGFloat, _ r: CornerRadius) {
        self.init(left: left, top: top, right: right, bottom: bottom,
                  topLeftCornerRadius: r, topRightCornerRadius: r, bottomRightCornerRadius: r, bottomLeftCornerRadius: r)
    }
    public init(rect: CGRect, radiusX: CGFloat, radiusY: CGFloat) { self.init(rect: rect, cornerRadius: CornerRadius(radiusX, radiusY)) }
    public init(rect: CGRect, topLeft: CornerRadius = .Zero, topRight: CornerRadius = .Zero,
                bottomRight: CornerRadius = .Zero, bottomLeft: CornerRadius = .Zero) {
        self.init(left: rect.left, top: rect.top, right: rect.right, bottom: rect.bottom, topLeftCornerRadius: topLeft,
                  topRightCornerRadius: topRight, bottomRightCornerRadius: bottomRight, bottomLeftCornerRadius: bottomLeft)
    }
    public static let Zero = RoundRect(left: 0, top: 0, right: 0, bottom: 0)
    public var width: CGFloat { right - left }
    public var height: CGFloat { bottom - top }
    public func translate(_ o: CGPoint) -> RoundRect {
        var r = self
        r.left += o.x; r.top += o.y; r.right += o.x; r.bottom += o.y
        return r
    }
    /// The largest rectangle that the corners leave free.
    public var safeInnerRect: CGRect {
        let inset: CGFloat = 0.29289321881
        return CGRect(left: left + Swift.max(bottomLeftCornerRadius.x, topLeftCornerRadius.x) * inset,
                      top: top + Swift.max(topLeftCornerRadius.y, topRightCornerRadius.y) * inset,
                      right: right - Swift.max(topRightCornerRadius.x, bottomRightCornerRadius.x) * inset,
                      bottom: bottom - Swift.max(bottomRightCornerRadius.y, bottomLeftCornerRadius.y) * inset)
    }
    public var isEmpty: Bool { left >= right || top >= bottom }
    public var isFinite: Bool { left.isFinite && top.isFinite && right.isFinite && bottom.isFinite }
    public var isRect: Bool {
        topLeftCornerRadius.isZero() && topRightCornerRadius.isZero() && bottomLeftCornerRadius.isZero() && bottomRightCornerRadius.isZero()
    }
    public var isEllipse: Bool {
        topLeftCornerRadius == topRightCornerRadius && topRightCornerRadius == bottomRightCornerRadius
            && bottomRightCornerRadius == bottomLeftCornerRadius && width <= 2 * topLeftCornerRadius.x && height <= 2 * topLeftCornerRadius.y
    }
    public var isCircle: Bool { width == height && isEllipse }
    public var minDimension: CGFloat { Swift.min(abs(width), abs(height)) }
    public var maxDimension: CGFloat { Swift.max(abs(width), abs(height)) }
    public var center: CGPoint { CGPoint(x: left + width / 2, y: top + height / 2) }
    public var boundingRect: CGRect { CGRect(left: left, top: top, right: right, bottom: bottom) }
    public var isSimple: Bool {
        topLeftCornerRadius == topRightCornerRadius && topRightCornerRadius == bottomRightCornerRadius
            && bottomRightCornerRadius == bottomLeftCornerRadius && topLeftCornerRadius.x == topLeftCornerRadius.y
    }
    /// Point containment honouring the elliptical corners, scaled down where they are larger than the sides.
    public func contains(_ p: CGPoint) -> Bool {
        if p.x < left || p.x >= right || p.y < top || p.y >= bottom { return false }
        var scale: CGFloat = 1
        func fit(_ r1: CGFloat, _ r2: CGFloat, _ limit: CGFloat) {
            let sum = r1 + r2
            if sum > limit && sum != 0 { scale = Swift.min(scale, limit / sum) }
        }
        fit(bottomLeftCornerRadius.y, topLeftCornerRadius.y, height)
        fit(topLeftCornerRadius.x, topRightCornerRadius.x, width)
        fit(topRightCornerRadius.y, bottomRightCornerRadius.y, height)
        fit(bottomRightCornerRadius.x, bottomLeftCornerRadius.x, width)
        let tl = topLeftCornerRadius * scale, tr = topRightCornerRadius * scale
        let br = bottomRightCornerRadius * scale, bl = bottomLeftCornerRadius * scale
        let x: CGFloat, y: CGFloat, r: CornerRadius
        if p.x < left + tl.x && p.y < top + tl.y {
            x = p.x - left - tl.x; y = p.y - top - tl.y; r = tl
        } else if p.x > right - tr.x && p.y < top + tr.y {
            x = p.x - right + tr.x; y = p.y - top - tr.y; r = tr
        } else if p.x > right - br.x && p.y > bottom - br.y {
            x = p.x - right + br.x; y = p.y - bottom + br.y; r = br
        } else if p.x < left + bl.x && p.y > bottom - bl.y {
            x = p.x - left - bl.x; y = p.y - bottom + bl.y; r = bl
        } else {
            return true
        }
        let nx = x / r.x, ny = y / r.y
        return nx * nx + ny * ny <= 1
    }
}

/// Compose's MutableRect.
public final class MutableRect {
    public var left, top, right, bottom: CGFloat
    public init(_ left: CGFloat, _ top: CGFloat, _ right: CGFloat, _ bottom: CGFloat) { self.left = left; self.top = top; self.right = right; self.bottom = bottom }
    public var width: CGFloat { right - left }
    public var height: CGFloat { bottom - top }
    public var isEmpty: Bool { left >= right || top >= bottom }
    public func intersect(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat) {
        left = max(l, left); top = max(t, top); right = min(r, right); bottom = min(b, bottom)
    }
    public func set(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat) { left = l; top = t; right = r; bottom = b }
    public func toRect() -> CGRect { CGRect(left: left, top: top, right: right, bottom: bottom) }
    public convenience init(offset: CGPoint, size: CGSize) { self.init(offset.x, offset.y, offset.x + size.width, offset.y + size.height) }
    public convenience init(topLeft: CGPoint, bottomRight: CGPoint) { self.init(topLeft.x, topLeft.y, bottomRight.x, bottomRight.y) }
    public convenience init(center: CGPoint, radius: CGFloat) { self.init(center.x - radius, center.y - radius, center.x + radius, center.y + radius) }
    public var size: CGSize { CGSize(width: width, height: height) }
    public var isInfinite: Bool { left == .infinity || top == .infinity || right == .infinity || bottom == .infinity }
    public var isFinite: Bool { left.isFinite && top.isFinite && right.isFinite && bottom.isFinite }
    public func translate(_ offset: CGPoint) { translate(offset.x, offset.y) }
    public func translate(_ dx: CGFloat, _ dy: CGFloat) { left += dx; top += dy; right += dx; bottom += dy }
    public func inflate(_ delta: CGFloat) { left -= delta; top -= delta; right += delta; bottom += delta }
    public func deflate(_ delta: CGFloat) { inflate(-delta) }
    public func overlaps(_ o: CGRect) -> Bool { left < o.right && o.left < right && top < o.bottom && o.top < bottom }
    public func overlaps(_ o: MutableRect) -> Bool { !(right <= o.left || o.right <= left || bottom <= o.top || o.bottom <= top) }
    public var minDimension: CGFloat { Swift.min(abs(width), abs(height)) }
    public var maxDimension: CGFloat { Swift.max(abs(width), abs(height)) }
    public var topLeft: CGPoint { CGPoint(x: left, y: top) }
    public var topCenter: CGPoint { CGPoint(x: left + width / 2, y: top) }
    public var topRight: CGPoint { CGPoint(x: right, y: top) }
    public var centerLeft: CGPoint { CGPoint(x: left, y: top + height / 2) }
    public var center: CGPoint { CGPoint(x: left + width / 2, y: top + height / 2) }
    public var centerRight: CGPoint { CGPoint(x: right, y: top + height / 2) }
    public var bottomLeft: CGPoint { CGPoint(x: left, y: bottom) }
    public var bottomCenter: CGPoint { CGPoint(x: left + width / 2, y: bottom) }
    public var bottomRight: CGPoint { CGPoint(x: right, y: bottom) }
    public func contains(_ p: CGPoint) -> Bool { p.x >= left && p.x < right && p.y >= top && p.y < bottom }
}

// MARK: - lerp

public func lerp<F: BinaryFloatingPoint>(_ start: CGPoint, _ stop: CGPoint, _ fraction: F) -> CGPoint {
    CGPoint(x: lerp(start.x, stop.x, fraction), y: lerp(start.y, stop.y, fraction))
}
public func lerp<F: BinaryFloatingPoint>(_ start: CGSize, _ stop: CGSize, _ fraction: F) -> CGSize {
    CGSize(width: lerp(start.width, stop.width, fraction), height: lerp(start.height, stop.height, fraction))
}
public func lerp<F: BinaryFloatingPoint>(_ start: CGRect, _ stop: CGRect, _ fraction: F) -> CGRect {
    CGRect(left: lerp(start.left, stop.left, fraction), top: lerp(start.top, stop.top, fraction),
           right: lerp(start.right, stop.right, fraction), bottom: lerp(start.bottom, stop.bottom, fraction))
}
public func lerp<F: BinaryFloatingPoint>(_ start: CornerRadius, _ stop: CornerRadius, _ fraction: F) -> CornerRadius {
    CornerRadius(lerp(start.x, stop.x, fraction), lerp(start.y, stop.y, fraction))
}
public func lerp<F: BinaryFloatingPoint>(_ start: RoundRect, _ stop: RoundRect, _ fraction: F) -> RoundRect {
    RoundRect(left: lerp(start.left, stop.left, fraction), top: lerp(start.top, stop.top, fraction),
              right: lerp(start.right, stop.right, fraction), bottom: lerp(start.bottom, stop.bottom, fraction),
              topLeftCornerRadius: lerp(start.topLeftCornerRadius, stop.topLeftCornerRadius, fraction),
              topRightCornerRadius: lerp(start.topRightCornerRadius, stop.topRightCornerRadius, fraction),
              bottomRightCornerRadius: lerp(start.bottomRightCornerRadius, stop.bottomRightCornerRadius, fraction),
              bottomLeftCornerRadius: lerp(start.bottomLeftCornerRadius, stop.bottomLeftCornerRadius, fraction))
}
public func lerp(_ start: IntOffset, _ stop: IntOffset, _ fraction: Float) -> IntOffset {
    IntOffset(lerp(start.x, stop.x, fraction), lerp(start.y, stop.y, fraction))
}
public func lerp(_ start: IntRect, _ stop: IntRect, _ fraction: Float) -> IntRect {
    IntRect(left: lerp(start.left, stop.left, fraction), top: lerp(start.top, stop.top, fraction),
            right: lerp(start.right, stop.right, fraction), bottom: lerp(start.bottom, stop.bottom, fraction))
}
public extension CGRect {
    func roundToIntRect() -> IntRect { IntRect(left: left.toPixels(), top: top.toPixels(), right: right.toPixels(), bottom: bottom.toPixels()) }
}

// MARK: - Velocity (androidx.compose.ui.input.pointer.util)

/// Compose's Velocity (points per second).
public struct Velocity: Hashable, CustomStringConvertible {
    public var x: CGFloat, y: CGFloat
    public init(_ x: CGFloat, _ y: CGFloat) { self.x = x; self.y = y }
    public static let Zero = Velocity(0, 0)
    public static func + (a: Velocity, b: Velocity) -> Velocity { Velocity(a.x + b.x, a.y + b.y) }
    public static func - (a: Velocity, b: Velocity) -> Velocity { Velocity(a.x - b.x, a.y - b.y) }
    public static prefix func - (a: Velocity) -> Velocity { Velocity(-a.x, -a.y) }
    public static func * (a: Velocity, k: CGFloat) -> Velocity { Velocity(a.x * k, a.y * k) }
    public static func / (a: Velocity, k: CGFloat) -> Velocity { Velocity(a.x / k, a.y / k) }
    public static func % (a: Velocity, k: CGFloat) -> Velocity { Velocity(a.x.truncatingRemainder(dividingBy: k), a.y.truncatingRemainder(dividingBy: k)) }
    public func copy(x: CGFloat? = nil, y: CGFloat? = nil) -> Velocity { Velocity(x ?? self.x, y ?? self.y) }
    public func component1() -> CGFloat { x }
    public func component2() -> CGFloat { y }
    public var description: String { "(\(x), \(y)) px/sec" }
}

/// Compose's VelocityTracker1D: impulse strategy (Compose's default), 100 ms horizon, a 40 ms gap
/// means the pointer stopped. Samples are (time ms, position).
public final class VelocityTracker1D {
    public enum Strategy { case impulse, lsq2 }
    private static let historySize = 20, horizonMs = 100.0, assumeStoppedMs = 40.0
    private var samples: [(t: Double, v: CGFloat)?] = Array(repeating: nil, count: historySize)
    private var index = 0
    public let isDataDifferential: Bool
    public let strategy: Strategy
    public init(isDataDifferential: Bool = false, strategy: Strategy = .impulse) {
        self.isDataDifferential = isDataDifferential; self.strategy = strategy
    }

    public func addDataPoint(timeMillis: Double, dataPoint: CGFloat) {
        index = (index + 1) % Self.historySize
        samples[index] = (timeMillis, dataPoint)
    }
    public func resetTracking() { samples = Array(repeating: nil, count: Self.historySize); index = 0 }

    /// Units per second, clamped to ±maximumVelocity.
    public func calculateVelocity(maximumVelocity: CGFloat = .greatestFiniteMagnitude) -> CGFloat {
        var data: [CGFloat] = [], time: [Double] = []
        var i = index
        guard let newest = samples[i] else { return 0 }
        var previous = newest
        while let s = samples[i] {
            let age = newest.t - s.t
            let gap = abs(s.t - previous.t)
            #if os(Android) || os(Linux)
            // Google's: positions of the impulse strategy are compared with the newest one. Apple's flings are tuned on every gap.
            previous = strategy == .lsq2 || isDataDifferential ? s : newest
            #else
            previous = s
            #endif
            if age > Self.horizonMs || gap > Self.assumeStoppedMs { break }
            data.append(s.v); time.append(-age)
            i = (i - 1 + Self.historySize) % Self.historySize
            if data.count >= Self.historySize { break }
        }
        guard data.count >= 2 else { return 0 }
        var v: CGFloat
        switch strategy {
        case .impulse: v = CGFloat(Self.impulse(data, time, isDataDifferential)) * 1000
        case .lsq2: v = Self.lsq2(data, time) * 1000
        }
        if v.isNaN { v = 0 }
        return Swift.max(-maximumVelocity, Swift.min(maximumVelocity, v))
    }

    private static func kinetic(_ work: Double) -> Double { (work < 0 ? -1 : 1) * (2 * abs(work)).squareRoot() }

    /// Arrays newest-first; time values are -age in ms.
    static func impulse(_ data: [CGFloat], _ time: [Double], _ differential: Bool) -> Double {
        let n = data.count
        var work = 0.0
        let start = n - 1
        var nextTime = time[start]
        for i in stride(from: start, through: 1, by: -1) {
            let currentTime = nextTime
            nextTime = time[i - 1]
            if currentTime == nextTime { continue }
            let delta = differential ? -Double(data[i - 1]) : Double(data[i]) - Double(data[i - 1])
            let vCurr = delta / (currentTime - nextTime)
            let vPrev = kinetic(work)
            work += (vCurr - vPrev) * abs(vCurr)
            if i == start { work *= 0.5 }
        }
        return kinetic(work)
    }

    /// Least-squares degree-2 fit; returns the derivative at t = 0 (units/ms).
    static func lsq2(_ data: [CGFloat], _ time: [Double]) -> CGFloat {
        // Solve normal equations for y = a + b t + c t².
        var s0 = 0.0, s1 = 0.0, s2 = 0.0, s3 = 0.0, s4 = 0.0, y0 = 0.0, y1 = 0.0, y2 = 0.0
        for (v, t) in zip(data, time) {
            let y = Double(v)
            s0 += 1; s1 += t; s2 += t * t; s3 += t * t * t; s4 += t * t * t * t
            y0 += y; y1 += y * t; y2 += y * t * t
        }
        let m = [[s0, s1, s2], [s1, s2, s3], [s2, s3, s4]]
        func det(_ a: [[Double]]) -> Double {
            a[0][0] * (a[1][1] * a[2][2] - a[1][2] * a[2][1]) - a[0][1] * (a[1][0] * a[2][2] - a[1][2] * a[2][0])
                + a[0][2] * (a[1][0] * a[2][1] - a[1][1] * a[2][0])
        }
        let d = det(m)
        // Two samples of one time say nothing about a speed (Compose's fit gives NaN, which becomes 0).
        guard abs(d) > 1e-9 else { return data.count >= 2 && time[0] != time[1] ? CGFloat((Double(data[0]) - Double(data[1])) / (time[0] - time[1])) : 0 }
        var mb = m
        for r in 0..<3 { mb[r][1] = [y0, y1, y2][r] }
        return CGFloat(det(mb) / d)
    }
}

/// Compose's VelocityTracker (2D).
public final class VelocityTracker {
    /// When `addPointerInputChange` last heard of the pointer.
    var lastMove: Int64 = 0
    #if os(Android) || os(Linux)
    private let xTracker = VelocityTracker1D(strategy: .lsq2), yTracker = VelocityTracker1D(strategy: .lsq2)
    #else
    private let xTracker = VelocityTracker1D(), yTracker = VelocityTracker1D()      // tuned on the iPhone
    #endif
    public init() {}
    public func addPosition(timeMillis: Double, position: CGPoint) {
        xTracker.addDataPoint(timeMillis: timeMillis, dataPoint: position.x)
        yTracker.addDataPoint(timeMillis: timeMillis, dataPoint: position.y)
    }
    public func calculateVelocity(maximumVelocity: Velocity = Velocity(.greatestFiniteMagnitude, .greatestFiniteMagnitude)) -> Velocity {
        Velocity(xTracker.calculateVelocity(maximumVelocity: maximumVelocity.x),
                 yTracker.calculateVelocity(maximumVelocity: maximumVelocity.y))
    }
    public func resetTracking() { xTracker.resetTracking(); yTracker.resetTracking(); lastMove = 0 }
}
