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


// androidx.compose.animation.core: specs, easing, converters, Animatable, animate*AsState.

// MARK: - Spring constants

public enum Spring {
    public static let DampingRatioHighBouncy: Float = 0.2
    public static let DampingRatioMediumBouncy: Float = 0.5
    public static let DampingRatioLowBouncy: Float = 0.75
    public static let DampingRatioNoBouncy: Float = 1
    public static let StiffnessHigh: Float = 10_000
    public static let StiffnessMedium: Float = 1_500
    public static let StiffnessMediumLow: Float = 400
    public static let StiffnessLow: Float = 200
    public static let StiffnessVeryLow: Float = 50
}

// MARK: - AnimationSpec

public enum RepeatMode: Equatable { case restart, reverse }

/// Compose's AnimationSpec family as one value type.
public indirect enum AnimationSpec: Equatable {
    case spring(dampingRatio: Float = Spring.DampingRatioNoBouncy, stiffness: Float = Spring.StiffnessMedium,
                visibilityThreshold: Float? = nil)
    case tween(durationMillis: Int = 300, delayMillis: Int = 0, easing: Easing = FastOutSlowInEasing)
    case snap(delayMillis: Int = 0)
    /// material3 adaptive's DelayedSpringSpec: a spring that waits for `delayedRatio` of its own duration first.
    case delayedSpring(dampingRatio: Float, stiffness: Float, delayedRatio: Float, visibilityThreshold: Float? = nil)
    /// Keyframes: (time in ms, value vector, easing into the next frame). Use `keyframes(_:)` to build.
    case keyframes(durationMillis: Int, delayMillis: Int, frames: [Keyframe])
    /// Keyframes joined by one smooth curve. Use `keyframesWithSpline(_:)` to build.
    case keyframesWithSpline(durationMillis: Int, delayMillis: Int, frames: [Keyframe], periodicBias: Float?)
    /// Compose's ArcAnimationSpec: two values (an offset, a size) move together along a quarter of an ellipse.
    case arc(mode: ArcMode = .ArcBelow, durationMillis: Int = 300, delayMillis: Int = 0, easing: Easing = FastOutSlowInEasing)
    case repeatable(iterations: Int, animation: AnimationSpec, repeatMode: RepeatMode, initialStartOffsetMillis: Int)
    /// A FloatAnimationSpec (one of your own too), applied to each dimension. Build it with `.of(spec)`.
    case floatSpec(FloatSpecValue)

    /// A FloatAnimationSpec as an AnimationSpec, for transitions and animate*AsState.
    public static func of(_ spec: FloatAnimationSpec) -> AnimationSpec { .floatSpec(FloatSpecValue(spec)) }
    /// A VectorizedAnimationSpec, all dimensions at once: an app's own `AnimationSpec` in Compose. Build it with `.of(spec)`.
    case vectorized(VectorizedSpecValue)
    public static func of(_ spec: VectorizedAnimationSpec) -> AnimationSpec { .vectorized(VectorizedSpecValue(spec)) }

    public struct Keyframe: Equatable {
        public let timeMillis: Int
        public let vector: [Float]
        public let easing: Easing
        /// How the values go on to the next frame.
        public var arcMode: ArcMode = .ArcLinear
    }

    /// SwiftUI-style spring: perceptual `duration` (response) and `bounce` (0 = critically damped).
    public static func spring(duration: Double, bounce: Double = 0, visibilityThreshold: Float? = nil) -> AnimationSpec {
        let omega = 2 * Double.pi / max(duration, 0.0001)
        let damping = bounce >= 0 ? 1 - bounce : 1 / (1 + bounce)
        return .spring(dampingRatio: Float(damping), stiffness: Float(omega * omega), visibilityThreshold: visibilityThreshold)
    }

    /// SwiftUI's `.smooth` / `.snappy` / `.bouncy` presets (duration 0.5 s).
    public static let smooth = AnimationSpec.spring(duration: 0.5, bounce: 0)
    public static let snappy = AnimationSpec.spring(duration: 0.5, bounce: 0.15)
    public static let bouncy = AnimationSpec.spring(duration: 0.5, bounce: 0.3)
    /// UIKit's default animation (0.25 s, ease-in-out-ish curve).
    public static let uiKitDefault = AnimationSpec.tween(durationMillis: 250, easing: EaseDefault)

    public static func infiniteRepeatable(_ animation: AnimationSpec, repeatMode: RepeatMode = .restart,
                                          initialStartOffsetMillis: Int = 0) -> AnimationSpec {
        // InfiniteRepeatableSpec's check. A spring has no duration here, and a repeat inside a repeat isn't Compose's.
        if animation.durationNanos == 0 { rejectArgument("infinite-repeat-zero", "Animation to be infinitely repeated cannot have a 0-duration") }
        return .repeatable(iterations: .max, animation: animation, repeatMode: repeatMode, initialStartOffsetMillis: initialStartOffsetMillis)
    }

    public static func repeatable(_ iterations: Int, _ animation: AnimationSpec, repeatMode: RepeatMode = .restart) -> AnimationSpec {
        .repeatable(iterations: iterations, animation: animation, repeatMode: repeatMode, initialStartOffsetMillis: 0)
    }

    /// Duration of one run for duration-based specs (nil for springs).
    var durationNanos: Int64? {
        switch self {
        case .spring, .delayedSpring, .floatSpec, .vectorized: return nil
        case let .tween(d, delay, _): return Int64(d + delay) * 1_000_000
        case let .snap(delay): return Int64(delay) * 1_000_000
        case let .keyframes(d, delay, _), let .keyframesWithSpline(d, delay, _, _), let .arc(_, d, delay, _): return Int64(d + delay) * 1_000_000
        case let .repeatable(n, a, _, offset):
            guard n != .max, let one = a.durationNanos else { return nil }
            return one * Int64(n) - Int64(offset) * 1_000_000
        }
    }
}

