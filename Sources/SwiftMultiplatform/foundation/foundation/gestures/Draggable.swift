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

// androidx.compose.foundation.gestures: draggable, draggable2D, transformable, anchoredDraggable.
// Drags run on the pointerInput pipeline (touch slop, orientation lock, VelocityTracker), so they win
// over the host's scroll pan the same way Compose's do.

// MARK: - Shared animation helper

/// Animates one scalar with an AnimationSpec on the frame clock, calling `apply` every frame.
/// Returns the velocity at the end (0 when finished, the current one when interrupted).
@MainActor
package func animateScalar(from start: CGFloat, to end: CGFloat, velocity v0: CGFloat, spec: AnimationSpec,
                   clock: FrameClock?, isCurrent: () -> Bool, speed: ((CGFloat) -> Void)? = nil, apply: (CGFloat) -> Void) async -> CGFloat {
    let engine = SpecEngine(spec: spec, start: [Float(start)], end: [Float(end)], startVelocity: [Float(v0)], threshold: 0.01)
    var vel: [Float] = [Float(v0)], current: [Float] = [Float(start)]
    var startNanos: Int64?, last: Int64 = 0
    while true {
        let now: Int64
        if let c = FrameClock.current ?? clock { now = await c.awaitFrame() } else { now = await withFrameNanos() }
        guard isCurrent(), !Task.isCancelled else { return CGFloat(vel[0]) }
        if startNanos == nil { startNanos = now; last = now }
        let dt = Float(min(now - last, 33_333_333)) / 1e9
        last = now
        let step = engine.value(elapsedNanos: now - startNanos!, dt: dt, current: current, velocity: &vel)
        current = step.value
        if step.finished { speed?(0); apply(end); return 0 }
        speed?(CGFloat(vel[0]))
        apply(CGFloat(current[0]))
    }
}

// MARK: - draggable

/// Compose's DraggableState.
public protocol DraggableState: AnyObject {
    func dispatchRawDelta(_ delta: CGFloat)
}

/// Who drags takes turns, by priority.
protocol DragTurns: AnyObject { var dragMutex: MutatorMutex { get } }

public final class DefaultDraggableState: DraggableState, DragTurns {
    let dragMutex = MutatorMutex()
    let onDelta: LambdaBox<(CGFloat) -> Void>
    let dragging = mutableStateOf(false)
    public init(onDelta: @escaping (CGFloat) -> Void) { self.onDelta = LambdaBox(onDelta) }
    init(box: LambdaBox<(CGFloat) -> Void>) { onDelta = box }
    public func dispatchRawDelta(_ delta: CGFloat) { onDelta.fn(delta) }
    /// Compose's `drag(dragPriority) { dragBy(…) }`: not run while a finger drags, and stopped by one.
    @MainActor public func drag(_ dragPriority: MutatePriority = .default, _ block: @escaping @MainActor ((CGFloat) -> Void) async -> Void) async {
        _ = await dragMutex.mutate(dragPriority) { [self] in
            dragging.value = true
            defer { dragging.value = false }
            await block { [weak self] d in if !Task.isCancelled { self?.dispatchRawDelta(d) } }
        }
    }
    public var isDragging: Bool { dragging.value }
}

/// Compose's `rememberDraggableState { delta -> }`.
public func rememberDraggableState(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                   _ onDelta: @escaping (CGFloat) -> Void) -> DefaultDraggableState {
    let box = memoLambda(file, line, column, onDelta)
    return remember(file: file, line: line, column: column) { DefaultDraggableState(box: box) }
}

/// Compose's Draggable2DState.
public protocol Draggable2DState: AnyObject {
    func dispatchRawDelta(_ delta: CGPoint)
}
public final class DefaultDraggable2DState: Draggable2DState, DragTurns {
    let dragMutex = MutatorMutex()
    let onDelta: LambdaBox<(CGPoint) -> Void>
    init(box: LambdaBox<(CGPoint) -> Void>) { onDelta = box }
    public init(onDelta: @escaping (CGPoint) -> Void) { self.onDelta = LambdaBox(onDelta) }
    public func dispatchRawDelta(_ delta: CGPoint) { onDelta.fn(delta) }
    /// Compose's `drag(dragPriority) { dragBy(…) }`.
    @MainActor public func drag(_ dragPriority: MutatePriority = .default, _ block: @escaping @MainActor ((CGPoint) -> Void) async -> Void) async {
        _ = await dragMutex.mutate(dragPriority) { [self] in
            await block { [weak self] d in if !Task.isCancelled { self?.dispatchRawDelta(d) } }
        }
    }
}
public func rememberDraggable2DState(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                     _ onDelta: @escaping (CGPoint) -> Void) -> DefaultDraggable2DState {
    let box = memoLambda(file, line, column, onDelta)
    return remember(file: file, line: line, column: column) { DefaultDraggable2DState(box: box) }
}

