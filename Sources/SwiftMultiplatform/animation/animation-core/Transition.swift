/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif
#if canImport(UIKit)
import UIKit
#endif


// androidx.compose.animation.core.Transition: updateTransition / rememberTransition, Transition.animate*,
// createChildTransition, MutableTransitionState, SeekableTransitionState; and InfiniteTransition.

// MARK: - Frame driver

/// Something advanced once per frame while it has work.
protocol FrameDriven: AnyObject {
    /// Advances to frame time `now`; returns false when there is nothing left to animate.
    func onFrame(_ now: Int64) -> Bool
    /// Its driver left the composition (Compose's Transition.onDisposed).
    func disposed()
}
extension FrameDriven { func disposed() {} }

/// Runs a FrameDriven on the composition's frame clock: sleeps until `wake()`, then advances each frame until
/// the target reports it's done (so an idle transition doesn't keep the display link running).
final class FrameDriver: RememberObserver {
    weak var target: (any FrameDriven)?
    weak var clock: FrameClock?
    private var task: Task<Void, Never>?
    private var waiter: CheckedContinuation<Void, Never>?
    private var pending = false

    init(clock: FrameClock?) { self.clock = clock }

    func wake() {
        pending = true
        if let w = waiter { waiter = nil; w.resume() }
    }

    func onRemembered() { start() }
    func onForgotten() { stop(); target?.disposed() }
    func onAbandoned() { stop() }

    private func start() {
        guard task == nil else { return }
        let clock = self.clock
        task = Task { @MainActor [weak self] in
            await FrameClock.$current.withValue(clock) {
                while !Task.isCancelled {
                    guard let self else { return }
                    if !self.pending {
                        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in self.waiter = c }
                        if Task.isCancelled { return }
                    }
                    self.pending = false
                    let left: Bool? = await withFrames { [weak self] now in
                        guard let t = self?.target else { return true }
                        return t.onFrame(now) ? nil : false
                    }
                    if left == true { return }
                }
            }
        }
    }
    private func stop() {
        task?.cancel(); task = nil
        if let w = waiter { waiter = nil; w.resume() }
    }
}

// MARK: - Segment and TransitionState

/// Compose's Transition.Segment: the states a transition animates between.
public struct TransitionSegment<S: Equatable>: Equatable {
    public let initialState: S
    public let targetState: S
    public init(initialState: S, targetState: S) { self.initialState = initialState; self.targetState = targetState }
    /// Compose's `initial isTransitioningTo target`.
    public func isTransitioningTo(_ initial: S, _ target: S) -> Bool { initial == initialState && target == targetState }
    public func isTransitioning(from initial: S, to target: S) -> Bool { isTransitioningTo(initial, target) }
}

/// Compose's TransitionState: the source of a Transition's current and target states.
open class TransitionState<S: Equatable> {
    let currentBox: MutableState<S>
    let targetBox: MutableState<S>
    weak var transition: Transition<S>?
    init(_ initial: S) { currentBox = mutableStateOf(initial); targetBox = mutableStateOf(initial) }
    /// Observable.
    public var currentState: S { currentBox.value }
    /// Observable.
    public var targetState: S { targetBox.value }
}

/// Compose's MutableTransitionState: set `targetState` (even before the first composition, to animate in on
/// appear); `currentState` follows once the transition finishes.
public final class MutableTransitionState<S: Equatable>: TransitionState<S> {
    public override init(_ initialState: S) { super.init(initialState) }
    public override var targetState: S {
        get { targetBox.value }
        set { targetBox.value = newValue; transition?.wake() }
    }
    /// True when settled (current == target and nothing is running).
    public var isIdle: Bool { currentState == targetState && !(transition?.isRunning ?? false) }
}

/// Compose's SeekableTransitionState: the transition follows `fraction` (predictive back, scrubbing) until
/// `animateTo` or `snapTo` finishes it. A new target in the middle of a segment starts from where that one was going.
public final class SeekableTransitionState<S: Equatable>: TransitionState<S> {
    let fractionBox = mutableStateOf(Float(0))
    /// Counts the calls: a newer one ends the one that runs, as Compose's mutex.
    private var token = 0
    /// The segments that were cut off and still run to their end, for the values the new one starts from.
    private var initialValueRuns: [SeekingAnimationState] = []
    /// Of `animateTo`.
    private var currentRun: SeekingAnimationState?
    private var lastFrameNanos: Int64?
    public override init(_ initialState: S) { super.init(initialState) }
    /// Observable: how far the seek is from currentState (0) to targetState (1).
    public var fraction: Float { fractionBox.value }

#if os(Android) || os(Linux)
    /// Calls of `seekTo` and `animateTo` that wait for the composition to see their target.
    private var compositionWaits: [Int: CheckedContinuation<Void, Never>] = [:]
    private var lastWait = 0
    /// The segment's length when it was last looked at, and whether a look is on its way.
    private var totalDurationNanos: Int64 = 0
    private var durationLookPending = false

#endif
}

#if os(Android) || os(Linux)
extension SeekableTransitionState {
    /// Compose's SeekableTransitionState.seekTo.
    @MainActor
    public func seekTo(_ fraction: Float, targetState: S? = nil) async {
        let oldTarget = targetBox.untrackedValue
        let target = targetState ?? oldTarget
        guard let transition else { return }
        let my = takeOver()
        let fraction = min(max(fraction, 0), 1)
        if target != oldTarget {
            moveAnimationToInitialState()
            transition.updateTarget(target)
            if currentBox.untrackedValue != oldTarget { currentBox.value = oldTarget }   // Compose's updateTarget
            transition.resetAnimationFraction(fraction)
        } else {
            currentRun = nil
            if currentBox.untrackedValue == target { return }       // nothing to seek between
        }
        fractionBox.value = fraction
        var running: Task<Void, Never>?
        if initialValueRuns.isEmpty { lastFrameNanos = nil } else { running = Task { @MainActor in await self.runAnimations(my) } }
        await composed(my)
        if my == token, !Task.isCancelled { seekToFraction() }
        await running?.value
    }

    /// Compose's SeekableTransitionState.animateTo: animates the rest of the way, then settles there.
    @MainActor
    public func animateTo(_ targetState: S? = nil, animationSpec: AnimationSpec? = nil) async {
        let oldTarget = targetBox.untrackedValue
        let target = targetState ?? oldTarget
        guard let transition else { return }
        let my = takeOver()
        if target != oldTarget {
            moveAnimationToInitialState()
            fractionBox.value = 0
            transition.updateTarget(target)
            if currentBox.untrackedValue != oldTarget { currentBox.value = oldTarget }
        }
        if transition.seenTarget != target {
            await oneFrame(my)         // the composition needs a frame
            guard my == token, !Task.isCancelled else { return }
            await composed(my)
        }
        guard my == token, !Task.isCancelled, currentBox.untrackedValue != target else { return }
        if fractionBox.value < 1 && (currentRun == nil || currentRun?.spec != animationSpec) { currentRun = makeRun(animationSpec) }
        await runAnimations(my)
        guard my == token, !Task.isCancelled else { return }
        currentBox.value = target
        fractionBox.value = 0
        transition.onTransitionEnd()
    }

    /// Compose's SeekableTransitionState.snapTo.
    @MainActor
    public func snapTo(_ targetState: S? = nil) async {
        let target = targetState ?? targetBox.untrackedValue
        guard let transition else { return }
        if currentBox.untrackedValue == target && targetBox.untrackedValue == target { return }
        let my = takeOver()
        endAllAnimations()
        lastFrameNanos = nil
        fractionBox.value = 0
        let reset: Float = target == currentBox.untrackedValue ? transitionResetSnapCurrent
            : target == targetBox.untrackedValue ? transitionResetSnapTarget : transitionResetSnap
        transition.updateTarget(target)
        targetBox.value = target
        currentBox.value = target
        transition.resetAnimationFraction(reset)
        if reset == transitionResetSnap {
            await composed(my)
            guard my == token, !Task.isCancelled else { return }
        }
        transition.onTransitionEnd()
    }

    /// This call is the one that runs now, as Compose's mutex: those before it end.
    @MainActor private func takeOver() -> Int {
        token += 1
        resumeCompositionWaits()
        return token
    }

    /// The composition saw the target (or the transition left): who waited for that goes on.
    func resumeCompositionWaits() {
        if compositionWaits.isEmpty { return }
        let waits = compositionWaits
        compositionWaits = [:]
        for c in waits.values { c.resume() }
    }