public struct FloatSpecValue: Equatable {
    public let spec: FloatAnimationSpec
    public init(_ spec: FloatAnimationSpec) { self.spec = spec }
    public static func == (a: FloatSpecValue, b: FloatSpecValue) -> Bool {
        type(of: a.spec) == type(of: b.spec) && (areEqual(a.spec, b.spec) || !(type(of: a.spec) is AnyClass) && String(reflecting: a.spec) == String(reflecting: b.spec))
    }
}

public struct VectorizedSpecValue: Equatable {
    public let spec: VectorizedAnimationSpec
    public init(_ spec: VectorizedAnimationSpec) { self.spec = spec }
    public static func == (a: VectorizedSpecValue, b: VectorizedSpecValue) -> Bool {
        // A class without `==` is itself only, as in Compose; a struct without it is compared by what it says of itself.
        type(of: a.spec) == type(of: b.spec) && (areEqual(a.spec, b.spec) || !(type(of: a.spec) is AnyClass) && String(reflecting: a.spec) == String(reflecting: b.spec))
    }
}

/// Builder for `.keyframes`: `keyframes(durationMillis: 400) { $0.at(0, 0); $0.at(150, 1.2, easing: EaseOut) }`.
public final class KeyframesBuilder<T> {
    public var durationMillis: Int
    public var delayMillis = 0
    let converter: TwoWayConverter<T>
    var frames: [AnimationSpec.Keyframe] = []
    init(_ durationMillis: Int, _ converter: TwoWayConverter<T>) { self.durationMillis = durationMillis; self.converter = converter }
    /// `arcMode` (Compose's `using ArcMode`): how it goes on to the next frame.
    public func at(_ timeMillis: Int, _ value: T, easing: Easing = .linear, arcMode: ArcMode = .ArcLinear) {
        frames.removeAll { $0.timeMillis == timeMillis }
        frames.append(.init(timeMillis: timeMillis, vector: converter.toVector(value), easing: easing, arcMode: arcMode))
    }
    /// Compose's `value atFraction fraction`: a part of the duration, set before.
    public func atFraction(_ fraction: Float, _ value: T, easing: Easing = .linear, arcMode: ArcMode = .ArcLinear) {
        at(Int((Float(durationMillis) * fraction).rounded()), value, easing: easing, arcMode: arcMode)
    }
}

public func keyframes<T>(durationMillis: Int = 300, converter: TwoWayConverter<T>,
                         _ build: (KeyframesBuilder<T>) -> Void) -> AnimationSpec {
    let b = KeyframesBuilder(durationMillis, converter)
    build(b)
    return .keyframes(durationMillis: b.durationMillis, delayMillis: b.delayMillis,
                      frames: b.frames.sorted { $0.timeMillis < $1.timeMillis })
}

public func keyframes(durationMillis: Int = 300, _ build: (KeyframesBuilder<Float>) -> Void) -> AnimationSpec {
    keyframes(durationMillis: durationMillis, converter: .float, build)
}

/// Compose's `keyframesWithSpline(periodicBias) { }`: one smooth curve through all frames. `periodicBias` (0...1) makes the speed at the
/// end and at the start the same, for one that repeats.
public func keyframesWithSpline<T>(durationMillis: Int = 300, converter: TwoWayConverter<T>, periodicBias: Float? = nil,
                                   _ build: (KeyframesBuilder<T>) -> Void) -> AnimationSpec {
    let b = KeyframesBuilder(durationMillis, converter)
    build(b)
    return .keyframesWithSpline(durationMillis: b.durationMillis, delayMillis: b.delayMillis,
                                frames: b.frames.sorted { $0.timeMillis < $1.timeMillis }, periodicBias: periodicBias)
}
public func keyframesWithSpline(durationMillis: Int = 300, periodicBias: Float? = nil, _ build: (KeyframesBuilder<Float>) -> Void) -> AnimationSpec {
    keyframesWithSpline(durationMillis: durationMillis, converter: .float, periodicBias: periodicBias, build)
}
/// Compose's ArcAnimationSpec.
public func ArcAnimationSpec(mode: ArcMode = .ArcBelow, durationMillis: Int = 300, delayMillis: Int = 0, easing: Easing = FastOutSlowInEasing) -> AnimationSpec {
    .arc(mode: mode, durationMillis: durationMillis, delayMillis: delayMillis, easing: easing)
}

public func spring(dampingRatio: Float = Spring.DampingRatioNoBouncy, stiffness: Float = Spring.StiffnessMedium,
                   visibilityThreshold: Float? = nil) -> AnimationSpec {
    checkSpring(dampingRatio: dampingRatio, stiffness: stiffness)
    return .spring(dampingRatio: dampingRatio, stiffness: stiffness, visibilityThreshold: visibilityThreshold)
}
public func tween(durationMillis: Int = 300, delayMillis: Int = 0, easing: Easing = FastOutSlowInEasing) -> AnimationSpec {
    .tween(durationMillis: durationMillis, delayMillis: delayMillis, easing: easing)
}
public func snap(delayMillis: Int = 0) -> AnimationSpec { .snap(delayMillis: delayMillis) }

/// What Compose throws an IllegalArgumentException for: an error on Android and Linux, as there. On Apple's systems, where such
/// apps have run so far, a message in debug builds.
func rejectArgument(_ id: String, _ message: @autoclosure () -> String) {
    #if os(Android) || os(Linux)
    preconditionFailure(message())
    #else
    ComposeDiagnostics.warn(id, message())
    #endif
}

/// SpringSimulation's checks. A negative stiffness passes Compose's own and ends there as a NaN, an error too.
func checkSpring(dampingRatio: Float, stiffness: Float) {
    if dampingRatio < 0 { rejectArgument("spring-damping", "Damping ratio must be non-negative") }
    if stiffness < 0 { rejectArgument("spring-stiffness", "Spring stiffness constant must be positive.") }
}

