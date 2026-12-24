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
    var isSpecified: Bool { !isNaN }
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
    public var center: IntOffset { IntOffset(width / 2, height / 2) }
    public func toSize() -> CGSize { CGSize(width: width, height: height) }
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
    public var center: IntOffset { IntOffset((left + right) / 2, (top + bottom) / 2) }
    public var isEmpty: Bool { left >= right || top >= bottom }
    public func contains(_ o: IntOffset) -> Bool { o.x >= left && o.x < right && o.y >= top && o.y < bottom }
    public func translate(_ o: IntOffset) -> IntRect { IntRect(left: left + o.x, top: top + o.y, right: right + o.x, bottom: bottom + o.y) }
    public func intersect(_ o: IntRect) -> IntRect {
        IntRect(left: max(left, o.left), top: max(top, o.top), right: min(right, o.right), bottom: min(bottom, o.bottom))
    }
    public func toRect() -> CGRect { CGRect(x: left, y: top, width: width, height: height) }
}

extension CGFloat {
    /// Kotlin's fastRoundToInt: the nearest Int32, 0 for what is no number, never an error.
    func toPixels() -> Int { isNaN ? 0 : Int(Swift.max(-2147483648, Swift.min(2147483647, rounded()))) }
}

public extension CGSize {
    func round() -> IntSize { IntSize(width.toPixels(), height.toPixels()) }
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
    var isSpecified: Bool { !x.isNaN && !y.isNaN }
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
    func toRect() -> CGRect { CGRect(origin: .zero, size: self) }
    static func * (s: CGSize, k: CGFloat) -> CGSize { CGSize(width: s.width * k, height: s.height * k) }
    static func / (s: CGSize, k: CGFloat) -> CGSize { CGSize(width: s.width / k, height: s.height / k) }
}

public extension CGRect {
    init(left: CGFloat, top: CGFloat, right: CGFloat, bottom: CGFloat) {
        self.init(x: left, y: top, width: right - left, height: bottom - top)
    }
    init(offset: CGPoint, size: CGSize) { self.init(origin: offset, size: size) }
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
    func inflate(_ d: CGFloat) -> CGRect { insetBy(dx: -d, dy: -d) }
    func deflate(_ d: CGFloat) -> CGRect { insetBy(dx: d, dy: d) }
    func intersect(_ o: CGRect) -> CGRect { CGRect(left: Swift.max(left, o.left), top: Swift.max(top, o.top), right: Swift.min(right, o.right), bottom: Swift.min(bottom, o.bottom)) }
    func overlaps(_ o: CGRect) -> Bool { left < o.right && o.left < right && top < o.bottom && o.top < bottom }
    func contains(_ p: CGPoint) -> Bool { p.x >= minX && p.x < maxX && p.y >= minY && p.y < maxY }
}

/// Compose's CornerRadius (elliptical).
public struct CornerRadius: Hashable {
    public var x: CGFloat, y: CGFloat
    public init(_ x: CGFloat, _ y: CGFloat? = nil) { self.x = x; self.y = y ?? x }
    public static let Zero = CornerRadius(0)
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
    public var width: CGFloat { right - left }
    public var height: CGFloat { bottom - top }
    public var boundingRect: CGRect { CGRect(left: left, top: top, right: right, bottom: bottom) }
    public var isSimple: Bool {
        topLeftCornerRadius == topRightCornerRadius && topRightCornerRadius == bottomRightCornerRadius
            && bottomRightCornerRadius == bottomLeftCornerRadius && topLeftCornerRadius.x == topLeftCornerRadius.y
    }
    /// Point containment honouring the elliptical corners.
    public func contains(_ p: CGPoint) -> Bool {
        guard boundingRect.contains(p) else { return false }
        func inCorner(_ cx: CGFloat, _ cy: CGFloat, _ r: CornerRadius, _ dxSign: CGFloat, _ dySign: CGFloat) -> Bool? {
            guard r.x > 0, r.y > 0 else { return nil }
            let ox = cx + dxSign * r.x, oy = cy + dySign * r.y
            let inX = dxSign > 0 ? p.x < ox : p.x > ox, inY = dySign > 0 ? p.y < oy : p.y > oy
            guard inX && inY else { return nil }
            let nx = (p.x - ox) / r.x, ny = (p.y - oy) / r.y
            return nx * nx + ny * ny <= 1
        }
        return inCorner(left, top, topLeftCornerRadius, 1, 1) ?? inCorner(right, top, topRightCornerRadius, -1, 1)
            ?? inCorner(right, bottom, bottomRightCornerRadius, -1, -1) ?? inCorner(left, bottom, bottomLeftCornerRadius, 1, -1) ?? true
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
            previous = s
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
        guard abs(d) > 1e-9 else { return data.count >= 2 ? CGFloat((Double(data[0]) - Double(data[1])) / max(1e-6, time[0] - time[1])) : 0 }
        var mb = m
        for r in 0..<3 { mb[r][1] = [y0, y1, y2][r] }
        return CGFloat(det(mb) / d)
    }
}

/// Compose's VelocityTracker (2D).
public final class VelocityTracker {
    private let xTracker = VelocityTracker1D(), yTracker = VelocityTracker1D()
    public init() {}
    public func addPosition(timeMillis: Double, position: CGPoint) {
        xTracker.addDataPoint(timeMillis: timeMillis, dataPoint: position.x)
        yTracker.addDataPoint(timeMillis: timeMillis, dataPoint: position.y)
    }
    public func calculateVelocity(maximumVelocity: Velocity = Velocity(.greatestFiniteMagnitude, .greatestFiniteMagnitude)) -> Velocity {
        Velocity(xTracker.calculateVelocity(maximumVelocity: maximumVelocity.x),
                 yTracker.calculateVelocity(maximumVelocity: maximumVelocity.y))
    }
    public func resetTracking() { xTracker.resetTracking(); yTracker.resetTracking() }
}
