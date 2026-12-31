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

/// Anything the host can route pan/scroll-wheel deltas and flings to.
public protocol Scrollable: AnyObject {
    /// Positive scrolls toward the end.
    func scrollBy(_ delta: CGFloat)
    func fling(velocity: CGFloat)
    func stopFling()
    var canScrollForward: Bool { get }
    var canScrollBackward: Bool { get }
    /// Compose's `isScrollInProgress`: a drag, a fling or an animated scroll is running.
    var isScrollInProgress: Bool { get }
    /// The host reports drags; flings and animated scrolls report themselves.
    func setScrollInProgress(_ active: Bool)
    /// Compose's `dispatchRawDelta`: consumes `delta` (positive = toward the end) without nested
    /// scroll and returns what was used.
    func dispatchRawDelta(_ delta: CGFloat) -> CGFloat
    /// Which way the last scroll went (observable).
    var lastScrolledForward: Bool { get }
    var lastScrolledBackward: Bool { get }
}

public extension Scrollable {
    var isScrollInProgress: Bool { false }
    var lastScrolledForward: Bool { false }
    var lastScrolledBackward: Bool { false }
    /// Default: everything is consumed if the scrollable can move that way.
    func dispatchRawDelta(_ delta: CGFloat) -> CGFloat {
        guard delta != 0, delta > 0 ? canScrollForward : canScrollBackward else { return 0 }
        scrollBy(delta)
        return delta
    }
}

final class LastScrolled {
    let forward = mutableStateOf(false), backward = mutableStateOf(false)
    func note(_ delta: CGFloat) {
        if forward.untrackedValue != (delta > 0) { forward.value = delta > 0 }
        if backward.untrackedValue != (delta < 0) { backward.value = delta < 0 }
    }
}

/// A scrollable with a turn for each who scrolls it (Compose's `scroll(scrollPriority) { }`).
protocol TakesTurns: Scrollable {
    var scrollMutex: MutatorMutex { get }
}

/// What a finger moves: forward is to the right or down, whichever way the content counts (Compose's `ScrollableDefaults.reverseDirection`).
/// Content that starts at the other end is moved the other way.
final class MirroredScrollable: TakesTurns {
    let base: Scrollable
    private let own = MutatorMutex()
    init(_ base: Scrollable) { self.base = base }
    var scrollMutex: MutatorMutex { (base as? TakesTurns)?.scrollMutex ?? own }
    func scrollBy(_ delta: CGFloat) { base.scrollBy(-delta) }
    func dispatchRawDelta(_ delta: CGFloat) -> CGFloat { -base.dispatchRawDelta(-delta) }
    func fling(velocity: CGFloat) { base.fling(velocity: -velocity) }
    func stopFling() { base.stopFling() }
    var canScrollForward: Bool { base.canScrollBackward }
    var canScrollBackward: Bool { base.canScrollForward }
    var lastScrolledForward: Bool { base.lastScrolledBackward }
    var lastScrolledBackward: Bool { base.lastScrolledForward }
    func setScrollInProgress(_ active: Bool) { base.setScrollInProgress(active) }
    var isScrollInProgress: Bool { base.isScrollInProgress }
}

extension Scrollable {
    /// The same for a scrollable and its mirror.
    var scrollKey: ObjectIdentifier { ObjectIdentifier((self as? MirroredScrollable)?.base ?? self) }
}

public extension Scrollable {
    /// Compose's `scroll(scrollPriority) { scrollBy(…) }`: cancels what scrolls it now, and is not run while something of a higher
    /// priority does (a finger).
    @MainActor
    func scroll(_ scrollPriority: MutatePriority = .default, _ block: @escaping @MainActor (ScrollScope) async -> Void) async {
        // A lazy list not laid out yet has nothing to scroll (Compose's AwaitFirstLayoutModifier).
        await ((self as? MirroredScrollable)?.base as? LazyListState ?? self as? LazyListState)?.awaitFirstLayout()
        let mutex = (self as? TakesTurns)?.scrollMutex ?? MutatorMutex()
        await mutex.mutate(scrollPriority) { [self] in
            stopFling()                 // a fling holds no turn: it ends here, as Compose's would
            setScrollInProgress(true)
            defer { setScrollInProgress(false) }
            await block(RawScrollScope(self))
        }
    }
}