/// Tracks a drag for velocity and drag interactions.
@PointerInputActor
final class DragSession {
    let tracker = VelocityTracker()
    var start: DragInteraction.Start?
    private var last: Int64?
    func track(_ timeMillis: Int64, _ position: CGPoint) {
        last = timeMillis
        tracker.addPosition(timeMillis: Double(timeMillis), position: position)
    }
    /// The speed when the finger leaves: none when it rested for 40 ms before.
    func velocity(_ event: PointerEvent) -> Velocity {
        if let last, let now = event.changes.first?.uptimeMillis, now - last > 40 { tracker.resetTracking() }
        return tracker.calculateVelocity()
    }
    func begin(_ source: MutableInteractionSource?) {
        tracker.resetTracking(); last = nil
        if let source { let s = DragInteraction.Start(); start = s; MainActor.assumeIsolated { source.emit(s) } }
    }
    func end(_ source: MutableInteractionSource?, cancelled: Bool) {
        if let source, let s = start {
            MainActor.assumeIsolated { source.emit(cancelled ? DragInteraction.Cancel(start: s) : DragInteraction.Stop(start: s)) }
        }
        start = nil
    }
}

public extension Modifier {
    /// Compose's `draggable(state, orientation, enabled, interactionSource, startDragImmediately,
    /// onDragStarted, onDragStopped(velocity), reverseDirection)`.
    __consuming func draggable(_ state: DraggableState, orientation: Orientation, enabled: Bool = true,
                   interactionSource: MutableInteractionSource? = nil, startDragImmediately: Bool = false,
                   onDragStarted: @escaping (CGPoint) -> Void = { _ in },
                   onDragStopped: @escaping (CGFloat) -> Void = { _ in },
                   reverseDirection: Bool = false,
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        draggableNode(state, orientation: orientation, enabled: enabled, interactionSource: interactionSource, startDragImmediately: startDragImmediately,
                      onDragStarted: { p, _ in onDragStarted(p) }, onDragStopped: { v, _ in onDragStopped(v) },
                      reverseDirection: reverseDirection, file: file, line: line, column: column)
    }

    /// The same with Compose's suspending `onDragStarted` and `onDragStopped`: each runs in a task of the element's, cancelled when it leaves.
    __consuming func draggable(_ state: DraggableState, orientation: Orientation, enabled: Bool = true,
                   interactionSource: MutableInteractionSource? = nil, startDragImmediately: Bool = false,
                   onDragStarted: @escaping @MainActor (CGPoint) async -> Void,
                   onDragStopped: @escaping @MainActor (CGFloat) async -> Void = { _ in },
                   reverseDirection: Bool = false,
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        draggableNode(state, orientation: orientation, enabled: enabled, interactionSource: interactionSource, startDragImmediately: startDragImmediately,
                      onDragStarted: { p, tasks in tasks.launch { await onDragStarted(p) } },
                      onDragStopped: { v, tasks in tasks.launch { await onDragStopped(v) } },
                      reverseDirection: reverseDirection, file: file, line: line, column: column)
    }

    /// Only `onDragStopped` suspends.
    __consuming func draggable(_ state: DraggableState, orientation: Orientation, enabled: Bool = true,
                   interactionSource: MutableInteractionSource? = nil, startDragImmediately: Bool = false,
                   onDragStarted: @escaping (CGPoint) -> Void = { _ in },
                   onDragStopped: @escaping @MainActor (CGFloat) async -> Void,
                   reverseDirection: Bool = false,
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        draggableNode(state, orientation: orientation, enabled: enabled, interactionSource: interactionSource, startDragImmediately: startDragImmediately,
                      onDragStarted: { p, _ in onDragStarted(p) }, onDragStopped: { v, tasks in tasks.launch { await onDragStopped(v) } },
                      reverseDirection: reverseDirection, file: file, line: line, column: column)
    }

