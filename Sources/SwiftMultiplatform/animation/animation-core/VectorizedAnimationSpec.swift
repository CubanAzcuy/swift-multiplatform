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

// androidx.compose.animation.core: VectorizedAnimationSpec, Animation (TargetBasedAnimation, DecayAnimation),
// FloatDecayAnimationSpec (exponential and Android's spline fling), AnimationState and the `animate` /
// `animateDecay` suspend functions. Everything here is a pure function of play time, so transitions can seek.

// MARK: - VectorizedAnimationSpec

/// Compose's VectorizedAnimationSpec: an AnimationSpec evaluated on value vectors as a function of play time.
public protocol VectorizedAnimationSpec {
    var isInfinite: Bool { get }
    func getValueFromNanos(_ playTimeNanos: Int64, initialValue: [Float], targetValue: [Float], initialVelocity: [Float]) -> [Float]
    func getVelocityFromNanos(_ playTimeNanos: Int64, initialValue: [Float], targetValue: [Float], initialVelocity: [Float]) -> [Float]
    func getDurationNanos(initialValue: [Float], targetValue: [Float], initialVelocity: [Float]) -> Int64
}

public extension VectorizedAnimationSpec {
    var isInfinite: Bool { false }
    func getEndVelocity(initialValue: [Float], targetValue: [Float], initialVelocity: [Float]) -> [Float] {
        getVelocityFromNanos(getDurationNanos(initialValue: initialValue, targetValue: targetValue, initialVelocity: initialVelocity),
                             initialValue: initialValue, targetValue: targetValue, initialVelocity: initialVelocity)
    }
}

/// Closed-form damped spring (Compose's SpringSimulation): every damping regime, exact at any time.
struct SpringSolution {
    let omega: Double, zeta: Double
    init(stiffness: Float, dampingRatio: Float) { omega = Double(max(stiffness, 0.0001)).squareRoot(); zeta = Double(max(dampingRatio, 0)) }

    /// Displacement from the target and velocity at time t for x0 (displacement) and v0.
    func state(x0: Double, v0: Double, t: Double) -> (x: Double, v: Double) {
        let w = omega, z = zeta
        if abs(z - 1) < 1e-6 {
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
            let cs = cos(wd * t), sn = sin(wd * t)
            let x = e * (c * cs + d * sn)
            return (x, -z * w * x + e * (-c * wd * sn + d * wd * cs))
        }
    }

    /// Time until |x| stays under `threshold` (Compose's estimateAnimationDurationMillis, by search).
    func settleNanos(x0: Double, v0: Double, threshold: Double) -> Int64 {
        if abs(x0) < threshold && abs(v0) < threshold { return 0 }
        // Walk in 1 ms steps; the first instant after which displacement and velocity stay small.
        var lastBusy = 0.0
        var t = 0.0
        let maxT = 30.0
        while t < maxT {
            let s = state(x0: x0, v0: v0, t: t)
            if abs(s.x) > threshold || abs(s.v) > threshold * 10 { lastBusy = t } else if t - lastBusy > 0.25 { break }
            t += 0.001
        }
        return Int64((lastBusy + 0.001) * 1e9)
    }
}

/// Compose's VectorizedSpringSpec.
public struct VectorizedSpringSpec: VectorizedAnimationSpec {
    public let dampingRatio: Float, stiffness: Float, visibilityThreshold: Float
    public init(dampingRatio: Float = Spring.DampingRatioNoBouncy, stiffness: Float = Spring.StiffnessMedium, visibilityThreshold: Float = 0.01) {
        checkSpring(dampingRatio: dampingRatio, stiffness: stiffness)
        self.dampingRatio = dampingRatio; self.stiffness = stiffness; self.visibilityThreshold = visibilityThreshold
    }
    var solution: SpringSolution { SpringSolution(stiffness: stiffness, dampingRatio: dampingRatio) }
    private func each(_ i: [Float], _ t: [Float], _ v: [Float], _ f: (Int, Double, Double) -> Float) -> [Float] {
        (0..<i.count).map { k in f(k, Double(i[k] - t[k]), Double(k < v.count ? v[k] : 0)) }
    }
    public func getValueFromNanos(_ p: Int64, initialValue i: [Float], targetValue t: [Float], initialVelocity v: [Float]) -> [Float] {
        let s = solution, time = Double(p) / 1e9
        return each(i, t, v) { k, x0, v0 in t[k] + Float(s.state(x0: x0, v0: v0, t: time).x) }
    }
    public func getVelocityFromNanos(_ p: Int64, initialValue i: [Float], targetValue t: [Float], initialVelocity v: [Float]) -> [Float] {
        let s = solution, time = Double(p) / 1e9
        return each(i, t, v) { _, x0, v0 in Float(s.state(x0: x0, v0: v0, t: time).v) }
    }
    public func getDurationNanos(initialValue i: [Float], targetValue t: [Float], initialVelocity v: [Float]) -> Int64 {
        #if os(Android) || os(Linux)
        return estimatedDurationNanos(i, t, v)
        #else
        let s = solution
        var d: Int64 = 0
        for k in 0..<i.count {
            d = max(d, s.settleNanos(x0: Double(i[k] - t[k]), v0: Double(k < v.count ? v[k] : 0), threshold: Double(visibilityThreshold)))
        }
        return d
        #endif
    }
    /// One value's place and speed, with no arrays (`FloatSpringSpec`).
    func state(_ p: Int64, _ i: Float, _ t: Float, _ v: Float) -> (value: Float, velocity: Float) {
        let s = solution.state(x0: Double(i - t), v0: Double(v), t: Double(p) / 1e9)
        return (t + Float(s.x), Float(s.v))
    }
    /// Compose's estimate, from the spring's equation.
    func estimatedDurationNanos(_ i: [Float], _ t: [Float], _ v: [Float]) -> Int64 {
        var d: Int64 = 0
        for k in 0..<i.count {
            let millis = estimateAnimationDurationMillis(stiffness: stiffness, dampingRatio: dampingRatio,
                                                         initialVelocity: (k < v.count ? v[k] : 0) / visibilityThreshold,
                                                         initialDisplacement: (i[k] - t[k]) / visibilityThreshold, delta: 1)
            d = max(d, min(millis, Int64.max / 1_000_000) * 1_000_000)     // Compose: whole milliseconds, also for ever
        }
        return d
    }
}

