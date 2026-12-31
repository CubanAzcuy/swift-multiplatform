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

// androidx.compose.foundation.gestures: ScrollableState, Modifier.scrollable, FlingBehavior,
// OverscrollEffect, plus the scroll chain the host drives (drag → pre-scroll → self → post-scroll →
// overscroll; release → pre-fling → fling → post-fling → overscroll bounce).
//
// iOS physics (values from UIScrollView, as measured by UIScrollView reimplementations):
//  - deceleration: DecelerationRate.normal 0.998/ms (friction 2.002/s), .fast 0.99/ms (10.05/s)
//  - rubber band: f(x) = (1 − 1 / (x·0.55 / d + 1)) · d, d = viewport length
//  - past an edge (measured on iOS 26): x(t) = (x0 + v·t)·e^(−10.9·t), v = the finger's speed; back over the edge it throws on

// MARK: - ScrollableState

/// Compose's ScrollScope: what a FlingBehavior (or `scroll { }`) scrolls through.
@MainActor
public protocol ScrollScope: AnyObject {
    /// Scrolls by `pixels` (positive = toward the end) through the nested-scroll chain; returns the
    /// amount consumed.
    func scrollBy(_ pixels: CGFloat) -> CGFloat
}

/// Compose's ScrollableState (`dispatchRawDelta`, `isScrollInProgress`, `canScrollForward/Backward`
/// come from Scrollable).
public typealias ScrollableState = Scrollable

/// Compose's `ScrollableState(consumeScrollDelta)`: the lambda gets the delta and returns what it used.
public final class DefaultScrollableState: ScrollableState, TakesTurns {
    let scrollMutex = MutatorMutex()
    let onDelta: LambdaBox<(CGFloat) -> CGFloat>
    private let progress = ScrollProgress()
    private let flinger = FlingAnimator()
    weak var clock: FrameClock?
    public internal(set) var canScrollForward = true
    public internal(set) var canScrollBackward = true

    public init(_ consumeScrollDelta: @escaping (CGFloat) -> CGFloat) { onDelta = LambdaBox(consumeScrollDelta) }
    init(box: LambdaBox<(CGFloat) -> CGFloat>) { onDelta = box }

    public func dispatchRawDelta(_ delta: CGFloat) -> CGFloat {
        if delta.isNaN { return 0 }
        let used = onDelta.fn(delta)
        lastScrolled.note(used)
        // A partial consumption means an edge was hit in that direction. On Android and Linux it can always scroll, as Compose's.
        #if !os(Android) && !os(Linux)
        if delta > 0 { canScrollForward = abs(used) >= abs(delta) * 0.5 } else if delta < 0 { canScrollBackward = abs(used) >= abs(delta) * 0.5 }
        if used != 0 { if delta > 0 { canScrollBackward = true } else { canScrollForward = true } }
        #endif
        return used
    }
    public func scrollBy(_ delta: CGFloat) { _ = dispatchRawDelta(delta) }
    public func fling(velocity: CGFloat) { flinger.start(velocity, clock: clock, target: self) }
    public func stopFling() { flinger.stop() }
    public var isScrollInProgress: Bool { progress.state.value }
    private let lastScrolled = LastScrolled()
    public var lastScrolledForward: Bool { lastScrolled.forward.value }
    public var lastScrolledBackward: Bool { lastScrolled.backward.value }
    public func setScrollInProgress(_ active: Bool) { if active { progress.begin() } else { progress.end() } }

    @MainActor public func animateScrollBy(_ delta: CGFloat) async { await animateScroll(self, by: delta, clock: clock) }
}

package final class RawScrollScope: ScrollScope {
    let target: Scrollable
    package init(_ t: Scrollable) { target = t }
    package func scrollBy(_ pixels: CGFloat) -> CGFloat { target.dispatchRawDelta(pixels) }
}

/// Compose's `rememberScrollableState { delta -> consumed }`.
public func rememberScrollableState(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                    _ consumeScrollDelta: @escaping (CGFloat) -> CGFloat) -> DefaultScrollableState {
    let box = memoLambda(file, line, column, consumeScrollDelta)
    let s = remember(file: file, line: line, column: column) { DefaultScrollableState(box: box) }
    if s.clock == nil { s.clock = Composer.current?.composition.recomposer?.frameClock }
    return s
}

// MARK: - FlingBehavior

/// Compose's FlingBehavior: performs a fling and returns the velocity left over.
public protocol FlingBehavior {
    @MainActor func performFling(_ scope: ScrollScope, initialVelocity: CGFloat, clock: FrameClock?) async -> CGFloat
}

/// Host frame times are display-link target timestamps on the CACurrentMediaTime clock.
@inline(__always) func flingClockNow() -> Int64 { Int64(CACurrentMediaTime() * 1_000_000_000) }
/// Start an animation at the release time when the frame clock is the host's (the first frame is at most
/// ~100 ms later); a synthetic clock (tests) starts at its first frame.
@inline(__always) func flingStartTime(released: Int64, firstFrame: Int64) -> Int64 {
    let d = firstFrame - released
    return d > 0 && d < 100_000_000 ? released : firstFrame
}

/// A damped harmonic oscillator toward 0: x'' = −ω²x − 2ζωx'. Closed form for every damping regime.
public struct DampedSpring: Equatable {
    public var omega: CGFloat
    public var zeta: CGFloat
    public init(omega: CGFloat, zeta: CGFloat) { self.omega = omega; self.zeta = zeta }