// MARK: - Converters

/// Compose's TwoWayConverter: maps a value to a float vector to animate and back.
public struct TwoWayConverter<T> {
    public let toVector: (T) -> [Float]
    public let fromVector: ([Float]) -> T
    /// Per-component threshold under which a spring counts as settled.
    public let visibilityThreshold: Float
    public init(visibilityThreshold: Float = 0.01, toVector: @escaping (T) -> [Float], fromVector: @escaping ([Float]) -> T) {
        self.toVector = toVector; self.fromVector = fromVector; self.visibilityThreshold = visibilityThreshold
    }
}

public extension TwoWayConverter where T == Float {
    static var float: TwoWayConverter<T> { TwoWayConverter(visibilityThreshold: 0.01, toVector: { [$0] }, fromVector: { $0[0] }) }
}
public extension TwoWayConverter where T == Double {
    static var double: TwoWayConverter<T> { TwoWayConverter(visibilityThreshold: 0.01, toVector: { [Float($0)] }, fromVector: { Double($0[0]) }) }
}
public extension TwoWayConverter where T == Int {
    static var int: TwoWayConverter<T> {
        #if os(Android) || os(Linux)
        TwoWayConverter(visibilityThreshold: 1, toVector: { [Float($0)] }, fromVector: { Int($0[0]) })          // toward zero, as Compose
        #else
        TwoWayConverter(visibilityThreshold: 1, toVector: { [Float($0)] }, fromVector: { Int($0[0].rounded()) })
        #endif
    }
}

#if canImport(UIKit) || os(Android) || os(Linux)
public extension TwoWayConverter where T == CGFloat {
    /// Points (Compose's Dp converter; its threshold of 0.4 on Android and Linux, 0.1 elsewhere).
    static var cgFloat: TwoWayConverter<T> { TwoWayConverter(visibilityThreshold: Float(CGFloat.VisibilityThreshold), toVector: { [Float($0)] }, fromVector: { CGFloat($0[0]) }) }
}
public extension TwoWayConverter where T == CGPoint {
    static var point: TwoWayConverter<T> { TwoWayConverter(visibilityThreshold: 0.5, toVector: { [Float($0.x), Float($0.y)] },
                                       fromVector: { CGPoint(x: CGFloat($0[0]), y: CGFloat($0[1])) }) }
}
public extension TwoWayConverter where T == CGSize {
    static var size: TwoWayConverter<T> { TwoWayConverter(visibilityThreshold: 0.5, toVector: { [Float($0.width), Float($0.height)] },
                                      fromVector: { CGSize(width: CGFloat($0[0]), height: CGFloat($0[1])) }) }
}
public extension TwoWayConverter where T == CGRect {
    /// Left, top, right, bottom, as Compose's. Not `minX` and the like: they turn a rect with a negative size around.
    static var rect: TwoWayConverter<T> { TwoWayConverter(visibilityThreshold: 0.5,
                                      toVector: { [Float($0.origin.x), Float($0.origin.y),
                                                   Float($0.origin.x + $0.size.width), Float($0.origin.y + $0.size.height)] },
                                      fromVector: { CGRect(x: CGFloat($0[0]), y: CGFloat($0[1]),
                                                           width: CGFloat($0[2]) - CGFloat($0[0]), height: CGFloat($0[3]) - CGFloat($0[1])) }) }
}
public extension TwoWayConverter where T == Color {
    /// Interpolates in Oklab (perceptually even), like Compose's Color converter.
    static var color: TwoWayConverter<T> { TwoWayConverter(visibilityThreshold: colorVisibilityThreshold, toVector: { c in
        let lab = c.toOklab()
        return [c.a, lab.0, lab.1, lab.2]
    }, fromVector: { v in
        #if os(Android) || os(Linux)
        Color.fromOklab(l: min(max(v[1], 0), 1), a: min(max(v[2], -0.5), 0.5), b: min(max(v[3], -0.5), 0.5), alpha: min(max(v[0], 0), 1))
        #else
        Color.fromOklab(l: v[1], a: v[2], b: v[3], alpha: min(max(v[0], 0), 1))
        #endif
    }) }
}
#endif

// MARK: - Animatable

public struct AnimationResult<T> {
    public enum EndReason { case finished, boundReached, interrupted }
    public let endReason: EndReason
    public let endValue: T
}

/// Compose's DecayAnimationSpec: a FloatDecayAnimationSpec applied per dimension. Exponential by default
/// (`exponentialDecay`); `splineBasedDecay` gives Android's fling curve.
public struct DecayAnimationSpec: Equatable {
    public let floatDecaySpec: FloatDecayAnimationSpec
    public init(frictionMultiplier: Float = 1, absVelocityThreshold: Float = 0.1) {
        self.init(FloatExponentialDecaySpec(frictionMultiplier: frictionMultiplier, absVelocityThreshold: absVelocityThreshold))
    }
    public init(_ spec: FloatDecayAnimationSpec) { floatDecaySpec = spec }
    public var absVelocityThreshold: Float { floatDecaySpec.absVelocityThreshold }
    public static func == (a: DecayAnimationSpec, b: DecayAnimationSpec) -> Bool {
        if a.floatDecaySpec is any Equatable { return areEqual(a.floatDecaySpec, b.floatDecaySpec) }
        if type(of: a.floatDecaySpec) is AnyClass { return (a.floatDecaySpec as AnyObject) === (b.floatDecaySpec as AnyObject) }
        return String(reflecting: a.floatDecaySpec) == String(reflecting: b.floatDecaySpec)
    }
}
/// Compose's `generateDecayAnimationSpec()` on a float spec.
public extension FloatDecayAnimationSpec {
    func generateDecayAnimationSpec() -> DecayAnimationSpec { DecayAnimationSpec(self) }
}
public func exponentialDecay(frictionMultiplier: Float = 1, absVelocityThreshold: Float = 0.1) -> DecayAnimationSpec {
    DecayAnimationSpec(frictionMultiplier: frictionMultiplier, absVelocityThreshold: absVelocityThreshold)
}

