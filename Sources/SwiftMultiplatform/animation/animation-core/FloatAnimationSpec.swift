/*
 * Copyright 2019 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift; AnimationSpec is an enum here; `AnimationSpec.of` wraps one.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif

/// An animation of one Float as a function of play time.
public protocol FloatAnimationSpec {
    func getValueFromNanos(_ playTimeNanos: Int64, initialValue: Float, targetValue: Float, initialVelocity: Float) -> Float
    func getVelocityFromNanos(_ playTimeNanos: Int64, initialValue: Float, targetValue: Float, initialVelocity: Float) -> Float
    func getEndVelocity(initialValue: Float, targetValue: Float, initialVelocity: Float) -> Float
    func getDurationNanos(initialValue: Float, targetValue: Float, initialVelocity: Float) -> Int64
}

public extension FloatAnimationSpec {
    func getEndVelocity(initialValue: Float, targetValue: Float, initialVelocity: Float) -> Float {
        getVelocityFromNanos(getDurationNanos(initialValue: initialValue, targetValue: targetValue, initialVelocity: initialVelocity),
                             initialValue: initialValue, targetValue: targetValue, initialVelocity: initialVelocity)
    }
}

public struct FloatSpringSpec: FloatAnimationSpec {
    public let dampingRatio: Float, stiffness: Float
    private let spring: VectorizedSpringSpec
    public init(dampingRatio: Float = Spring.DampingRatioNoBouncy, stiffness: Float = Spring.StiffnessMedium, visibilityThreshold: Float = 0.01) {
        self.dampingRatio = dampingRatio; self.stiffness = stiffness
        spring = VectorizedSpringSpec(dampingRatio: dampingRatio, stiffness: stiffness, visibilityThreshold: visibilityThreshold)
    }
    public func getValueFromNanos(_ p: Int64, initialValue i: Float, targetValue t: Float, initialVelocity v: Float) -> Float {
        spring.state(p / 1_000_000 * 1_000_000, i, t, v).value
    }
    public func getVelocityFromNanos(_ p: Int64, initialValue i: Float, targetValue t: Float, initialVelocity v: Float) -> Float {
        spring.state(p / 1_000_000 * 1_000_000, i, t, v).velocity
    }
    public func getEndVelocity(initialValue: Float, targetValue: Float, initialVelocity: Float) -> Float { 0 }
    public func getDurationNanos(initialValue i: Float, targetValue t: Float, initialVelocity v: Float) -> Int64 {
        spring.estimatedDurationNanos([i], [t], [v])
    }
}

public struct FloatTweenSpec: FloatAnimationSpec {
    public let duration: Int, delay: Int
    private let easing: Easing
    public init(duration: Int = 300, delay: Int = 0, easing: Easing = FastOutSlowInEasing) {
        self.duration = duration; self.delay = delay; self.easing = easing
    }
    private var durationNanos: Int64 { Int64(duration) * 1_000_000 }
    private var delayNanos: Int64 { Int64(delay) * 1_000_000 }
    private func clampPlayTimeNanos(_ p: Int64) -> Int64 { min(max(p - delayNanos, 0), durationNanos) }

    public func getValueFromNanos(_ p: Int64, initialValue: Float, targetValue: Float, initialVelocity: Float) -> Float {
        value(clampPlayTimeNanos(p), initialValue, targetValue)
    }
    private func value(_ clamped: Int64, _ initialValue: Float, _ targetValue: Float) -> Float {
        let fraction = easing.transform(duration == 0 ? 1 : Float(clamped) / Float(durationNanos))
        return initialValue * (1 - fraction) + targetValue * fraction
    }
    public func getDurationNanos(initialValue: Float, targetValue: Float, initialVelocity: Float) -> Int64 { delayNanos + durationNanos }
    public func getVelocityFromNanos(_ p: Int64, initialValue: Float, targetValue: Float, initialVelocity: Float) -> Float {
        let clamped = clampPlayTimeNanos(p)
        if clamped == 0 { return initialVelocity }
        #if os(Android) || os(Linux)
        // Compose asks its public function, which takes the delay off the clamped time a second time.
        return (getValueFromNanos(clamped, initialValue: initialValue, targetValue: targetValue, initialVelocity: initialVelocity)
            - getValueFromNanos(clamped - 1_000_000, initialValue: initialValue, targetValue: targetValue, initialVelocity: initialVelocity)) * 1000
        #else
        // The slope of the curve at the play time (Compose's is the slope `delay` earlier): what Apple's animations hand on.
        return (value(clamped, initialValue, targetValue) - value(clamped - 1_000_000, initialValue, targetValue)) * 1000
        #endif
    }
}