    /// Position and velocity at time t, starting at x0 with velocity v0.
    public func state(x0: CGFloat, v0: CGFloat, t: CGFloat) -> (x: CGFloat, v: CGFloat) {
        let w = omega, z = zeta
        if abs(z - 1) < 1e-4 {
            let e = exp(-w * t), b = v0 + w * x0
            return ((x0 + b * t) * e, (b - w * (x0 + b * t)) * e)
        } else if z > 1 {
            let s = (z * z - 1).squareRoot()
            let r1 = -w * (z - s), r2 = -w * (z + s)
            let a = (v0 - r2 * x0) / (r1 - r2), b = x0 - a
            let e1 = exp(r1 * t), e2 = exp(r2 * t)
            return (a * e1 + b * e2, a * r1 * e1 + b * r2 * e2)
        } else {
            let wd = w * (1 - z * z).squareRoot()
            let e = exp(-z * w * t)
            let c = x0, d = (v0 + z * w * x0) / wd
            let x = e * (c * cos(wd * t) + d * sin(wd * t))
            let v = -z * w * x + e * (-c * wd * sin(wd * t) + d * wd * cos(wd * t))
            return (x, v)
        }
    }
}

/// UIScrollView.DecelerationRate as a fling.
public struct DecayFlingBehavior: FlingBehavior {
    public enum DecelerationRate: Equatable {
        case normal, fast, custom(perMillisecond: Double)
        public static let Normal = DecelerationRate.normal, Fast = DecelerationRate.fast
        /// Friction k for v(t) = v0·e^(−kt).
        var friction: CGFloat {
            switch self {
            case .normal: return CGFloat(-log(0.998) * 1000)
            case .fast: return CGFloat(-log(0.99) * 1000)
            case .custom(let r): return CGFloat(-log(r) * 1000)
            }
        }
    }
    public var rate: DecelerationRate
    public init(rate: DecelerationRate = .normal) { self.rate = rate }

    @MainActor
    public func performFling(_ scope: ScrollScope, initialVelocity: CGFloat, clock: FrameClock?) async -> CGFloat {
        guard abs(initialVelocity) > 1, let clock else { return initialVelocity }
        let k = rate.friction
        var v = initialVelocity
        var last: Int64?
        let released = flingClockNow()
        while !Task.isCancelled {
            let now = await clock.awaitFrame()
            guard !Task.isCancelled else { return 0 }          // caught: not one more step
            // UIScrollView decelerates from the moment of release: the first frame already moves by the
            // time that has passed (no standing-still frame between finger-up and the fling).
            if last == nil { last = flingStartTime(released: released, firstFrame: now) }
            if let l = last, now > l {
                // Real elapsed time (exact integral, so a late frame catches up instead of losing distance).
                let dt = min(CGFloat(now - l) / 1e9, 0.25)
                let decay = exp(-k * dt)
                let delta = v * (1 - decay) / k                // exact integral of v0·e^(−kt)
                let used = scope.scrollBy(delta)
                if abs(delta - used) > 0.5 {
                    // Hit an edge mid-frame: hand over the velocity at the moment of contact (for exponential
                    // decay, v(s) = v0 − k·s), so the bounce carries UIScrollView's momentum into the stretch.
                    return v - k * used
                }
                v *= decay
            }
            last = now
            if abs(v) < 10 { return 0 }
        }
        return 0
    }
}

#if os(Android) || os(Linux)
/// Android's fling: the platform's spline curve at the screen's real density.
public struct AndroidFlingBehavior: FlingBehavior {
    nonisolated(unsafe) public static var density: CGFloat = 1
    public init() {}
    @MainActor
    public func performFling(_ scope: ScrollScope, initialVelocity: CGFloat, clock: FrameClock?) async -> CGFloat {
        guard abs(initialVelocity) > 1, let clock else { return initialVelocity }
        let d = Self.density, spec = SplineBasedFloatDecayAnimationSpec(density: Float(d)), v0 = Float(initialVelocity * d)
        let duration = spec.getDurationNanos(initialValue: 0, initialVelocity: v0)
        var start: Int64?, last: CGFloat = 0
        while !Task.isCancelled {
            let now = await clock.awaitFrame()
            guard !Task.isCancelled else { return 0 }          // caught: not one more step
            if start == nil { start = now }
            let t = now - start!
            let x = CGFloat(spec.getValueFromNanos(t, initialValue: 0, initialVelocity: v0)) / d
            let used = scope.scrollBy(x - last)
            if abs(x - last - used) * d > 0.5 { return CGFloat(spec.getVelocityFromNanos(t, initialValue: 0, initialVelocity: v0)) / d }
            last = x
            if t >= duration { return 0 }
        }
        return 0
    }
}

#endif
/// Compose's ScrollableDefaults.
public enum ScrollableDefaults {
    /// Whether a scrollable's deltas run against the finger.
    public static func reverseDirection(layoutDirection: LayoutDirection, orientation: Orientation, reverseScrolling: Bool) -> Bool {
        (layoutDirection == .rtl && orientation != .vertical) == reverseScrolling
    }
#if os(Android) || os(Linux)
    @MainActor public static func flingBehavior() -> FlingBehavior { AndroidFlingBehavior() }
#else
    @MainActor public static func flingBehavior() -> FlingBehavior { DecayFlingBehavior() }
#endif
    /// Compose's `overscrollEffect()`: the platform's, the rubber band on Apple and the stretch on Android.
    public static func overscrollEffect() -> OverscrollEffect { defaultOverscrollFactory()?.createOverscrollEffect() ?? FactoryOverscrollEffect.shared }
}

