/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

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
    public static let iterations = 3, Iterations = 3
    public static let repeatDelayMillis = 1_200, RepeatDelayMillis = 1_200
    public static let spacing = MarqueeSpacing.fractionOfContainer(1.0 / 3.0)
    public static let velocity: CGFloat = 30            // dp per second
}

public extension Modifier {
    /// Compose's `Modifier.basicMarquee`: when the content is wider than the space it has, it scrolls
    /// horizontally (RTL scrolls the other way), followed by a copy after `spacing`. A negative `velocity` goes backwards;
    /// `Int.max` iterations never end.
    __consuming func basicMarquee(iterations: Int = MarqueeDefaults.iterations, animationMode: MarqueeAnimationMode = .immediately,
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
        let old = node.params
        node.params = self
        if old.iterations != iterations || old.repeatDelay != repeatDelay || old.initialDelay != initialDelay || old.velocity != velocity { node.restart() }
        else if old != self { node.restartIfNeeded() }
    }
    func inspectableProperties(_ info: inout InspectorInfo) {
        info.name = "basicMarquee"
        info.properties = [("iterations", iterations), ("animationMode", mode), ("delayMillis", repeatDelay), ("initialDelayMillis", initialDelay),
                           ("spacing", spacing), ("velocity", velocity)]
    }
}

final class MarqueeNode: ModifierNode, LayoutModifierNode, DrawModifierNode, FocusEventModifierNode {
    var params: MarqueeElement
    private var contentWidth: CGFloat = 0, containerWidth: CGFloat = 0
    private var hasFocus = false
    private(set) var offset: CGFloat = 0
    private var job: Task<Void, Never>?
    /// The way the running animation goes, content and gap; nil when nothing runs.
    private var running: CGFloat?

    init(_ p: MarqueeElement) { params = p }

    override func onAttach() { restart() }
    override func onDetach() { stop() }

    func onFocusEvent(_ state: FocusState) {
        hasFocus = state.hasFocus
        restartIfNeeded()
    }

    // MARK: Layout: measure the content unbounded, take only what the constraints allow.

    func measure(_ measurable: Measurable, _ c: Constraints) -> MeasureResult {
        let p = measurable.measure(Constraints(minW: c.minW, maxW: .infinity, minH: c.minH, maxH: c.maxH))
        contentWidth = p.width; containerWidth = min(max(p.width, c.minW), c.maxW)
        restartIfNeeded()
        return layout(containerWidth, p.height) { _ in p.place(x: 0, y: 0) }
    }
    func minIntrinsicWidth(_ m: Measurable, _ height: CGFloat) -> CGFloat { 0 }
    func maxIntrinsicWidth(_ m: Measurable, _ height: CGFloat) -> CGFloat { m.maxIntrinsicWidth(height) }
    func minIntrinsicHeight(_ m: Measurable, _ width: CGFloat) -> CGFloat { m.minIntrinsicHeight(.infinity) }
    func maxIntrinsicHeight(_ m: Measurable, _ width: CGFloat) -> CGFloat { m.maxIntrinsicHeight(.infinity) }

    // MARK: Animation: a delay, one length of content and gap at `velocity`, and again.

    private var overflowing: Bool { contentWidth > containerWidth + 0.01 }
    private var distance: CGFloat { contentWidth + PixelGrid.dimension(params.spacing.value(container: containerWidth)) }
    /// What it should run along now.
    private var wanted: CGFloat? {
        guard isAttached, overflowing, params.iterations > 0, params.velocity != 0, params.mode == .immediately || hasFocus else { return nil }
        return distance
    }

    private func stop() { job?.cancel(); job = nil; running = nil }
    func restartIfNeeded() { if wanted != running { restart() } }

    func restart() {
        stop()
        if offset != 0 { offset = 0; invalidateDraw() }
        guard let length = wanted, let clock = owner?.rootOwner?.frameClock else { return }
        running = length
        // As Compose, whatever the system's animation speed is.
        let p = params, travel = Int64((Double(length / abs(p.velocity)) * 1000).rounded(.up)) * 1_000_000
        let first = Int64(p.initialDelay) * 1_000_000, again = Int64(p.repeatDelay) * 1_000_000
        job = coroutineScope.launch { [weak self] in
            var began: Int64?
            while !Task.isCancelled {
                let now = await clock.awaitFrame()
                guard !Task.isCancelled, let self else { return }
                if began == nil { began = now }
                let t = now - began! - first
                guard t > 0 else { continue }
                let round = t / (travel + again), into = t % (travel + again)
                // The delay stands before each time but the first, whose own it is.
                let done = p.iterations != .max && (round >= p.iterations || round == p.iterations - 1 && into >= travel)
                let at = done || into >= travel ? 0 : CGFloat(Double(into) / Double(travel)) * length
                if at != self.offset { self.offset = at; self.invalidateDraw() }
                if done { return }
            }
        }
    }

    func draw(_ scope: ContentDrawScope) {
        guard overflowing else { scope.drawContent(); return }
        let rtl = layoutDirection == .rtl, length = distance
        // The part of the two copies in a row that shows.
        let window: CGFloat
        if params.velocity > 0 { window = rtl ? -offset + contentWidth * 2 + (length - contentWidth) - containerWidth : offset }
        else { window = rtl ? offset + contentWidth - containerWidth : -offset + length }
        scope.clipRect(left: 0, top: 0, right: containerWidth, bottom: scope.size.height) {
            if window < contentWidth { scope.translate(left: -window) { scope.drawContent() } }
            if window + containerWidth > length { scope.translate(left: length - window) { scope.drawContent() } }
        }
    }
}
#endif
