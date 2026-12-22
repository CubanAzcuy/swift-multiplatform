/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit

// androidx.compose.animation.graphics.vector.AnimatedImageVector / rememberAnimatedVectorPainter. iOS has
// no animated vector drawables; the native counterpart is SF Symbols with symbol effects, so an
// AnimatedImageVector here is a symbol plus an effect, played by the painter when `atEnd` changes.

/// Symbol effects (like iOS 17/18 `SymbolEffect`s; named so as not to clash with that protocol), with system-like timings.
public enum AnimatedSymbolEffect: Equatable {
    /// Squash and overshoot (`.bounce`), played on every change.
    case bounce
    /// Opacity pulse (`.pulse`), played on every change.
    case pulse
    /// Layers light up in turn (`.variableColor.iterative`) for variable-color symbols.
    case variableColor
    /// Old symbol shrinks out, `to` springs in (`.replace.downUp`); `atEnd` shows `to`.
    case replace(to: String)
    /// Scales up and stays (`.scale.up`) while `atEnd`.
    case scaleUp
    /// One full turn (`.rotate`), played on every change.
    case rotate

    /// One-shot effects play forward on every change; the others are states (reversible).
    var isOneShot: Bool {
        switch self { case .bounce, .pulse, .variableColor, .rotate: return true; case .replace, .scaleUp: return false }
    }
    var durationMillis: Int {
        switch self {
        case .bounce: return 550
        case .pulse: return 1000
        case .variableColor: return 1200
        case .replace: return 450
        case .scaleUp: return 300
        case .rotate: return 1000
        }
    }
}

/// Compose's AnimatedImageVector: here an SF Symbol and its effect.
public struct AnimatedImageVector: Equatable {
    public let systemName: String
    public let effect: AnimatedSymbolEffect
    public let pointSize: CGFloat
    public let weight: UIImage.SymbolWeight
    public let renderingMode: SymbolRenderingMode
    /// Compose's `totalDuration` (ms).
    public var totalDuration: Int { effect.durationMillis }

    public init(systemName: String, effect: AnimatedSymbolEffect, pointSize: CGFloat = 24, weight: UIImage.SymbolWeight = .regular,
                renderingMode: SymbolRenderingMode = .monochrome) {
        self.systemName = systemName; self.effect = effect; self.pointSize = pointSize; self.weight = weight
        self.renderingMode = renderingMode
    }

    /// Compose's `AnimatedImageVector.animatedVectorResource(id)` counterpart.
    public static func symbol(_ systemName: String, effect: AnimatedSymbolEffect, pointSize: CGFloat = 24,
                              weight: UIImage.SymbolWeight = .regular, renderingMode: SymbolRenderingMode = .monochrome) -> AnimatedImageVector {
        AnimatedImageVector(systemName: systemName, effect: effect, pointSize: pointSize, weight: weight, renderingMode: renderingMode)
    }
}

/// Draws an AnimatedImageVector at `progress` (0...1 of the effect).
public final class AnimatedSymbolPainter: Painter {
    let vector: AnimatedImageVector
    let progress: Animatable<Float>
    private let start: SymbolPainter
    private let end: SymbolPainter?
    private let steps: [SymbolPainter]
    /// For state effects: whether the painter shows the end state when `progress` is 1.
    var atEnd = false

    init(_ v: AnimatedImageVector, progress: Animatable<Float>) {
        vector = v
        self.progress = progress
        start = SymbolPainter(systemName: v.systemName, pointSize: v.pointSize, weight: v.weight, renderingMode: v.renderingMode)
        if case .replace(let to) = v.effect {
            end = SymbolPainter(systemName: to, pointSize: v.pointSize, weight: v.weight, renderingMode: v.renderingMode)
        } else { end = nil }
        if v.effect == .variableColor {
            steps = (1...3).map { SymbolPainter(systemName: v.systemName, pointSize: v.pointSize, weight: v.weight,
                                                renderingMode: v.renderingMode, variableValue: Double($0) / 3) }
        } else { steps = [] }
        super.init()
    }

    public override var intrinsicSize: CGSize {
        let a = start.intrinsicSize, b = end?.intrinsicSize ?? .zero
        return CGSize(width: max(a.width, b.width), height: max(a.height, b.height))
    }

