/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Velocities are in points; the decay on Apple's systems is UIScrollView's.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A fling in two parts: it coasts as far as `snapLayoutInfoProvider` says, with the decay when that reaches it and else with the spring, and
/// then springs onto the place to stop.
public func snapFlingBehavior(snapLayoutInfoProvider: SnapLayoutInfoProvider, decayAnimationSpec: DecayAnimationSpec,
                              snapAnimationSpec: AnimationSpec) -> TargetedFlingBehavior {
    SnapFlingBehavior(snapLayoutInfoProvider: snapLayoutInfoProvider, decayAnimationSpec: decayAnimationSpec, snapAnimationSpec: snapAnimationSpec)
}

struct SnapFlingBehavior: TargetedFlingBehavior {
    let snapLayoutInfoProvider: SnapLayoutInfoProvider, decayAnimationSpec: DecayAnimationSpec, snapAnimationSpec: AnimationSpec

    @MainActor
    func performFling(_ scope: ScrollScope, initialVelocity: CGFloat, clock: FrameClock?,
                      onRemainingDistanceUpdated: @escaping (CGFloat) -> Void) async -> CGFloat {
        // Scrolling doesn't follow the animator duration scale (Compose's DefaultScrollMotionDurationScale).
        await MotionDurationScale.$override.withValue(1) {
            guard FrameClock.current == nil, let clock else { return await fling(scope, Float(initialVelocity), onRemainingDistanceUpdated) }
            return await FrameClock.$current.withValue(clock) { await fling(scope, Float(initialVelocity), onRemainingDistanceUpdated) }
        }
    }

    @MainActor
    private func fling(_ scope: ScrollScope, _ initialVelocity: Float, _ tell: @escaping (CGFloat) -> Void) async -> CGFloat {
        let decayOffset = decayAnimationSpec.calculateTargetValue(initialValue: 0, initialVelocity: initialVelocity)
        let approach = snapLayoutInfoProvider.calculateApproachOffset(velocity: CGFloat(initialVelocity), decayOffset: CGFloat(decayOffset))
        precondition(!approach.isNaN, "calculateApproachOffset returned NaN. Please use a valid value.")
        var remaining = initialVelocity == 0 ? 0 : abs(Float(approach)) * (initialVelocity > 0 ? 1 : -1)
        tell(CGFloat(remaining))
        let step: (Float) -> Void = { remaining -= $0; tell(CGFloat(remaining)) }

        var state = AnimationState(0, initialVelocity: initialVelocity)
        if remaining != 0 && initialVelocity != 0 {
            state = abs(decayOffset) >= abs(remaining)
                ? await animateDecay(scope, remaining, state, step)
                : await animateWithTarget(scope, remaining, state, step).state
        }
        let final = snapLayoutInfoProvider.calculateSnapOffset(velocity: CGFloat(state.velocity))
        precondition(!final.isNaN, "calculateSnapOffset returned NaN. Please use a valid value.")
        remaining = Float(final)
        let (left, end) = await animateWithTarget(scope, remaining, state.copy(value: 0, velocity: state.velocity), step)
        tell(0)
        return left == 0 ? 0 : CGFloat(end.velocity)
    }

    @MainActor
    private func animateDecay(_ scope: ScrollScope, _ target: Float, _ state: AnimationState<Float>, _ step: (Float) -> Void) async -> AnimationState<Float> {
        var previous: Float = 0
        await state.animateDecay(decayAnimationSpec, sequentialAnimation: state.velocity != 0) { a in
            @MainActor func consume(_ delta: Float) {
                let used = Float(scope.scrollBy(CGFloat(delta)))
                step(used)
                if abs(delta - used) > 0.5 { a.cancelAnimation() }
            }
            if abs(a.value) >= abs(target) {
                let final = a.value.coerced(to: target)
                consume(final - previous)
                a.cancelAnimation()
                previous = final
            } else {
                consume(a.value - previous)
                previous = a.value
            }
        }
        return state
    }

    /// Returns what was left to go and the state at the end.
    @MainActor
    private func animateWithTarget(_ scope: ScrollScope, _ target: Float, _ state: AnimationState<Float>,
                                   _ step: (Float) -> Void) async -> (left: Float, state: AnimationState<Float>) {
        var consumed: Float = 0
        let initialVelocity = state.velocity
        await state.animateTo(target, animationSpec: snapAnimationSpec, sequentialAnimation: initialVelocity != 0) { a in
            let real = a.value.coerced(to: target), delta = real - consumed
            let used = Float(scope.scrollBy(CGFloat(delta)))
            step(used)
            if abs(delta - used) > 0.5 || real != a.value { a.cancelAnimation() }
            consumed += used
        }
        return (target - consumed, state.copy(velocity: state.velocity.coerced(to: initialVelocity)))
    }
}

private extension Float {
    func coerced(to target: Float) -> Float { target == 0 ? 0 : target > 0 ? Swift.min(self, target) : Swift.max(self, target) }
}

/// The snap fling for a layout of your own.
public func rememberSnapFlingBehavior(_ snapLayoutInfoProvider: SnapLayoutInfoProvider) -> TargetedFlingBehavior {
    #if os(Android) || os(Linux)
    let decay = rememberSplineBasedDecay()
    #else
    let decay = exponentialDecay(frictionMultiplier: Float(DecayFlingBehavior.DecelerationRate.normal.friction) / 4.2, absVelocityThreshold: 10)
    #endif
    return snapFlingBehavior(snapLayoutInfoProvider: snapLayoutInfoProvider, decayAnimationSpec: decay,
                             snapAnimationSpec: .spring(stiffness: Spring.StiffnessMediumLow))
}

/// Points a second a release has to have to go on to the next item.
let MinFlingVelocityDp: CGFloat = 400

func calculateFinalOffset(_ item: FinalSnappingItem, lowerBound: CGFloat, upperBound: CGFloat) -> CGFloat {
    let distance: CGFloat
    switch item {
    case .closestItem: distance = abs(upperBound) <= abs(lowerBound) ? upperBound : lowerBound
    case .nextItem: distance = upperBound
    case .previousItem: distance = lowerBound
    }
    return distance.isFinite ? distance : 0
}
#endif