/// material3 adaptive's DelayedVectorizedSpringSpec.
struct VectorizedDelayedSpringSpec: VectorizedAnimationSpec {
    let spring: VectorizedSpringSpec, delayedRatio: Float
    /// The last duration: every value and speed asks for it, and one run always asks for the same.
    private final class Last { var of: ([Float], [Float], [Float])?; var nanos: Int64 = 0 }
    private let last = Last()
    private func duration(_ i: [Float], _ t: [Float], _ v: [Float]) -> Int64 {
        if let l = last.of, l == (i, t, v) { return last.nanos }
        last.nanos = spring.getDurationNanos(initialValue: i, targetValue: t, initialVelocity: v)
        last.of = (i, t, v)
        return last.nanos
    }
    private func delay(_ i: [Float], _ t: [Float], _ v: [Float]) -> Int64 { Int64(Double(duration(i, t, v)) * Double(delayedRatio)) }
    func getValueFromNanos(_ p: Int64, initialValue i: [Float], targetValue t: [Float], initialVelocity v: [Float]) -> [Float] {
        let d = delay(i, t, v)
        return p <= d ? i : spring.getValueFromNanos(p - d, initialValue: i, targetValue: t, initialVelocity: v)
    }
    func getVelocityFromNanos(_ p: Int64, initialValue i: [Float], targetValue t: [Float], initialVelocity v: [Float]) -> [Float] {
        let d = delay(i, t, v)
        return p <= d ? i.indices.map { $0 < v.count ? v[$0] : 0 } : spring.getVelocityFromNanos(p - d, initialValue: i, targetValue: t, initialVelocity: v)
    }
    func getDurationNanos(initialValue i: [Float], targetValue t: [Float], initialVelocity v: [Float]) -> Int64 {
        duration(i, t, v) + delay(i, t, v)
    }
}

/// Duration-based specs (tween, snap, keyframes, repeatable, infiniteRepeatable): pure functions of time.
public struct VectorizedDurationBasedSpec: VectorizedAnimationSpec {
    public let spec: AnimationSpec
    public var isInfinite: Bool { spec.durationNanos == nil }
    public func getValueFromNanos(_ p: Int64, initialValue i: [Float], targetValue t: [Float], initialVelocity v: [Float]) -> [Float] {
        let d = spec.durationNanos
        return SpecEngine.sample(spec, i, t, d.map { min(p, $0) } ?? p)
    }
    public func getVelocityFromNanos(_ p: Int64, initialValue i: [Float], targetValue t: [Float], initialVelocity v: [Float]) -> [Float] {
        #if os(Android) || os(Linux)
        if case .snap = spec { return v.count == i.count ? v : i.map { _ in 0 } }       // Compose: a snap keeps the speed it was given
        #endif
        if let d = spec.durationNanos, p >= d { return i.map { _ in 0 } }
        return SpecEngine.timed(spec, i, t, p).1
    }
    public func getDurationNanos(initialValue: [Float], targetValue: [Float], initialVelocity: [Float]) -> Int64 {
        spec.durationNanos ?? .max
    }
}

/// Compose's ArcMode: along which side of the straight line two values move together.
public enum ArcMode: Equatable {
    /// Quarters of an ellipse over the line, or under it.
    case ArcAbove, ArcBelow
    case ArcLinear
    var value: Int {
        switch self { case .ArcAbove: return ArcSpline.arcAbove; case .ArcBelow: return ArcSpline.arcBelow; case .ArcLinear: return ArcSpline.arcStartLinear }
    }
}

/// The times and values of keyframes, with the start and the end where no frame is there.
struct KeyframeLine {
    let durationMillis: Int, delayMillis: Int
    let stamps: [Int]
    let frames: [Int: AnimationSpec.Keyframe]
    var defaultEasing = Easing.linear
    var times: [Float] { stamps.map { Float($0) / 1000 } }
    var durationNanos: Int64 { Int64(durationMillis + delayMillis) * 1_000_000 }