public extension Scrollable {
    /// Compose's `animateScrollBy(value, animationSpec)`: returns how much was scrolled.
    @MainActor @discardableResult
    func animateScrollBy(_ value: CGFloat, animationSpec: AnimationSpec) async -> CGFloat {
        var consumed: CGFloat = 0
        let clock = (self as? DefaultScrollableState)?.clock ?? (self as? LazyListState)?.clock ?? (self as? ScrollState)?.clock
        await scroll { scope in
            var previous: CGFloat = 0
            _ = await animateScalar(from: 0, to: value, velocity: 0, spec: animationSpec, clock: clock, isCurrent: { !Task.isCancelled }) { v in
                consumed += scope.scrollBy(v - previous); previous = v
            }
        }
        return consumed
    }
    /// Compose's suspending `scrollBy(value)`: waits its turn, unlike `scrollBy(_:)`, and returns how much was scrolled.
    @MainActor @discardableResult
    func scrollBy(value: CGFloat) async -> CGFloat {
        var consumed: CGFloat = 0
        await scroll { consumed = $0.scrollBy(value) }
        return consumed
    }
    /// Compose's `stopScroll(scrollPriority)`: ends the scroll that runs, unless it goes first.
    @MainActor func stopScroll(_ scrollPriority: MutatePriority = .default) async {
        await scroll(scrollPriority) { [self] _ in stopFling() }
    }
}

/// Shared "is a drag, fling or animated scroll running" flag (Compose's `isScrollInProgress`).
final class ScrollProgress {
    let state = mutableStateOf(false)
    private var sources = 0
    func begin() { sources += 1; if !state.untrackedValue { state.value = true } }
    func end() { sources = max(0, sources - 1); if sources == 0, state.untrackedValue { state.value = false } }
    func reset() { sources = 0; if state.untrackedValue { state.value = false } }
}

/// The scrollables a running `animateScroll` moves: code scrolling, which shows no indicator (UIScrollView).
@MainActor var codeScrolls = Set<ObjectIdentifier>()

/// Animates a scroll by `delta` with Compose's default spring (damping 1, stiffness 1500),
/// driven by the frame clock. Returns when settled or cancelled.
@MainActor
func animateScroll(_ target: Scrollable, by delta: CGFloat, clock: FrameClock?) async {
    guard delta != 0 else { return }
    let mutex = (target as? TakesTurns)?.scrollMutex ?? MutatorMutex()
    guard let turn = mutex.take(.default) else { return }       // a finger has it
    defer { mutex.end(turn) }
    guard let clock else { target.scrollBy(delta); return }
    let stiffness: CGFloat = 1500, damping: CGFloat = 2 * sqrt(1500)   // critically damped
    var position: CGFloat = 0, velocity: CGFloat = 0
    var last: Int64?
    let id = ObjectIdentifier(target)
    codeScrolls.insert(id)
    target.setScrollInProgress(true)
    defer { if !turn.isOver { codeScrolls.remove(id) }; target.setScrollInProgress(false) }   // one that was replaced leaves the mark to the new one
    while !Task.isCancelled {
        let now = await clock.awaitFrame()
        if Task.isCancelled || turn.isOver { return }               // cancelled while waiting: another scroll owns it now
        if let l = last {
            var dt = min(CGFloat(now - l) / 1e9, 1 / 30)
            while dt > 0 {                               // semi-implicit Euler in ≤4 ms steps
                let h = min(dt, 0.004)
                let force = -stiffness * (position - delta) - damping * velocity
                velocity += force * h
                let previous = position
                position += velocity * h
                target.scrollBy(position - previous)
                dt -= h
            }
        }
        last = now
        if abs(position - delta) < 0.5 && abs(velocity) < 1 {
            target.scrollBy(delta - position)
            return
        }
        let blocked = (velocity > 0 && !target.canScrollForward) || (velocity < 0 && !target.canScrollBackward)
        if blocked && last != nil && abs(position) > 0 { return }
    }
}