// MARK: - Overscroll

/// Compose's OverscrollEffect (1.7 API).
public protocol OverscrollEffect: AnyObject {
    /// Wraps a scroll: `performScroll` scrolls (and nests) and returns what it consumed.
    func applyToScroll(_ delta: CGFloat, source: NestedScrollSource, performScroll: (CGFloat) -> CGFloat) -> CGFloat
    /// Wraps a fling: `performFling` flings and returns the velocity left over.
    @MainActor func applyToFling(_ velocity: CGFloat, performFling: @MainActor (CGFloat) async -> CGFloat) async
    /// The same for a scroll of both ways at once (`scrollable2D`). An effect written for one way lets it pass.
    func applyToScroll(_ delta: CGPoint, source: NestedScrollSource, performScroll: (CGPoint) -> CGPoint) -> CGPoint
    /// The same for its fling.
    @MainActor func applyToFling(_ velocity: Velocity, performFling: @MainActor (Velocity) async -> Velocity) async
    var isInProgress: Bool { get }
    /// Content translation along the scroll axis (positive = toward the end of the content's
    /// coordinate space, i.e. down/right). Read in placement: observable.
    var displacement: CGFloat { get }
    /// Compose's `OverscrollEffect.node`: an effect of the app's own draws with this node, on the element of
    /// `Modifier.overscroll`. nil: what it shows is `displacement`.
    var node: ModifierNode? { get }
}

public extension OverscrollEffect {
    var node: ModifierNode? { nil }
    func applyToScroll(_ delta: CGPoint, source: NestedScrollSource, performScroll: (CGPoint) -> CGPoint) -> CGPoint { performScroll(delta) }
    @MainActor func applyToFling(_ velocity: Velocity, performFling: @MainActor (Velocity) async -> Velocity) async { _ = await performFling(velocity) }
}

/// SwiftUI's `ScrollBounceBehavior`: whether a scroll container rubber-bands when its content fits.
public enum ScrollBounceBehavior: Equatable {
    /// SwiftUI/UITableView default: vertical scroll views always bounce (content can be pushed off screen
    /// and springs back even when it fits); horizontal ones only when the content overflows.
    case automatic
    /// Always bounce (`alwaysBounceVertical/Horizontal = true`).
    case always
    /// Bounce only when the content is larger than the viewport.
    case basedOnSize
}

/// UIScrollView's rubber band: resisted pull past an edge while dragging, a critically damped bounce
/// on release or when a fling hits an edge. Whether it bounces when the content fits follows
/// `bounceBehavior` (default: always for vertical, as UITableView and SwiftUI's ScrollView).
public final class IOSOverscrollEffect: OverscrollEffect {
    /// Default for every scroll container (`ScrollBounceBehavior.automatic`).
    public static var defaultBounceBehavior = ScrollBounceBehavior.automatic
    public var bounceBehavior: ScrollBounceBehavior? = nil
    /// The scroll axis (set by verticalScroll/horizontalScroll and lazy lists).
    var isVertical: () -> Bool = { true }
    var bounces: Bool {
        switch bounceBehavior ?? Self.defaultBounceBehavior {
        case .always: return true
        case .basedOnSize: return canScroll()
        case .automatic: return isVertical() || canScroll()
        }
    }
    /// Raw (unresisted) pull distance in scroll units: negative past the start, positive past the end.
    package private(set) var raw: CGFloat = 0
    let displacementState = mutableStateOf(CGFloat(0))
    weak var clock: FrameClock?
    /// Viewport length along the axis (the rubber band's d).
    var viewport: () -> CGFloat = { 800 }
    /// Whether the content is scrollable at all.
    var canScroll: () -> Bool = { true }
    @WeakNode var layoutNode: LayoutNode?
    private var token = 0
    private var animating = false
    public static let rubberBandCoefficient: CGFloat = 0.55
    /// What a page past its edge does, measured on UIScrollView (iOS 26, within 0.15 pt): x(t) = (x0 + v·t)·e^(−rate·t).
    /// x0 is the stretch, v the speed it was let go or ran into the edge with. Let go while pulling out, it first goes further;
    /// thrown back in, it crosses the edge at v·e^(−rate·t) and goes on as a normal throw.
    public static var edgeRate: CGFloat = 10.9
    /// Zoomed content (Zoomable).
    public static var releaseSpring = DampedSpring(omega: 42.5, zeta: 2.65)
    public static var edgeSpring = DampedSpring(omega: 10.75, zeta: 1.0)

    public init() {}

    public var displacement: CGFloat { displacementState.value }
    public var isInProgress: Bool { raw != 0 || animating }

    static func rubberBand(_ x: CGFloat, _ d: CGFloat, c: CGFloat = rubberBandCoefficient) -> CGFloat {
        return (1 - 1 / (abs(x) * c / d + 1)) * d * (x < 0 ? -1 : 1)
    }
    static func inverseRubberBand(_ a: CGFloat, _ d: CGFloat) -> CGFloat {
        let m = min(abs(a), d * 0.999)
        return (d / rubberBandCoefficient) * (1 / (1 - m / d) - 1) * (a < 0 ? -1 : 1)
    }

    private func setAmount(_ amount: CGFloat) {
        // amount > 0 = past the end → content moves toward the start (negative displacement).
        let disp = -amount
        if displacementState.untrackedValue != disp { displacementState.value = disp; layoutNode?.requestLayout() }
    }