    private __consuming func draggableNode(_ state: DraggableState, orientation: Orientation, enabled: Bool,
                               interactionSource: MutableInteractionSource?, startDragImmediately: Bool,
                               onDragStarted: @escaping (CGPoint, TaskScope) -> Void,
                               onDragStopped: @escaping (CGFloat, TaskScope) -> Void,
                               reverseDirection: Bool, file: StaticString, line: UInt, column: UInt) -> Modifier {
        guard enabled else { return self }
        let started = memoLambda(file, line, column, onDragStarted)
        let stopped = memoLambda(file, line, column, onDragStopped)
        let vertical = orientation == .vertical
        let sign: CGFloat = reverseDirection ? -1 : 1
        // Not a key: changing it during a drag doesn't end the drag.
        let given = memoLambda(file, line, column, { startDragImmediately }), moving = state as? MovingDraggable, immediately = { given.fn() || moving?.isMoving == true }
        return pointerInput(ObjectIdentifier(state), vertical, reverseDirection, interactionSource.map { ObjectIdentifier($0) }) { scope in
            scope.claimGestures([vertical ? .vertical : .horizontal, .connection])
            let session = DragSession()
            // The speed is the finger's: positions inside the element are no use when it moves along with the finger.
            var way: CGFloat = 0
            let turns = state as? DragTurns
            var turn: MutatorMutex.Turn?
            // Compose sends the deltas inside `state.drag`: none while a mutation that goes first runs, or once one has taken over.
            let hasState = { turns == nil || turn?.isOver == false }
            let onDrag: (PointerInputChange, CGFloat) -> Void = { change, d in
                way += d
                // The samples between two frames, from the finger's place now.
                for h in change.historical {
                    let back = vertical ? h.position.y - change.position.y : h.position.x - change.position.x
                    session.track(h.uptimeMillis, vertical ? CGPoint(x: 0, y: way + back) : CGPoint(x: way + back, y: 0))
                }
                session.track(change.uptimeMillis, vertical ? CGPoint(x: 0, y: way) : CGPoint(x: way, y: 0))
                if hasState() { state.dispatchRawDelta(d * sign) }
            }
            var active = false
            let start: (CGPoint) -> Void = { p in
                active = true; way = 0; turn = turns?.dragMutex.take(.userInput); session.begin(interactionSource); started.fn(p, scope.node.coroutineScope)
            }
            let finish: (Bool) -> Void = { cancelled in
                active = false
                turns?.dragMutex.end(turn)
                var v = session.velocity(scope.node.currentEvent)
                #if os(Android) || os(Linux)
                let most = scope.viewConfiguration.maximumFlingVelocity
                v = Velocity(min(max(v.x, -most), most), min(max(v.y, -most), most))
                #endif
                session.end(interactionSource, cancelled: cancelled)
                stopped.fn(cancelled ? 0 : (vertical ? v.y : v.x) * sign, scope.node.coroutineScope)
            }
            defer { if active { finish(true) } }        // taken away in the middle of a drag
            scope.node.indirectDrag = IndirectPointerInputDragCycleDetector(IndirectDrag(
                orientation: orientation, startDragImmediately: immediately,
                started: { p in start(p) },
                dragged: { d in let d = vertical ? d.y : d.x; way += d; if hasState() { state.dispatchRawDelta(d * sign) } },
                stopped: { v in
                    active = false
                    turns?.dragMutex.end(turn)
                    session.end(interactionSource, cancelled: false)
                    stopped.fn((vertical ? v.y : v.x) * sign, scope.node.coroutineScope)
                },
                cancelled: { finish(true) }))
            #if os(Android) || os(Linux)
            // Compose's DragStarted: where the slop was crossed, less what went past it.
            // A horizontal one leaves a drag steeper than 30 degrees to a vertical scroller at that place (Compose's processAwaitTouchSlop).
            let yields: (CGPoint, CGPoint) -> Bool = { total, at in
                !vertical && abs(total.y) > abs(total.x) * steepTangent && scope.isOverScrollContainer(at, horizontal: false)
            }
            try await scope.dragGesture(vertical ? .vertical : .horizontal, alongAxis: true, yields: yields,
                                        { _, change, over in start(CGPoint(x: change.position.x - over.x, y: change.position.y - over.y)) },
                                        { _ in finish(false) }, { finish(true) }, immediately: immediately) { c, d in onDrag(c, vertical ? d.y : d.x) }
            #else
            try await scope.detectDrag(vertical ? .vertical : .horizontal, start, { finish(false) }, { finish(true) }, immediately: immediately) { c, d in onDrag(c, vertical ? d.y : d.x) }
            #endif
        }
    }

    /// Compose's `draggable2D(state, enabled, interactionSource, …, onDragStopped(velocity))`.
    __consuming func draggable2D(_ state: Draggable2DState, enabled: Bool = true, interactionSource: MutableInteractionSource? = nil,
                     onDragStarted: @escaping (CGPoint) -> Void = { _ in },
                     onDragStopped: @escaping (Velocity) -> Void = { _ in },
                     reverseDirection: Bool = false, startDragImmediately: Bool = false,
                     file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        guard enabled else { return self }
        let started = memoLambda(file, line, column, onDragStarted)
        let stopped = memoLambda(file, line, column, onDragStopped)
        let sign: CGFloat = reverseDirection ? -1 : 1
        // Asked at each down: a `scrollable2D` still on its way is held there and then.
        let given = memoLambda(file, line, column, { startDragImmediately || (state as? ScrollingLogic2D)?.isMoving == true })
        return pointerInput(ObjectIdentifier(state), reverseDirection, interactionSource.map { ObjectIdentifier($0) }) { scope in
            scope.claimGestures(.connection)
            let session = DragSession()
            var way = CGPoint.zero, active = false
            let turns = state as? DragTurns
            var turn: MutatorMutex.Turn?
            let finish: (Bool) -> Void = { cancelled in
                active = false
                turns?.dragMutex.end(turn)
                var v = session.velocity(scope.node.currentEvent)
                #if os(Android) || os(Linux)
                let most = scope.viewConfiguration.maximumFlingVelocity
                v = Velocity(min(max(v.x, -most), most), min(max(v.y, -most), most))
                #endif
                session.end(interactionSource, cancelled: cancelled)
                stopped.fn(cancelled ? .Zero : v * sign)
            }
            defer { if active { finish(true) } }
            let hasState = { turns == nil || turn?.isOver == false }
            let start: (CGPoint) -> Void = { p in active = true; way = .zero; turn = turns?.dragMutex.take(.userInput); session.begin(interactionSource); started.fn(p) }
            scope.node.indirectDrag = IndirectPointerInputDragCycleDetector(IndirectDrag(
                orientation: nil, startDragImmediately: { given.fn() }, started: start,
                dragged: { d in if hasState() { state.dispatchRawDelta(CGPoint(x: d.x * sign, y: d.y * sign)) } },
                stopped: { v in
                    active = false
                    turns?.dragMutex.end(turn)
                    session.end(interactionSource, cancelled: false)
                    stopped.fn(v * sign)
                },
                cancelled: { finish(true) }))
            let moved: (PointerInputChange, CGPoint) -> Void = { change, d in
                way.x += d.x; way.y += d.y
                session.track(change.uptimeMillis, way)
                if hasState() { state.dispatchRawDelta(CGPoint(x: d.x * sign, y: d.y * sign)) }
            }
            #if os(Android) || os(Linux)
            // Compose's DragStarted: where the slop was crossed, less what went past it.
            try await scope.dragGesture(nil, alongAxis: false,
                                        { _, change, over in start(CGPoint(x: change.position.x - over.x, y: change.position.y - over.y)) },
                                        { _ in finish(false) }, { finish(true) }, immediately: { given.fn() }, moved)
            #else
            try await scope.detectDrag(nil, start, { finish(false) }, { finish(true) }, immediately: { given.fn() }, moved)
            #endif
        }
    }
}