/// Exponential decay matching UIScrollView.DecelerationRate.normal (≈0.998 per ms), driven by the frame clock.
final class FlingAnimator {
    private var velocity: CGFloat = 0
    private var last: Int64?
    private var token = 0
    private let friction: CGFloat = 2.0

    private var running = false
    private weak var target: Scrollable?

    func start(_ v: CGFloat, clock: FrameClock?, target: Scrollable) {
        stop()
        guard abs(v) > 50, let clock else { target.setScrollInProgress(false); return }
        velocity = v
        last = nil
        running = true
        self.target = target
        schedule(clock, target, token)
    }

    func stop() {
        token += 1
        if running { running = false; target?.setScrollInProgress(false) }
    }

    private func finish() {
        if running { running = false; target?.setScrollInProgress(false) }
    }

    private func schedule(_ clock: FrameClock, _ target: Scrollable, _ t: Int) {
        clock.withFrameNanos { [weak self, weak clock, weak target] nanos in
            guard let self, let clock, let target, t == self.token else { return }
            if let l = self.last {
                let dt = min(CGFloat(nanos - l) / 1e9, 1 / 30)
                let decay = exp(-self.friction * dt)
                target.scrollBy(self.velocity * (1 - decay) / self.friction)   // exact integral of v0·e^(−kt)
                self.velocity *= decay
            }
            self.last = nanos
            let blocked = (self.velocity > 0 && !target.canScrollForward) || (self.velocity < 0 && !target.canScrollBackward)
            if abs(self.velocity) > 10 && !blocked { self.schedule(clock, target, t) } else { self.finish() }
        }
    }
}

/// Compose's ScrollState for verticalScroll/horizontalScroll. `value` is observable; content is placed
/// at -value inside a clip layer, and the content layer is not re-recorded while scrolling.
public final class ScrollState: Scrollable, TakesTurns {
    let scrollMutex = MutatorMutex()
    private weak var mirror: MirroredScrollable?
    package let valueState: MutableState<CGFloat>
    /// How far it goes, from the last layout. Observable; `limit` is the same without being observed.
    public var maxValue: CGFloat { _ = sizeChanges.value; return limit }
    var limit: CGFloat = .infinity
    /// Size of the visible area along the scroll axis, from the last layout.
    public private(set) var viewportSize: CGFloat = 0
    /// Counts the changes of the two above: a scroll bar reads it to follow content that grows.
    let sizeChanges = mutableStateOf(0)
    private let progress = ScrollProgress()
    @WeakNode var node: LayoutNode? {
        didSet {
            if clock == nil { clock = node.flatMap(ScrollState.findClock) }
            overscroll.layoutNode = node
        }
    }
    weak var clock: FrameClock? { didSet { overscroll.clock = clock } }
    private let flinger = FlingAnimator()
    /// Set by `verticalScroll/horizontalScroll(state, enabled, flingBehavior, reverseScrolling)`.
    var scrollEnabled = true
    var flingBehavior: FlingBehavior?
    /// What a finger drags the content with (Compose's interactionSource).
    let internalInteractionSource = MutableInteractionSource()
    public var interactionSource: InteractionSource { internalInteractionSource }
    var reverseScrolling = false
    /// iOS rubber band, applied in placement.
    var overscroll: IOSOverscrollEffect { (givenOverscroll as? IOSOverscrollEffect) ?? ends.bounce }
    /// The `overscrollEffect` of `verticalScroll` or `horizontalScroll`.
    private(set) var givenOverscroll: OverscrollEffect? = FactoryOverscrollEffect.shared
    func giveOverscroll(_ effect: OverscrollEffect?) {
        guard !isSameOverscroll(effect, givenOverscroll) else { return }
        givenOverscroll = effect
        if let bounce = effect?.bounce { connect(bounce) }
    }
    private func connect(_ bounce: IOSOverscrollEffect) {
        bounce.viewport = { [weak self] in self?.viewportSize ?? 0 }
        bounce.canScroll = { [weak self] in (self?.limit ?? 0) > 0 }
        bounce.layoutNode = node
        bounce.clock = clock
    }
    let ends = ContainerOverscroll()
    /// What the local factory gives this container.
    var activeOverscroll: OverscrollEffect? {
        let vertical = node?.scrollsVertically(self) ?? true
        guard givenOverscroll === FactoryOverscrollEffect.shared else {
            (givenOverscroll?.shown as? LayerOverscrollEffect)?.attach(to: node, layer: node?.scrollLayer(self), vertical: vertical)
            return givenOverscroll
        }
        return ends.effect(on: node, layer: node?.scrollLayer(self), vertical: vertical)
    }
    /// Current rubber-band displacement (positive = content pulled down/right past the start). SwiftMultiplatform extra.
    public var overscrollDisplacement: CGFloat {
        givenOverscroll === FactoryOverscrollEffect.shared ? ends.bounce.displacement : givenOverscroll?.displacement ?? 0
    }
    /// SwiftUI's `.scrollBounceBehavior(_:)` for this container (nil: `IOSOverscrollEffect.defaultBounceBehavior`).
    public var bounceBehavior: ScrollBounceBehavior? {
        get { overscroll.bounceBehavior } set { overscroll.bounceBehavior = newValue }
    }

