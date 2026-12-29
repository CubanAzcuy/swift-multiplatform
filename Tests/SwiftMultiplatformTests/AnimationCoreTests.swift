import XCTest
@testable import SwiftMultiplatform
#if os(Linux)
// XCTest brings Foundation's types of the same names.
import SwiftMultiplatformFoundation
private typealias CGFloat = SwiftMultiplatformFoundation.CGFloat
private typealias CGPoint = SwiftMultiplatformFoundation.CGPoint
private typealias CGSize = SwiftMultiplatformFoundation.CGSize
private typealias CGRect = SwiftMultiplatformFoundation.CGRect
private typealias CGVector = SwiftMultiplatformFoundation.CGVector
#endif

/// Property tests for the pure animation math behind Transition, AnimatedVisibility and friends.
final class AnimationCoreTests: XCTestCase {
    private var rng = SeededRNG(seed: 0xA11)

    /// The closed-form spring (all damping regimes) matches a fine numerical integration of x'' = −kx − cx'.
    func testSpringClosedFormMatchesIntegration() {
        for _ in 0..<300 {
            let damping = Float.random(in: 0.1...3, using: &rng)
            let stiffness = Float.random(in: 50...5000, using: &rng)
            let x0 = Double.random(in: -500...500, using: &rng), v0 = Double.random(in: -3000...3000, using: &rng)
            let s = SpringSolution(stiffness: stiffness, dampingRatio: damping)
            // RK4 at 0.1 ms.
            var x = x0, v = v0, t = 0.0
            let k = Double(stiffness), c = 2 * Double(damping) * Double(stiffness).squareRoot(), h = 0.0001
            func a(_ x: Double, _ v: Double) -> Double { -k * x - c * v }
            for check in stride(from: 0.05, through: 1.0, by: 0.05) {
                while t < check - h / 2 {
                    let k1x = v, k1v = a(x, v)
                    let k2x = v + h / 2 * k1v, k2v = a(x + h / 2 * k1x, v + h / 2 * k1v)
                    let k3x = v + h / 2 * k2v, k3v = a(x + h / 2 * k2x, v + h / 2 * k2v)
                    let k4x = v + h * k3v, k4v = a(x + h * k3x, v + h * k3v)
                    x += h / 6 * (k1x + 2 * k2x + 2 * k3x + k4x); v += h / 6 * (k1v + 2 * k2v + 2 * k3v + k4v); t += h
                }
                let cf = s.state(x0: x0, v0: v0, t: t)
                XCTAssertEqual(cf.x, x, accuracy: max(1e-3, abs(x) * 1e-4), "ζ\(damping) k\(stiffness) t\(t)")
                XCTAssertEqual(cf.v, v, accuracy: max(1e-2, abs(v) * 1e-4))
            }
        }
    }

    /// Spring duration: settled after it (within threshold), still moving a little before it.
    func testSpringDurationIsSettleTime() {
        for _ in 0..<100 {
            let spec = VectorizedSpringSpec(dampingRatio: Float.random(in: 0.2...2, using: &rng),
                                            stiffness: Float.random(in: 100...3000, using: &rng), visibilityThreshold: 0.5)
            let i: [Float] = [Float.random(in: -400...400, using: &rng)], t: [Float] = [0], v: [Float] = [0]
            let d = spec.getDurationNanos(initialValue: i, targetValue: t, initialVelocity: v)
            // Compose cuts the time to whole milliseconds, so it may still be a millisecond short of it.
            for extra in stride(from: Int64(1_000_000), through: 2_000_000_000, by: 50_000_000) {
                XCTAssertLessThanOrEqual(abs(spec.getValueFromNanos(d + extra, initialValue: i, targetValue: t, initialVelocity: v)[0]), 0.5 + 1e-3)
            }
            if abs(i[0]) > 1 {
                XCTAssertGreaterThan(abs(spec.getValueFromNanos(d - 300_000_000, initialValue: i, targetValue: t, initialVelocity: v)[0]), 0.2)
            }
        }
    }