    /// Waits until the composition has seen the new target: its animations don't know where to go before.
    @MainActor private func composed(_ my: Int) async {
        while my == token, !Task.isCancelled, let t = transition, let seen = t.seenTarget, seen != targetBox.untrackedValue {
            lastWait += 1
            let id = lastWait
            await withTaskCancellationHandler {
                await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
                    if Task.isCancelled { c.resume() } else { compositionWaits[id] = c }
                }
            } onCancel: { DispatchQueue.main.async { self.compositionWaits.removeValue(forKey: id)?.resume() } }
        }
    }

    /// The frame that sets the clock, or the next step of what runs.
    @MainActor private func oneFrame(_ my: Int) async {
        let scale = MotionDurationScale.current
        if scale <= 0 { endAllAnimations(); return }
        _ = await withFrames { now -> Void? in
            guard my == self.token else { return () }
            if self.lastFrameNanos == nil { self.lastFrameNanos = now } else { self.animationFrame(now, scale: scale) }
            return ()
        }
    }

    @MainActor private func runAnimations(_ my: Int) async {
        guard my == token, hasRuns else { return }
        let scale = MotionDurationScale.current
        if scale <= 0 { endAllAnimations(); lastFrameNanos = nil; return }
        // Compose's animateOneFrameLambda: the frame's values are made inside the frame, so that it composes and draws them.
        _ = await withFrames { now -> Void? in
            guard my == self.token, self.transition != nil else { return () }
            if self.lastFrameNanos == nil { self.lastFrameNanos = now; return nil }
            self.animationFrame(now, scale: scale)
            return self.hasRuns ? nil : ()
        }
        if my == token && !hasRuns { lastFrameNanos = nil }
    }

    private var hasRuns: Bool { currentRun != nil || !initialValueRuns.isEmpty }

    private func animationFrame(_ now: Int64, scale: Float) {
        guard let transition else { return }
        let delta = Int64(Double(now - (lastFrameNanos ?? now)) / Double(scale))
        lastFrameNanos = now
        if !initialValueRuns.isEmpty {
            for run in initialValueRuns { run.advance(delta, total: run.durationNanos); run.isComplete = true }
            transition.updateInitialValues()         // who still follows a run takes it back
            initialValueRuns.removeAll { $0.isComplete }
        }
        if let run = currentRun {
            run.durationNanos = transition.seekDurationNanos()
            run.advance(delta, total: run.durationNanos)
            fractionBox.value = run.value
            if run.value >= 1 { currentRun = nil }
            seekToFraction()
        }
    }

    private func endAllAnimations() {
        transition?.clearInitialAnimations()
        initialValueRuns = []
        if currentRun != nil {
            currentRun = nil
            fractionBox.value = 1
            seekToFraction()
        }
    }

    private func seekToFraction() {
        guard let transition else { return }
        totalDurationNanos = transition.seekDurationNanos()
        transition.seekAnimations(Int64((Double(fractionBox.value) * Double(totalDurationNanos)).rounded()))
    }

    /// Compose observes the transition's length: a new one (an animation or a child that came) seeks again.
    func durationMayHaveChanged() {
        if durationLookPending { return }
        durationLookPending = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.durationLookPending = false
            guard let transition = self.transition else { return }
            let total = transition.seekDurationNanos()
            if total == self.totalDurationNanos { return }
            if let run = self.currentRun {
                self.totalDurationNanos = total
                if run.progressNanos > total { self.endAllAnimations() } else { run.durationNanos = total }
            } else if total != 0 && self.currentBox.untrackedValue != self.targetBox.untrackedValue {
                self.seekToFraction()
            }
        }
    }

    /// The segment that runs now goes on by itself: the next one takes its values as where to start.
    private func moveAnimationToInitialState() {
        guard let transition else { return }
        var run = currentRun
        currentRun = nil
        if run == nil {
            let total = transition.seekDurationNanos(), f = fractionBox.value
            if total <= 0 || f >= 1 || currentBox.untrackedValue == targetBox.untrackedValue { return }
            let new = SeekingAnimationState()
            new.start = f
            new.value = f
            run = new
        }
        guard let run else { return }
        run.durationNanos = transition.seekDurationNanos()
        initialValueRuns.append(run)
        transition.setInitialAnimations(run)
    }

    private func makeRun(_ spec: AnimationSpec?) -> SeekingAnimationState {
        var velocity: Float = 0
        if let running = currentRun, running.progressNanos > 0 {
            if let animation = running.animation { velocity = animation.getVelocityVectorFromNanos(running.progressNanos).first ?? 0 }
            else if running.durationNanos > 0 { velocity = Float(1e9 / Double(running.durationNanos)) }
        }
        let run = SeekingAnimationState()
        run.spec = spec
        run.start = fractionBox.value
        run.value = run.start
        if let spec {
            run.animation = TargetBasedAnimation(animationSpec: spec, typeConverter: .float, initialValue: run.start, targetValue: 1,
                                                 initialVelocityVector: [velocity])
        }
        return run
    }
}

/// Compose's ResetAnimationSnap, ResetAnimationSnapCurrent and ResetAnimationSnapTarget: what `snapTo` asks of the animations.
let transitionResetSnap: Float = -3, transitionResetSnapCurrent: Float = -4, transitionResetSnapTarget: Float = -5
#else
extension SeekableTransitionState {
    /// Seeks to `fraction` toward `targetState` (default: the current target).
    @MainActor
    public func seekTo(_ fraction: Float, targetState: S? = nil) async {
        token += 1
        let my = token
        if let t = targetState, t != targetBox.untrackedValue {
            moveAnimationToInitialState()
            targetBox.value = t
        } else {
            currentRun = nil
        }
        fractionBox.value = min(max(fraction, 0), 1)
        if initialValueRuns.isEmpty { lastFrameNanos = nil }
        await composed(my)
        guard my == token, !Task.isCancelled else { return }
        transition?.seek(fraction: fractionBox.value)
        await runAnimations(my)
    }

    /// Animates the rest of the way to `targetState` (default: the current target), then settles there.
    @MainActor
    public func animateTo(_ targetState: S? = nil, animationSpec: AnimationSpec? = nil) async {
        token += 1
        let my = token
        if let t = targetState, t != targetBox.untrackedValue {
            let old = targetBox.untrackedValue
            moveAnimationToInitialState()
            fractionBox.value = 0
            targetBox.value = t
            if currentBox.untrackedValue != old { currentBox.value = old }
        }
        await composed(my)
        guard my == token, !Task.isCancelled else { return }
        if transition != nil, currentBox.untrackedValue != targetBox.untrackedValue || !initialValueRuns.isEmpty {
            if fractionBox.value < 1 && (currentRun == nil || currentRun?.spec != animationSpec) {
                currentRun = makeRun(animationSpec)
            }
            await runAnimations(my)
            if Task.isCancelled || my != token { return }
        }
        settle(at: targetBox.value)
    }

    /// Jumps to `targetState` (default: the current target).
    @MainActor    // as the other two: a nonisolated async function runs on the pool's threads, and this one changes state
    public func snapTo(_ targetState: S? = nil) async { token += 1; settle(at: targetState ?? targetBox.value) }

    /// A run from the fraction where it is to 1, with the speed of the one it takes over from.
    private func makeRun(_ spec: AnimationSpec?) -> SeekingAnimationState {
        var velocity: Float = 0
        if let running = currentRun, running.progressNanos > 0 {
            if let animation = running.animation { velocity = animation.getVelocityVectorFromNanos(running.progressNanos).first ?? 0 }
            else if running.durationNanos > 0 { velocity = Float(1e9 / Double(running.durationNanos)) }
        }
        let run = SeekingAnimationState()
        run.spec = spec
        run.start = fractionBox.value
        run.value = run.start
        if let spec {
            run.animation = TargetBasedAnimation(animationSpec: spec, typeConverter: .float, initialValue: run.start, targetValue: 1,
                                                 initialVelocityVector: [velocity])
        }
        return run
    }

    /// The segment that runs now goes on by itself: the next one takes its values as where to start.
    private func moveAnimationToInitialState() {
        guard let transition else { return }
        var run = currentRun
        currentRun = nil
        if run == nil {
            let total = transition.seekDurationNanos(), f = fractionBox.value
            if total <= 0 || f >= 1 || currentBox.untrackedValue == targetBox.untrackedValue { return }
            let new = SeekingAnimationState()
            new.start = f
            new.value = f
            run = new
        }
        guard let run else { return }
        // From here on it runs evenly to its end, over what was left of it.
        run.durationNanos = transition.seekDurationNanos()
        initialValueRuns.append(run)
        transition.setInitialAnimations(run)
    }

    @MainActor
    private func runAnimations(_ my: Int) async {
        var waited = 0
        while my == token && !Task.isCancelled && (currentRun != nil || initialValueRuns.contains { !$0.isComplete }) {
            let scale = MotionDurationScale.current
            if scale <= 0 {
                for run in initialValueRuns { run.value = 1; run.isComplete = true }
                currentRun = nil
                fractionBox.value = 1
                transition?.seek(fraction: 1)
                return
            }
            let now = await withFrameNanos()
            guard my == token, !Task.isCancelled, let transition else { return }
            // The segment's length is known once the new target has been composed, so it is asked for on every frame.
            let total = transition.seekDurationNanos()
            let delta = lastFrameNanos.map { Int64(Double(now - $0) / Double(scale)) } ?? 0
            for run in initialValueRuns where !run.isComplete { run.advance(delta, total: run.durationNanos) }
            if let run = currentRun {
                if total <= 0 && run.animation == nil {
                    waited += 1
                    if waited > 2 { currentRun = nil }
                    continue
                }
                run.durationNanos = total
                run.advance(delta, total: total)
                fractionBox.value = run.value
                if run.value >= 1 { currentRun = nil }
            }
            lastFrameNanos = now
            transition.seek(fraction: fractionBox.value)
        }
    }