    public func applyToScroll(_ delta: CGFloat, source: NestedScrollSource, performScroll: (CGFloat) -> CGFloat) -> CGFloat {
        if source == .userInput, animating { token += 1; animating = false }
        var d = delta, consumed: CGFloat = 0
        // Pulling back toward the content first relaxes the stretch.
        if raw != 0, (d > 0) != (raw > 0) {
            let r = (d > 0 ? 1 : -1) * min(abs(d), abs(raw))
            raw += r; d -= r; consumed += r
        }
        if d != 0 {
            let used = performScroll(d)
            consumed += used
            let left = d - used
            // Only a real rest stretches. A page caught mid-flight sits at a fraction, and adding the finger's points to it leaves
            // 1e-14 over: taken for a stretch, the release then sprang back from nothing instead of throwing the page.
            if abs(left) > 1e-3, source == .userInput, bounces {
                raw += left; consumed += left
            }
        }
        setAmount(raw == 0 ? 0 : Self.rubberBand(raw, max(1, viewport())))
        return consumed
    }

    @MainActor
    public func applyToFling(_ velocity: CGFloat, performFling: @MainActor (CGFloat) async -> CGFloat) async {
        var speed = velocity
        if raw != 0 {
            speed = await settle(from: Self.rubberBand(raw, max(1, viewport())), velocity: velocity)
            guard speed != 0 else { return }
        }
        let left = await performFling(speed)
        if abs(left) > 50, canScroll() {   // a fling only hits an edge if there is somewhere to scroll
            // A fling that hits the edge carries on into the stretch and bounces back.
            _ = await settle(from: 0, velocity: left)
        }
    }

    /// Position and speed `t` seconds after letting go at `x0` past the edge.
    static func pastEdge(_ x0: CGFloat, _ v: CGFloat, _ t: CGFloat) -> (x: CGFloat, v: CGFloat) {
        let e = exp(-edgeRate * t), x = (x0 + v * t) * e
        return (x, v * e - edgeRate * x)
    }

    /// Back to the edge. Returns the speed left when it crosses into the content, 0 when it comes to rest or is caught.
    @MainActor
    private func settle(from x0: CGFloat, velocity v0: CGFloat) async -> CGFloat {
        guard let clock else { raw = 0; setAmount(0); return 0 }
        let crossing = x0 != 0 && (v0 > 0) != (x0 > 0) && v0 != 0 ? -x0 / v0 : .infinity
        token += 1
        let my = token
        animating = true
        defer { if my == token { animating = false } }
        var start: Int64?
        let released = flingClockNow()
        while !Task.isCancelled, my == token {
            let now = await clock.awaitFrame()
            guard my == token, !Task.isCancelled else { return 0 }
            // The spring starts at release (or edge contact), not at the next frame.
            if start == nil { start = flingStartTime(released: released, firstFrame: now) }
            let t = CGFloat(now - start!) / 1e9
            if t >= crossing {
                raw = 0; setAmount(0)
                return v0 * exp(-Self.edgeRate * crossing)
            }
            let (x, v) = Self.pastEdge(x0, v0, t)
            raw = Self.inverseRubberBand(x, max(1, viewport()))
            setAmount(x)
            if abs(x) < 0.25 && abs(v) < 5 && t > 0.05 { break }
        }
        if my == token, !Task.isCancelled { raw = 0; setAmount(0) }
        return 0
    }

    /// Stops a bounce and settles (a new touch, or programmatic scroll).
    func stop() { token += 1; animating = false }
    /// Back at the edge at once: nobody sees it.
    func rest() { stop(); raw = 0; setAmount(0) }
}

/// A nested-scroll parent that moves with the rubber band of the list inside it (a large title).
package protocol OverscrollFollower: AnyObject {
    @MainActor func follow(_ effect: IOSOverscrollEffect)
}

/// Compose's `Modifier.overscroll(effect)`: draws the effect (here: translates the content).
struct OverscrollElement: ModifierNodeElement {
    let effect: OverscrollEffect
    let vertical: Bool
    static func == (a: Self, b: Self) -> Bool { isSameOverscroll(a.effect, b.effect) && a.vertical == b.vertical }
    func create() -> OverscrollNode { let n = OverscrollNode(); update(n); return n }
    func update(_ node: OverscrollNode) { node.effect = effect; node.vertical = vertical }
}
final class OverscrollNode: ModifierNode, LayoutModifierNode {
    var effect: OverscrollEffect?
    var vertical = true
    override func onAttach() { effect?.bounce?.layoutNode = owner }
    func measure(_ measurable: Measurable, _ c: Constraints) -> MeasureResult {
        let p = measurable.measure(c)
        let eff = effect
        let vertical = self.vertical
        return layout(p.width, p.height) { _ in
            let d = eff?.displacement ?? 0                 // read in placement: relayout only
            p.place(x: vertical ? 0 : d, y: vertical ? d : 0)
        }
    }
}

public extension Modifier {
    __consuming func overscroll(_ effect: OverscrollEffect?, orientation: Orientation = .vertical) -> Modifier {
        // One made without its visual effect shows nothing.
        guard let effect = effect?.shown else { return self }
        if effect.node != nil { return then(OverscrollNodeElement(effect: effect)) }
        let m = then(OverscrollElement(effect: effect, vertical: orientation == .vertical))
        // One that bends its content needs a layer of its own.
        return effect is LayerOverscrollEffect ? m.graphicsLayer(GraphicsLayerScope()) : m
    }
}