/// Compose's Animatable: a value animated by suspending calls. `value` is observable state.
/// A new animateTo/snapTo/animateDecay interrupts the running one (which returns `.interrupted`),
/// and the new animation continues from the current velocity.
public final class Animatable<T> {
    public let converter: TwoWayConverter<T>
    let valueState: MutableState<T>
    let runningState = mutableStateOf(false)
    public private(set) var targetValue: T
    private var velocityVector: [Float]
    private var token = 0
    /// The time of the last frame while an animation runs: the next one goes on from there, so that a target that
    /// changes at every frame still moves the value.
    private var lastFrameNanos: Int64?
    weak var clock: FrameClock?
    public private(set) var lowerBound: T?
    public private(set) var upperBound: T?

    public init(_ initialValue: T, converter: TwoWayConverter<T>, clock: FrameClock? = nil) {
        self.converter = converter
        valueState = MutableState(initialValue, policy: { _, _ in false })
        targetValue = initialValue
        velocityVector = converter.toVector(initialValue).map { _ in 0 }
        self.clock = clock ?? Composer.current?.composition.recomposer?.frameClock
    }

    /// Observable.
    public var value: T { valueState.value }
    public var velocity: T { converter.fromVector(velocityVector) }
    /// Observable.
    public var isRunning: Bool { runningState.value }
    /// The state object, for passing to draw/layout lambdas.
    public var asState: MutableState<T> { valueState }

    /// The bound that is left out stays.
    public func updateBounds(lower: T?) { updateBounds(lower: lower, upper: upperBound) }
    public func updateBounds(upper: T?) { updateBounds(lower: lowerBound, upper: upper) }
    public func updateBounds(lower: T?, upper: T?) {
        lowerBound = lower
        upperBound = upper
        guard !runningState.untrackedValue else { return }      // the running animation meets them itself
        let (clamped, hit) = clamp(converter.toVector(valueState.untrackedValue))
        if hit { valueState.value = converter.fromVector(clamped) }   // every write tells the readers
    }

    /// Ends the wait of the run that goes on now, so that it returns at once, not at its next frame.
    private var running: FrameRunEnding?
    /// A new owner of the value (Compose's MutatorMutex): what ran before returns.
    @MainActor private func takeOver() -> Int {
        token += 1
        let before = running
        running = nil
        before?.end?()
        return token
    }
    @MainActor private func frames(_ my: Int, _ step: @escaping @MainActor (Int64) -> AnimationResult<T>?) async -> AnimationResult<T> {
        let ending = FrameRunEnding()
        running = ending
        return await withFrames(clock: clock, ending: ending, step) ?? interrupted(my)
    }

    /// Jumps to `target`, stopping any animation.
    @MainActor
    public func snapTo(_ target: T) {
        _ = takeOver()
        let (v, _) = clamp(converter.toVector(target))
        velocityVector = v.map { _ in 0 }
        targetValue = converter.fromVector(v)
        valueState.value = targetValue
        ended()
    }

    @MainActor
    public func stop() {
        _ = takeOver()
        velocityVector = velocityVector.map { _ in 0 }
        ended()
    }

    private func ended() {
        lastFrameNanos = nil
        if runningState.untrackedValue { runningState.value = false }
    }

    private func clamp(_ v: [Float]) -> ([Float], Bool) {
        var out = v, hit = false
        if let lo = lowerBound.map(converter.toVector) {
            for i in out.indices where i < lo.count && out[i] < lo[i] { out[i] = lo[i]; hit = true }
        }
        if let hi = upperBound.map(converter.toVector) {
            for i in out.indices where i < hi.count && out[i] > hi[i] { out[i] = hi[i]; hit = true }
        }
        return (out, hit)
    }

    /// The task was cancelled while it waited for a frame.
    @MainActor private func interrupted(_ my: Int) -> AnimationResult<T> {
        if my == token { stop() }
        return AnimationResult(endReason: .interrupted, endValue: valueState.untrackedValue)
    }

    /// Animates to `target`. Suspends until it finishes, hits a bound or is interrupted.
    /// `block` is Compose's: run at every frame, after `value` and `velocity` took that frame's.
    @MainActor
    @discardableResult
    public func animateTo(_ target: T, animationSpec: AnimationSpec = .spring(), initialVelocity: T? = nil,
                          block: ((Animatable<T>) -> Void)? = nil) async -> AnimationResult<T> {
        let my = takeOver()
        targetValue = target
        let start = converter.toVector(valueState.untrackedValue)
        let end = converter.toVector(target)
        var vel = initialVelocity.map(converter.toVector) ?? velocityVector
        if vel.count != start.count { vel = start.map { _ in 0 } }
        if !runningState.untrackedValue { runningState.value = true }
        // Under the clock that runs the frames, so that its motion scale counts.
        let engine = FrameClock.$current.withValue(FrameClock.current ?? clock) {
            SpecEngine(spec: animationSpec, start: start, end: end, startVelocity: vel, threshold: converter.visibilityThreshold)
        }
        if (FrameClock.current ?? clock)?.stopsInfiniteAnimations?() == true,
           TargetBasedAnimation(animationSpec: animationSpec, typeConverter: converter, initialValue: valueState.untrackedValue, targetValue: target).isInfinite {
            return interrupted(my)          // a test doesn't wait for what never ends
        }
        var startNanos = lastFrameNanos
        var lastNanos: Int64 = startNanos ?? 0
        var current = start
        // Compose: a run that goes on from a running one has its first frame at once, at the time the other one ended on.
        if startNanos != nil, let block { block(self) }
        return await frames(my) { [self] now -> AnimationResult<T>? in
            guard my == token else { return interrupted(my) }
            if startNanos == nil { startNanos = now; lastNanos = now }
            let elapsed = now - startNanos!
            let dt = Float(min(now - lastNanos, 33_333_333)) / 1e9
            lastNanos = now
            lastFrameNanos = now
            let step = engine.value(elapsedNanos: elapsed, dt: dt, current: current, velocity: &vel)
            current = step.value
            let (clamped, hit) = clamp(current)
            velocityVector = hit ? vel.map { _ in 0 } : vel
            valueState.value = converter.fromVector(clamped)
            if hit {
                block?(self)
                ended()
                return AnimationResult(endReason: .boundReached, endValue: valueState.untrackedValue)
            }
            if step.finished {
                velocityVector = vel.map { _ in 0 }
                valueState.value = target
                block?(self)
                ended()
                return AnimationResult(endReason: .finished, endValue: target)
            }
            block?(self)
            return nil
        }
    }