    /// Waits until the composition has seen the new target: its animations don't know where to go before.
    @MainActor private func composed(_ my: Int) async {
        var frames = 0
        while let tr = transition, let seen = tr.seenTarget, seen != targetBox.untrackedValue, frames < 10, my == token, !Task.isCancelled {
            _ = await withFrameNanos(); frames += 1
        }
    }

    private func settle(at s: S) {
        currentRun = nil
        lastFrameNanos = nil
        if !initialValueRuns.isEmpty { initialValueRuns = []; transition?.clearInitialAnimations() }
        targetBox.value = s
        transition?.seek(fraction: 1)
        currentBox.value = s
        fractionBox.value = 0
    }
}
#endif

/// Compose's SeekableTransitionState.SeekingAnimationState: a segment's fraction while it runs by the clock.
final class SeekingAnimationState {
    var progressNanos: Int64 = 0
    var spec: AnimationSpec?
    var animation: TargetBasedAnimation<Float>?
    var start: Float = 0
    var value: Float = 0
    var durationNanos: Int64 = 0
    var isComplete = false

    func advance(_ delta: Int64, total: Int64) {
        progressNanos += delta
        let length = animation.map { $0.durationNanos } ?? Int64((1 - Double(start)) * Double(total))
        if length <= 0 || progressNanos >= length { value = 1; isComplete = true; return }
        let v = animation.map { $0.getValueFromNanos(progressNanos) } ?? start + (1 - start) * Float(Double(progressNanos) / Double(length))
        value = v.isNaN ? 1 : min(max(v, 0), 1)
    }
}

/// Compose's DeferredTransitionState: a transition whose next target is prepared (`defer`) before it starts (`animateTo`), so that
/// what enters can be composed, measured and moved by a gesture first.
public final class DeferredTransitionState<S: Equatable>: TransitionState<S> {
    let pendingBox = mutableStateOf(nil as S?)
    public override init(_ initialState: S) { super.init(initialState) }
    /// Observable: the target that is prepared, nil when none is.
    public var pendingTargetState: S? { pendingBox.value }
    /// Prepares `targetState` without animating to it; the current target takes back what was prepared.
    public func `defer`(_ targetState: S) {
        let pending: S? = targetBox.untrackedValue == targetState ? nil : targetState
        if pendingBox.untrackedValue != pending { pendingBox.value = pending; transition?.wake() }
    }
    /// Animates to `targetState`.
    public func animateTo(_ targetState: S) {
        if pendingBox.untrackedValue != nil { pendingBox.value = nil }
        if targetBox.untrackedValue != targetState { targetBox.value = targetState }
        transition?.wake()
    }
}

// MARK: - Transition

/// One animated value of a Transition.
/// Compose's `Transition.TransitionAnimationState` as a tool sees it: its label and value.
public protocol TransitionAnimationInfo: AnyObject {
    var label: String { get }
    var anyValue: Any { get }
}
/// A transition as a tool sees it, of any state type.
public protocol TransitionInfo: AnyObject {
    var label: String? { get }
    var animations: [any TransitionAnimationInfo] { get }
    var transitions: [any TransitionInfo] { get }
}

protocol TransitionAnimation: AnyObject {
    /// Advances to the transition's play time; true when finished.
    func advance(_ playTimeNanos: Int64) -> Bool
    func seek(fraction: Float, totalNanos: Int64)
    #if os(Android) || os(Linux)
    /// A seek of the transition to this play time.
    func seek(playTime: Int64)
    #endif
    /// The next update of the target starts anew, also when it is the same.
    func reset()
    var seekDurationNanos: Int64 { get }
    var isFinished: Bool { get }
}

#if os(Android) || os(Linux)
extension TransitionAnimation {
    func seek(playTime: Int64) { seek(fraction: 1, totalNanos: playTime) }
}
#endif

/// Compose's Transition: animates any number of values when its target state changes; all of them finish
/// together before `currentState` moves to the target. Interrupted animations continue from their current
/// value and velocity.
public class Transition<S: Equatable>: FrameDriven, TransitionInfo {
    private let rawLabel: String?
    /// A child's has its parent's before it, as Compose's: `Parent > ChildTransition`.
    public var label: String? {
        guard let outer = parent?.hostLabel else { return rawLabel }
        return rawLabel.map { "\(outer) > \($0)" } ?? outer
    }
    let state: TransitionState<S>
    let runningBox = mutableStateOf(false)
    /// Play time of the running segment (scaled by MotionDurationScale).
    public private(set) var playTimeNanos: Int64 = 0
    private var startTimeNanos: Int64?
    var running: [ObjectIdentifier: TransitionAnimation] = [:]
    private var children: [ObjectIdentifier: () -> TransitionChild?] = [:]
    private var animationOrder: [ObjectIdentifier] = [], childOrder: [ObjectIdentifier] = []
    /// Compose's `Transition.animations`: those in the composition, in the order they came.
    public var animations: [any TransitionAnimationInfo] { animationOrder.compactMap { running[$0] as? any TransitionAnimationInfo } }
    /// Compose's `Transition.transitions`: the child transitions.
    public var transitions: [any TransitionInfo] { childOrder.compactMap { children[$0]?() as? any TransitionInfo } }
    weak var parent: TransitionChildHost?
    /// Only of a deferred transition and its children.
    private var pendingBox: MutableState<S?>?
    /// Observable: the target that a DeferredTransition has prepared.
    public var pendingTargetState: S? { pendingBox?.value }
    /// A DeferredTransition, or a child of one.
    var isDeferred: Bool { self is DeferredTransition<S> || (parent?.isDeferredHost ?? false) }
    /// Transition.updatePendingTarget. What is taken back animates from where it is to the target.
    func updatePendingTarget(_ value: S?) {
        let box = pendingBox ?? mutableStateOf(nil as S?)
        if pendingBox == nil { pendingBox = box }
        let previous = box.untrackedValue
        guard previous != value else { return }
        box.value = value
        guard let previous, value == nil, state.targetBox.untrackedValue == state.currentBox.untrackedValue else { return }
        if previous != state.currentBox.untrackedValue { state.currentBox.value = previous }
        for a in running.values { a.reset() }
        wake()
    }
    var driver: FrameDriver?
    /// Where the last seek put it.
    private(set) var seekPlayTimeNanos: Int64 = 0
    /// At rest: nothing to seek or run to, here or above.
    var isSettled: Bool { parent?.isSettledHost ?? (state.currentBox.untrackedValue == state.targetBox.untrackedValue) }
    #if os(Android) || os(Linux)
    /// Compose's `updateTarget`, as a seekable state calls it: the segment starts at the old target and every animation is made anew.
    func updateTarget(_ target: S) {
        let old = state.targetBox.untrackedValue
        guard old != target else { return }
        if state.currentBox.untrackedValue != old { state.currentBox.value = old }
        state.targetBox.value = target
        playTimeNanos = 0
        for a in running.values { a.reset() }
    }
    /// Compose's `seekAnimations`.
    func seekAnimations(_ playTime: Int64) {
        playTimeNanos = playTime
        seekPlayTimeNanos = playTime
        if !runningBox.untrackedValue { runningBox.value = true }
        for a in running.values { a.seek(playTime: playTime) }
        for c in children.values { c()?.seekChildAnimations(playTime) }
    }
    func resetAnimationFraction(_ fraction: Float) {
        for a in running.values { (a as? TransitionInitialValues)?.resetAnimationValue(fraction) }
        for c in children.values { c()?.resetChildAnimationFraction(fraction) }
    }
    func updateInitialValues() {
        for a in running.values { (a as? TransitionInitialValues)?.updateInitialValue(playTime: playTimeNanos) }
        for c in children.values { c()?.updateChildInitialValues() }
    }
    /// Compose's `onTransitionEnd`: a child is at its target when its parent's segment ends.
    /// A state held outside is left settled, not for ever on its way.
    func disposed() {
        if !(state is SeekableTransitionState<S>), state.currentBox.untrackedValue != state.targetBox.untrackedValue {
            state.currentBox.value = state.targetBox.untrackedValue
        }
        if runningBox.untrackedValue { runningBox.value = false }
    }