/// Compose's OverscrollModifierNode: the effect's own node, on this element.
struct OverscrollNodeElement: ModifierNodeElement {
    let effect: OverscrollEffect
    static func == (a: Self, b: Self) -> Bool { isSameOverscroll(a.effect, b.effect) }
    func create() -> OverscrollHostNode { let n = OverscrollHostNode(); n.host(effect.node); return n }
    func update(_ n: OverscrollHostNode) { n.host(effect.node) }
    func inspectableProperties(_ info: inout InspectorInfo) { info.name = "overscroll"; info.properties = [("overscrollEffect", effect)] }
}
final class OverscrollHostNode: DelegatingNode {
    private var hosted: ModifierNode?
    func host(_ n: ModifierNode?) {
        guard n !== hosted else { return }
        if let hosted { undelegate(hosted) }
        hosted = nil
        // A node draws on one element only: one that is in use stays where it is.
        if let n, !n.isAttached, n.delegatingParent == nil { hosted = delegate(n) }
    }
}

// MARK: - Modifier.scrollable

struct ScrollableElement: ModifierNodeElement {
    let state: Scrollable
    let vertical: Bool
    let enabled: Bool
    let reverseDirection: Bool
    let flingBehavior: FlingBehavior?
    let overscrollEffect: OverscrollEffect?
    let interactionSource: MutableInteractionSource?
    var bringIntoViewSpec: BringIntoViewSpec? = nil
    static func == (a: Self, b: Self) -> Bool {
        a.state === b.state && a.vertical == b.vertical && a.enabled == b.enabled && a.reverseDirection == b.reverseDirection
            && isSameOverscroll(a.overscrollEffect, b.overscrollEffect) && a.interactionSource === b.interactionSource && same(a.flingBehavior, b.flingBehavior)
            && sameSpec(a.bringIntoViewSpec, b.bringIntoViewSpec)
    }
    /// The same object; a value counts as changed.
    // A class by identity; a value counts as changed.
    private static func sameSpec(_ a: BringIntoViewSpec?, _ b: BringIntoViewSpec?) -> Bool {
        guard let a, let b else { return a == nil && b == nil }
        return (a as AnyObject) === (b as AnyObject)
    }
    private static func same(_ a: FlingBehavior?, _ b: FlingBehavior?) -> Bool {
        guard let a, let b else { return a == nil && b == nil }
        return (a as AnyObject) === (b as AnyObject)
    }
    func create() -> ScrollableModifierNode { let n = ScrollableModifierNode(); update(n); return n }
    func update(_ node: ScrollableModifierNode) {
        node.state = state; node.vertical = vertical; node.enabled = enabled; node.reverse = reverseDirection
        node.flingBehavior = flingBehavior; node.overscroll = overscrollEffect; node.interactionSource = interactionSource
        node.bringIntoViewSpec = bringIntoViewSpec
    }
}

/// Found by the host's hit test; `target` is what a finger moves.
final class ScrollableModifierNode: ModifierNode, SemanticsModifierNode, KeyInputModifierNode, MeasuredSizeAwareModifierNode {
    private var size = CGSize.zero
    func onRemeasured(_ size: CGSize) {
        #if os(Android) || os(Linux)
        viewportMeasured(self.size, size)
        #endif
        self.size = size
    }
    #if os(Android) || os(Linux)
    /// Compose's ContentInViewNode.onRemeasured: the focused element stays in view when the viewport shrinks.
    private func viewportMeasured(_ previous: CGSize, _ size: CGSize) {
        guard enabled, vertical ? size.height < previous.height : size.width < previous.width, let node = owner,
              let k = node.slots.firstIndex(where: { $0?.custom?.flattened.contains { $0 === self } == true }) else { return }
        assumeMainActor {
            ContentInViewScrolls.viewportShrank(target, at: node, vertical: vertical, reverse: !reverse, from: previous, to: size,
                                                viewport: { [weak node] in node?.elementRect(k) ?? .zero })
        }
    }
    #endif
    /// TalkBack and VoiceOver scroll it.
    func applySemantics(_ receiver: SemanticsPropertyReceiver) {
        guard enabled else { return }
        // Where the state counts the finger's way, down on the screen is less of it.
        if !reverse { receiver.scrollMirrored = true }
        receiver.scrollBy { [weak self] dx, dy in
            guard let self else { return false }
            // The amount reaches the state as given (Compose's semanticsScrollBy reverses it twice).
            return self.scrollThroughParents((self.reverse ? 1 : -1) * (self.vertical ? dy : dx)) != 0
        }
    }
    /// A scroll no finger drives, through the nested scroll parents as a drag goes. `x` is toward the end; returns what was used.
    private func scrollThroughParents(_ x: CGFloat) -> CGFloat {
        let vertical = vertical
        let above = owner.map { ScrollChainEntry.ancestors(of: $0, below: self) }?.filter {
            if case .scrollable(_, let v) = $0 { return v == vertical } else { return true }
        } ?? []
        let finger = { (v: CGFloat) in vertical ? CGPoint(x: 0, y: -v) : CGPoint(x: -v, y: 0) }
        let p = ScrollChainEntry.preScroll(above, finger(x), .userInput), pre = -(vertical ? p.y : p.x)
        let own = target.dispatchRawDelta(x - pre)
        let q = ScrollChainEntry.postScroll(above, consumed: finger(own), available: finger(x - pre - own), .userInput)
        return pre + own - (vertical ? q.y : q.x)
    }
    /// PageUp and PageDown move by what shows.
    func onKeyEvent(_ event: KeyEvent) -> Bool {
        guard enabled, event.key == .PageDown || event.key == .PageUp, event.type == .keyDown, !event.isCtrlPressed else { return false }
        let mutex = (target as? TakesTurns)?.scrollMutex
        let turn = mutex?.take(.userInput)
        if mutex != nil, turn == nil { return true }
        let page = vertical ? size.height : size.width
        _ = scrollThroughParents(event.key == .PageUp ? -page : page)
        mutex?.end(turn)
        return true
    }