    init(durationMillis: Int, delayMillis: Int, frames: [AnimationSpec.Keyframe]) {
        self.durationMillis = durationMillis; self.delayMillis = delayMillis
        self.frames = Dictionary(frames.map { ($0.timeMillis, $0) }, uniquingKeysWith: { $1 })
        stamps = Set(frames.map(\.timeMillis) + [0, durationMillis]).sorted()
    }
    func values(_ i: [Float], _ t: [Float]) -> [[Float]] {
        stamps.map { frames[$0]?.vector ?? ($0 == 0 ? i : t) }
    }
    private func millis(_ p: Int64) -> Float {
        #if os(Android) || os(Linux)
        let played = Float(p / 1_000_000)         // whole milliseconds, as Compose
        #else
        let played = Float(Double(p) / 1e6)
        #endif
        return min(max(played - Float(delayMillis), 0), Float(durationMillis))
    }
    /// The piece the play time is in: the last frame at or before it.
    func segment(_ p: Int64) -> Int { let ms = millis(p); return stamps.lastIndex { Float($0) <= ms } ?? 0 }
    /// The value where none has to be worked out: at the start and at the end.
    func value(_ p: Int64, _ i: [Float], _ t: [Float]) -> [Float]? {
        let ms = millis(p)
        if ms >= Float(durationMillis) { return frames[durationMillis]?.vector ?? t }
        return ms <= 0 ? frames[0]?.vector ?? i : nil
    }
    /// Seconds, eased between the two frames around them.
    func easedTime(_ p: Int64) -> Float {
        let ms = millis(p)
        guard let k = stamps.lastIndex(where: { Float($0) <= ms }), k < stamps.count - 1 else { return ms / 1000 }
        let from = Float(stamps[k]), range = Float(stamps[k + 1]) - from
        let easing = frames[stamps[k]]?.easing ?? defaultEasing
        return (range * easing.transform((ms - from) / range) + from) / 1000
    }
}

/// Compose's VectorizedKeyframesSpec where some frames are joined by arcs.
final class VectorizedArcKeyframesSpec: VectorizedAnimationSpec {
    private var line: KeyframeLine
    private let initialArcMode: ArcMode
    private var made: (initial: [Float], target: [Float], spline: ArcSpline)?

    init(durationMillis: Int, delayMillis: Int, frames: [AnimationSpec.Keyframe], defaultEasing: Easing = .linear, initialArcMode: ArcMode = .ArcLinear) {
        line = KeyframeLine(durationMillis: durationMillis, delayMillis: delayMillis, frames: frames)
        line.defaultEasing = defaultEasing
        self.initialArcMode = initialArcMode
    }
    private func spline(_ i: [Float], _ t: [Float]) -> ArcSpline {
        if let m = made, m.initial == i, m.target == t { return m.spline }
        let modes = line.stamps.map { (line.frames[$0]?.arcMode ?? initialArcMode).value }
        let s = ArcSpline(arcModes: modes, timePoints: line.times, y: line.values(i, t).map { $0.count % 2 == 0 ? $0 : $0 + [0] })
        made = (i, t, s)
        return s
    }
    func getValueFromNanos(_ p: Int64, initialValue i: [Float], targetValue t: [Float], initialVelocity: [Float]) -> [Float] {
        line.value(p, i, t) ?? Array(spline(i, t).getPos(line.easedTime(p)).prefix(i.count))
    }
    func getVelocityFromNanos(_ p: Int64, initialValue i: [Float], targetValue t: [Float], initialVelocity: [Float]) -> [Float] {
        line.durationMillis <= 0 ? i.map { _ in 0 } : Array(spline(i, t).getSlope(line.easedTime(p)).prefix(i.count))
    }
    func getDurationNanos(initialValue: [Float], targetValue: [Float], initialVelocity: [Float]) -> Int64 { line.durationNanos }
}

/// A FloatAnimationSpec for each dimension (Compose's VectorizedFloatAnimationSpec).
private struct VectorizedFloatSpec: VectorizedAnimationSpec {
    let spec: FloatAnimationSpec
    var isInfinite: Bool { false }
    func getValueFromNanos(_ p: Int64, initialValue i: [Float], targetValue t: [Float], initialVelocity v: [Float]) -> [Float] {
        i.indices.map { spec.getValueFromNanos(p, initialValue: i[$0], targetValue: t[$0], initialVelocity: $0 < v.count ? v[$0] : 0) }
    }
    func getVelocityFromNanos(_ p: Int64, initialValue i: [Float], targetValue t: [Float], initialVelocity v: [Float]) -> [Float] {
        i.indices.map { spec.getVelocityFromNanos(p, initialValue: i[$0], targetValue: t[$0], initialVelocity: $0 < v.count ? v[$0] : 0) }
    }
    func getDurationNanos(initialValue i: [Float], targetValue t: [Float], initialVelocity v: [Float]) -> Int64 {
        i.indices.map { spec.getDurationNanos(initialValue: i[$0], targetValue: t[$0], initialVelocity: $0 < v.count ? v[$0] : 0) }.max() ?? 0
    }
}