    private let lastScrolled = LastScrolled()
    public var lastScrolledForward: Bool { lastScrolled.forward.value }
    public var lastScrolledBackward: Bool { lastScrolled.backward.value }

    public init(initial: CGFloat = 0) {
        valueState = mutableStateOf(initial)
        overscroll.viewport = { [unowned self] in viewportSize }
        overscroll.canScroll = { [unowned self] in limit > 0 }
    }

    public func dispatchRawDelta(_ delta: CGFloat) -> CGFloat {
        let before = valueState.untrackedValue
        set(before + delta)
        return valueState.untrackedValue - before
    }

    /// The start is at the bottom or the right.
    var isMirrored: Bool { reverseScrolling != (node.map { $0.layoutDirection == .rtl && !$0.scrollsVertically(self) } ?? false) }
    var onScreen: Scrollable {
        guard isMirrored else { return self }
        if let mirror { return mirror }
        let m = MirroredScrollable(self); mirror = m
        return m
    }

    public var value: CGFloat { valueState.value }
    /// Observable: they tell their readers only when the answer is another one.
    public var canScrollForward: Bool { forward.value }
    public var canScrollBackward: Bool { backward.value }
    private lazy var forward = derivedStateOf { [unowned self] in value < maxValue }
    private lazy var backward = derivedStateOf { [unowned self] in value > 0 }

    /// Ends a fling or an animation; does nothing while a finger scrolls.
    /// Returns how far it went.
    @discardableResult public func scrollTo(_ v: CGFloat) -> CGFloat {
        guard let turn = scrollMutex.take(.default) else { return 0 }
        stopFling()
        let before = valueState.untrackedValue
        set(v)
        scrollMutex.end(turn)
        return valueState.untrackedValue - before
    }

    /// Compose's suspending `scrollTo(value)`: waits its turn, unlike `scrollTo(_:)`, and returns how far it went.
    @MainActor @discardableResult public func scrollTo(value: CGFloat) async -> CGFloat {
        var moved: CGFloat = 0
        await scroll { [self] scope in moved = scope.scrollBy(value - valueState.untrackedValue) }
        return moved
    }

