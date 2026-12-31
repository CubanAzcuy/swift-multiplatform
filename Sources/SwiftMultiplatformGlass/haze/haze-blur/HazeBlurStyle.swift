// Copyright 2024, Christopher Banes and the Haze project contributors
// SPDX-License-Identifier: Apache-2.0

// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// How a blur looks. Styles add up: `a.then(b)` is `a` with what `b` sets on top.
///
///     HazeBlurStyle { $0.blurRadius(30); $0.colorEffects([.tint(Color.black.copy(alpha: 0.3))]) }
public struct HazeBlurStyle: Equatable {
    private final class Leaf: Equatable {
        let inputs: [AnyHashable]?, block: (HazeBlurStyleScope) -> Void
        init(_ i: [AnyHashable]?, _ b: @escaping (HazeBlurStyleScope) -> Void) { inputs = i; block = b }
        static func == (a: Leaf, b: Leaf) -> Bool { a === b || a.inputs != nil && a.inputs == b.inputs }
    }
    private var styles: [Leaf] = []
    /// Sets nothing.
    public init() {}
    public init(_ block: @escaping (HazeBlurStyleScope) -> Void) { styles = [Leaf(nil, block)] }
    /// Equal to another one with the same inputs.
    init(inputs: [AnyHashable], _ block: @escaping (HazeBlurStyleScope) -> Void) { styles = [Leaf(inputs, block)] }
    public func then(_ other: HazeBlurStyle) -> HazeBlurStyle { var s = self; s.styles += other.styles; return s }
    public func then(_ block: @escaping (HazeBlurStyleScope) -> Void) -> HazeBlurStyle { then(HazeBlurStyle(block)) }
    func replay(_ scope: HazeBlurStyleScope) { for s in styles { s.block(scope) } }
}

public let LocalHazeBlurStyle = compositionLocalOf { HazeBlurStyle() }

public final class HazeBlurStyleScope {
    var resolved = ResolvedHazeBlurStyle()
    init() {}
    public func blurEnabled(_ enabled: Bool) { resolved.blurEnabled = enabled }
    public func blurRadius(_ radius: CGFloat) { precondition(radius.isFinite, "blurRadius must be finite"); resolved.blurRadius = max(radius, 0) }
    /// The grain over the blur, 0...1.
    public func noiseFactor(_ factor: CGFloat) { resolved.noiseFactor = min(max(factor, 0), 1) }
    /// Lies under the sources, for where they are see-through.
    public func backgroundColor(_ color: Color) { resolved.backgroundColor = color }
    public func colorEffects(_ effects: [HazeColorEffect]) { resolved.colorEffects = effects }
    /// Drawn in place of the blur where that isn't possible.
    public func fallbackColorEffect(_ effect: HazeColorEffect?) { resolved.fallbackColorEffect = effect }
    public func alpha(_ alpha: CGFloat) { resolved.alpha = min(max(alpha, 0), 1) }
    /// The effect shows as strongly as the brush's alpha.
    public func mask(_ mask: Brush?) { resolved.mask = mask }
    public func progressive(_ progressive: HazeProgressive?) { resolved.progressive = progressive }
    public func blurredEdgeTreatment(_ treatment: BlurredEdgeTreatment) { resolved.blurredEdgeTreatment = treatment }
}

struct ResolvedHazeBlurStyle: Equatable {
    var blurEnabled = HazeBlurDefaults.isBlurEnabledByDefault()
    var blurRadius = HazeBlurDefaults.blurRadius, noiseFactor = HazeBlurDefaults.noiseFactor
    var backgroundColor = Color(0, 0, 0, 0)
    var colorEffects: [HazeColorEffect] = [], fallbackColorEffect: HazeColorEffect?
    var alpha: CGFloat = 1
    var mask: Brush?, progressive: HazeProgressive?
    var blurredEdgeTreatment = HazeBlurDefaults.blurredEdgeTreatment
    var isBounded: Bool { blurredEdgeTreatment.shape != nil }

    static func resolve(local: HazeBlurStyle, explicit: HazeBlurStyle) -> ResolvedHazeBlurStyle {
        let s = HazeBlurStyleScope()
        local.replay(s); explicit.replay(s)
        return s.resolved
    }
}

public enum HazeBlurDefaults {
    public static let blurRadius: CGFloat = 20
    public static let noiseFactor: CGFloat = 0.15
    public static let blurredEdgeTreatment = BlurredEdgeTreatment.Rectangle
    public static func isBlurEnabledByDefault() -> Bool { platformIsBlurEnabledByDefault() }
}

/// A colour change over the blur.
public enum HazeColorEffect: Equatable {
    case tint(Color, blendMode: BlendMode = .srcOver)
    case tintBrush(Brush, blendMode: BlendMode = .srcOver)
    case colorFilter(ColorFilter, blendMode: BlendMode = .srcOver)

    /// Without a blur the tint has to cover more. A radius of 72 counts as nearly opaque.
    func boostForFallback(_ blurRadius: CGFloat) -> HazeColorEffect {
        guard case .tint(let c, let mode) = self else { return self }
        return .tint(c.copy(alpha: min(c.a * Float(1 + blurRadius / 72), 1)), blendMode: mode)
    }
}
#endif