extension AnimationSpec {
    /// The specs that work something out first (a curve, how long a spring takes): made once for each animation.
    func prepared(threshold: Float) -> VectorizedAnimationSpec? {
        switch self {
        case .floatSpec(let value): return VectorizedFloatSpec(spec: value.spec)
        case .vectorized(let value): return value.spec
        case .delayedSpring: return vectorize(visibilityThreshold: threshold)
        case let .arc(mode, d, delay, easing):
            return VectorizedArcKeyframesSpec(durationMillis: d, delayMillis: delay, frames: [], defaultEasing: easing, initialArcMode: mode)
        case let .keyframes(d, delay, frames) where frames.contains { $0.arcMode != .ArcLinear }:
            return VectorizedArcKeyframesSpec(durationMillis: d, delayMillis: delay, frames: frames)
        case let .keyframesWithSpline(d, delay, frames, bias):
            return VectorizedMonoSplineKeyframesSpec(durationMillis: d, delayMillis: delay, frames: frames, periodicBias: bias)
        default: return nil
        }
    }
}

public extension AnimationSpec {
    /// Compose's `AnimationSpec.vectorize(converter)`. `threshold` is the converter's visibility threshold,
    /// used by springs without their own.
    func vectorize(visibilityThreshold threshold: Float = 0.01) -> VectorizedAnimationSpec {
        if case let .spring(damping, stiffness, visibility) = self {
            return VectorizedSpringSpec(dampingRatio: damping, stiffness: stiffness, visibilityThreshold: visibility ?? threshold)
        }
        if case let .delayedSpring(damping, stiffness, ratio, visibility) = self {
            return VectorizedDelayedSpringSpec(spring: VectorizedSpringSpec(dampingRatio: damping, stiffness: stiffness, visibilityThreshold: visibility ?? threshold),
                                               delayedRatio: ratio)
        }
        return prepared(threshold: threshold) ?? VectorizedDurationBasedSpec(spec: self)
    }
    func vectorize<T>(_ converter: TwoWayConverter<T>) -> VectorizedAnimationSpec { vectorize(visibilityThreshold: converter.visibilityThreshold) }
}

// MARK: - Animation

/// Compose's `Animation<T, V>`: a stateless animation evaluated at a play time.
public protocol AnimationProtocol {
    associatedtype Value
    var typeConverter: TwoWayConverter<Value> { get }
    var targetValue: Value { get }
    var isInfinite: Bool { get }
    var durationNanos: Int64 { get }
    func getValueFromNanos(_ playTimeNanos: Int64) -> Value
    func getVelocityVectorFromNanos(_ playTimeNanos: Int64) -> [Float]
}
public extension AnimationProtocol {
    /// An animation that never ends lasts Int64.max, and is finished only there: where a motion scale of 0 jumps to.
    func isFinishedFromNanos(_ playTimeNanos: Int64) -> Bool { isInfinite ? playTimeNanos == .max : playTimeNanos >= durationNanos }
    func getVelocityFromNanos(_ playTimeNanos: Int64) -> Value { typeConverter.fromVector(getVelocityVectorFromNanos(playTimeNanos)) }
}

/// Compose's TargetBasedAnimation: from an initial value (and velocity) to a target with an AnimationSpec.
public final class TargetBasedAnimation<T>: AnimationProtocol {
    public let animationSpec: AnimationSpec
    public let typeConverter: TwoWayConverter<T>
    public let initialValue: T
    public let targetValue: T
    let initialVector: [Float], targetVector: [Float], initialVelocityVector: [Float]
    let vectorized: VectorizedAnimationSpec

    public init(animationSpec: AnimationSpec, typeConverter: TwoWayConverter<T>, initialValue: T, targetValue: T, initialVelocity: T? = nil) {
        self.animationSpec = animationSpec; self.typeConverter = typeConverter
        self.initialValue = initialValue; self.targetValue = targetValue
        initialVector = typeConverter.toVector(initialValue)
        targetVector = typeConverter.toVector(targetValue)
        initialVelocityVector = initialVelocity.map(typeConverter.toVector) ?? initialVector.map { _ in 0 }
        vectorized = animationSpec.vectorize(typeConverter)
    }
    init(animationSpec: AnimationSpec, typeConverter: TwoWayConverter<T>, initialValue: T, targetValue: T, initialVelocityVector v: [Float]) {
        self.animationSpec = animationSpec; self.typeConverter = typeConverter
        self.initialValue = initialValue; self.targetValue = targetValue
        initialVector = typeConverter.toVector(initialValue)
        targetVector = typeConverter.toVector(targetValue)
        initialVelocityVector = v.count == initialVector.count ? v : initialVector.map { _ in 0 }
        vectorized = animationSpec.vectorize(typeConverter)
    }

    public var isInfinite: Bool { vectorized.isInfinite }
    public private(set) lazy var durationNanos: Int64 =
        vectorized.getDurationNanos(initialValue: initialVector, targetValue: targetVector, initialVelocity: initialVelocityVector)