    func set(_ v: CGFloat) {
        let clamped = max(0, limit.isFinite ? min(v, limit) : v)   // never below zero, also before the first layout
        if clamped != valueState.untrackedValue {
            lastScrolled.note(clamped - valueState.untrackedValue)
            valueState.value = clamped
            node?.requestLayout()
        }
    }

    public func scrollBy(_ delta: CGFloat) { set(valueState.untrackedValue + delta) }
    public func fling(velocity: CGFloat) { flinger.start(velocity, clock: clock, target: self) }
    public func stopFling() { flinger.stop() }

    /// Observable: true while the user drags, a fling runs or `animateScrollTo` runs.
    public var isScrollInProgress: Bool { progress.state.value }
    public func setScrollInProgress(_ active: Bool) { if active { progress.begin() } else { progress.end() } }

    /// Spring-animates to `value` (Compose's default spring). Suspends until done.
    @MainActor
    public func animateScrollTo(_ value: CGFloat) async {
        stopFling()
        let target = max(0, limit.isFinite ? min(value, limit) : value)
        await animateScroll(self, by: target - valueState.untrackedValue, clock: clock)
    }

    /// Compose's `animateScrollTo(value, animationSpec)`.
    @MainActor
    public func animateScrollTo(_ value: CGFloat, animationSpec: AnimationSpec) async {
        stopFling()
        let from = valueState.untrackedValue, to = max(0, limit.isFinite ? min(value, limit) : value)
        var task: Task<Void, Never>?        // the turn cancels it: a finger that takes over ends the animation
        guard from != to, let turn = scrollMutex.take(.default, cancel: { task?.cancel() }) else { return }
        defer { scrollMutex.end(turn) }
        setScrollInProgress(true); defer { setScrollInProgress(false) }
        let running = Task { @MainActor in
            await animate(initialValue: Float(from), targetValue: Float(to), animationSpec: animationSpec) { v, _ in
                if !turn.isOver { self.set(CGFloat(v)) }
            }
        }
        task = running
        await withTaskCancellationHandler { await running.value } onCancel: { running.cancel() }
    }

    @MainActor
    public func animateScrollBy(_ delta: CGFloat) async {
        await animateScrollTo(valueState.untrackedValue + delta)
    }

    func setMax(_ m: CGFloat, viewport: CGFloat = 0) {
        let changed = limit != m || viewportSize != viewport
        #if os(Android) || os(Linux)
        if viewport < viewportSize { shrunk(to: viewport) }
        #endif
        limit = m
        viewportSize = viewport
        if changed { sizeChanges.value = sizeChanges.untrackedValue &+ 1 }
        if valueState.untrackedValue > m { valueState.value = m }
    }

    #if os(Android) || os(Linux)
    private func shrunk(to viewport: CGFloat) {
        let previous = viewportSize
        guard let node, let k = node.modifier.elements.firstIndex(where: {
            if case let .scroll(state, _) = $0 { return state === self } else { return false }
        }), case let .scroll(_, vertical) = node.modifier.elements[k] else { return }
        let size = { (length: CGFloat) in vertical ? CGSize(width: 0, height: length) : CGSize(width: length, height: 0) }
        assumeMainActor {
            ContentInViewScrolls.viewportShrank(onScreen, at: node, vertical: vertical, reverse: isMirrored, from: size(previous), to: size(viewport),
                                                viewport: { [weak node] in node?.elementRect(k) ?? .zero })
        }
    }
    #endif

    private static func findClock(_ n: LayoutNode) -> FrameClock? {
        var x: LayoutNode? = n
        while let c = x {
#if os(Android) || os(Linux)
            if let host = c.owner as? ComposeView { return host.recomposer.frameClock }
#else
            if let host = c.owner as? ComposeView { return host.recomposer.frameClock }
#endif
            x = c.parent
        }
        return nil
    }
}