    func onTransitionEnd() {
        playTimeNanos = 0
        seekPlayTimeNanos = 0
        startTimeNanos = nil
        if parent != nil && state.currentBox.untrackedValue != state.targetBox.untrackedValue {
            state.currentBox.value = state.targetBox.untrackedValue
        }
        if runningBox.untrackedValue { runningBox.value = false }
        // What is not one of the transition's own values (shared bounds, a content's size) is brought to its end and told of it.
        for a in running.values where !(a is TransitionInitialValues) { a.seek(fraction: 1, totalNanos: a.seekDurationNanos) }
        for c in children.values { c()?.endChildTransition() }
    }
    /// An animation or a child that came or changed: a seek has a length to look at again.
    func durationMayHaveChanged() {
        if let parent { parent.childDurationMayHaveChanged() }
        else { (state as? SeekableTransitionState<S>)?.durationMayHaveChanged() }
    }
    #endif

    /// Its own state, or the parent's: a child of a seekable transition is moved by the seek too.
    var isSeekable: Bool { state is SeekableTransitionState<S> || (parent?.isSeekableHost ?? false) }

    init(state: TransitionState<S>, label: String?) {
        self.state = state; rawLabel = label
        state.transition = self
    }

    /// Observable.
    public var currentState: S { state.currentState }
    /// Observable.
    public var targetState: S { state.targetState }
    /// Observable: true while any animation of this transition (or a child) runs.
    public var isRunning: Bool { runningBox.value }
    public typealias Segment = TransitionSegment<S>
    public var segment: TransitionSegment<S> { TransitionSegment(initialState: currentState, targetState: targetState) }
    /// The longest animation's duration in the current segment.
    public var totalDurationNanos: Int64 { seekDurationNanos() }

    func setTarget(_ target: S) {
        if state.targetBox.untrackedValue != target { state.targetBox.value = target }
        sawTarget()
    }
    /// At rest in `s`, without an animation to it.
    func starts(at s: S) {
        seenTarget = s
        if state.currentBox.untrackedValue != s { state.currentBox.value = s }
    }
    /// The target that the composition saw last.
    private(set) var seenTarget: S?
    /// Transition.updateTarget: a segment that is cut short starts the next one from the state it was going to.
    func sawTarget() {
        let new = state.targetBox.untrackedValue
        guard let old = seenTarget else { seenTarget = new; return }
        guard old != new else { return }
        seenTarget = new
        #if os(Android) || os(Linux)
        // A seekable state has done `updateTarget` itself, before the composition.
        if state is SeekableTransitionState<S> { return }
        #endif
        // Compose's updateTarget: every animation is made anew, from where it is, also one whose own target stays the same
        // (its spec is that of the new segment).
        for a in running.values { a.reset() }
        if !(state is SeekableTransitionState<S>), state.currentBox.untrackedValue != old { state.currentBox.value = old }
    }

    func add(_ a: TransitionAnimation) {
        let id = ObjectIdentifier(a)
        if running[id] == nil { animationOrder.append(id) }
        running[id] = a
        #if os(Android) || os(Linux)
        if isSeekable { durationMayHaveChanged() }
        #endif
    }
    func remove(_ a: TransitionAnimation) {
        let id = ObjectIdentifier(a)
        running[id] = nil; animationOrder.removeAll { $0 == id }
    }
    func addChild(_ c: TransitionChild) {
        let id = ObjectIdentifier(c)
        if children[id] == nil { childOrder.append(id) }
        children[id] = { [weak c] in c }
        #if os(Android) || os(Linux)
        if isSeekable { durationMayHaveChanged() }
        #endif
    }
    func removeChild(_ c: TransitionChild) {
        let id = ObjectIdentifier(c)
        children[id] = nil; childOrder.removeAll { $0 == id }
    }

    /// Something changed (a new target or animation): run frames until everything settles.
    func wake() {
        if isSeekable { return }
        let busy = state.currentBox.untrackedValue != state.targetBox.untrackedValue
            || running.values.contains { !$0.isFinished }
            || children.values.contains { $0()?.needsFrames ?? false }
        guard busy else { return }
        if !runningBox.untrackedValue { runningBox.value = true }
        if let p = parent { p.childNeedsFrames() } else { driver?.wake() }
    }

    func onFrame(_ now: Int64) -> Bool {
        if startTimeNanos == nil { startTimeNanos = now }
        return advance(to: scaledPlayTime(now - startTimeNanos!, total: .max / 2))
    }

    /// Advances every animation (and child) to `playTime`; settles when all have finished.
    func advance(to playTime: Int64) -> Bool {
        playTimeNanos = playTime
        var done = true
        for a in running.values where !a.advance(playTime) { done = false }
        for c in children.values { if let c = c(), !c.advanceChild(playTime) { done = false } }
        if done {
            if state.currentBox.untrackedValue != state.targetBox.untrackedValue { state.currentBox.value = state.targetBox.untrackedValue }
            if runningBox.untrackedValue { runningBox.value = false }
            playTimeNanos = 0
            startTimeNanos = nil
            for a in running.values { (a as? TransitionOffsetResettable)?.resetOffset() }
        }
        return !done
    }

    /// SeekableTransitionState's new segment: what runs now gives the values it starts from.
    func setInitialAnimations(_ run: SeekingAnimationState) {
        for a in running.values { (a as? TransitionInitialValues)?.setInitialValueAnimation(run) }
        for c in children.values { c()?.setInitialChildAnimations(run) }
    }
    func clearInitialAnimations() {
        for a in running.values { (a as? TransitionInitialValues)?.clearInitialAnimation() }
        for c in children.values { c()?.clearInitialChildAnimations() }
    }

    func seekDurationNanos() -> Int64 {
        max(running.values.map(\.seekDurationNanos).max() ?? 0, children.values.compactMap { $0()?.childSeekDurationNanos }.max() ?? 0)
    }

    /// Seekable transitions: every animation at `fraction` of the current→target segment.
    func seek(fraction: Float) { seek(fraction: fraction, totalNanos: seekDurationNanos()) }

    func seek(fraction: Float, totalNanos total: Int64) {
        seekPlayTimeNanos = Int64(Double(total) * Double(fraction))
        for a in running.values { a.seek(fraction: fraction, totalNanos: total) }
        for c in children.values { c()?.seekChild(fraction: fraction, totalNanos: total) }
        let running = fraction > 0 && fraction < 1
        if runningBox.untrackedValue != running { runningBox.value = running }
    }
}

/// Parent side of child transitions (lets a Transition<C> report to a Transition<S> without generics).
protocol TransitionChildHost: AnyObject {
    func childNeedsFrames()
    var hostLabel: String? { get }
    var isSeekableHost: Bool { get }
    var isSettledHost: Bool { get }
    #if os(Android) || os(Linux)
    func childDurationMayHaveChanged()
    #endif
    var isDeferredHost: Bool { get }
    /// The play time of the transition at the top: a child that has finished gets a new target at that time.
    var hostPlayTimeNanos: Int64 { get }
}
protocol TransitionChild: AnyObject {
    var needsFrames: Bool { get }
    var childSeekDurationNanos: Int64 { get }
    func seekChild(fraction: Float, totalNanos: Int64)
    #if os(Android) || os(Linux)
    func seekChildAnimations(_ playTime: Int64)
    func resetChildAnimationFraction(_ fraction: Float)
    func updateChildInitialValues()
    func endChildTransition()
    #endif
    func setInitialChildAnimations(_ run: SeekingAnimationState)
    func clearInitialChildAnimations()
    func advanceChild(_ playTime: Int64) -> Bool
}
protocol TransitionOffsetResettable: AnyObject { func resetOffset() }
protocol TransitionInitialValues: AnyObject {
    #if os(Android) || os(Linux)
    func resetAnimationValue(_ fraction: Float)
    func updateInitialValue(playTime: Int64)
    #endif
    func setInitialValueAnimation(_ run: SeekingAnimationState)
    func clearInitialAnimation()
}

extension Transition: TransitionChildHost {
    var hostLabel: String? { label }
    var isSeekableHost: Bool { isSeekable }
    var isSettledHost: Bool { isSettled }
    #if os(Android) || os(Linux)
    func childDurationMayHaveChanged() { durationMayHaveChanged() }
    #endif
    var isDeferredHost: Bool { isDeferred }
    var hostPlayTimeNanos: Int64 { parent?.hostPlayTimeNanos ?? playTimeNanos }
    func childNeedsFrames() {
        if !runningBox.untrackedValue { runningBox.value = true }
        if let p = parent { p.childNeedsFrames() } else { driver?.wake() }
    }
}
extension Transition: TransitionChild {
    var needsFrames: Bool {
        state.currentBox.untrackedValue != state.targetBox.untrackedValue || running.values.contains { !$0.isFinished }
    }
    func advanceChild(_ playTime: Int64) -> Bool { !advance(to: playTime) }
    var childSeekDurationNanos: Int64 { seekDurationNanos() }
    func seekChild(fraction: Float, totalNanos: Int64) { seek(fraction: fraction, totalNanos: totalNanos) }
    #if os(Android) || os(Linux)
    func seekChildAnimations(_ playTime: Int64) {
        if state.currentBox.untrackedValue != state.targetBox.untrackedValue { seekAnimations(playTime) }
    }
    func resetChildAnimationFraction(_ fraction: Float) { resetAnimationFraction(fraction) }
    func updateChildInitialValues() { updateInitialValues() }
    func endChildTransition() { onTransitionEnd() }
    #endif
    func setInitialChildAnimations(_ run: SeekingAnimationState) { setInitialAnimations(run) }
    func clearInitialChildAnimations() { clearInitialAnimations() }
}