    /// `animateTo` with a FloatAnimationSpec (a spec of your own too), applied to each dimension of the value.
    @MainActor
    @discardableResult
    public func animateTo(_ target: T, animationSpec: FloatAnimationSpec, initialVelocity: T? = nil,
                          block: ((Animatable<T>) -> Void)? = nil) async -> AnimationResult<T> {
        let my = takeOver()
        targetValue = target
        let start = converter.toVector(valueState.untrackedValue)
        let end = converter.toVector(target)
        var vel = initialVelocity.map(converter.toVector) ?? velocityVector
        if vel.count != start.count { vel = start.map { _ in 0 } }
        let durations = start.indices.map { animationSpec.getDurationNanos(initialValue: start[$0], targetValue: end[$0], initialVelocity: vel[$0]) }
        let duration = durations.max() ?? 0
        if !runningState.untrackedValue { runningState.value = true }
        let motion = FrameClock.$current.withValue(FrameClock.current ?? clock) { MotionDurationScale.Source() }
        var startNanos = lastFrameNanos
        return await frames(my) { [self] now -> AnimationResult<T>? in
            guard my == token else { return interrupted(my) }
            if startNanos == nil { startNanos = now }
            lastFrameNanos = now
            let play = min(scaledPlayTime(now - startNanos!, total: duration, motion), duration)
            var x = end, v = end.map { _ in Float(0) }
            for i in start.indices where play < durations[i] {
                x[i] = animationSpec.getValueFromNanos(play, initialValue: start[i], targetValue: end[i], initialVelocity: vel[i])
                v[i] = animationSpec.getVelocityFromNanos(play, initialValue: start[i], targetValue: end[i], initialVelocity: vel[i])
            }
            let (clamped, hit) = clamp(x)
            velocityVector = hit ? v.map { _ in 0 } : v
            valueState.value = converter.fromVector(clamped)
            if !hit && play < duration { block?(self); return nil }
            if !hit { valueState.value = target }
            block?(self)
            ended()
            return AnimationResult(endReason: hit ? .boundReached : .finished, endValue: valueState.untrackedValue)
        }
    }

    /// Decelerates from `initialVelocity` (units per second) until it stops (Compose's animateDecay).
    @MainActor
    @discardableResult
    public func animateDecay(_ initialVelocity: T, animationSpec: DecayAnimationSpec = exponentialDecay(),
                             block: ((Animatable<T>) -> Void)? = nil) async -> AnimationResult<T> {
        let my = takeOver()
        let anim = DecayAnimation(animationSpec: animationSpec, typeConverter: converter,
                                  initialValue: valueState.untrackedValue, initialVelocity: initialVelocity)
        targetValue = anim.targetValue
        if !runningState.untrackedValue { runningState.value = true }
        let motion = FrameClock.$current.withValue(FrameClock.current ?? clock) { MotionDurationScale.Source() }
        var startNanos = lastFrameNanos
        return await frames(my) { [self] now -> AnimationResult<T>? in
            guard my == token else { return interrupted(my) }
            if startNanos == nil { startNanos = now }
            lastFrameNanos = now
            let play = min(scaledPlayTime(now - startNanos!, total: anim.durationNanos, motion), anim.durationNanos)
            let x = converter.toVector(anim.getValueFromNanos(play))
            let v = anim.getVelocityVectorFromNanos(play)
            let (clamped, hit) = clamp(x)
            velocityVector = hit ? v.map { _ in 0 } : v
            valueState.value = converter.fromVector(clamped)
            if hit {                            // `targetValue` stays where the fling would have ended, as in Compose
                block?(self)
                ended()
                return AnimationResult(endReason: .boundReached, endValue: valueState.untrackedValue)
            }
            if anim.isFinishedFromNanos(play) {
                block?(self)          // Compose's block sees the speed the run ends with
                velocityVector = v.map { _ in 0 }
                ended()
                return AnimationResult(endReason: .finished, endValue: valueState.untrackedValue)
            }
            block?(self)
            return nil
        }
    }
}

public extension Animatable where T == Float {
    convenience init(_ initialValue: Float) { self.init(initialValue, converter: .float) }
}
#if canImport(UIKit) || os(Android) || os(Linux)
public extension Animatable where T == CGFloat {
    convenience init(_ initialValue: CGFloat) { self.init(initialValue, converter: .cgFloat) }
}
public extension Animatable where T == Color {
    convenience init(_ initialValue: Color) { self.init(initialValue, converter: .color) }
}
#endif