    public func getValueFromNanos(_ p: Int64) -> T {
        if isFinishedFromNanos(p) { return targetValue }
        let v = vectorized.getValueFromNanos(p, initialValue: initialVector, targetValue: targetVector, initialVelocity: initialVelocityVector)
        #if os(Android) || os(Linux)
        precondition(!v.contains { $0.isNaN }, "AnimationVector cannot contain a NaN. \(v). Animation: \(animationSpec), from \(initialValue) to \(targetValue)")
        #endif
        return typeConverter.fromVector(v)
    }
    public func getVelocityVectorFromNanos(_ p: Int64) -> [Float] {
        if isFinishedFromNanos(p) {
            #if os(Android) || os(Linux)
            // Compose: the speed a tween ends with, so that a run that follows starts with it.
            if case let .tween(ms, delay, _) = animationSpec, ms > 0 {
                return SpecEngine.timed(animationSpec, initialVector, targetVector, Int64(ms + delay) * 1_000_000).1
            }
            // Compose: keyframes end with the speed of their last millisecond, or of their curve.
            if case let .keyframes(ms, delay, frames) = animationSpec, ms > 0, !frames.contains(where: { $0.arcMode != .ArcLinear }) {
                return SpecEngine.timed(animationSpec, initialVector, targetVector, Int64(ms + delay) * 1_000_000).1
            }
            switch animationSpec {
            case .keyframes, .keyframesWithSpline:
                return vectorized.getVelocityFromNanos(durationNanos, initialValue: initialVector, targetValue: targetVector,
                                                       initialVelocity: initialVelocityVector)
            default: break
            }
            // Compose: a snap ends with the speed it was given, and an app's own spec says which it ends with. A spring ends at rest.
            if case .snap = animationSpec { return initialVelocityVector }
            if case .vectorized = animationSpec, !isInfinite, !(vectorized is VectorizedSpringSpec) {
                return vectorized.getVelocityFromNanos(durationNanos, initialValue: initialVector, targetValue: targetVector,
                                                       initialVelocity: initialVelocityVector)
            }
            #endif
            return initialVector.map { _ in 0 }
        }
        return vectorized.getVelocityFromNanos(p, initialValue: initialVector, targetValue: targetVector, initialVelocity: initialVelocityVector)
    }
}

// MARK: - Decay

/// Compose's FloatDecayAnimationSpec.
public protocol FloatDecayAnimationSpec {
    var absVelocityThreshold: Float { get }
    func getValueFromNanos(_ playTimeNanos: Int64, initialValue: Float, initialVelocity: Float) -> Float
    func getVelocityFromNanos(_ playTimeNanos: Int64, initialValue: Float, initialVelocity: Float) -> Float
    func getDurationNanos(initialValue: Float, initialVelocity: Float) -> Int64
    func getTargetValue(initialValue: Float, initialVelocity: Float) -> Float
}

/// Compose's FloatExponentialDecaySpec: v(t) = v0·e^(−4.2·m·t).
public struct FloatExponentialDecaySpec: FloatDecayAnimationSpec, Equatable {
    public let frictionMultiplier: Float
    public let absVelocityThreshold: Float
    public init(frictionMultiplier: Float = 1, absVelocityThreshold: Float = 0.1) {
        self.frictionMultiplier = frictionMultiplier; self.absVelocityThreshold = max(0.0000001, abs(absVelocityThreshold))
    }
    var friction: Double { -4.2 * Double(max(frictionMultiplier, 0.0001)) }
    public func getValueFromNanos(_ p: Int64, initialValue x: Float, initialVelocity v: Float) -> Float {
        let t = Double(p) / 1e9, f = friction, v0 = Double(v)
        return Float(Double(x) - v0 / f + v0 / f * exp(f * t))
    }
    public func getVelocityFromNanos(_ p: Int64, initialValue: Float, initialVelocity v: Float) -> Float {
        Float(Double(v) * exp(friction * Double(p) / 1e9))
    }
    public func getDurationNanos(initialValue: Float, initialVelocity v: Float) -> Int64 {
        guard abs(v) > absVelocityThreshold else { return 0 }
        return Int64(log(Double(absVelocityThreshold) / Double(abs(v))) / friction * 1e9)
    }
    public func getTargetValue(initialValue x: Float, initialVelocity v: Float) -> Float {
        guard abs(v) > absVelocityThreshold else { return x }
        let duration = Double(getDurationNanos(initialValue: x, initialVelocity: v)) / 1e9
        return Float(Double(x) - Double(v) / friction + Double(v) / friction * exp(friction * duration))
    }
}

/// Android's fling spline (OverScroller/FlingCalculator), as Compose's SplineBasedFloatDecayAnimationSpec.
/// `density` converts points to the pixel scale the physics constants assume; SwiftMultiplatform works in points,
/// so the default is 1.
public struct SplineBasedFloatDecayAnimationSpec: FloatDecayAnimationSpec, Equatable {
    public let density: Float
    public let friction: Float
    public var absVelocityThreshold: Float { 0 }
    public init(density: Float = 1, scrollFriction: Float = 0.015) { self.density = density; friction = scrollFriction }

    static let inflexion: Double = 0.35
    static let decelerationRate: Double = log(0.78) / log(0.9)
    var physicalCoeff: Double { 9.80665 * 39.37 * Double(density) * 160 * 0.84 }

    private func splineDeceleration(_ v: Double) -> Double { log(Self.inflexion * abs(v) / (Double(friction) * physicalCoeff)) }
    /// Fling duration in seconds.
    func flingDuration(_ v: Double) -> Double {
        guard v != 0 else { return 0 }
        return exp(splineDeceleration(v) / (Self.decelerationRate - 1))
    }
    func flingDistance(_ v: Double) -> Double {
        guard v != 0 else { return 0 }
        let l = splineDeceleration(v)
        return Double(friction) * physicalCoeff * exp(Self.decelerationRate / (Self.decelerationRate - 1) * l) * (v < 0 ? -1 : 1)
    }

