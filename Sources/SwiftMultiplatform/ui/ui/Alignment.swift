/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Layout positions and text sizes land on whole screen pixels (Compose rounds to px, UIKit too), not whole points:
/// on a 3× screen that is a third of a point. `scale` is the screen of the view being laid out.
enum PixelGrid {
    #if canImport(UIKit)
    nonisolated(unsafe) static var scale: CGFloat = max(1, UITraitCollection.current.displayScale)
    static func round(_ v: CGFloat) -> CGFloat { (v * scale).rounded() / scale }
    /// UIKit doesn't round paddings, sizes and spacing.
    @inline(__always) static func dimension(_ v: CGFloat) -> CGFloat { v }
    @inline(__always) static func dimension(_ p: EdgeInsets) -> EdgeInsets { p }
    @inline(__always) static func border(_ v: CGFloat, _ size: CGSize) -> CGFloat { v }
    #else
    nonisolated(unsafe) static var scale: CGFloat = 1
    /// Paddings, sizes and spacing are rounded too (Compose's roundToPx).
    nonisolated(unsafe) static var roundsDimensions = false
    /// Half a pixel rounds up, as in Compose; the epsilon keeps 10.5 px from becoming 10.4999 in points.
    @inline(__always) static func round(_ v: CGFloat) -> CGFloat { (v * scale + 0.5 + 1e-6).rounded(.down) / scale }
    /// A dp value from the caller.
    @inline(__always) static func dimension(_ v: CGFloat) -> CGFloat { roundsDimensions && v.isFinite ? round(v) : v }
    /// Compose's Border.kt: rounded up, and at most half the box.
    static func border(_ v: CGFloat, _ size: CGSize) -> CGFloat {
        roundsDimensions ? min((v * scale - 1e-6).rounded(.up), (min(size.width, size.height) * scale / 2 - 1e-6).rounded(.up)) / scale : v
    }
    static func dimension(_ p: EdgeInsets) -> EdgeInsets {
        roundsDimensions ? EdgeInsets(left: dimension(p.left), top: dimension(p.top), right: dimension(p.right), bottom: dimension(p.bottom)) : p
    }
    #endif
    static func floor(_ v: CGFloat) -> CGFloat { v.isFinite ? (v * scale + 1e-6).rounded(.down) / scale : v }
    /// Splits `total` by `weights` into whole pixels that add up to it: Compose rounds each share, then hands out what is left
    /// one pixel at a time from the start.
    static func split(_ total: CGFloat, _ weights: [CGFloat]) -> [CGFloat] {
        let sum = weights.reduce(0, +)
        guard sum > 0 else { return weights.map { _ in 0 } }
        var shares = weights.map { round(total * $0 / sum) }
        var left = Int(((total - shares.reduce(0, +)) * scale).rounded())
        for i in shares.indices where left != 0 {
            let step = left.signum()
            shares[i] = max(0, shares[i] + CGFloat(step) / scale)
            left -= step
        }
        return shares
    }
    static func ceil(_ v: CGFloat) -> CGFloat { v.isFinite ? (v * scale - 1e-6).rounded(.up) / scale : v }
}

public enum HAlign: Equatable {
    case start, center, end
    func offset(_ free: CGFloat) -> CGFloat {
        switch self { case .start: return 0; case .center: return PixelGrid.round(free / 2); case .end: return free }
    }
}

public enum VAlign: Equatable {
    case top, center, bottom
    func offset(_ free: CGFloat) -> CGFloat {
        switch self { case .top: return 0; case .center: return PixelGrid.round(free / 2); case .bottom: return free }
    }
}

public struct Alignment: Equatable {
    public var h: HAlign
    public var v: VAlign
    public init(_ h: HAlign, _ v: VAlign) { self.h = h; self.v = v }
    public static let topStart = Alignment(.start, .top)
    public static let center = Alignment(.center, .center)
    public static let bottomEnd = Alignment(.end, .bottom)
    public static let topCenter = Alignment(.center, .top)
    public static let topEnd = Alignment(.end, .top)
    public static let centerStart = Alignment(.start, .center)
    public static let centerEnd = Alignment(.end, .center)
    public static let bottomStart = Alignment(.start, .bottom)
    public static let bottomCenter = Alignment(.center, .bottom)

    /// Compose's `Alignment.align(size, space, layoutDirection)`: offset of `size` inside `space`.
    public func align(_ size: CGSize, _ space: CGSize, _ layoutDirection: LayoutDirection = .ltr) -> CGPoint {
        let fw = space.width - size.width, fh = space.height - size.height
        var x = h.offset(fw)
        if layoutDirection == .rtl { x = fw - x }
        return CGPoint(x: x, y: v.offset(fh))
    }
}
#endif