/// Evaluates one spec. Springs integrate step by step; duration-based specs are pure functions of time.
/// Compose's MotionDurationScale. ComposeView sets 0 while iOS Reduce Motion is on (animations jump to
/// their end) and Android's animator duration scale there, unless `followsReduceMotion` is false;
/// read `LocalAccessibilityManager.current.isReduceMotionEnabled` to swap in crossfades instead.
public enum MotionDurationScale {
    public static var scaleFactor: Float = 1 {
        didSet { if scaleFactor > 0, oldValue <= 0 { let w = waiting; waiting = []; for f in w { f() } } }
    }
    /// Called once animations may run again (endless ones rest until then).
    static var waiting: [() -> Void] = []
    public static var followsReduceMotion = true
    /// Compose's `MotionDurationScale` in a coroutine context: the scale for the tasks started inside
    /// `MotionDurationScale.$override.withValue(2) { … }`, whatever the window's is.
    @TaskLocal public static var override: Float?
    /// The scale of the animation that runs here: the task's `override`, else its composition's
    /// (`recomposer.frameClock.motionDurationScale`, one per window or test), else `scaleFactor`.
    public static var current: Float { override ?? FrameClock.current?.motionDurationScale ?? scaleFactor }
    /// Where an animation has its scale from, noted when it starts: its frames run outside its task, where `current` would not see the
    /// task's own.
    struct Source {
        private let override = MotionDurationScale.override, clock = FrameClock.current
        var scale: Float { override ?? clock?.motionDurationScale ?? MotionDurationScale.current }
    }
    static func update() {
        #if canImport(UIKit) || os(Android) || os(Linux)
        guard followsReduceMotion else { return }
        scaleFactor = UIAccessibility.isReduceMotionEnabled ? 0 : 1
        #endif
    }
}

struct SpecEngine {
    let spec: AnimationSpec
    let start: [Float]
    let end: [Float]
    let startVelocity: [Float]
    let threshold: Float
    private let prepared: VectorizedAnimationSpec?
    /// What a repeated arc or spline is made of, made once: its table is not built again on every frame.
    private let inner: VectorizedAnimationSpec?
    private let motion = MotionDurationScale.Source()
    /// How long it takes: worked out once, for nothing it depends on changes (Compose's TargetBasedAnimation keeps it too).
    private let total: Int64

    init(spec: AnimationSpec, start: [Float], end: [Float], startVelocity: [Float], threshold: Float) {
        self.spec = spec; self.start = start; self.end = end; self.startVelocity = startVelocity; self.threshold = threshold
        let prepared = spec.prepared(threshold: threshold)
        self.prepared = prepared
        if case let .repeatable(_, repeated, _, _) = spec { inner = repeated.prepared(threshold: 0) } else { inner = nil }
        if let prepared {
            total = prepared.getDurationNanos(initialValue: start, targetValue: end, initialVelocity: startVelocity)
            return
        }
        #if os(Android) || os(Linux)
        if case let .spring(damping, stiffness, visibility) = spec {
            total = VectorizedSpringSpec(dampingRatio: damping, stiffness: stiffness, visibilityThreshold: visibility ?? threshold)
                .estimatedDurationNanos(start, end, startVelocity)
            return
        }
        #endif
        total = .max
    }

    func value(elapsedNanos rawElapsed: Int64, dt rawDt: Float, current: [Float], velocity: inout [Float]) -> (value: [Float], finished: Bool) {
        // Compose's MotionDurationScale: 0 snaps to the end, 2 runs at half speed.
        let scale = motion.scale
        if scale <= 0 {
            velocity = velocity.map { _ in 0 }
            return (end, true)
        }
        let elapsedNanos = scale == 1 ? rawElapsed : Int64(Double(rawElapsed) / Double(scale))
        let dt = scale == 1 ? rawDt : rawDt / scale
        if let prepared {
            if elapsedNanos >= total { velocity = velocity.map { _ in 0 }; return (end, true) }
            velocity = prepared.getVelocityFromNanos(elapsedNanos, initialValue: start, targetValue: end, initialVelocity: startVelocity)
            return (prepared.getValueFromNanos(elapsedNanos, initialValue: start, targetValue: end, initialVelocity: startVelocity), false)
        }
        switch spec {
        case let .spring(damping, stiffness, visibility):
            let th = visibility ?? threshold
            #if os(Android) || os(Linux)
            // Compose's SpringSimulation: the closed form from where it started, at whole milliseconds, for as long as estimated.
            if elapsedNanos >= total {
                velocity = velocity.map { _ in 0 }
                return (end, true)
            }
            let solution = SpringSolution(stiffness: stiffness, dampingRatio: damping)
            let time = Double(elapsedNanos / 1_000_000) / 1000
            var y = end
            for i in y.indices {
                let s = solution.state(x0: Double(start[i] - end[i]), v0: Double(i < startVelocity.count ? startVelocity[i] : 0), t: time)
                y[i] += Float(s.x)
                velocity[i] = Float(s.v)
            }
            return (y, false)
            #else
            var x = current
            var settled = true
            let c = 2 * damping * stiffness.squareRoot()
            let longestStep = Self.springStep(damping: c, frequency: stiffness.squareRoot())
            for i in x.indices {
                var p = x[i], v = velocity[i]
                var remaining = dt
                while remaining > 0 {                      // semi-implicit Euler, ≤4 ms steps
                    let h = min(remaining, longestStep)
                    let a = -stiffness * (p - end[i]) - c * v
                    v += a * h
                    p += v * h
                    remaining -= h
                }
                x[i] = p
                velocity[i] = v
                if abs(p - end[i]) > th || abs(v) > th * 10 { settled = false }
            }
            return (settled ? end : x, settled)
            #endif
        default:
            guard let total = spec.durationNanos else {          // infinite repeat
                let (v, vel) = Self.timed(spec, start, end, elapsedNanos, inner)
                velocity = vel
                return (v, false)
            }
            let t = min(elapsedNanos, total)
            let (v, vel) = Self.timed(spec, start, end, t, inner)
            velocity = vel
            return (v, elapsedNanos >= total)
        }
    }