// MARK: - anchoredDraggable

/// Compose's DraggableAnchors: values at positions along the drag axis.
public struct DraggableAnchors<T: Hashable>: Equatable {
    public private(set) var anchors: [(value: T, position: CGFloat)] = []
    public init() {}
    /// Compose's `DraggableAnchors { value at position }`: `DraggableAnchors { $0.at(.start, 0); $0.at(.end, 200) }`.
    public init(_ build: (inout DraggableAnchors<T>) -> Void) { build(&self) }
    public static func == (a: Self, b: Self) -> Bool {
        a.anchors.count == b.anchors.count && zip(a.anchors, b.anchors).allSatisfy { $0.value == $1.value && $0.position == $1.position }
    }
    /// Compose's `value at position`.
    public mutating func at(_ value: T, _ position: CGFloat) {
        anchors.removeAll { $0.value == value }
        anchors.append((value, position))
    }
    public func positionOf(_ value: T) -> CGFloat { anchors.first { $0.value == value }?.position ?? .nan }
    public func hasAnchorFor(_ value: T) -> Bool { anchors.contains { $0.value == value } }
    public var size: Int { anchors.count }
    public func minAnchor() -> CGFloat { anchors.lazy.map(\.position).min() ?? .nan }
    public func maxAnchor() -> CGFloat { anchors.lazy.map(\.position).max() ?? .nan }
    public func closestAnchor(_ position: CGFloat) -> T? {
        anchors.min { abs($0.position - position) < abs($1.position - position) }?.value
    }
    public func closestAnchor(_ position: CGFloat, searchUpwards: Bool) -> T? {
        let candidates = anchors.lazy.filter { searchUpwards ? $0.position >= position : $0.position <= position }
        return candidates.min { abs($0.position - position) < abs($1.position - position) }?.value
    }
}


public enum AnchoredDraggableDefaults {
    /// Half the way to the next anchor.
    public static let PositionalThreshold: @Sendable (CGFloat) -> CGFloat = { $0 / 2 }
    public static var DecayAnimationSpec: DecayAnimationSpec { exponentialDecay() }
    /// Compose's `flingBehavior(state, positionalThreshold, animationSpec)`, for `anchoredDraggable`'s parameter.
    public static func flingBehavior<T: Hashable>(_ state: AnchoredDraggableState<T>,
                                                  positionalThreshold: @escaping (CGFloat) -> CGFloat = PositionalThreshold,
                                                  animationSpec: AnimationSpec = SnapAnimationSpec) -> FlingBehavior {
        AnchoredFlingBehavior(state: state, positionalThreshold: positionalThreshold, animationSpec: animationSpec)
    }
    /// How it settles: Compose's tween on Android and Linux, a spring elsewhere.
    public static var SnapAnimationSpec: AnimationSpec {
        #if os(Android) || os(Linux)
        tween()
        #else
        .spring()
        #endif
    }
}

/// To the anchor the throw asks for.
struct AnchoredFlingBehavior<T: Hashable>: FlingBehavior {
    let state: AnchoredDraggableState<T>
    let positionalThreshold: (CGFloat) -> CGFloat
    let animationSpec: AnimationSpec
    @MainActor func performFling(_ scope: ScrollScope, initialVelocity: CGFloat, clock: FrameClock?) async -> CGFloat {
        await state.fling(initialVelocity, positionalThreshold: positionalThreshold, animationSpec: animationSpec)
        return 0
    }
}

/// What a fling behaviour of the app's scrolls between the anchors.
final class AnchoredScrollScope<T: Hashable>: ScrollScope {
    let state: AnchoredDraggableState<T>
    init(_ s: AnchoredDraggableState<T>) { state = s }
    func scrollBy(_ pixels: CGFloat) -> CGFloat { state.dispatchRawDelta(pixels) }
}

