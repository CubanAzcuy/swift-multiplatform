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

// androidx.compose.animation.AnimationModifier: Modifier.animateContentSize.

struct SizeAnimationElement: ModifierNodeElement {
    let animationSpec: AnimationSpec
    let alignment: Alignment
    let finishedListener: ((CGSize, CGSize) -> Void)?
    weak var clock: FrameClock?
    func create() -> SizeAnimationNode { SizeAnimationNode(self) }
    func update(_ node: SizeAnimationNode) {
        node.spec = animationSpec; node.alignment = alignment; node.listener = finishedListener
        if node.clock == nil { node.clock = clock }
    }
    static func == (a: SizeAnimationElement, b: SizeAnimationElement) -> Bool {
        a.animationSpec == b.animationSpec && a.alignment == b.alignment && areEqual(a.finishedListener as Any, b.finishedListener as Any)
    }
}

/// Measures the content at its natural size and animates the reported size toward it.
final class SizeAnimationNode: ModifierNode, LayoutModifierNode, LookaheadAwareModifierNode {
    var spec: AnimationSpec
    var alignment: Alignment
    var listener: ((CGSize, CGSize) -> Void)?
    weak var clock: FrameClock?
    private var anim: Animatable<CGSize>?
    private var target: CGSize?
    private var task: Task<Void, Never>?
    private var lookaheadSize: CGSize?
    private var lookaheadConstraints: Constraints?

    init(_ e: SizeAnimationElement) { spec = e.animationSpec; alignment = e.alignment; listener = e.finishedListener; clock = e.clock }

    override func onDetach() { task?.cancel(); task = nil; lookaheadSize = nil; lookaheadConstraints = nil }
    override func onReset() { task?.cancel(); task = nil; anim = nil; target = nil; lookaheadSize = nil; lookaheadConstraints = nil }

    // Compose's LayoutModifierNodeWithPassThroughIntrinsics: a question about sizes starts no animation.
    func minIntrinsicWidth(_ m: Measurable, _ height: CGFloat) -> CGFloat { m.minIntrinsicWidth(height) }
    func maxIntrinsicWidth(_ m: Measurable, _ height: CGFloat) -> CGFloat { m.maxIntrinsicWidth(height) }
    func minIntrinsicHeight(_ m: Measurable, _ width: CGFloat) -> CGFloat { m.minIntrinsicHeight(width) }
    func maxIntrinsicHeight(_ m: Measurable, _ width: CGFloat) -> CGFloat { m.maxIntrinsicHeight(width) }

    func measure(_ measurable: Measurable, _ constraints: Constraints) -> MeasureResult {
        // Compose: the lookahead pass measures straight to the end, and the animation goes to what it found.
        if (measurable as? LayoutNode.ChainMeasurable)?.ctx.lookahead == true {
            let p = measurable.measure(constraints)
            lookaheadConstraints = constraints
            lookaheadSize = CGSize(width: p.width, height: p.height)
            return layout(p.width, p.height) { _ in p.place(.zero) }
        }
        let p = measurable.measure(lookaheadConstraints ?? constraints)
        let measured = CGSize(width: p.width, height: p.height)
        let natural = lookaheadSize ?? measured
        if anim == nil {
            anim = Animatable(natural, converter: .size, clock: clock)
            target = natural
        } else if let a = anim, target != natural || task == nil && a.value != natural {      // again after a detach cut it off
            let start = a.value
            target = natural
            let spec = self.spec
            task = Task { @MainActor [weak self] in
                let r = await a.animateTo(natural, animationSpec: spec)
                if r.endReason == .finished { self?.listener?(start, natural) }      // the one it has now, as Compose's
            }
        }
        let size = constraints.constrain(anim!.value)          // observed: each frame re-measures this node
        let off = alignment.align(measured, size, layoutDirection)
        return layout(size.width, size.height) { _ in p.place(off) }
    }
}

public extension Modifier {
    /// Compose's `Modifier.animateContentSize(animationSpec, alignment, finishedListener)`: the size animates
    /// whenever the content's measured size changes (clipped to the animated bounds).
    __consuming func animateContentSize(animationSpec: AnimationSpec = .spring(stiffness: Spring.StiffnessMediumLow, visibilityThreshold: 1),
                            alignment: Alignment = .topStart,
                            finishedListener: ((_ initialValue: CGSize, _ targetValue: CGSize) -> Void)? = nil) -> Modifier {
        clipToBounds().then(SizeAnimationElement(animationSpec: animationSpec, alignment: alignment, finishedListener: finishedListener,
                                                 clock: Composer.current?.composition.recomposer?.frameClock))
    }
}
#endif