    #if !(os(Android) || os(Linux))
    /// The longest step a spring is moved by at once: 4 ms, less for a spring so stiff or damped that such a step would throw it past its end.
    private static func springStep(damping: Float, frequency: Float) -> Float {
        if damping <= 250, frequency <= 250 { return 0.004 }
        return max(1 / (damping + frequency), 0.000_001)
    }
    #endif

    /// Value and velocity (per second, by finite difference) of a duration-based spec at time t.
    static func timed(_ spec: AnimationSpec, _ start: [Float], _ end: [Float], _ t: Int64, _ made: VectorizedAnimationSpec? = nil) -> ([Float], [Float]) {
        let v = sample(spec, start, end, t, made)
        let prev = sample(spec, start, end, max(0, t - 1_000_000), made)
        let vel = zip(v, prev).map { ($0 - $1) * 1000 }
        return (v, vel)
    }

    /// `made`: the repeated spec of a `repeatable`, already prepared (`inner`).
    static func sample(_ spec: AnimationSpec, _ start: [Float], _ end: [Float], _ tNanos: Int64, _ made: VectorizedAnimationSpec? = nil) -> [Float] {
        let ms = Float(tNanos) / 1e6
        func lerp(_ a: [Float], _ b: [Float], _ f: Float) -> [Float] { zip(a, b).map { $0 == $1 ? $0 : (1 - f) * $0 + f * $1 } }
        switch spec {
        case .spring, .delayedSpring, .floatSpec, .vectorized:
            return end
        case .arc, .keyframesWithSpline:
            return (made ?? spec.prepared(threshold: 0))?.getValueFromNanos(tNanos, initialValue: start, targetValue: end, initialVelocity: []) ?? end
        case let .keyframes(_, _, frames) where frames.contains { $0.arcMode != .ArcLinear }:
            return (made ?? spec.prepared(threshold: 0))?.getValueFromNanos(tNanos, initialValue: start, targetValue: end, initialVelocity: []) ?? end
        case let .tween(d, delay, easing):
            let f = d <= 0 ? 1 : min(max((ms - Float(delay)) / Float(d), 0), 1)
            return lerp(start, end, easing.transform(f))
        case let .snap(delay):
            return ms >= Float(delay) ? end : start
        case let .keyframes(d, delay, frames):
            let local = min(max(ms - Float(delay), 0), Float(d))
            // Compose: a frame before 0 or after the duration counts for nothing; one at either end stands for the start or the end.
            var points = frames.filter { $0.vector.count == start.count && $0.timeMillis >= 0 && $0.timeMillis <= d }
                .map { (Float($0.timeMillis), $0.vector, $0.easing) }
            points.sort { $0.0 < $1.0 }
            if points.first?.0 != 0 { points.insert((0, start, .linear), at: 0) }
            if points.last?.0 != Float(d) || points.count == 1 { points.append((Float(d), end, .linear)) }
            for i in 0..<(points.count - 1) where local <= points[i + 1].0 {
                let (t0, v0, e) = points[i]
                let (t1, v1, _) = points[i + 1]
                let f = t1 > t0 ? (local - t0) / (t1 - t0) : 1
                return lerp(v0, v1, e.transform(f))
            }
            return end
        case let .repeatable(n, inner, mode, offset):
            guard let oneNanos = inner.durationNanos, oneNanos > 0 else { return end }
            if let total = spec.durationNanos, tNanos >= total {
                // Ends where the last iteration ends (back at `start` for an even count in reverse mode).
                return mode == .reverse && (n - 1) % 2 == 1 ? start : end
            }
            // Positive offset fast-forwards into the cycle; negative (StartOffset .delay) holds the start first.
            let shifted = max(0, tNanos + Int64(offset) * 1_000_000)
            let iteration = shifted / oneNanos
            var local = shifted % oneNanos
            if mode == .reverse && iteration % 2 == 1 { local = oneNanos - local }
            return sample(inner, start, end, local, made)
        }
    }
}

// MARK: - animate*AsState

/// Drives an Animatable toward the latest target from composition (Compose's animateValueAsState).
final class AnimateAsStateController<T>: RememberObserver {
    let animatable: Animatable<T>
    private var task: Task<Void, Never>?
    private var lastTarget: [Float]
    var spec: AnimationSpec
    var finishedListener: ((T) -> Void)?

    init(initial: T, converter: TwoWayConverter<T>, spec: AnimationSpec, clock: FrameClock?) {
        animatable = Animatable(initial, converter: converter, clock: clock)
        lastTarget = converter.toVector(initial)
        self.spec = spec
    }

    func animate(to target: T) {
        let v = animatable.converter.toVector(target)
        guard v != lastTarget else { return }
        lastTarget = v
        task?.cancel()
        let anim = animatable, spec = self.spec
        task = Task { @MainActor [weak self] in
            let result = await anim.animateTo(target, animationSpec: spec)
            if result.endReason == .finished { self?.finishedListener?(result.endValue) }
        }
    }

    func onRemembered() {}
    func onForgotten() { task?.cancel(); task = nil }
    func onAbandoned() { task?.cancel(); task = nil }
}

