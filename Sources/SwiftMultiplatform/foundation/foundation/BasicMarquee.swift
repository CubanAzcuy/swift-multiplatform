/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit

/// Compose's MarqueeAnimationMode.
public enum MarqueeAnimationMode: Equatable {
    /// Starts as soon as the content overflows.
    case immediately
    /// Starts while the node is focused.
    case whileFocused
    public static let Immediately = MarqueeAnimationMode.immediately, WhileFocused = MarqueeAnimationMode.whileFocused
}

/// Compose's MarqueeSpacing: gap between the end of the content and the start of its next copy.
public struct MarqueeSpacing: Equatable {
    let fraction: CGFloat?
    let fixed: CGFloat
    public init(_ spacing: CGFloat) { fraction = nil; fixed = spacing }
    private init(fraction: CGFloat) { self.fraction = fraction; fixed = 0 }
    /// A fraction of the container width (Compose's default is 1/3).
    public static func fractionOfContainer(_ f: CGFloat) -> MarqueeSpacing { MarqueeSpacing(fraction: f) }
    func value(container: CGFloat) -> CGFloat { fraction.map { $0 * container } ?? fixed }
}

public enum MarqueeDefaults {
    public static let iterations = 3
    public static let repeatDelayMillis = 1_200
    public static let spacing = MarqueeSpacing.fractionOfContainer(1.0 / 3.0)
    public static let velocity: CGFloat = 30            // dp per second
}

public extension Modifier {
    /// Compose's `Modifier.basicMarquee`: when the content is wider than the space it has, it scrolls
    /// horizontally (RTL scrolls the other way), followed by a copy after `spacing`.
    func basicMarquee(iterations: Int = MarqueeDefaults.iterations, animationMode: MarqueeAnimationMode = .immediately,
                      repeatDelayMillis: Int = MarqueeDefaults.repeatDelayMillis,
                      initialDelayMillis: Int? = nil, spacing: MarqueeSpacing = MarqueeDefaults.spacing,
                      velocity: CGFloat = MarqueeDefaults.velocity) -> Modifier {
        // Own layer (as Compose's marquee): each frame re-records only this node, not the whole screen.
        graphicsLayer(GraphicsLayerScope()).then(MarqueeElement(iterations: iterations, mode: animationMode, repeatDelay: repeatDelayMillis,
                            initialDelay: initialDelayMillis ?? (animationMode == .immediately ? repeatDelayMillis : 0),
                            spacing: spacing, velocity: velocity))
    }
}

struct MarqueeElement: ModifierNodeElement {
    let iterations: Int, mode: MarqueeAnimationMode, repeatDelay: Int, initialDelay: Int
    let spacing: MarqueeSpacing, velocity: CGFloat
    func create() -> MarqueeNode { MarqueeNode(self) }
    func update(_ node: MarqueeNode) {
        let restart = node.params != self
        node.params = self
        if restart { node.restart() }
    }
}

final class MarqueeNode: ModifierNode, LayoutModifierNode, DrawModifierNode, FocusEventModifierNode {
    var params: MarqueeElement
    private var contentWidth: CGFloat = 0
    private var containerWidth: CGFloat = 0
    private var link: CADisplayLink?
    private var startTime: CFTimeInterval = 0
    private var focused = false
    private var offset: CGFloat = 0

    init(_ p: MarqueeElement) { params = p }

    override func onAttach() { restart() }
    override func onDetach() { stop() }

    func onFocusEvent(_ state: FocusState) {
        focused = state.isFocused
        if params.mode == .whileFocused { restart() }
    }

    // MARK: Layout: measure the content unbounded, take only what the constraints allow.

    func measure(_ measurable: Measurable, _ c: Constraints) -> MeasureResult {
        let p = measurable.measure(Constraints(minW: 0, maxW: .infinity, minH: c.minH, maxH: c.maxH))
        let w = min(max(p.width, c.minW), c.maxW)
        let changed = p.width != contentWidth || w != containerWidth
        contentWidth = p.width; containerWidth = w
        if changed { restart() }
        return layout(w, min(max(p.height, c.minH), c.maxH)) { _ in p.place(x: 0, y: 0) }
    }
    func minIntrinsicWidth(_ m: Measurable, _ height: CGFloat) -> CGFloat { 0 }
    func maxIntrinsicWidth(_ m: Measurable, _ height: CGFloat) -> CGFloat { m.maxIntrinsicWidth(height) }

    // MARK: Animation: delay, scroll one content+spacing length at `velocity`, repeat.

    private var overflowing: Bool { contentWidth > containerWidth + 0.5 }
    private var active: Bool { overflowing && (params.mode == .immediately || focused) }

    func restart() {
        stop()
        offset = 0
        invalidateDraw()
        guard isAttached, active, params.iterations != 0,
              (owner?.rootOwner as? ComposeView)?.manualFrames != true else { return }
        startTime = CACurrentMediaTime()
        let l = CADisplayLink(target: Tick(self), selector: #selector(Tick.fire))
        l.add(to: .main, forMode: .common)
        link = l
    }
    private func stop() { link?.invalidate(); link = nil }

    fileprivate func tick() {
        let distance = contentWidth + params.spacing.value(container: containerWidth)
        let travel = Double(distance / max(1, params.velocity))
        let initial = Double(params.initialDelay) / 1000, repeatDelay = Double(params.repeatDelay) / 1000
        var t = CACurrentMediaTime() - startTime - initial
        guard t >= 0 else { return }
        // Iteration k: travel, then wait repeatDelay (none after the last).
        let cycle = travel + repeatDelay
        let k = Int(t / cycle)
        if params.iterations >= 0 && k >= params.iterations { offset = 0; stop(); invalidateDraw(); return }
        t -= Double(k) * cycle
        offset = t < travel ? CGFloat(t / travel) * distance : 0
        invalidateDraw()
    }

    func draw(_ scope: ContentDrawScope) {
        guard overflowing else { scope.drawContent(); return }
        let rtl = layoutDirection == .rtl
        let distance = contentWidth + params.spacing.value(container: containerWidth)
        let x = rtl ? offset : -offset
        scope.clipRect(left: 0, top: 0, right: containerWidth, bottom: scope.size.height) {
            scope.translate(left: rtl ? containerWidth - contentWidth + x : x) { scope.drawContent() }
            if offset > 0 {
                scope.translate(left: (rtl ? containerWidth - contentWidth + x - distance : x + distance)) { scope.drawContent() }
            }
        }
    }

    private final class Tick: NSObject {
        weak var node: MarqueeNode?
        init(_ n: MarqueeNode) { node = n }
        @objc func fire() { node?.tick() }
    }
}
#endif