/// Compose's AnchoredDraggableState: an offset between anchors that settles to one of them.
public final class AnchoredDraggableState<T: Hashable> {
    #if os(Android) || os(Linux)
    private let anchorsState: MutableState<DraggableAnchors<T>>
    public private(set) var anchors: DraggableAnchors<T> { get { anchorsState.value } set { anchorsState.value = newValue } }
    #else
    public private(set) var anchors: DraggableAnchors<T>
    #endif
    /// Where a drag or an animation is going, so what depends on `targetValue` changes when it starts, not when it is half way.
    private let dragTargetState = mutableStateOf(T?.none)
    private var dragTarget: T? { get { dragTargetState.value } set { if dragTargetState.untrackedValue != newValue { dragTargetState.value = newValue } } }
    /// Held by a finger: new anchors don't move it.
    private(set) var held = false
    let offsetState = mutableStateOf(CGFloat.nan)
    let currentValueState: MutableState<T>
    let settledValueState: MutableState<T>
    let animating = mutableStateOf(false)
    public var positionalThreshold: (CGFloat) -> CGFloat
    public var velocityThreshold: () -> CGFloat
    public var snapAnimationSpec: AnimationSpec
    public var decayAnimationSpec: DecayAnimationSpec
    public var confirmValueChange: (T) -> Bool
    weak var clock: FrameClock?
    private var token = 0

    public init(initialValue: T, anchors: DraggableAnchors<T> = DraggableAnchors(),
                positionalThreshold: @escaping (CGFloat) -> CGFloat = { $0 * 0.5 },
                velocityThreshold: @escaping () -> CGFloat = { 125 },
                snapAnimationSpec: AnimationSpec = AnchoredDraggableDefaults.SnapAnimationSpec,
                decayAnimationSpec: DecayAnimationSpec = exponentialDecay(),
                confirmValueChange: @escaping (T) -> Bool = { _ in true }) {
        #if os(Android) || os(Linux)
        anchorsState = mutableStateOf(anchors)
        #else
        self.anchors = anchors
        #endif
        currentValueState = mutableStateOf(initialValue)
        settledValueState = mutableStateOf(initialValue)
        self.positionalThreshold = positionalThreshold
        self.velocityThreshold = velocityThreshold
        self.snapAnimationSpec = snapAnimationSpec
        self.decayAnimationSpec = decayAnimationSpec
        self.confirmValueChange = confirmValueChange
        clock = Composer.current?.composition.recomposer?.frameClock
        let p = anchors.positionOf(initialValue)
        if !p.isNaN { offsetState.value = p }
    }

    /// Observable; NaN until anchors are set.
    public var offset: CGFloat { offsetState.value }
    public func requireOffset() -> CGFloat {
        let o = offsetState.value
        precondition(!o.isNaN, "The offset was read before the anchors were initialized")
        return o
    }
    public var currentValue: T { currentValueState.value }
    public var settledValue: T { settledValueState.value }
    public var isAnimationRunning: Bool { animating.value }
    private let lastVelocityState = mutableStateOf(CGFloat(0))
    /// The speed of the last animation, as it went.
    public var lastVelocity: CGFloat { lastVelocityState.value }
    private func note(_ speed: CGFloat) { if lastVelocityState.untrackedValue != speed { lastVelocityState.value = speed } }

    /// A throw, settled with a threshold and a spec of the caller's (AnchoredDraggableDefaults.flingBehavior).
    @MainActor func fling(_ velocity: CGFloat, positionalThreshold: @escaping (CGFloat) -> CGFloat, animationSpec: AnimationSpec) async {
        let proposed = computeTarget(offset: offsetState.untrackedValue, velocity: velocity, threshold: positionalThreshold)
        dragTarget = nil
        held = false
        await animateTo(confirmValueChange(proposed) ? proposed : currentValueState.untrackedValue, velocity: velocity, animationSpec: animationSpec)
    }

    /// After a fling behaviour of the app's own: at an anchor, that is the value.
    @MainActor func flingEnded() {
        dragTarget = nil
        held = false
        let o = offsetState.untrackedValue
        if let t = anchors.closestAnchor(o), abs(anchors.positionOf(t) - o) < 0.5 { currentValueState.value = t; settledValueState.value = t }
    }
    /// The value the state would settle to now (closest anchor in the drag direction past the threshold).
    #if os(Android) || os(Linux)
    public var targetValue: T { target.value }
    private lazy var target = derivedStateOf { [unowned self] in dragTarget ?? closest(offsetState.value) }

    private func closest(_ offset: CGFloat) -> T {
        let current = currentValueState.value
        if offset.isNaN || anchors.positionOf(current) == offset { return current }     // several anchors may share a place
        return anchors.closestAnchor(offset) ?? current
    }
    /// Compose's `dragTo`: the value changes half way between two anchors.
    private func dragTo(_ new: CGFloat) {
        let old = offsetState.untrackedValue
        offsetState.value = new
        guard !old.isNaN, anchors.size > 0 else { return }
        let forward = new >= old, current = currentValueState.untrackedValue, at = anchors.positionOf(current)
        let from = new == at ? new + (forward ? 1 : -1) : new
        let left = new == at && forward ? current : anchors.closestAnchor(from, searchUpwards: false) ?? current
        let right = new == at && !forward ? current : anchors.closestAnchor(from, searchUpwards: true) ?? current
        if abs(new - at) >= abs(anchors.positionOf(left) - anchors.positionOf(right)) / 2 {
            let next = forward ? right : left
            if next != current, confirmValueChange(next) { currentValueState.value = next }
        }
    }
    #else
    public var targetValue: T { dragTarget ?? computeTarget(offset: offsetState.value, velocity: 0) }
    #endif