    /// Piecewise keyframes with ease-in-out segments.
    static func keyframes(_ p: CGFloat, _ k: [(CGFloat, CGFloat)]) -> CGFloat {
        guard let first = k.first else { return 0 }
        if p <= first.0 { return first.1 }
        for i in 1..<k.count where p <= k[i].0 {
            let (t0, v0) = k[i - 1], (t1, v1) = k[i]
            let u = (p - t0) / max(1e-6, t1 - t0)
            let e = u * u * (3 - 2 * u)
            return v0 + (v1 - v0) * e
        }
        return k.last!.1
    }

    private func layer(_ scope: DrawScope, _ painter: SymbolPainter, scale: CGFloat = 1, alpha: CGFloat = 1, degrees: CGFloat = 0) {
        guard alpha > 0.001, scale > 0.001 else { return }
        // Each symbol keeps its own aspect, centred (replace's symbols differ in size).
        let all = intrinsicSize, own = painter.intrinsicSize
        let k = all.width > 0 && all.height > 0 ? min(scope.size.width / all.width, scope.size.height / all.height) : 1
        let size = CGSize(width: own.width * k, height: own.height * k)
        scope.rotate(degrees) {
            scope.scale(scale, scale) {
                scope.translate(left: (scope.size.width - size.width) / 2, top: (scope.size.height - size.height) / 2) {
                    painter.draw(scope, size: size, alpha: alpha)
                }
            }
        }
    }

    public override func onDraw(_ scope: DrawScope) {
        let p = CGFloat(progress.value)
        switch vector.effect {
        case .bounce:
            layer(scope, start, scale: Self.keyframes(p, [(0, 1), (0.16, 0.84), (0.46, 1.1), (0.72, 0.98), (1, 1)]))
        case .pulse:
            layer(scope, start, alpha: Self.keyframes(p, [(0, 1), (0.5, 0.3), (1, 1)]))
        case .variableColor:
            if p <= 0 || p >= 1 { layer(scope, start); return }
            let i = min(steps.count - 1, Int(p * CGFloat(steps.count)))
            layer(scope, steps[i])
        case .replace:
            guard let end else { layer(scope, start); return }
            layer(scope, start, scale: Self.keyframes(p, [(0, 1), (0.4, 0.6)]), alpha: Self.keyframes(p, [(0, 1), (0.4, 0)]))
            layer(scope, end, scale: Self.keyframes(p, [(0.3, 0.6), (0.75, 1.08), (1, 1)]), alpha: Self.keyframes(p, [(0.3, 0), (0.6, 1)]))
        case .scaleUp:
            layer(scope, start, scale: 1 + 0.2 * Self.keyframes(p, [(0, 0), (1, 1)]))
        case .rotate:
            layer(scope, start, degrees: 360 * Self.keyframes(p, [(0, 0), (1, 1)]))
        }
    }
}

/// Compose's `rememberAnimatedVectorPainter(animatedImageVector, atEnd)`: plays the effect when `atEnd`
/// changes (one-shot effects play forward each time; replace / scaleUp animate to the `atEnd` state and back).
public func rememberAnimatedVectorPainter(_ animatedImageVector: AnimatedImageVector, atEnd: Bool,
                                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Painter {
    let v = animatedImageVector
    let painter: AnimatedSymbolPainter = remember(v.systemName, String(describing: v.effect), v.pointSize, v.weight.rawValue,
                                                   String(describing: v.renderingMode), file: file, line: line, column: column) {
        AnimatedSymbolPainter(v, progress: Animatable(Float(atEnd && !v.effect.isOneShot ? 1 : 0)))
    }
    let first = remember(file: file, line: line, column: column &+ 1) { FirstRun() }
    LaunchedEffect(atEnd, file: file, line: line, column: column &+ 2) { _ in
        if first.value { first.value = false; painter.atEnd = atEnd; return }      // initial state: no animation
        painter.atEnd = atEnd
        let spec = AnimationSpec.tween(durationMillis: v.totalDuration, easing: LinearEasing)
        if v.effect.isOneShot {
            painter.progress.snapTo(0)
            _ = await painter.progress.animateTo(1, animationSpec: spec)
            painter.progress.snapTo(0)
        } else {
            _ = await painter.progress.animateTo(atEnd ? 1 : 0, animationSpec: spec)
        }
    }
    return painter
}

private final class FirstRun { var value = true }
#endif