    public func getValueFromNanos(_ p: Int64, initialValue x: Float, initialVelocity v: Float) -> Float {
        let d = flingDuration(Double(v))
        guard d > 0 else { return x }
        let f = min(1, Double(p) / 1e9 / d)
        return x + Float(flingDistance(Double(v)) * AndroidFlingSpline.position(f).distance)
    }
    public func getVelocityFromNanos(_ p: Int64, initialValue: Float, initialVelocity v: Float) -> Float {
        let d = flingDuration(Double(v))
        guard d > 0 else { return 0 }
        let f = Double(p) / 1e9 / d
        if f >= 1 { return 0 }
        return Float(AndroidFlingSpline.position(f).velocity * flingDistance(Double(v)) / d)
    }
    public func getDurationNanos(initialValue: Float, initialVelocity v: Float) -> Int64 { Int64(flingDuration(Double(v)) * 1e9) }
    public func getTargetValue(initialValue x: Float, initialVelocity v: Float) -> Float { x + Float(flingDistance(Double(v))) }
}

/// Android's precomputed fling spline (Scroller.SPLINE_POSITION).
enum AndroidFlingSpline {
    static let samples = 100
    static let position: [Double] = {
        let startTension = 0.5, endTension = 1.0
        let inflexion = 0.35
        let p1 = startTension * inflexion, p2 = 1 - endTension * (1 - inflexion)
        var out = [Double](repeating: 0, count: samples + 1)
        var xMin = 0.0
        for i in 0..<samples {
            let alpha = Double(i) / Double(samples)
            var xMax = 1.0
            var x = 0.0, coef = 0.0
            while true {
                x = xMin + (xMax - xMin) / 2
                coef = 3 * x * (1 - x)
                let tx = coef * ((1 - x) * p1 + x * p2) + x * x * x
                if abs(tx - alpha) < 1e-5 { break }
                if tx > alpha { xMax = x } else { xMin = x }
            }
            out[i] = coef * ((1 - x) * startTension + x) + x * x * x
        }
        out[samples] = 1
        return out
    }()

    /// Distance and velocity coefficients at time fraction `t` (0…1).
    static func position(_ t: Double) -> (distance: Double, velocity: Double) {
        let time = min(max(t, 0), 1)
        let index = Int(Double(samples) * time)
        guard index < samples else { return (1, 0) }
        let tInf = Double(index) / Double(samples), tSup = Double(index + 1) / Double(samples)
        let dInf = position[index], dSup = position[index + 1]
        let velocity = (dSup - dInf) / (tSup - tInf)
        return (dInf + (time - tInf) * velocity, velocity)
    }
}

/// Compose's `splineBasedDecay(density)`: Android's scroll fling curve.
public func splineBasedDecay(density: Float = 1) -> DecayAnimationSpec { DecayAnimationSpec(SplineBasedFloatDecayAnimationSpec(density: density)) }
/// Compose's `rememberSplineBasedDecay()` (units are points, so density 1).
public func rememberSplineBasedDecay() -> DecayAnimationSpec { splineBasedDecay(density: 1) }

public extension DecayAnimationSpec {
    /// Compose's `DecayAnimationSpec.calculateTargetValue`.
    func calculateTargetValue(initialValue: Float, initialVelocity: Float) -> Float {
        floatDecaySpec.getTargetValue(initialValue: initialValue, initialVelocity: initialVelocity)
    }
    func calculateTargetValue<T>(_ converter: TwoWayConverter<T>, initialValue: T, initialVelocity: T) -> T {
        let x = converter.toVector(initialValue), v = converter.toVector(initialVelocity)
        return converter.fromVector((0..<x.count).map { floatDecaySpec.getTargetValue(initialValue: x[$0], initialVelocity: $0 < v.count ? v[$0] : 0) })
    }
}

/// Compose's DecayAnimation: decelerates from an initial velocity; the target is where it stops.
public final class DecayAnimation<T>: AnimationProtocol {
    public let animationSpec: DecayAnimationSpec
    public let typeConverter: TwoWayConverter<T>
    public let initialValue: T
    let initialVector: [Float], initialVelocityVector: [Float]
    public let targetValue: T
    public let durationNanos: Int64
    public var isInfinite: Bool { false }

    public init(animationSpec: DecayAnimationSpec, typeConverter: TwoWayConverter<T>, initialValue: T, initialVelocity: T) {
        self.animationSpec = animationSpec; self.typeConverter = typeConverter; self.initialValue = initialValue
        let x = typeConverter.toVector(initialValue)
        let v0 = typeConverter.toVector(initialVelocity)
        let v = x.indices.map { $0 < v0.count ? v0[$0] : 0 }
        initialVector = x
        initialVelocityVector = v
        let s = animationSpec.floatDecaySpec
        targetValue = typeConverter.fromVector(x.indices.map { s.getTargetValue(initialValue: x[$0], initialVelocity: v[$0]) })
        durationNanos = x.indices.map { s.getDurationNanos(initialValue: x[$0], initialVelocity: v[$0]) }.max() ?? 0
    }