/// Compose's Transition.TransitionAnimationState: one value animated by a transition.
public final class TransitionAnimationState<T>: TransitionAnimation, TransitionAnimationInfo, TransitionOffsetResettable, TransitionInitialValues, ComposeState {
    public let label: String
    let converter: TwoWayConverter<T>
    let valueBox: MutableState<T>
    public var value: T { valueBox.value }
    public var anyValue: Any { valueBox.value }
    public private(set) var animationSpec: AnimationSpec { didSet { segment = nil } }
    public private(set) var animation: TargetBasedAnimation<T>
    private var offset: Int64 = 0
    var isFinished = true
    #if os(Android) || os(Linux)
    /// Compose's `targetValue`: where the segment goes. `animation` can hold still while an earlier segment's run is followed.
    private var goal: T
    /// Compose's resetSnapValue: -1 nothing, -2 to be made anew, -3 snapped, from 0 on the fraction of a seek that started the segment.
    private var resetSnap: Float = -1
    private var seeking = false
    private var velocity: [Float] = []
    private var useOnlyInitialValue = false
    private var initialValueRun: (animation: TargetBasedAnimation<T>, offset: Int64, run: SeekingAnimationState)?
    func reset() { resetSnap = -2 }
    #else
    private var resets = false
    func reset() { resets = true }
    #endif
    weak var transitionPlayTime: AnyObject?
    // Seeking: the values at the segment's two states.
    var seekInitial: T { didSet { segment = nil } }
    var seekTarget: T { didSet { segment = nil } }
    private var segment: TargetBasedAnimation<T>?

    init(initial: T, target: T, spec: AnimationSpec, converter: TwoWayConverter<T>, label: String) {
        self.label = label; self.converter = converter; animationSpec = spec
        valueBox = MutableState(initial, policy: { _, _ in false })
        animation = TargetBasedAnimation(animationSpec: spec, typeConverter: converter, initialValue: initial, targetValue: target)
        seekInitial = initial; seekTarget = target
        #if os(Android) || os(Linux)
        goal = target
        // Compose's first animation is a spring from the initial value to itself, which takes no time: a spec's own length (a
        // keyframes' 300 ms) counts only once there is somewhere to go.
        if converter.toVector(initial) == converter.toVector(target) {
            animation = TargetBasedAnimation(animationSpec: .spring(), typeConverter: converter, initialValue: initial, targetValue: target)
        }
        #endif
        isFinished = converter.toVector(initial) == converter.toVector(target)
    }

#if os(Android) || os(Linux)
    /// Compose's `updateTargetValue`: a new segment starts from the current value and velocity, at the transition's play time.
    /// `forcedInitialValue` and `forcedInitialVelocity` start it from there (what a gesture hands over).
    func updateTarget(_ target: T, spec: AnimationSpec, playTime: Int64, forcedInitialValue: T? = nil, forcedInitialVelocity: [Float]? = nil) {
        animationSpec = spec
        let to = converter.toVector(target)
        if useOnlyInitialValue, let old = initialValueRun, to == converter.toVector(old.animation.targetValue) { return }
        let forced = forcedInitialValue.map(converter.toVector)
        if converter.toVector(goal) == to && resetSnap == -1 && (forced == nil || forced == converter.toVector(animation.initialValue)) { return }
        goal = target
        let from = forcedInitialValue ?? (resetSnap == transitionResetSnap ? target : valueBox.untrackedValue)
        var speed = seeking ? velocity : isFinished ? [] : animation.getVelocityVectorFromNanos(max(0, playTime - offset))
        if let forcedInitialValue {
            set(forcedInitialValue)
            if let forcedInitialVelocity { speed = forcedInitialVelocity }
        }
        if let old = initialValueRun, converter.toVector(old.animation.targetValue) == to {
            animation = TargetBasedAnimation(animationSpec: interruptionSpec, typeConverter: converter, initialValue: from, targetValue: from)
            offset = 0
        } else {
            var spec = spec
            // What is cut short goes on with its own spec only if that is a spring, else with the default one.
            if !isFinished && forced == nil && !seeking {
                switch spec {
                case .spring, .delayedSpring: break
                default: spec = interruptionSpec
                }
            }
            animation = TargetBasedAnimation(animationSpec: spec, typeConverter: converter, initialValue: from, targetValue: target,
                                             initialVelocityVector: speed)
            offset = playTime
        }
        isFinished = resetSnap == transitionResetSnap
        if resetSnap >= 0 { set(animation.getValueFromNanos(max(0, Int64(Double(seekDurationNanos) * Double(resetSnap)) - offset))) }
        else if resetSnap == transitionResetSnap { set(target) }
        useOnlyInitialValue = false
        resetSnap = -1
    }

    private var interruptionSpec: AnimationSpec {
#if os(Android) || os(Linux)
        .spring(visibilityThreshold: converter.visibilityThreshold)   // the type's own, as Compose
#else
        .spring(visibilityThreshold: 0.01)
#endif
    }
    var seekDurationNanos: Int64 { offset + animation.durationNanos }

    /// Compose's `seekTo`.
    func seek(playTime: Int64) {
        if resetSnap != -1 { return }
        seeking = true
        if converter.toVector(animation.targetValue) == converter.toVector(animation.initialValue) {
            set(animation.targetValue)
        } else {
            let local = max(0, playTime - offset)
            set(animation.getValueFromNanos(local))
            velocity = animation.getVelocityVectorFromNanos(local)
        }
    }
    func seek(fraction: Float, totalNanos: Int64) { seek(playTime: Int64(Double(totalNanos) * Double(fraction))) }

    /// Compose's `updateInitialValue`: the segment that was cut off moves on, and this one starts where it is now.
    func updateInitialValue(playTime: Int64) {
        guard let old = initialValueRun else { return }
        let time = Int64((Double(old.run.durationNanos) * Double(old.run.value)).rounded())
        let from = old.animation.getValueFromNanos(max(0, time - old.offset))
        animation = TargetBasedAnimation(animationSpec: animation.animationSpec, typeConverter: converter, initialValue: from,
                                         targetValue: useOnlyInitialValue ? from : animation.targetValue,
                                         initialVelocityVector: animation.initialVelocityVector)
        if resetSnap == -2 || useOnlyInitialValue { set(from) } else { seek(playTime: playTime) }
        if time >= old.run.durationNanos { initialValueRun = nil } else { old.run.isComplete = false }
    }

    /// Compose's `resetAnimationValue`.
    func resetAnimationValue(_ fraction: Float) {
        guard fraction == transitionResetSnapCurrent || fraction == transitionResetSnapTarget else { resetSnap = fraction; return }
        var from = animation.initialValue
        if let old = initialValueRun { from = old.animation.targetValue; initialValueRun = nil }
        let value = fraction == transitionResetSnapCurrent ? from : animation.targetValue
        animation = TargetBasedAnimation(animationSpec: animation.animationSpec, typeConverter: converter, initialValue: value, targetValue: value)
        offset = 0
        set(value)
    }

    /// The segment that was cut off when a seekable transition got another target.
    func setInitialValueAnimation(_ run: SeekingAnimationState) {
        if converter.toVector(animation.targetValue) != converter.toVector(animation.initialValue) { initialValueRun = (animation, offset, run) }
        animation = TargetBasedAnimation(animationSpec: interruptionSpec, typeConverter: converter, initialValue: valueBox.untrackedValue,
                                         targetValue: valueBox.untrackedValue)
        offset = 0
        useOnlyInitialValue = true
    }
    func clearInitialAnimation() { initialValueRun = nil; useOnlyInitialValue = false }

#else
    /// The target for the current segment; restarts from the current value and velocity when it changes.
    /// `forcedInitialValue` and `forcedInitialVelocity` start it from there (what a gesture hands over).
    func updateTarget(_ target: T, spec: AnimationSpec, playTime: Int64, forcedInitialValue: T? = nil, forcedInitialVelocity: [Float]? = nil) {
        animationSpec = spec
        let forced = forcedInitialValue.map(converter.toVector)
        guard resets || converter.toVector(target) != converter.toVector(animation.targetValue)
                || (forced != nil && forced != converter.toVector(animation.initialValue)) else { return }
        resets = false
        var vel = isFinished ? [] : animation.getVelocityVectorFromNanos(max(0, playTime - offset))
        if let forcedInitialValue {
            valueBox.value = forcedInitialValue
            if let forcedInitialVelocity { vel = forcedInitialVelocity }
        }
        animation = TargetBasedAnimation(animationSpec: spec, typeConverter: converter, initialValue: valueBox.untrackedValue,
                                         targetValue: target, initialVelocityVector: vel)
        offset = playTime
        isFinished = false
    }

#endif
    func advance(_ playTime: Int64) -> Bool {
        guard !isFinished else { return true }
        let local = max(0, playTime - offset)
        set(animation.getValueFromNanos(local))
        isFinished = animation.isFinishedFromNanos(local)
        return isFinished
    }
    func resetOffset() { offset = 0 }
    /// One that is added while the transition runs starts from the transition's time then, as Compose's delayed spec.
    func starts(atPlayTime playTime: Int64) { offset = playTime }
    private func set(_ value: T) {
        #if os(Android) || os(Linux)
        // Compose's `value` is a mutableStateOf: the same value again tells nobody. A seek in a measure would otherwise ask
        // for the next measure for ever.
        if converter.toVector(valueBox.untrackedValue) == converter.toVector(value) { return }
        #endif
        valueBox.value = value
    }
#if !(os(Android) || os(Linux))
    /// A seekable transition's spec for the segment it is in: the next seek plays it.
    func seek(on spec: AnimationSpec) { animationSpec = spec }
    /// A seekable transition at rest: the value of its state.
    func rest(at target: T) {
        if converter.toVector(valueBox.untrackedValue) != converter.toVector(target) { valueBox.value = target }
    }