    /// Fraction between two anchors at the current offset (Compose's `progress(from, to)`).
    public func progress(from: T, to: T) -> CGFloat {
        let a = anchors.positionOf(from), b = anchors.positionOf(to), o = offsetState.value
        guard !a.isNaN, !b.isNaN, !o.isNaN, a != b else { return 1 }
        return min(max((o - a) / (b - a), 0), 1)
    }

    public func updateAnchors(_ newAnchors: DraggableAnchors<T>, newTarget: T? = nil) {
        guard newAnchors != anchors else { return }
        anchors = newAnchors
        #if os(Android) || os(Linux)
        // The anchor nearest to where it is.
        let target: T? = newTarget ?? (offsetState.untrackedValue.isNaN ? targetValue : newAnchors.closestAnchor(offsetState.untrackedValue) ?? targetValue)
        #else
        let target = newTarget ?? (newAnchors.hasAnchorFor(currentValueState.untrackedValue) ? currentValueState.untrackedValue
                                    : newAnchors.closestAnchor(offsetState.untrackedValue.isNaN ? 0 : offsetState.untrackedValue))
        #endif
        if held { return }
        if animating.untrackedValue {
            // The running animation goes on to where the anchor nearest to it is now.
            dragTarget = newTarget ?? newAnchors.closestAnchor(offsetState.untrackedValue) ?? dragTarget
            return
        }
        if let target {
            offsetState.value = newAnchors.positionOf(target)
            currentValueState.value = target; settledValueState.value = target
        }
    }

    /// Clamped to the anchors; returns the delta consumed.
    @discardableResult
    public func dispatchRawDelta(_ delta: CGFloat) -> CGFloat {
        let o = offsetState.untrackedValue.isNaN ? 0 : offsetState.untrackedValue
        let lo = anchors.minAnchor(), hi = anchors.maxAnchor()
        let n = lo.isNaN ? o + delta : min(max(o + delta, lo), hi)
        #if os(Android) || os(Linux)
        dragTo(n)
        #else
        offsetState.value = n
        if !animating.untrackedValue { dragTarget = computeTarget(offset: n, velocity: 0) }
        #endif
        return n - o
    }

    /// The way the finger goes decides, wherever the drag began.
    func computeTarget(offset: CGFloat, velocity: CGFloat, threshold given: ((CGFloat) -> CGFloat)? = nil) -> T {
        let current = currentValueState.untrackedValue
        guard !offset.isNaN, anchors.size > 0 else { return current }
        let forward = velocity > 0
        if velocity == 0 { return anchors.closestAnchor(offset) ?? current }
        let left = anchors.closestAnchor(offset, searchUpwards: false) ?? anchors.closestAnchor(offset)!, right = anchors.closestAnchor(offset, searchUpwards: true) ?? anchors.closestAnchor(offset)!
        if abs(velocity) >= abs(velocityThreshold()) { return forward ? right : left }
        let a = anchors.positionOf(left), b = anchors.positionOf(right), threshold = abs(given?(abs(a - b)) ?? positionalThreshold(abs(a - b)))
        return abs((forward ? a : b) - offset) >= threshold ? (forward ? right : left) : (forward ? left : right)
    }

    /// Settles to the anchor chosen from the offset and `velocity`; returns the velocity consumed.
    @MainActor
    @discardableResult
    public func settle(_ velocity: CGFloat) async -> CGFloat {
        let target = computeTarget(offset: offsetState.untrackedValue, velocity: velocity)

        dragTarget = nil
        held = false
        #if os(Android) || os(Linux)
        return await animateToWithDecay(confirmValueChange(target) ? target : currentValueState.untrackedValue, velocity: velocity)
        #else
        if confirmValueChange(target) {
            await animateTo(target, velocity: velocity)
        } else {
            await animateTo(currentValueState.untrackedValue, velocity: velocity)
        }
        return velocity
        #endif
    }

    #if os(Android) || os(Linux)
    /// Compose's `AnchoredDraggableDefaults.flingBehavior`, which its sheets settle with: a spring that stays between the anchors.
    @MainActor
    @discardableResult
    package func settleWithinAnchors(_ velocity: CGFloat) async -> CGFloat {
        let proposed = computeTarget(offset: offsetState.untrackedValue, velocity: velocity)
        let target = confirmValueChange(proposed) ? proposed : currentValueState.untrackedValue
        dragTarget = nil; held = false
        if offsetState.untrackedValue == anchors.positionOf(target) { snapTo(target); return velocity }
        await animateTo(target, velocity: velocity, withinAnchors: true)
        return velocity
    }