    public func getValueFromNanos(_ p: Int64) -> T {
        if isFinishedFromNanos(p) { return targetValue }
        let s = animationSpec.floatDecaySpec
        return typeConverter.fromVector(initialVector.indices.map { s.getValueFromNanos(p, initialValue: initialVector[$0], initialVelocity: initialVelocityVector[$0]) })
    }
    public func getVelocityVectorFromNanos(_ p: Int64) -> [Float] {
        var p = p
        if isFinishedFromNanos(p) {
            #if os(Android) || os(Linux)
            p = durationNanos          // Compose: the speed it ends with, about the threshold
            #else
            return initialVector.map { _ in 0 }
            #endif
        }
        let s = animationSpec.floatDecaySpec
        return initialVector.indices.map { s.getVelocityFromNanos(p, initialValue: initialVector[$0], initialVelocity: initialVelocityVector[$0]) }
    }
}

// MARK: - AnimationState and the suspend functions

/// Compose's AnimationState: a value + velocity that `animateTo` / `animateDecay` advance (observable value).
public final class AnimationState<T> {
    public let typeConverter: TwoWayConverter<T>
    let valueState: MutableState<T>
    public var value: T { get { valueState.value } set { valueState.value = newValue } }
    public var velocityVector: [Float]
    public var velocity: T { typeConverter.fromVector(velocityVector) }
    /// Frame time of the last frame that changed this state (Int64.min before the first).
    public internal(set) var lastFrameTimeNanos: Int64
    public internal(set) var finishedTimeNanos: Int64
    public internal(set) var isRunning: Bool
    var token = 0

    public init(typeConverter: TwoWayConverter<T>, initialValue: T, initialVelocityVector: [Float]? = nil,
                lastFrameTimeNanos: Int64 = .min, finishedTimeNanos: Int64 = .min, isRunning: Bool = false) {
        self.typeConverter = typeConverter
        valueState = MutableState(initialValue, policy: { _, _ in false })
        velocityVector = initialVelocityVector ?? typeConverter.toVector(initialValue).map { _ in 0 }
        self.lastFrameTimeNanos = lastFrameTimeNanos; self.finishedTimeNanos = finishedTimeNanos; self.isRunning = isRunning
    }
    public convenience init(typeConverter: TwoWayConverter<T>, initialValue: T, initialVelocity: T,
                            lastFrameTimeNanos: Int64 = .min, finishedTimeNanos: Int64 = .min, isRunning: Bool = false) {
        self.init(typeConverter: typeConverter, initialValue: initialValue, initialVelocityVector: typeConverter.toVector(initialVelocity),
                  lastFrameTimeNanos: lastFrameTimeNanos, finishedTimeNanos: finishedTimeNanos, isRunning: isRunning)
    }
    public var isFinished: Bool { finishedTimeNanos != .min }
    public func copy(value: T? = nil, velocityVector: [Float]? = nil, lastFrameTimeNanos: Int64? = nil,
                     finishedTimeNanos: Int64? = nil, isRunning: Bool? = nil) -> AnimationState<T> {
        AnimationState(typeConverter: typeConverter, initialValue: value ?? valueState.untrackedValue,
                       initialVelocityVector: velocityVector ?? self.velocityVector,
                       lastFrameTimeNanos: lastFrameTimeNanos ?? self.lastFrameTimeNanos,
                       finishedTimeNanos: finishedTimeNanos ?? self.finishedTimeNanos, isRunning: isRunning ?? self.isRunning)
    }
}
public extension AnimationState where T == Float {
    convenience init(_ initialValue: Float, initialVelocity: Float = 0) {
        self.init(typeConverter: .float, initialValue: initialValue, initialVelocityVector: [initialVelocity])
    }
    public func copy(value: Float? = nil, velocity: Float, lastFrameTimeNanos: Int64? = nil, finishedTimeNanos: Int64? = nil,
              isRunning: Bool? = nil) -> AnimationState<Float> {
        copy(value: value, velocityVector: [velocity], lastFrameTimeNanos: lastFrameTimeNanos,
             finishedTimeNanos: finishedTimeNanos, isRunning: isRunning)
    }
}

public extension TwoWayConverter {
    /// A vector of zeros as long as `value`'s.
    func createZeroVectorFrom(_ value: T) -> [Float] { toVector(value).map { _ in 0 } }
}

/// Compose's AnimationScope: the per-frame view of a running animation, passed to the block.
public final class AnimationScope<T> {
    public let typeConverter: TwoWayConverter<T>
    public internal(set) var value: T
    public internal(set) var velocityVector: [Float]
    public let targetValue: T
    public let startTimeNanos: Int64
    public internal(set) var lastFrameTimeNanos: Int64
    public internal(set) var isRunning = true
    public var playTimeNanos: Int64 { lastFrameTimeNanos - startTimeNanos }
    public var velocity: T { typeConverter.fromVector(velocityVector) }
    var cancelled = false
    /// Tells the AnimationState that runs with it.
    var onCancel: (() -> Void)?
    init(_ c: TwoWayConverter<T>, value: T, velocity: [Float], target: T, start: Int64) {
        typeConverter = c; self.value = value; velocityVector = velocity; targetValue = target
        startTimeNanos = start; lastFrameTimeNanos = start
    }
    /// Stops the animation at its current value (Compose's `cancelAnimation()`).
    public func cancelAnimation() { isRunning = false; cancelled = true; onCancel?() }
    public func toAnimationState() -> AnimationState<T> {
        AnimationState(typeConverter: typeConverter, initialValue: value, initialVelocityVector: velocityVector,
                       lastFrameTimeNanos: lastFrameTimeNanos, isRunning: isRunning)
    }
}