    /// The segment that was cut off when a seekable transition got another target.
    private var initialValueRun: (animation: TargetBasedAnimation<T>, run: SeekingAnimationState)?
    func setInitialValueAnimation(_ run: SeekingAnimationState) {
        // Cut off again while it only followed an earlier segment to the same value: that one takes it there, not the new run.
        if let going = initialValueRun, going.run.value < 1, converter.toVector(going.animation.targetValue) == converter.toVector(seekTarget) { return }
        if converter.toVector(animation.targetValue) != converter.toVector(animation.initialValue) { initialValueRun = (animation, run) }
        else { initialValueRun = (TargetBasedAnimation(animationSpec: .snap(), typeConverter: converter, initialValue: valueBox.untrackedValue,
                                                       targetValue: valueBox.untrackedValue), run) }
    }
    func clearInitialAnimation() { initialValueRun = nil }

    private var hasMoved = false
    private func segmentAnimation() -> TargetBasedAnimation<T> {
        guard let initialValueRun else {
            // Kept while the ends and the spec are the same (their `didSet`s), as Compose keeps `animation`: a seek asks several times a frame.
            if let segment { return segment }
            // Compose's first animation is a spring from the value to itself, which takes no time: a spec's own length (a keyframes' 300 ms)
            // counts only once there was somewhere to go.
            if !hasMoved { hasMoved = converter.toVector(seekInitial) != converter.toVector(seekTarget) }
            let made = TargetBasedAnimation(animationSpec: hasMoved ? animationSpec : .spring(), typeConverter: converter, initialValue: seekInitial, targetValue: seekTarget)
            segment = made
            return made
        }
        let old = initialValueRun.animation, run = initialValueRun.run
        let time = Int64(Double(run.durationNanos) * Double(run.value))
        let from = old.getValueFromNanos(time)
        // Going on to where it went already: it only follows that run.
        if converter.toVector(old.targetValue) == converter.toVector(seekTarget) {
            return TargetBasedAnimation(animationSpec: animationSpec, typeConverter: converter, initialValue: from, targetValue: from)
        }
        return TargetBasedAnimation(animationSpec: animationSpec, typeConverter: converter, initialValue: from, targetValue: seekTarget,
                                    initialVelocityVector: run.value >= 1 ? [] : old.getVelocityVectorFromNanos(time))
    }
    var seekDurationNanos: Int64 { segmentAnimation().durationNanos }
    func seek(fraction: Float, totalNanos: Int64) {
        let a = segmentAnimation()
        animation = a
        offset = 0
        set(a.getValueFromNanos(Int64(Double(totalNanos) * Double(fraction))))
        isFinished = true
    }
#endif
}

/// Registers an animation with its transition while it is in the composition.
final class TransitionAnimationRegistration: RememberObserver {
    weak var transition: AnyObject?
    let add: () -> Void, remove: () -> Void
    init(add: @escaping () -> Void, remove: @escaping () -> Void) { self.add = add; self.remove = remove }
    func onRemembered() { add() }
    func onForgotten() { remove() }
    func onAbandoned() {}
}

/// Compose's Transition.DeferredAnimation: a value of the transition whose target is only known while measuring or drawing.
public final class TransitionDeferredAnimation<S: Equatable, T> {
    let typeConverter: TwoWayConverter<T>
    let label: String
    // Strong, as Kotlin's inner class holds it: a modifier node can forget it after the transition has nobody else.
    private let transition: Transition<S>
    private(set) var data: TransitionAnimationState<T>?
    private var spec: ((TransitionSegment<S>) -> AnimationSpec)?
    private var targetValueByState: ((S) -> T)?

    init(_ transition: Transition<S>, _ typeConverter: TwoWayConverter<T>, _ label: String) {
        self.transition = transition; self.typeConverter = typeConverter; self.label = label
    }

    /// The value now; follows the transition's segment.
    @discardableResult
    public func animate(transitionSpec: @escaping (TransitionSegment<S>) -> AnimationSpec,
                        forcedInitialValue: T? = nil, forcedInitialVelocity: [Float]? = nil,
                        targetValueByState: @escaping (S) -> T) -> T {
        spec = transitionSpec; self.targetValueByState = targetValueByState
        let animation: TransitionAnimationState<T>
        if let data {
            animation = data
        } else {
            let initial = targetValueByState(transition.state.currentBox.untrackedValue)
            animation = TransitionAnimationState(initial: initial, target: initial, spec: .spring(), converter: typeConverter, label: label)
            data = animation
            transition.add(animation)
        }
        let segment = TransitionSegment(initialState: transition.state.currentBox.untrackedValue,
                                        targetState: transition.state.targetBox.untrackedValue)
        let target = targetValueByState(segment.targetState)
        let spec = transitionSpec(segment)
        #if os(Android) || os(Linux)
        animation.updateTarget(target, spec: spec, playTime: transition.hostPlayTimeNanos,
                               forcedInitialValue: forcedInitialValue, forcedInitialVelocity: forcedInitialVelocity)
        if transition.isSeekable { transition.durationMayHaveChanged() } else if !animation.isFinished { transition.wake() }
        #else
        if transition.isSeekable {
            setupSeeking()
            if transition.isSettled { animation.rest(at: target) }
            else { animation.seek(fraction: 1, totalNanos: transition.seekPlayTimeNanos) }
        } else {
            animation.updateTarget(target, spec: spec, playTime: transition.hostPlayTimeNanos,
                                   forcedInitialValue: forcedInitialValue, forcedInitialVelocity: forcedInitialVelocity)
            if !animation.isFinished { transition.wake() }
        }
        #endif
        return animation.value
    }

#if !(os(Android) || os(Linux))
    func setupSeeking() {
        guard let data, let spec, let targetValueByState else { return }
        let from = transition.state.currentBox.untrackedValue, to = transition.state.targetBox.untrackedValue
        data.seekInitial = targetValueByState(from)
        data.seekTarget = targetValueByState(to)
        data.seek(on: spec(TransitionSegment(initialState: from, targetState: to)))
    }
#endif
    func remove() {
        if let data { transition.remove(data) }
        data = nil
    }
}

public extension Transition {
    /// Compose's `Transition.createDeferredAnimation(typeConverter, label)`.
    func createDeferredAnimation<T>(_ typeConverter: TwoWayConverter<T>, label: String = "DeferredAnimation",
                                    file: StaticString = #fileID, line: UInt = #line,
                                    column: UInt = #column) -> TransitionDeferredAnimation<S, T> {
        guard let c = Composer.current else { preconditionFailure("createDeferredAnimation outside composition") }
        let site = siteKey(file, line, column)
        let animation = c.rememberImpl(site, keys: [ObjectIdentifier(self)]) { TransitionDeferredAnimation(self, typeConverter, label) }
        _ = c.rememberImpl(site &+ 1, keys: [ObjectIdentifier(self)]) { [weak animation] in
            TransitionAnimationRegistration(add: {}, remove: { animation?.remove() })
        }
#if !(os(Android) || os(Linux))
        if isSeekable { animation.setupSeeking() }
#endif
        return animation
    }
}

/// Compose's DeferredTransition: what `rememberDeferredTransition` gives.
public final class DeferredTransition<S: Equatable>: Transition<S> {}

/// Compose's `rememberDeferredTransition(transitionState, label)`.
public func rememberDeferredTransition<S: Equatable>(_ transitionState: DeferredTransitionState<S>, label: String? = nil,
                                                     file: StaticString = #fileID, line: UInt = #line,
                                                     column: UInt = #column) -> DeferredTransition<S> {
    rememberTransition(transitionState, label: label, file: file, line: line, column: column) as! DeferredTransition<S>
}

// MARK: - Composables