    var state: Scrollable?
    var vertical = true
    var enabled = true
    var reverse = false
    var flingBehavior: FlingBehavior?
    var overscroll: OverscrollEffect?
    var interactionSource: MutableInteractionSource?
    var bringIntoViewSpec: BringIntoViewSpec?
    private(set) lazy var target: Scrollable = NodeScrollable(self)
}

/// The node's state with the node's options. The state counts the way the finger goes (down is positive), or with `reverseDirection` the
/// way the content does.
final class NodeScrollable: TakesTurns {
    /// Gone when the modifier left the tree: a fling that still runs scrolls nothing then, and ends.
    private(set) weak var node: ScrollableModifierNode?
    init(_ n: ScrollableModifierNode) { node = n }
    private let own = MutatorMutex()
    private var s: Scrollable? { node?.state }
    var scrollMutex: MutatorMutex { (s as? TakesTurns)?.scrollMutex ?? own }
    var flips: Bool { !(node?.reverse ?? false) }
    private var sign: CGFloat { flips ? -1 : 1 }
    func scrollBy(_ delta: CGFloat) { s?.scrollBy(sign * delta) }
    func dispatchRawDelta(_ delta: CGFloat) -> CGFloat { sign * (s?.dispatchRawDelta(sign * delta) ?? 0) }
    func fling(velocity: CGFloat) { s?.fling(velocity: sign * velocity) }
    func stopFling() { s?.stopFling() }
    var canScrollForward: Bool { (flips ? s?.canScrollBackward : s?.canScrollForward) ?? false }
    var canScrollBackward: Bool { (flips ? s?.canScrollForward : s?.canScrollBackward) ?? false }
    func setScrollInProgress(_ active: Bool) { s?.setScrollInProgress(active) }
    var isScrollInProgress: Bool { s?.isScrollInProgress ?? false }
}

public extension Modifier {
    /// Compose's `Modifier.scrollable(state, orientation, enabled, reverseDirection, flingBehavior,
    /// interactionSource, overscrollEffect)`. Deltas arrive through the nested-scroll chain.
    __consuming func scrollable(_ state: Scrollable, orientation: Orientation, enabled: Bool = true, reverseDirection: Bool = false,
                    flingBehavior: FlingBehavior? = nil, interactionSource: MutableInteractionSource? = nil,
                    overscrollEffect: OverscrollEffect? = nil, bringIntoViewSpec: BringIntoViewSpec? = nil) -> Modifier {
        focusGroup().then(ScrollableElement(state: state, vertical: orientation == .vertical, enabled: enabled,
                               reverseDirection: reverseDirection, flingBehavior: flingBehavior,
                               overscrollEffect: overscrollEffect, interactionSource: interactionSource, bringIntoViewSpec: bringIntoViewSpec))
    }
}

// MARK: - The chain the host drives

/// UIScrollView's quick flicks in a row: the first three throw the page as fast as the finger, each one after that adds
/// `points the finger moved × (number − 2) / 480` to a factor on the speed. The next touch must come within a second, on the page
/// that still moves, and the finger must do 600 pt/s in its last sample, the same way; anything else (a tap, a slow drag, a
/// longer pause) starts over. Measured on iOS 26.5 with `ScrollShadow` (`testPausesCompose`): 576 pt/s and 1.03 s don't
/// count, 612 pt/s and 0.96 s do.
struct FlickSeries {
    /// Below this a page let go stays where it is.
    static let slowest: CGFloat = 250
    static let quick: CGFloat = 600, pause: CFTimeInterval = 1
    private(set) var count = 0
    private(set) var factor: CGFloat = 1
    private var target: ObjectIdentifier?
    private var speed: CGFloat = 0, thrown: CFTimeInterval = 0, goesOn = false

    /// A finger landed: on the page that was thrown last, if `id` is it, or on something at rest (nil).
    mutating func touched(_ id: ObjectIdentifier?, at now: CFTimeInterval) {
        goesOn = id != nil && id == target && now - thrown < Self.pause
    }

    /// The finger throws the page at `velocity` after moving it by `points`, `last` its speed at the very end: the speed it leaves with.
    mutating func thrown(_ id: ObjectIdentifier, velocity: CGFloat, last: CGFloat, points: CGFloat, at now: CFTimeInterval) -> CGFloat {
        guard abs(last) >= Self.quick else { self = FlickSeries(); return velocity }
        if !goesOn || id != target || (speed > 0) != (velocity > 0) { self = FlickSeries(); target = id }
        goesOn = false
        count += 1
        if count > 3 { factor += abs(points) * CGFloat(count - 2) / 480 }
        speed = velocity * factor; thrown = now
        return speed
    }
}