/// Remembered and saveable: the offset survives the composition being recycled (lazy items, back stack).
public func rememberScrollState(initial: CGFloat = 0, file: StaticString = #fileID, line: UInt = #line,
                                column: UInt = #column) -> ScrollState {
    guard let c = Composer.current else { preconditionFailure("rememberScrollState outside composition") }
    let state = rememberSaveable(file: file, line: line, column: column) { ScrollState(initial: initial) }
    if state.clock == nil { state.clock = c.composition.recomposer?.frameClock }
    return state
}

public extension Modifier {
    /// Compose's `verticalScroll(state, enabled, flingBehavior, reverseScrolling)`. Bounces like UIScrollView.
    __consuming func verticalScroll(_ state: ScrollState, enabled: Bool = true, flingBehavior: FlingBehavior? = nil,
                        reverseScrolling: Bool = false) -> Modifier {
        verticalScroll(state, overscrollEffect: FactoryOverscrollEffect.shared, enabled: enabled, flingBehavior: flingBehavior,
                       reverseScrolling: reverseScrolling)
    }
    /// The same with the effect its ends show; nil: they just stop.
    __consuming func verticalScroll(_ state: ScrollState, overscrollEffect: OverscrollEffect?, enabled: Bool = true, flingBehavior: FlingBehavior? = nil,
                        reverseScrolling: Bool = false) -> Modifier {
        state.scrollEnabled = enabled; state.flingBehavior = flingBehavior; if state.reverseScrolling != reverseScrolling { state.reverseScrolling = reverseScrolling; state.node?.requestLayout() }
        state.giveOverscroll(overscrollEffect)
        state.overscroll.isVertical = { true }
        let scrolls = scrollIndicator(state, vertical: true)
        // An effect with a node of its own draws on this element (Compose's scrollableArea adds Modifier.overscroll).
        let own = overscrollEffect === FactoryOverscrollEffect.shared ? state.ends.nodeEffectOfFactory() : overscrollEffect
        let drawn = own?.node != nil ? scrolls.overscroll(own) : scrolls
        return drawn.focusGroup().adding(.scroll(state, vertical: true))      // ScrollableNode has a focus target of its own
    }
    /// Compose's `horizontalScroll(state, enabled, flingBehavior, reverseScrolling)`.
    __consuming func horizontalScroll(_ state: ScrollState, enabled: Bool = true, flingBehavior: FlingBehavior? = nil,
                          reverseScrolling: Bool = false) -> Modifier {
        horizontalScroll(state, overscrollEffect: FactoryOverscrollEffect.shared, enabled: enabled, flingBehavior: flingBehavior,
                         reverseScrolling: reverseScrolling)
    }
    __consuming func horizontalScroll(_ state: ScrollState, overscrollEffect: OverscrollEffect?, enabled: Bool = true, flingBehavior: FlingBehavior? = nil,
                          reverseScrolling: Bool = false) -> Modifier {
        state.scrollEnabled = enabled; state.flingBehavior = flingBehavior; if state.reverseScrolling != reverseScrolling { state.reverseScrolling = reverseScrolling; state.node?.requestLayout() }
        state.giveOverscroll(overscrollEffect)
        state.overscroll.isVertical = { false }
        let scrolls = scrollIndicator(state, vertical: false)
        // An effect with a node of its own draws on this element (Compose's scrollableArea adds Modifier.overscroll).
        let own = overscrollEffect === FactoryOverscrollEffect.shared ? state.ends.nodeEffectOfFactory() : overscrollEffect
        let drawn = own?.node != nil ? scrolls.overscroll(own) : scrolls
        return drawn.focusGroup().adding(.scroll(state, vertical: false))
    }
}

extension ScrollState: RestorableValue {
    public var savedValue: Any { Double(valueState.untrackedValue) }
    public func restore(from saved: Any) {
        if let v = saved as? Double { valueState.value = CGFloat(v) }
    }
}
#endif

#if canImport(UIKit) || os(Android) || os(Linux)
extension ScrollState: Equatable {
    public static func == (a: ScrollState, b: ScrollState) -> Bool { a === b }
}
#endif