    /// Compose's `animateToWithDecay`: where it is already, it stays, whatever the velocity. A throw that reaches the target
    /// slows down and stops there; one that doesn't, or goes the other way, is taken there by the spring. Returns the velocity used.
    @MainActor
    private func animateToWithDecay(_ target: T, velocity: CGFloat) async -> CGFloat {
        let end = anchors.positionOf(target), start = offsetState.untrackedValue.isNaN ? 0 : offsetState.untrackedValue
        if start == end { snapTo(target); return 0 }
        let decay = decayAnimationSpec.floatDecaySpec, x = Float(start), v = Float(velocity)
        let stop = CGFloat(decay.getTargetValue(initialValue: x, initialVelocity: v))
        guard !end.isNaN, velocity != 0, velocity * (end - start) > 0, velocity > 0 ? stop >= end : stop <= end else {
            await animateTo(target, velocity: velocity)
            return velocity
        }
        token += 1
        let my = token, duration = decay.getDurationNanos(initialValue: x, initialVelocity: v)
        animating.value = true; dragTarget = target
        var began: Int64?, remaining = velocity
        while true {
            let now: Int64
            if let c = FrameClock.current ?? clock { now = await c.awaitFrame() } else { now = await withFrameNanos() }
            guard my == token else { return velocity - remaining }
            if Task.isCancelled { dragTarget = nil; animating.value = false; return velocity - remaining }
            let place = anchors.positionOf(target)
            if place != end { await animateTo(target, velocity: remaining); return velocity }       // the anchors moved: the spring follows them
            if began == nil { began = now }
            let time = min(now - began!, duration), value = CGFloat(decay.getValueFromNanos(time, initialValue: x, initialVelocity: v))
            remaining = CGFloat(decay.getVelocityFromNanos(time, initialValue: x, initialVelocity: v))
            if time >= duration || (velocity > 0 ? value >= end : value <= end) { break }
            note(remaining)
            dragTo(value)
        }
        dragTo(end)
        dragTarget = nil; animating.value = false
        currentValueState.value = target; settledValueState.value = target
        return velocity - remaining
    }
    #endif

    @MainActor
    public func animateTo(_ target: T, velocity: CGFloat = 0, animationSpec: AnimationSpec? = nil) async {
        await animateTo(target, velocity: velocity, animationSpec: animationSpec, withinAnchors: false)
    }

    @MainActor
    private func animateTo(_ target: T, velocity: CGFloat, animationSpec: AnimationSpec? = nil, withinAnchors: Bool) async {
        let end = anchors.positionOf(target)
        guard !end.isNaN else { currentValueState.value = target; return }
        token += 1
        let my = token
        animating.value = true
        let start = offsetState.untrackedValue.isNaN ? end : offsetState.untrackedValue
        held = false
        dragTarget = target
        // The anchors may move on the way, when the sheet grows or the keyboard opens: carry on to the new place.
        var target = target, from = start, to = end, speed = velocity
        while true {
            speed = await animateScalar(from: from, to: to, velocity: speed, spec: animationSpec ?? snapAnimationSpec, clock: clock,
                                        isCurrent: { my == token && anchors.positionOf(dragTarget ?? target) == to }, speed: { self.note($0) }) {
                                            #if os(Android) || os(Linux)
                                            dragTo(withinAnchors ? min(max($0, anchors.minAnchor()), anchors.maxAnchor()) : $0)
                                            #else
                                            offsetState.value = $0
                                            #endif
                                        }
            if my == token, let latest = dragTarget { target = latest }
            let now = anchors.positionOf(target)
            if my != token || now.isNaN || now == to || Task.isCancelled { break }
            from = offsetState.untrackedValue; to = now
        }
        if my == token { dragTarget = nil }
        if my == token, Task.isCancelled { animating.value = false; return }        // a finger stopped it on the way
        if my == token {
            animating.value = false
            currentValueState.value = target
            settledValueState.value = target
        }
    }

    @MainActor
    public func snapTo(_ target: T) {
        token += 1
        dragTarget = nil
        held = false
        let p = anchors.positionOf(target)
        if !p.isNaN { offsetState.value = p }
        currentValueState.value = target
        settledValueState.value = target
        if animating.untrackedValue { animating.value = false }
    }

    /// A new drag interrupts a running settle.
    @MainActor func stopAnimation() {
        token += 1
        held = true; dragTarget = nil
        if animating.untrackedValue { animating.value = false }
    }
}

public extension AnchoredDraggableState {
    /// Keeps `currentValue`.
    static func Saver() -> SwiftMultiplatformRuntime.Saver<AnchoredDraggableState<T>, T> {
        SwiftMultiplatformRuntime.Saver(save: { $0.currentValue }, restore: { AnchoredDraggableState(initialValue: $0) })
    }
}