private func rememberTransitionImpl<S: Equatable>(_ c: Composer, site: Int, state: () -> TransitionState<S>, label: String?) -> Transition<S> {
    let clock = c.composition.recomposer?.frameClock
    let driver = c.rememberImpl(site, keys: []) { FrameDriver(clock: clock) }
    let transition = c.rememberImpl(site &+ 1, keys: []) { () -> Transition<S> in
        let s = state()
        return s is DeferredTransitionState<S> ? DeferredTransition(state: s, label: label) : Transition(state: s, label: label)
    }
    if driver.target == nil { driver.target = transition; transition.driver = driver }
    SideEffect { [weak transition] in transition?.wake() }
    return transition
}

/// Compose's `updateTransition(targetState, label)`.
public func updateTransition<S: Equatable>(_ targetState: S, label: String? = nil,
                                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Transition<S> {
    guard let c = Composer.current else { preconditionFailure("updateTransition outside composition") }
    let t = rememberTransitionImpl(c, site: siteKey(file, line, column), state: { MutableTransitionState(targetState) }, label: label)
    t.setTarget(targetState)
    return t
}

/// Compose's `rememberTransition(transitionState, label)` (MutableTransitionState or SeekableTransitionState).
public func rememberTransition<S: Equatable>(_ transitionState: TransitionState<S>, label: String? = nil,
                                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Transition<S> {
    guard let c = Composer.current else { preconditionFailure("rememberTransition outside composition") }
    let t = rememberTransitionImpl(c, site: siteKey(file, line, column) &+ ObjectIdentifier(transitionState).hashValue,
                                   state: { transitionState }, label: label)
    _ = t.targetState   // observe the state's target
    t.sawTarget()
    #if os(Android) || os(Linux)
    // Compose's LaunchedEffect(currentState, targetState): after the composition, `seekTo` and `animateTo` go on.
    if let seekable = transitionState as? SeekableTransitionState<S> { SideEffect { seekable.resumeCompositionWaits() } }
    #endif
    if let deferred = transitionState as? DeferredTransitionState<S> { t.updatePendingTarget(deferred.pendingTargetState) }
    return t
}
/// Compose's deprecated `updateTransition(transitionState: MutableTransitionState)`.
public func updateTransition<S: Equatable>(transitionState: MutableTransitionState<S>, label: String? = nil,
                                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Transition<S> {
    rememberTransition(transitionState, label: label, file: file, line: line, column: column)
}

public extension Transition {
    /// Compose's `Transition.animateValue(typeConverter, transitionSpec, label, targetValueByState)`.
    func animateValue<T>(_ typeConverter: TwoWayConverter<T>,
                         transitionSpec: (TransitionSegment<S>) -> AnimationSpec = { _ in .spring() },
                         label: String = "ValueAnimation",
                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                         targetValueByState: (S) -> T) -> TransitionAnimationState<T> {
        guard let c = Composer.current else { preconditionFailure("Transition.animate* outside composition") }
        let site = siteKey(file, line, column)
        // As Compose: the current state is read once and unobserved (seeking apart), so that its change at the end of a run
        // composes nobody who did not read it.
        let initialState = isSeekable ? currentState
            : c.rememberImpl(site &+ 2, keys: [ObjectIdentifier(self)]) { state.currentBox.untrackedValue }
        let initial = targetValueByState(initialState)
        let target = targetValueByState(targetState)
        let spec = transitionSpec(isSeekable ? segment
            : TransitionSegment(initialState: state.currentBox.untrackedValue, targetState: targetState))
        // Keyed by the transition, as Compose's `remember(this)`: another transition at this place has its own.
        let anim = c.rememberImpl(site, keys: [ObjectIdentifier(self)]) {
            let anim = TransitionAnimationState(initial: initial, target: target, spec: spec, converter: typeConverter, label: label)
            anim.starts(atPlayTime: hostPlayTimeNanos)
            return anim
        }
        _ = c.rememberImpl(site &+ 1, keys: [ObjectIdentifier(self)]) { [weak self, weak anim] in
            TransitionAnimationRegistration(add: { if let anim { self?.add(anim) } }, remove: { if let anim { self?.remove(anim) } })
        }
        #if os(Android) || os(Linux)
        anim.updateTarget(target, spec: spec, playTime: hostPlayTimeNanos)
        if isSeekable { durationMayHaveChanged() }
        #else
        anim.seekInitial = initial
        anim.seekTarget = target
        if !isSeekable {
            anim.updateTarget(target, spec: spec, playTime: hostPlayTimeNanos)
            // The scope that asks may run alone, without the one that made the transition (Compose's onChildAnimationUpdated).
            if !anim.isFinished { SideEffect { [weak self] in self?.wake() } }
        }
        else if currentState == targetState { anim.rest(at: target) }
        else { anim.seek(on: spec) }        // as Compose, a new segment brings its own spec
        #endif
        return anim
    }

    func animateFloat(transitionSpec: (TransitionSegment<S>) -> AnimationSpec = { _ in .spring(visibilityThreshold: 0.01) },
                      label: String = "FloatAnimation",
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                      targetValueByState: (S) -> Float) -> TransitionAnimationState<Float> {
        animateValue(.float, transitionSpec: transitionSpec, label: label, file: file, line: line, column: column, targetValueByState: targetValueByState)
    }
    func animateInt(transitionSpec: (TransitionSegment<S>) -> AnimationSpec = { _ in .spring(visibilityThreshold: 1) },
                    label: String = "IntAnimation",
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                    targetValueByState: (S) -> Int) -> TransitionAnimationState<Int> {
        animateValue(.int, transitionSpec: transitionSpec, label: label, file: file, line: line, column: column, targetValueByState: targetValueByState)
    }
    #if canImport(UIKit) || os(Android) || os(Linux)
    /// Compose's `animateDp` (points).
    func animateDp(transitionSpec: (TransitionSegment<S>) -> AnimationSpec = { _ in .spring(visibilityThreshold: Float(CGFloat.VisibilityThreshold)) },
                   label: String = "DpAnimation",
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                   targetValueByState: (S) -> CGFloat) -> TransitionAnimationState<CGFloat> {
        animateValue(.cgFloat, transitionSpec: transitionSpec, label: label, file: file, line: line, column: column, targetValueByState: targetValueByState)
    }
    func animateOffset(transitionSpec: (TransitionSegment<S>) -> AnimationSpec = { _ in .spring(visibilityThreshold: 0.5) },
                       label: String = "OffsetAnimation",
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                       targetValueByState: (S) -> CGPoint) -> TransitionAnimationState<CGPoint> {
        animateValue(.point, transitionSpec: transitionSpec, label: label, file: file, line: line, column: column, targetValueByState: targetValueByState)
    }
    func animateSize(transitionSpec: (TransitionSegment<S>) -> AnimationSpec = { _ in .spring(visibilityThreshold: 0.5) },
                     label: String = "SizeAnimation",
                     file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                     targetValueByState: (S) -> CGSize) -> TransitionAnimationState<CGSize> {
        animateValue(.size, transitionSpec: transitionSpec, label: label, file: file, line: line, column: column, targetValueByState: targetValueByState)
    }
    func animateRect(transitionSpec: (TransitionSegment<S>) -> AnimationSpec = { _ in .spring(visibilityThreshold: 0.5) },
                     label: String = "RectAnimation",
                     file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                     targetValueByState: (S) -> CGRect) -> TransitionAnimationState<CGRect> {
        animateValue(.rect, transitionSpec: transitionSpec, label: label, file: file, line: line, column: column, targetValueByState: targetValueByState)
    }
    /// Compose's `animateColor` (interpolated in Oklab).
    func animateColor(transitionSpec: (TransitionSegment<S>) -> AnimationSpec = { _ in .spring() },
                      label: String = "ColorAnimation",
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                      targetValueByState: (S) -> Color) -> TransitionAnimationState<Color> {
        animateValue(.color, transitionSpec: transitionSpec, label: label, file: file, line: line, column: column, targetValueByState: targetValueByState)
    }
    #endif

    /// Compose's `createChildTransition { parentState -> childState }`: a transition driven by this one's
    /// clock; it finishes with the parent.
    func createChildTransition<C: Equatable>(label: String = "ChildTransition",
                                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                             transformToChildState: (S) -> C) -> Transition<C> {
        guard let c = Composer.current else { preconditionFailure("createChildTransition outside composition") }
        let site = siteKey(file, line, column)
        let initial = transformToChildState(currentState)
        let child = c.rememberImpl(site, keys: [ObjectIdentifier(self)]) { Transition<C>(state: MutableTransitionState(initial), label: label) }
        child.parent = self
        _ = c.rememberImpl(site &+ 1, keys: [ObjectIdentifier(self)]) { [weak self, weak child] in
            TransitionAnimationRegistration(add: { if let child { self?.addChild(child) } }, remove: { if let child { self?.removeChild(child) } })
        }
        #if os(Android) || os(Linux)
        // Compose gives the initial state only as it makes the child: later the old one stays current until the child has run.
        if child.seenTarget == nil || (isSeekable && !isRunning) { child.starts(at: initial) }
        #else
        if !isRunning { child.starts(at: initial) }
        #endif
        child.setTarget(transformToChildState(targetState))
        if isDeferred { child.updatePendingTarget(pendingTargetState.map(transformToChildState)) }
        SideEffect { [weak child] in child?.wake() }
        return child
    }
}

// MARK: - InfiniteTransition

/// Compose's InfiniteTransition: runs infinitely repeating animations while in the composition.
public final class InfiniteTransition: FrameDriven {
    public let label: String
    var running: [ObjectIdentifier: InfiniteAnimationBase] = [:]
    private var order: [ObjectIdentifier] = []
    /// Compose's `InfiniteTransition.animations`: those in the composition, in the order they came.
    public var animations: [any InfiniteTransitionAnimation] { order.compactMap { running[$0] } }
    var driver: FrameDriver?
    private var startTimeNanos: Int64?
    private var rests = false
    let runningBox = mutableStateOf(false)
    init(label: String) { self.label = label }
    /// Observable.
    public var isRunning: Bool { runningBox.value }

    func add(_ a: InfiniteAnimationBase) {
        if running.updateValue(a, forKey: ObjectIdentifier(a)) == nil { order.append(ObjectIdentifier(a)) }
        wake()
    }
    func remove(_ a: InfiniteAnimationBase) { running[ObjectIdentifier(a)] = nil; order.removeAll { $0 == ObjectIdentifier(a) } }
    func wake() {
        guard !running.isEmpty else { return }
        if !runningBox.untrackedValue { runningBox.value = true }
        if driver?.clock?.stopsInfiniteAnimations?() == true { return }
        driver?.wake()
    }
    func onFrame(_ now: Int64) -> Bool {
        if driver?.clock?.stopsInfiniteAnimations?() == true { return false }
        // Without motion: at the end of each, and at rest until motion is allowed again.
        if MotionDurationScale.current <= 0 {
            for a in running.values { a.skipToEnd() }
            startTimeNanos = nil
            if !rests { rests = true; MotionDurationScale.waiting.append { [weak self] in self?.rests = false; self?.wake() } }
            return false
        }
        if startTimeNanos == nil { startTimeNanos = now }
        let play = scaledPlayTime(now - startTimeNanos!, total: .max / 2)
        var any = false
        for a in running.values where a.advance(play) { any = true }
        if !any { if runningBox.untrackedValue { runningBox.value = false }; startTimeNanos = nil }
        return any
    }
}

/// Compose's InfiniteTransition.TransitionAnimationState, whatever its value.
public protocol InfiniteTransitionAnimation: AnyObject {
    var label: String { get }
}
protocol InfiniteAnimationBase: InfiniteTransitionAnimation {
    /// True while it keeps animating.
    func advance(_ playTime: Int64) -> Bool
    func skipToEnd()
}

/// Compose's InfiniteTransition.TransitionAnimationState.
public final class InfiniteTransitionAnimationState<T>: InfiniteAnimationBase, ComposeState {
    public let label: String
    let converter: TwoWayConverter<T>
    let valueBox: MutableState<T>
    public var value: T { valueBox.value }
    private(set) var animation: TargetBasedAnimation<T>
    private var offset: Int64?
    init(initial: T, target: T, spec: AnimationSpec, converter: TwoWayConverter<T>, label: String) {
        self.converter = converter; self.label = label
        valueBox = MutableState(initial, policy: { _, _ in false })
        animation = TargetBasedAnimation(animationSpec: spec, typeConverter: converter, initialValue: initial, targetValue: target)
    }
    /// New values or spec restart the animation on the next frame.
    func update(initial: T, target: T, spec: AnimationSpec) -> Bool {
        // Compose: a new spec alone does not start it again.
        guard converter.toVector(initial) != converter.toVector(animation.initialValue)
                || converter.toVector(target) != converter.toVector(animation.targetValue) else { return false }
        animation = TargetBasedAnimation(animationSpec: spec, typeConverter: converter, initialValue: initial, targetValue: target)
        offset = nil
        return true
    }
    func advance(_ playTime: Int64) -> Bool {
        if offset == nil { offset = playTime }
        let local = playTime - offset!
        valueBox.value = animation.getValueFromNanos(local)
        return !animation.isFinishedFromNanos(local)
    }
    func skipToEnd() {
        if converter.toVector(valueBox.untrackedValue) != converter.toVector(animation.targetValue) { valueBox.value = animation.targetValue }
        offset = nil
    }
}

/// Compose's `rememberInfiniteTransition(label)`.
public func rememberInfiniteTransition(label: String = "InfiniteTransition",
                                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> InfiniteTransition {
    guard let c = Composer.current else { preconditionFailure("rememberInfiniteTransition outside composition") }
    let site = siteKey(file, line, column)
    let clock = c.composition.recomposer?.frameClock
    let driver = c.rememberImpl(site, keys: []) { FrameDriver(clock: clock) }
    let t = c.rememberImpl(site &+ 1, keys: []) { InfiniteTransition(label: label) }
    if driver.target == nil { driver.target = t; t.driver = driver }
    return t
}

public extension InfiniteTransition {
    /// Compose's `InfiniteTransition.animateValue(initialValue, targetValue, typeConverter, animationSpec, label)`.
    /// Use `infiniteRepeatable(...)` for the spec.
    func animateValue<T>(initialValue: T, targetValue: T, typeConverter: TwoWayConverter<T>, animationSpec: AnimationSpec,
                         label: String = "ValueAnimation",
                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> InfiniteTransitionAnimationState<T> {
        guard let c = Composer.current else { preconditionFailure("InfiniteTransition.animate* outside composition") }
        let site = siteKey(file, line, column)
        let anim = c.rememberImpl(site, keys: []) {
            InfiniteTransitionAnimationState(initial: initialValue, target: targetValue, spec: animationSpec, converter: typeConverter, label: label)
        }
        _ = c.rememberImpl(site &+ 1, keys: []) { [weak self, weak anim] in
            TransitionAnimationRegistration(add: { if let anim { self?.add(anim) } }, remove: { if let anim { self?.remove(anim) } })
        }
        if anim.update(initial: initialValue, target: targetValue, spec: animationSpec) {
            SideEffect { [weak self] in self?.wake() }
        }
        return anim
    }
    func animateFloat(initialValue: Float, targetValue: Float, animationSpec: AnimationSpec, label: String = "FloatAnimation",
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> InfiniteTransitionAnimationState<Float> {
        animateValue(initialValue: initialValue, targetValue: targetValue, typeConverter: .float, animationSpec: animationSpec,
                     label: label, file: file, line: line, column: column)
    }
    #if canImport(UIKit) || os(Android) || os(Linux)
    /// Compose's `InfiniteTransition.animateColor` (Oklab).
    func animateColor(initialValue: Color, targetValue: Color, animationSpec: AnimationSpec, label: String = "ColorAnimation",
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> InfiniteTransitionAnimationState<Color> {
        animateValue(initialValue: initialValue, targetValue: targetValue, typeConverter: .color, animationSpec: animationSpec,
                     label: label, file: file, line: line, column: column)
    }
    #endif
}

// MARK: - Spec builders

/// Compose's StartOffset for repeatable specs: `.fastForward` starts mid-cycle, `.delay` waits first.
public struct StartOffset: Equatable {
    public enum OffsetType: Equatable { case delay, fastForward }
    public let offsetMillis: Int
    public let offsetType: OffsetType
    public init(_ offsetMillis: Int, offsetType: OffsetType = .delay) { self.offsetMillis = offsetMillis; self.offsetType = offsetType }
    /// Encoded for AnimationSpec.repeatable: positive fast-forwards, negative delays.
    var encodedMillis: Int { offsetType == .fastForward ? offsetMillis : -offsetMillis }
}

/// Compose's `infiniteRepeatable(animation, repeatMode, initialStartOffset)`.
public func infiniteRepeatable(_ animation: AnimationSpec, repeatMode: RepeatMode = .restart,
                               initialStartOffset: StartOffset = StartOffset(0)) -> AnimationSpec {
    if animation.durationNanos == 0 { rejectArgument("infinite-repeat-zero", "Animation to be infinitely repeated cannot have a 0-duration") }
    return .repeatable(iterations: .max, animation: animation, repeatMode: repeatMode, initialStartOffsetMillis: initialStartOffset.encodedMillis)
}
/// Compose's `repeatable(iterations, animation, repeatMode, initialStartOffset)`.
public func repeatable(iterations: Int, animation: AnimationSpec, repeatMode: RepeatMode = .restart,
                       initialStartOffset: StartOffset = StartOffset(0)) -> AnimationSpec {
    #if os(Android) || os(Linux)
    precondition(iterations >= 1, "Iterations count can't be less than 1")
    #endif
    return .repeatable(iterations: iterations, animation: animation, repeatMode: repeatMode, initialStartOffsetMillis: initialStartOffset.encodedMillis)
}