/// Generic animate-as-state; returns the observable state (read `.value` in a draw/layout lambda to
/// keep the animation out of composition, or in composition to recompose per frame).
public func animateValueAsState<T>(_ target: T, converter: TwoWayConverter<T>, animationSpec: AnimationSpec = .spring(),
                                   visibilityThreshold: T? = nil, label: String = "ValueAnimation",
                                   finishedListener: ((T) -> Void)? = nil,
                                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> MutableState<T> {
    guard let c = Composer.current else { preconditionFailure("animate*AsState outside composition") }
    // Compose: a spring takes the threshold given here.
    var animationSpec = animationSpec
    if let visibilityThreshold, case let .spring(dampingRatio, stiffness, own) = animationSpec,
       let threshold = converter.toVector(visibilityThreshold).first, own != threshold {
        animationSpec = .spring(dampingRatio: dampingRatio, stiffness: stiffness, visibilityThreshold: threshold)
    }
    let clock = c.composition.recomposer?.frameClock
    let controller = c.rememberImpl(siteKey(file, line, column), keys: []) {
        AnimateAsStateController(initial: target, converter: converter, spec: animationSpec, clock: clock)
    }
    controller.spec = animationSpec
    controller.finishedListener = finishedListener
    #if os(Android) || os(Linux)
    SideEffect { [weak controller] in controller?.animate(to: target) }     // Compose: once the composition is applied
    #else
    controller.animate(to: target)
    #endif
    return controller.animatable.asState
}

/// Compose's `animateFloatAsState` (default spring: no bounce, StiffnessMedium, threshold 0.01).
/// Returns the current value: the caller recomposes each frame while it runs.
public func animateFloatAsState(_ target: Float, animationSpec: AnimationSpec = .spring(visibilityThreshold: 0.01),
                                label: String = "FloatAnimation", finishedListener: ((Float) -> Void)? = nil,
                                file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Float {
    animateValueAsState(target, converter: .float, animationSpec: animationSpec, finishedListener: finishedListener,
                        file: file, line: line, column: column).value
}

/// Spring shorthand (kept for existing callers).
public func animateFloatAsState(_ target: Float, stiffness: Float, dampingRatio: Float = 1,
                                file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Float {
    animateFloatAsState(target, animationSpec: .spring(dampingRatio: dampingRatio, stiffness: stiffness),
                        file: file, line: line, column: column)
}

/// State form: read `.value` inside graphicsLayer/draw lambdas so the animation runs in the draw
/// phase only, without recomposing the caller every frame.
public func animateFloatState(_ target: Float, animationSpec: AnimationSpec = .spring(visibilityThreshold: 0.01),
                              finishedListener: ((Float) -> Void)? = nil,
                              file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> MutableState<Float> {
    animateValueAsState(target, converter: .float, animationSpec: animationSpec, finishedListener: finishedListener,
                        file: file, line: line, column: column)
}

public func animateFloatState(_ target: Float, stiffness: Float, dampingRatio: Float = 1,
                              file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> MutableState<Float> {
    animateFloatState(target, animationSpec: .spring(dampingRatio: dampingRatio, stiffness: stiffness),
                      file: file, line: line, column: column)
}

public func animateIntAsState(_ target: Int, animationSpec: AnimationSpec = .spring(visibilityThreshold: 1),
                              label: String = "IntAnimation", finishedListener: ((Int) -> Void)? = nil,
                              file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Int {
    animateValueAsState(target, converter: .int, animationSpec: animationSpec, finishedListener: finishedListener,
                        file: file, line: line, column: column).value
}

public func animateIntOffsetAsState(_ target: IntOffset, animationSpec: AnimationSpec = .spring(visibilityThreshold: 1),
                                    label: String = "IntOffsetAnimation", finishedListener: ((IntOffset) -> Void)? = nil,
                                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> IntOffset {
    animateValueAsState(target, converter: .intOffset, animationSpec: animationSpec, finishedListener: finishedListener,
                        file: file, line: line, column: column).value
}

public func animateIntSizeAsState(_ target: IntSize, animationSpec: AnimationSpec = .spring(visibilityThreshold: 1),
                                  label: String = "IntSizeAnimation", finishedListener: ((IntSize) -> Void)? = nil,
                                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> IntSize {
    animateValueAsState(target, converter: .intSize, animationSpec: animationSpec, finishedListener: finishedListener,
                        file: file, line: line, column: column).value
}

#if canImport(UIKit) || os(Android) || os(Linux)
/// Compose's animateDpAsState (points here).
public func animateDpAsState(_ target: CGFloat, animationSpec: AnimationSpec = .spring(visibilityThreshold: Float(CGFloat.VisibilityThreshold)),
                             label: String = "DpAnimation", finishedListener: ((CGFloat) -> Void)? = nil,
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> CGFloat {
    animateValueAsState(target, converter: .cgFloat, animationSpec: animationSpec, finishedListener: finishedListener,
                        file: file, line: line, column: column).value
}

public func animateOffsetAsState(_ target: CGPoint, animationSpec: AnimationSpec = .spring(visibilityThreshold: 0.5),
                                 label: String = "OffsetAnimation",
    finishedListener: ((CGPoint) -> Void)? = nil,
                                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> CGPoint {
    animateValueAsState(target, converter: .point, animationSpec: animationSpec, finishedListener: finishedListener,
                        file: file, line: line, column: column).value
}

public func animateSizeAsState(_ target: CGSize, animationSpec: AnimationSpec = .spring(visibilityThreshold: 0.5),
                               label: String = "SizeAnimation",
    finishedListener: ((CGSize) -> Void)? = nil,
                               file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> CGSize {
    animateValueAsState(target, converter: .size, animationSpec: animationSpec, finishedListener: finishedListener,
                        file: file, line: line, column: column).value
}

public func animateRectAsState(_ target: CGRect, animationSpec: AnimationSpec = .spring(visibilityThreshold: 0.5),
                               label: String = "RectAnimation",
    finishedListener: ((CGRect) -> Void)? = nil,
                               file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> CGRect {
    animateValueAsState(target, converter: .rect, animationSpec: animationSpec, finishedListener: finishedListener,
                        file: file, line: line, column: column).value
}

/// Compose's animateColorAsState (interpolates in Oklab).
public func animateColorAsState(_ target: Color, animationSpec: AnimationSpec = .spring(),
                                label: String = "ColorAnimation",
    finishedListener: ((Color) -> Void)? = nil,
                                file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Color {
    animateValueAsState(target, converter: .color, animationSpec: animationSpec, finishedListener: finishedListener,
                        file: file, line: line, column: column).value
}
#endif