    /// The step by step spring stays between its ends and comes to rest however stiff and damped it is.
    func testStiffOverdampedSpringsComeToRest() {
        for (damping, stiffness) in [(3, 10_000), (2.5, 10_000), (6.5, 1500), (1, 10_000), (1, 90_000), (20, 100_000)] as [(Float, Float)] {
            let engine = SpecEngine(spec: .spring(dampingRatio: damping, stiffness: stiffness), start: [0], end: [100], startVelocity: [0], threshold: 0.01)
            var current: [Float] = [0], velocity: [Float] = [0], finished = false, frame: Int64 = 0
            while !finished, frame < 1200 {
                frame += 1
                (current, finished) = engine.value(elapsedNanos: frame * 16_666_667, dt: 1 / 60, current: current, velocity: &velocity)
                XCTAssertTrue(current[0] >= -0.01 && current[0] <= 100.5, "\(damping), \(stiffness): \(current[0]) at frame \(frame)")
                if !(abs(current[0]) < 1000) { break }
            }
            XCTAssertTrue(finished, "\(damping), \(stiffness)")
            XCTAssertEqual(current[0], 100)
        }
    }

    /// TargetBasedAnimation: starts at the initial value, ends exactly at the target, and the velocity is the
    /// derivative of the value.
    func testTargetBasedAnimation() {
        for spec in [AnimationSpec.spring(dampingRatio: 0.5, stiffness: 400), .tween(durationMillis: 300), .tween(durationMillis: 200, delayMillis: 50, easing: LinearEasing),
                     .keyframes(durationMillis: 400, delayMillis: 0, frames: [.init(timeMillis: 100, vector: [80], easing: .linear)])] {
            let a = TargetBasedAnimation(animationSpec: spec, typeConverter: .float, initialValue: Float(0), targetValue: 100)
            XCTAssertEqual(a.getValueFromNanos(0), 0, accuracy: 1e-3)
            XCTAssertEqual(a.getValueFromNanos(a.durationNanos), 100)
            XCTAssertTrue(a.isFinishedFromNanos(a.durationNanos))
            XCTAssertFalse(a.isFinishedFromNanos(a.durationNanos - 1))
            for t in stride(from: Int64(70_000_000), to: a.durationNanos - 10_000_000, by: 40_000_000) {   // off keyframe corners
                let h: Int64 = 100_000
                let numeric = (a.getValueFromNanos(t + h) - a.getValueFromNanos(t - h)) / Float(2 * h) * 1e9
                let v = a.getVelocityFromNanos(t)
                XCTAssertEqual(v, numeric, accuracy: max(2, abs(numeric) * 0.05), "\(spec) t=\(t)")
            }
        }
    }

    /// Exponential decay: the shared spec matches Compose's formula, stops at its target, and its duration is
    /// when the velocity falls under the threshold.
    func testExponentialDecay() {
        for _ in 0..<200 {
            let x0 = Float.random(in: -1000...1000, using: &rng), v0 = Float.random(in: -5000...5000, using: &rng)
            let spec = FloatExponentialDecaySpec(frictionMultiplier: Float.random(in: 0.5...3, using: &rng))
            let f = -4.2 * Double(spec.frictionMultiplier)
            for t in [0.0, 0.1, 0.3, 1.0] {
                let expected = Double(x0) - Double(v0) / f + Double(v0) / f * exp(f * t)
                XCTAssertEqual(Double(spec.getValueFromNanos(Int64(t * 1e9), initialValue: x0, initialVelocity: v0)), expected, accuracy: 0.01)
            }
            let d = spec.getDurationNanos(initialValue: x0, initialVelocity: v0)
            XCTAssertEqual(abs(spec.getVelocityFromNanos(d, initialValue: x0, initialVelocity: v0)), spec.absVelocityThreshold, accuracy: 0.01)
            XCTAssertEqual(spec.getTargetValue(initialValue: x0, initialVelocity: v0),
                           spec.getValueFromNanos(d, initialValue: x0, initialVelocity: v0), accuracy: 0.01)
        }
    }