/// One gesture's scroll chain: entries innermost first (the scrollable under the finger, then every
/// connection and same-axis scrollable above it).
@MainActor
final class ScrollChain: ScrollScope {
    let entries: [ScrollChainEntry]
    let vertical: Bool
    let target: Scrollable
    let overscroll: OverscrollEffect?
    let flingBehavior: FlingBehavior
    let interactionSource: MutableInteractionSource?
    weak var clock: FrameClock?
    private var source: NestedScrollSource = .userInput
    private var drag: DragInteraction.Start?
    var flingTask: Task<Void, Never>?
    private var releases = 0
    private var turn: MutatorMutex.Turn?
    /// Something the finger may not interrupt scrolls it.
    private var refused = false

    /// Running flings by scrollable, so a new touch stops them (UIScrollView catch).
    static var running: [ObjectIdentifier: ScrollChain] = [:]
    /// Quick flicks in a row (one finger, so one series).
    static var flicks = FlickSeries()
    /// All scrolling so far, points (`ScrollShadow` compares it with a UIScrollView's).
    static var traveled: CGFloat = 0
    /// Where the finger is, for an effect that follows it (Android's glow).
    nonisolated(unsafe) static var pointer: CGPoint?
    /// A mouse wheel stops at the end (Compose's MouseWheelScrollable).
    var isMouseWheel = false
    /// The wheel's or a trackpad's: no drag for the interaction source, and over when something else takes the scroll mutex.
    var isNonTouch = false
    /// The bounce decides by itself (`bounceBehavior`); any other effect is only for content that scrolls (Compose's shouldDispatchOverscroll).
    private var activeOverscroll: OverscrollEffect? {
        // A wheel stretches nothing; what is stretched already it may still pull back.
        if isMouseWheel, overscroll?.isInProgress != true { return nil }
        guard let overscroll, overscroll.bounce == nil else { return overscroll }
        return !isMouseWheel && (target.canScrollForward || target.canScrollBackward || overscroll.isInProgress) ? overscroll : nil
    }

    init?(entries: [ScrollChainEntry], vertical: Bool, clock: FrameClock?) {
        guard let t = entries.first?.asScrollable else { return nil }
        self.entries = entries; self.vertical = vertical; target = t; self.clock = clock
        parents = Array(entries.dropFirst())
        let options = ScrollChain.options(for: t)
        overscroll = options.overscroll
#if os(Android) || os(Linux)
        flingBehavior = options.fling ?? AndroidFlingBehavior()
#else
        flingBehavior = options.fling ?? DecayFlingBehavior()
#endif
        interactionSource = options.source
        overscroll?.bounce?.clock = clock
    }

    private static func options(for s: Scrollable) -> (overscroll: OverscrollEffect?, fling: FlingBehavior?, source: MutableInteractionSource?) {
        let s = (s as? MirroredScrollable)?.base ?? s
        if let r = s as? NodeScrollable { return (r.node?.overscroll, r.node?.flingBehavior, r.node?.interactionSource) }
        if let st = s as? ScrollState { return (st.activeOverscroll, st.flingBehavior, st.internalInteractionSource) }
        if let l = s as? LazyListState { return (l.activeOverscroll, l.flingBehavior, l.internalInteractionSource) }
        return (nil, nil, nil)
    }

    /// The chain around the target, made once: asked for twice with every delta.
    private let parents: [ScrollChainEntry]
    private func offset(_ d: CGFloat) -> CGPoint { vertical ? CGPoint(x: 0, y: -d) : CGPoint(x: -d, y: 0) }   // finger direction
    private func axis(_ p: CGPoint) -> CGFloat { -(vertical ? p.y : p.x) }

    /// Stops flings on every scrollable in this chain (a touch landed).
    func begin() {
        for e in entries {
            guard let s = e.asScrollable else { continue }
            ScrollChain.running[s.scrollKey]?.cancel()
            BringIntoViewScrolls.cancel(s)                      // the finger wins over bring-into-view
            s.stopFling()
        }
        if let bounce = overscroll?.bounce {
            bounce.stop()
            if vertical {
                for case .connection(let c) in entries { (c as? OverscrollFollower)?.follow(bounce) }
            }
        }
        if let mutex {
            turn = mutex.take(.userInput)
            refused = turn == nil
        }
        target.setScrollInProgress(true)
        if let src = interactionSource, !isNonTouch { let d = DragInteraction.Start(); drag = d; src.emit(d) }
    }

    func cancel() { flingTask?.cancel(); flingTask = nil }

    /// `node` left the page: what still glides on it ends, as Compose's does with the scope of its scrollable node.
    static func left(_ node: LayoutNode) {
        for case .scrollable(let s, _) in node.ownScrollEntries(vertical: nil) {
            guard let chain = running[s.scrollKey] else { continue }
            chain.cancel()
            chain.overscroll?.bounce?.rest()
        }
    }

    private var mutex: MutatorMutex? { (target as? TakesTurns)?.scrollMutex }
    /// The target counts the other way: its fling behaviour gets the speed, and gives its distances, its own way.
    private var flips: Bool { target is MirroredScrollable || (target as? NodeScrollable)?.flips == true }
    private final class Flipped: ScrollScope {
        let scope: ScrollScope
        init(_ s: ScrollScope) { scope = s }
        func scrollBy(_ pixels: CGFloat) -> CGFloat { -scope.scrollBy(-pixels) }
    }

