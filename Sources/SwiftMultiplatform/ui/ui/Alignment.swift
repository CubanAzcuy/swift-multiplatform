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
package enum PixelGrid {
    #if canImport(UIKit)
    package nonisolated(unsafe) static var scale: CGFloat = max(1, UITraitCollection.current.displayScale)
    package static func round(_ v: CGFloat) -> CGFloat { (v * scale).rounded() / scale }
    /// UIKit doesn't round paddings, sizes and spacing.
    @inline(__always) package static func dimension(_ v: CGFloat) -> CGFloat { v }
    @inline(__always) package static func dimension(_ p: EdgeInsets) -> EdgeInsets { p }
    @inline(__always) static func border(_ v: CGFloat, _ size: CGSize) -> CGFloat { v }
    #else
    package nonisolated(unsafe) static var scale: CGFloat = 1
    /// Paddings, sizes and spacing are rounded too (Compose's roundToPx).
    nonisolated(unsafe) static var roundsDimensions = false
    /// Half a pixel rounds up, as in Compose; the epsilon keeps 10.5 px from becoming 10.4999 in points.
    @inline(__always) package static func round(_ v: CGFloat) -> CGFloat { (v * scale + 0.5 + 1e-6).rounded(.down) / scale }
    /// A dp value from the caller.
    @inline(__always) package static func dimension(_ v: CGFloat) -> CGFloat { roundsDimensions && v.isFinite ? round(v) : v }
    /// Compose's Border.kt: rounded up, and at most half the box.
    static func border(_ v: CGFloat, _ size: CGSize) -> CGFloat {
        roundsDimensions ? min((v * scale - 1e-6).rounded(.up), (min(size.width, size.height) * scale / 2 - 1e-6).rounded(.up)) / scale : v
    }
    package static func dimension(_ p: EdgeInsets) -> EdgeInsets {
        roundsDimensions ? EdgeInsets(left: dimension(p.left), top: dimension(p.top), right: dimension(p.right), bottom: dimension(p.bottom)) : p
    }
    #endif
    package static func floor(_ v: CGFloat) -> CGFloat { v.isFinite ? (v * scale + 1e-6).rounded(.down) / scale : v }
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

/// Where a width goes in the room it has. Compose's `Alignment.Horizontal`: `.start`, `.center`, `.end`, any bias between them, or your own rule.
public struct HAlign: Hashable {
    final class Rule: Hashable {
        let align: (CGFloat, CGFloat, LayoutDirection) -> CGFloat
        init(_ align: @escaping (CGFloat, CGFloat, LayoutDirection) -> CGFloat) { self.align = align }
        static func == (a: Rule, b: Rule) -> Bool { a === b }
        func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
    }
    enum Kind: Hashable { case bias(Float), absolute(Float), rule(Rule) }
    let kind: Kind
    /// -1 is the start, 0 the middle, 1 the end; values beyond go outside.
    public init(bias: Float) { kind = .bias(bias) }
    init(_ kind: Kind) { self.kind = kind }
    /// Your own rule: the position for a size, the room and the direction. Keep the value: another one made from the same rule is not equal.
    public init(align: @escaping (_ size: CGFloat, _ space: CGFloat, _ layoutDirection: LayoutDirection) -> CGFloat) { kind = .rule(Rule(align)) }
    /// The same side in both directions of writing.
    public static func absolute(bias: Float) -> HAlign { HAlign(.absolute(bias)) }
    public static let start = HAlign(bias: -1), center = HAlign(bias: 0), end = HAlign(bias: 1)

    public func align(_ size: CGFloat, _ space: CGFloat, _ layoutDirection: LayoutDirection) -> CGFloat {
        switch kind {
        case .bias(let b): return biased(space - size, layoutDirection == .rtl ? -b : b)
        case .absolute(let b): return biased(space - size, b)
        case .rule(let r): return r.align(size, space, layoutDirection)
        }
    }
    /// The distance from the side where the direction starts: what is placed with mirroring.
    func offset(_ size: CGFloat, in space: CGFloat, rtl: Bool) -> CGFloat {
        rtl ? space - size - align(size, space, .rtl) : align(size, space, .ltr)
    }
    package func offset(_ free: CGFloat) -> CGFloat { align(0, free, .ltr) }
    /// The place as a part of the room, not rounded.
    package func fraction(rtl: Bool) -> CGFloat {
        switch kind { case .bias(let b): return CGFloat(1 + (rtl ? -b : b)) / 2; case .absolute(let b): return CGFloat(1 + b) / 2; case .rule(let r): return r.align(0, 1, rtl ? .rtl : .ltr) }
    }
    public static func + (h: HAlign, v: VAlign) -> Alignment { Alignment(h, v) }
}

/// Compose's `Alignment.Vertical`.
public struct VAlign: Hashable {
    enum Kind: Hashable { case bias(Float), rule(HAlign.Rule) }
    let kind: Kind
    /// -1 is the top, 0 the middle, 1 the bottom.
    public init(bias: Float) { kind = .bias(bias) }
    public init(align: @escaping (_ size: CGFloat, _ space: CGFloat) -> CGFloat) { kind = .rule(HAlign.Rule { size, space, _ in align(size, space) }) }
    public static let top = VAlign(bias: -1), center = VAlign(bias: 0), bottom = VAlign(bias: 1)

    public func align(_ size: CGFloat, _ space: CGFloat) -> CGFloat {
        switch kind {
        case .bias(let b): return biased(space - size, b)
        case .rule(let r): return r.align(size, space, .ltr)
        }
    }
    package func offset(_ free: CGFloat) -> CGFloat { align(0, free) }
    package var fraction: CGFloat { switch kind { case .bias(let b): return CGFloat(1 + b) / 2; case .rule(let r): return r.align(0, 1, .ltr) } }
    public static func + (v: VAlign, h: HAlign) -> Alignment { Alignment(h, v) }
}
/// The ends exactly, everything between on whole pixels.
@inline(__always) private func biased(_ free: CGFloat, _ bias: Float) -> CGFloat {
    bias == -1 ? 0 : bias == 1 ? free : PixelGrid.round(free / 2 * CGFloat(1 + bias))
}

public struct Alignment: Hashable {
    public typealias Horizontal = HAlign
    public typealias Vertical = VAlign
    public var h: HAlign
    public var v: VAlign
    /// A rule for both at once.
    private var rule: Rule?
    private final class Rule: Hashable {
        let align: (CGSize, CGSize, LayoutDirection) -> CGPoint
        init(_ align: @escaping (CGSize, CGSize, LayoutDirection) -> CGPoint) { self.align = align }
        static func == (a: Rule, b: Rule) -> Bool { a === b }
        func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
    }
    public init(_ h: HAlign, _ v: VAlign) { self.h = h; self.v = v }
    /// Your own rule, as for `HAlign(align:)`.
    public init(align: @escaping (_ size: CGSize, _ space: CGSize, _ layoutDirection: LayoutDirection) -> CGPoint) { h = .start; v = .top; rule = Rule(align) }
    public static let topStart = Alignment(.start, .top)
    public static let center = Alignment(.center, .center)
    public static let bottomEnd = Alignment(.end, .bottom)
    public static let topCenter = Alignment(.center, .top)
    public static let topEnd = Alignment(.end, .top)
    public static let centerStart = Alignment(.start, .center)
    public static let centerEnd = Alignment(.end, .center)
    public static let bottomStart = Alignment(.start, .bottom)
    public static let bottomCenter = Alignment(.center, .bottom)
    public static let TopStart = topStart, TopCenter = topCenter, TopEnd = topEnd, CenterStart = centerStart, Center = center
    public static let CenterEnd = centerEnd, BottomStart = bottomStart, BottomCenter = bottomCenter, BottomEnd = bottomEnd
    public static let Top = VAlign.top, CenterVertically = VAlign.center, Bottom = VAlign.bottom
    public static let Start = HAlign.start, CenterHorizontally = HAlign.center, End = HAlign.end

    /// Compose's `Alignment.align(size, space, layoutDirection)`: offset of `size` inside `space`.
    public func align(_ size: CGSize, _ space: CGSize, _ layoutDirection: LayoutDirection = .ltr) -> CGPoint {
        if let rule { return rule.align(size, space, layoutDirection) }
        return CGPoint(x: h.align(size.width, space.width, layoutDirection), y: v.align(size.height, space.height))
    }
    /// `align` without the rounding to whole pixels, for what is placed between them.
    func exact(_ size: CGSize, _ space: CGSize, _ layoutDirection: LayoutDirection) -> CGPoint {
        if rule != nil { return align(size, space, layoutDirection) }
        let x: CGFloat, y: CGFloat
        if case .rule = h.kind { x = h.align(size.width, space.width, layoutDirection) }
        else { x = (space.width - size.width) * h.fraction(rtl: layoutDirection == .rtl) }
        if case .rule = v.kind { y = v.align(size.height, space.height) } else { y = (space.height - size.height) * v.fraction }
        return CGPoint(x: x, y: y)
    }
    /// With x from the side where the direction starts: what is placed with mirroring.
    func offset(_ size: CGSize, in space: CGSize, rtl: Bool) -> CGPoint {
        let p = align(size, space, rtl ? .rtl : .ltr)
        return rtl ? CGPoint(x: space.width - size.width - p.x, y: p.y) : p
    }
}

/// Alignments that keep their side in right-to-left layouts.
public enum AbsoluteAlignment {
    public static let Left = HAlign.absolute(bias: -1), Right = HAlign.absolute(bias: 1)
    public static let TopLeft = Alignment(Left, .top), TopRight = Alignment(Right, .top)
    public static let CenterLeft = Alignment(Left, .center), CenterRight = Alignment(Right, .center)
    public static let BottomLeft = Alignment(Left, .bottom), BottomRight = Alignment(Right, .bottom)
}
/// Compose's class of this name: 0, 0 is the centre, -1, -1 the top start. `BiasAlignment.Horizontal(x)` is `Alignment.Horizontal(bias: x)`.
public func BiasAlignment(_ horizontalBias: Float, _ verticalBias: Float) -> Alignment { Alignment(HAlign(bias: horizontalBias), VAlign(bias: verticalBias)) }
public func BiasAbsoluteAlignment(_ horizontalBias: Float, _ verticalBias: Float) -> Alignment { Alignment(.absolute(bias: horizontalBias), VAlign(bias: verticalBias)) }
#endif