    /// Android's spline fling: monotonic, ends at its target with zero velocity, longer flings go further and
    /// last longer, and the velocity is the derivative of the position.
    func testSplineDecay() {
        let spec = SplineBasedFloatDecayAnimationSpec()
        var lastDistance: Float = 0, lastDuration: Int64 = 0
        for v0 in stride(from: Float(200), through: 8000, by: 400) {
            let d = spec.getDurationNanos(initialValue: 0, initialVelocity: v0)
            let target = spec.getTargetValue(initialValue: 0, initialVelocity: v0)
            XCTAssertGreaterThan(target, lastDistance); XCTAssertGreaterThan(d, lastDuration)
            lastDistance = target; lastDuration = d
            XCTAssertEqual(spec.getValueFromNanos(d, initialValue: 0, initialVelocity: v0), target, accuracy: 0.01)
            var prev: Float = -1
            for k in 0...50 {
                let x = spec.getValueFromNanos(d * Int64(k) / 50, initialValue: 0, initialVelocity: v0)
                XCTAssertGreaterThanOrEqual(x, prev - 1e-3); prev = x
            }
            // Mid-fling velocity matches the position's slope.
            let t = d / 3, h: Int64 = 1_000_000
            let numeric = (spec.getValueFromNanos(t + h, initialValue: 0, initialVelocity: v0) - spec.getValueFromNanos(t - h, initialValue: 0, initialVelocity: v0)) / Float(2 * h) * 1e9
            XCTAssertEqual(spec.getVelocityFromNanos(t, initialValue: 0, initialVelocity: v0), numeric, accuracy: max(5, abs(numeric) * 0.03))
            // Negative velocity mirrors.
            XCTAssertEqual(spec.getTargetValue(initialValue: 0, initialVelocity: -v0), -target, accuracy: 0.01)
        }
        // Android's known shape: a 1000 pt/s fling (density 1) travels ~ tens of points and lasts well under 2 s.
        let d1000 = spec.getTargetValue(initialValue: 0, initialVelocity: 1000)
        XCTAssertEqual(d1000, 194.31, accuracy: 0.05)        // Google's distance and duration: every Android and Linux fling
        XCTAssertEqual(Double(spec.getDurationNanos(initialValue: 0, initialVelocity: 1000)) / 1e6, 555.2, accuracy: 1)
    }

    /// Repeatable with StartOffset: delay holds the start, fast-forward starts mid-cycle; reverse ends correctly.
    func testRepeatableStartOffset() {
        let tween = AnimationSpec.tween(durationMillis: 100, easing: LinearEasing)
        let delayed = repeatable(iterations: 2, animation: tween, initialStartOffset: StartOffset(50))
        let a = TargetBasedAnimation(animationSpec: delayed, typeConverter: .float, initialValue: Float(0), targetValue: 10)
        XCTAssertEqual(a.durationNanos, 250_000_000)
        XCTAssertEqual(a.getValueFromNanos(30_000_000), 0, accuracy: 1e-4)          // still waiting
        XCTAssertEqual(a.getValueFromNanos(100_000_000), 5, accuracy: 1e-3)         // halfway through cycle 1
        let ff = repeatable(iterations: 2, animation: tween, initialStartOffset: StartOffset(50, offsetType: .fastForward))
        let b = TargetBasedAnimation(animationSpec: ff, typeConverter: .float, initialValue: Float(0), targetValue: 10)
        XCTAssertEqual(b.getValueFromNanos(0), 5, accuracy: 1e-3)
        let inf = infiniteRepeatable(tween, repeatMode: .reverse)
        let c = TargetBasedAnimation(animationSpec: inf, typeConverter: .float, initialValue: Float(0), targetValue: 10)
        XCTAssertTrue(c.isInfinite)
        XCTAssertEqual(c.getValueFromNanos(150_000_000), 5, accuracy: 1e-3)         // reversing
        XCTAssertFalse(c.isFinishedFromNanos(10_000_000_000))
    }
}

/// SplitMix64: reproducible randomness.
extension AnimationCoreTests {
    func testNothingToAnimate() {
        let spline = SplineBasedFloatDecayAnimationSpec()
        XCTAssertEqual(spline.getTargetValue(initialValue: 3, initialVelocity: 0), 3)
        XCTAssertEqual(spline.getValueFromNanos(1_000_000, initialValue: 3, initialVelocity: 0), 3)
        let a = TargetBasedAnimation(animationSpec: .tween(durationMillis: 0), typeConverter: .float, initialValue: Float(0), targetValue: 5)
        XCTAssertEqual(a.getValueFromNanos(0), 5)
        XCTAssertFalse(a.getVelocityFromNanos(0).isNaN)
    }
}

struct SeededRNG: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