    /// A finger landed on a scrollable that is still moving: it stops right there, before the finger moves (UIScrollView;
    /// Compose's `startDragImmediately`). The caller then lets go or hands over to the drag that follows.
    static func hold(_ entries: [ScrollChainEntry], clock: FrameClock? = nil) -> ScrollChain? {
        let found = entries.lazy.compactMap({ $0.asScrollable.flatMap { running[$0.scrollKey] } }).first
        flicks.touched(found.map { $0.target.scrollKey }, at: CACurrentMediaTime())
        guard let moving = found else {
            // A stretch that is still springing back is caught too.
            for e in entries {
                guard case .scrollable(let s, let vertical) = e, let effect = options(for: s).overscroll as? LayerOverscrollEffect, effect.isInProgress,
                      let k = entries.firstIndex(where: { $0.asScrollable === s }),
                      let chain = ScrollChain(entries: Array(entries[k...]), vertical: vertical, clock: clock) else { continue }
                effect.hold(); chain.target.setScrollInProgress(true)
                return chain
            }
            return nil
        }
        moving.cancel()
        moving.target.stopFling()
        moving.overscroll?.bounce?.stop()
        moving.target.setScrollInProgress(true)
        return moving
    }
    /// The finger lifted without dragging: a stretched edge springs back and a pager settles; anything else stays.
    func letGo() { release(velocity: 0) }
    /// The finger drags on: the drag's own chain takes it from here.
    func handOver() { target.setScrollInProgress(false) }

    /// A drag (or wheel) delta: positive = toward the end.
    func dispatchDrag(_ d: CGFloat) {
        guard !refused, !(isNonTouch && turn?.isOver == true) else { return }
        source = .userInput
        _ = dispatch(d)
    }

    /// Compose's dispatch: pre-scroll (outermost first), then overscroll around (self + post-scroll).
    private func dispatch(_ d: CGFloat) -> CGFloat {
        let pre = axis(ScrollChainEntry.preScroll(parents, offset(d), source))
        let left = d - pre
        let perform: (CGFloat) -> CGFloat = { [self] x in
            let own = target.dispatchRawDelta(x)
            ScrollChain.traveled += own
            let rest = abs(x - own) < 1e-6 ? 0 : x - own          // rounding isn't leftover scroll
            // Compose tells the parents about consumed scroll too, also when nothing is left.
            guard own != 0 || rest != 0 else { return own }
            let post = axis(ScrollChainEntry.postScroll(parents, consumed: offset(own), available: offset(rest), source))
            return own + post
        }
        let used = activeOverscroll?.applyToScroll(left, source: source, performScroll: perform) ?? perform(left)
        return pre + used
    }

    func scrollBy(_ pixels: CGFloat) -> CGFloat { dispatch(pixels) }

    /// The finger lifted at `velocity` after dragging by `points`: quick flicks in a row add up, as on UIScrollView.
    /// Pagers and other flings that settle somewhere get the plain speed.
    /// Let go slower than 250 pt/s, UIScrollView stays where the finger left it: no drift.
    func flick(velocity: CGFloat, last: CGFloat, points: CGFloat) {
        if flingBehavior is DecayFlingBehavior, abs(velocity) < FlickSeries.slowest, overscroll?.isInProgress != true {
            ScrollChain.flicks = FlickSeries()
            return release(velocity: 0)
        }
        guard let decay = flingBehavior as? DecayFlingBehavior, decay.rate == .normal else { ScrollChain.flicks = FlickSeries(); return release(velocity: velocity) }
        release(velocity: ScrollChain.flicks.thrown(target.scrollKey, velocity: velocity, last: last, points: points, at: CACurrentMediaTime()))
    }

    /// Release with `velocity` (points/s, positive = toward the end).
    func release(velocity: CGFloat) {
        if let src = interactionSource, let d = drag { src.emit(DragInteraction.Stop(start: d)); drag = nil }
        let key = target.scrollKey
        ScrollChain.running[key] = self
        releases += 1
        mutex?.end(turn)
        turn = refused ? nil : mutex?.take(.default, cancel: { [weak self] in self?.cancel() })
        let turn = turn, mutex = mutex, velocity = refused ? 0 : velocity
        let mine = releases                              // caught and let go again: the first task ends after the second started
        flingTask = Task { @MainActor [self] in
            defer {
                target.setScrollInProgress(false)
                mutex?.end(turn)
                if mine == releases, ScrollChain.running[key] === self { ScrollChain.running[key] = nil }
            }
            source = .sideEffect
            let fingerV = vertical ? Velocity(0, -velocity) : Velocity(-velocity, 0)
            let preV = await ScrollChainEntry.preFling(parents, fingerV)
            let afterPre = velocity + (vertical ? preV.y : preV.x)       // consumed (finger) → scroll units
            let flingAndPost: @MainActor (CGFloat) async -> CGFloat = { [self] v in
                let left = flips ? -(await flingBehavior.performFling(Flipped(self), initialVelocity: -v, clock: clock))
                    : await flingBehavior.performFling(self, initialVelocity: v, clock: clock)
                guard !Task.isCancelled else { return left }
                let consumedV = vertical ? Velocity(0, -(v - left)) : Velocity(-(v - left), 0)
                let availV = vertical ? Velocity(0, -left) : Velocity(-left, 0)
                let post = await ScrollChainEntry.postFling(parents, consumed: consumedV, available: availV, clock: clock)
                return left + (vertical ? post.y : post.x)
            }
            if let overscroll = activeOverscroll {
                await overscroll.applyToFling(afterPre, performFling: flingAndPost)
            } else {
                _ = await flingAndPost(afterPre)
            }
        }
    }
}
#endif