/// Play time scaled by MotionDurationScale (0 = jump to the end).
@inline(__always) func scaledPlayTime(_ elapsed: Int64, total: Int64, _ motion: MotionDurationScale.Source? = nil) -> Int64 {
    let s = motion?.scale ?? MotionDurationScale.current
    if s <= 0 { return total }
    return s == 1 ? elapsed : Int64(Double(elapsed) / Double(s))
}

@MainActor
func runAnimation<A: AnimationProtocol>(_ animation: A, state: AnimationState<A.Value>?, startVelocity: [Float],
                                        sequential: Bool = false, block: (AnimationScope<A.Value>) -> Void) async {
    let my: Int
    if let state { state.token += 1; my = state.token; state.isRunning = true } else { my = 0 }
    var scope: AnimationScope<A.Value>?
    // Compose's `sequentialAnimation`: the run starts at the frame the one before ended on, which it takes at once.
    var pending: Int64?
    #if os(Android) || os(Linux)
    if sequential, let last = state?.lastFrameTimeNanos, last != .min { pending = last }
    #endif
    while !Task.isCancelled {
        let now: Int64
        if let p = pending { now = p; pending = nil } else { now = await withFrameNanos() }
        if let state, state.token != my { return }
        if Task.isCancelled { break }          // Compose throws here: no frame for a cancelled run
        if scope == nil {
            scope = AnimationScope(animation.typeConverter, value: animation.getValueFromNanos(0), velocity: startVelocity,
                                   target: animation.targetValue, start: now)
            scope?.onCancel = { state?.isRunning = false }
        }
        let s = scope!
        s.lastFrameTimeNanos = now
        let total = animation.isInfinite ? Int64.max : animation.durationNanos
        let play = min(scaledPlayTime(now - s.startTimeNanos, total: total), total)
        s.value = animation.getValueFromNanos(play)
        s.velocityVector = animation.getVelocityVectorFromNanos(play)
        let finished = animation.isFinishedFromNanos(play)
        if finished { s.isRunning = false }
        if let state {
            state.value = s.value; state.velocityVector = s.velocityVector; state.lastFrameTimeNanos = now
            if finished { state.finishedTimeNanos = now; state.isRunning = false }
        }
        block(s)
        if s.cancelled { state?.isRunning = false; return }
        if finished { return }
    }
    state?.isRunning = false
}

public extension AnimationState {
    /// Compose's `AnimationState.animateTo`: animates from the current value and velocity
    /// (`sequentialAnimation` keeps the frame timeline; here the next frame starts the run either way).
    @MainActor
    func animateTo(_ targetValue: T, animationSpec: AnimationSpec = .spring(), sequentialAnimation: Bool = false,
                   block: (AnimationScope<T>) -> Void = { _ in }) async {
        let anim = TargetBasedAnimation(animationSpec: animationSpec, typeConverter: typeConverter,
                                        initialValue: valueState.untrackedValue, targetValue: targetValue, initialVelocityVector: velocityVector)
        await runAnimation(anim, state: self, startVelocity: velocityVector, sequential: sequentialAnimation, block: block)
    }
    /// Compose's `AnimationState.animateDecay`.
    @MainActor
    func animateDecay(_ animationSpec: DecayAnimationSpec, sequentialAnimation: Bool = false,
                      block: (AnimationScope<T>) -> Void = { _ in }) async {
        let anim = DecayAnimation(animationSpec: animationSpec, typeConverter: typeConverter,
                                  initialValue: valueState.untrackedValue, initialVelocity: velocity)
        await runAnimation(anim, state: self, startVelocity: velocityVector, sequential: sequentialAnimation, block: block)
    }
}

/// Compose's `animate(initialValue, targetValue, initialVelocity, animationSpec) { value, velocity -> }`.
@MainActor
public func animate(initialValue: Float, targetValue: Float, initialVelocity: Float = 0, animationSpec: AnimationSpec = .spring(),
                    block: (Float, Float) -> Void) async {
    await animate(typeConverter: .float, initialValue: initialValue, targetValue: targetValue, initialVelocity: initialVelocity,
                  animationSpec: animationSpec, block: block)
}
@MainActor
public func animate<T>(typeConverter: TwoWayConverter<T>, initialValue: T, targetValue: T, initialVelocity: T? = nil,
                       animationSpec: AnimationSpec = .spring(), block: (T, T) -> Void) async {
    let anim = TargetBasedAnimation(animationSpec: animationSpec, typeConverter: typeConverter, initialValue: initialValue,
                                    targetValue: targetValue, initialVelocity: initialVelocity)
    await runAnimation(anim, state: nil, startVelocity: anim.initialVelocityVector) { block($0.value, $0.velocity) }
}
/// Compose's `animateDecay(initialValue, initialVelocity, animationSpec) { value, velocity -> }`.
@MainActor
public func animateDecay(initialValue: Float, initialVelocity: Float, animationSpec: FloatDecayAnimationSpec,
                         block: (Float, Float) -> Void) async {
    let anim = DecayAnimation(animationSpec: DecayAnimationSpec(animationSpec), typeConverter: .float,
                              initialValue: initialValue, initialVelocity: initialVelocity)
    await runAnimation(anim, state: nil, startVelocity: [initialVelocity]) { block($0.value, $0.velocity) }
}