public extension Modifier {
    /// Compose's `anchoredDraggable(state, orientation, enabled, reverseDirection, interactionSource,
    /// startDragImmediately)`: drags between anchors and settles with `state.settle(velocity)`.
    /// `reverseDirection` nil: a horizontal one is reversed in right-to-left.
    __consuming func anchoredDraggable<T: Hashable>(_ state: AnchoredDraggableState<T>, orientation: Orientation, enabled: Bool = true,
                                        reverseDirection: Bool? = nil, interactionSource: MutableInteractionSource? = nil,
                                        startDragImmediately: Bool = false,
                                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        let reverse = reverseDirection ?? (orientation == .horizontal && Composer.current != nil && LocalLayoutDirection.current == .rtl)
        return anchoredDraggable(state, orientation: orientation, enabled: enabled, reverseDirection: reverse, interactionSource: interactionSource,
                          startDragImmediately: startDragImmediately, settle: { await state.settle($0) }, file: file, line: line, column: column)
    }
}

public extension Modifier {
    /// Compose's `anchoredDraggable` with a `flingBehavior` (see `AnchoredDraggableDefaults.flingBehavior`) that takes the throw.
    /// `overscrollEffect` hears the drag and the fling; `Modifier.overscroll` shows it.
    __consuming func anchoredDraggable<T: Hashable>(_ state: AnchoredDraggableState<T>, orientation: Orientation, enabled: Bool = true,
                                        reverseDirection: Bool? = nil, interactionSource: MutableInteractionSource? = nil,
                                        startDragImmediately: Bool = false, overscrollEffect: OverscrollEffect? = nil, flingBehavior: FlingBehavior,
                                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        let reverse = reverseDirection ?? (orientation == .horizontal && Composer.current != nil && LocalLayoutDirection.current == .rtl)
        let clock = Composer.current?.composition.recomposer?.frameClock
        return anchoredDraggable(state, orientation: orientation, enabled: enabled, reverseDirection: reverse, interactionSource: interactionSource,
                                 startDragImmediately: startDragImmediately, overscrollEffect: overscrollEffect, settle: { v in
                                     let left = await flingBehavior.performFling(AnchoredScrollScope(state), initialVelocity: v, clock: state.clock ?? clock)
                                     state.flingEnded()
                                     return v - left
                                 }, file: file, line: line, column: column)
    }

    /// The same settled by the state.
    __consuming func anchoredDraggable<T: Hashable>(_ state: AnchoredDraggableState<T>, orientation: Orientation, enabled: Bool = true,
                                        reverseDirection: Bool? = nil, interactionSource: MutableInteractionSource? = nil,
                                        startDragImmediately: Bool = false, overscrollEffect: OverscrollEffect,
                                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        let reverse = reverseDirection ?? (orientation == .horizontal && Composer.current != nil && LocalLayoutDirection.current == .rtl)
        return anchoredDraggable(state, orientation: orientation, enabled: enabled, reverseDirection: reverse, interactionSource: interactionSource,
                                 startDragImmediately: startDragImmediately, overscrollEffect: overscrollEffect, settle: { await state.settle($0) },
                                 file: file, line: line, column: column)
    }
}

extension Modifier {
    /// The same with the caller's own way to settle (Compose's flingBehavior).
    __consuming package func anchoredDraggable<T: Hashable>(_ state: AnchoredDraggableState<T>, orientation: Orientation, enabled: Bool, reverseDirection: Bool = false, interactionSource: MutableInteractionSource? = nil,
                                        startDragImmediately: Bool = false, overscrollEffect: OverscrollEffect? = nil,
                                        settle: @escaping @MainActor (CGFloat) async -> CGFloat, file: StaticString, line: UInt, column: UInt) -> Modifier {
        // A state made outside of the composition settles by this window's frames too.
        if state.clock == nil { state.clock = Composer.current?.composition.recomposer?.frameClock }
        let ds = remember(ObjectIdentifier(state), file: file, line: line, column: column) { AnchoredDragAdapter(state) }
        overscrollEffect?.bounce?.clock = state.clock
        ds.overscroll = overscrollEffect
        // Whether it moves is asked when the finger lands (MovingDraggable), so the page isn't composed again for it.
        return draggable(ds, orientation: orientation, enabled: enabled, interactionSource: interactionSource,
                         startDragImmediately: startDragImmediately,
                         onDragStarted: { _ in MainActor.assumeIsolated { state.stopAnimation() } },
                         onDragStopped: { v in Task { @MainActor in
                             #if os(Android) || os(Linux)
                             // The same touch may have sent it somewhere, as a tap on a menu's item does: that goes on.
                             if !state.held { return }
                             #endif
                             if let overscrollEffect {
                                 await overscrollEffect.applyToFling(v) { speed in speed - (await settle(speed)) }
                             } else {
                                 _ = await settle(v)
                             }
                         } },
                         reverseDirection: reverseDirection, file: file, line: line, column: column)
    }
}

/// Something that can be caught while it moves by itself.
protocol MovingDraggable { var isMoving: Bool { get } }
final class AnchoredDragAdapter<T: Hashable>: DraggableState, MovingDraggable {
    var isMoving: Bool { state.animating.untrackedValue }
    let state: AnchoredDraggableState<T>
    var overscroll: OverscrollEffect?
    init(_ s: AnchoredDraggableState<T>) { state = s }
    func dispatchRawDelta(_ delta: CGFloat) {
        if let overscroll { _ = overscroll.applyToScroll(delta, source: .userInput) { state.dispatchRawDelta($0) } } else { state.dispatchRawDelta(delta) }
    }
}
#endif
