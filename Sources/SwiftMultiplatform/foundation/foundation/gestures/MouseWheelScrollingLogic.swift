/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: MouseWheelScrollingLogic.kt's smoothing, in Swift. ComposeView.frame steps it where the original
// animates in a coroutine.
#if os(Android) || os(Linux) || targetEnvironment(macCatalyst)
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#else
import SwiftMultiplatformFoundation
#endif

/// The wheel's way to a new place: 6 dp at once, the rest at 1 dp per millisecond but in 100 ms at most, and straight
/// there for a touchpad or a free wheel. Distances are dp, positive toward the end.
@MainActor
final class DesktopWheelScroll {
    private static let animationThreshold: CGFloat = 6, animationSpeed: CGFloat = 1
    private static let maxAnimationDuration = 100.0, scrollProgressTimeout = 50.0
    let chain: ScrollChain
    let vertical: Bool
    private var left: CGFloat = 0, speed: CGFloat = 0, last = 0.0, idleSince = 0.0
    private let velocityTracker = DifferentialVelocityTracker()
    private var target: CGFloat = 0

    init(_ chain: ScrollChain, vertical: Bool) { self.chain = chain; self.vertical = vertical; chain.isMouseWheel = true; chain.begin() }

    func add(_ delta: CGFloat, precise: Bool, now: Double) {
        left += delta
        target = left
        idleSince = 0
        velocityTracker.addDelta(Int64(now), CGPoint(x: delta, y: 0))
        if precise { dispatch(left); speed = 0 }
        else {
            if speed == 0 { dispatch(min(abs(left), Self.animationThreshold) * (left < 0 ? -1 : 1)); last = now }
            let duration = min(Double(abs(left) / Self.animationSpeed).rounded(), Self.maxAnimationDuration)
            speed = duration > 0 ? abs(left) / duration : 0
        }
    }
    private func dispatch(_ d: CGFloat) {
        guard d != 0 else { return }
        chain.dispatchDrag(d)
        left -= d
    }
    /// One frame at `now` milliseconds; false when the scroll is over.
    func step(_ now: Double) -> Bool {
        if abs(left) > 0.5 {
            dispatch(min(abs(left), speed * CGFloat(max(0, now - last))) * (left < 0 ? -1 : 1))
            last = now
            return true
        }
        left = 0; speed = 0
        if idleSince == 0 { idleSince = now }
        if now - idleSince < Self.scrollProgressTimeout { return true }
        chain.release(velocity: flingVelocity)
        return false
    }
    /// Only a fling that settles somewhere (a pager, a snapping list) takes the wheel's speed (Compose's
    /// shouldBeTriggeredByMouseWheel); any other stops where the wheel left it.
    private var flingVelocity: CGFloat {
        guard chain.flingBehavior is PagerSnapFlingBehavior || chain.flingBehavior is SnapFlingBehavior else { return 0 }
        let tracked = velocityTracker.calculateVelocity().x
        if tracked != 0 { return tracked }
        return min(abs(target) / CGFloat(Self.maxAnimationDuration), Self.animationSpeed) * 1000 * (target < 0 ? -1 : 1)
    }
    func stop() { left = 0; chain.release(velocity: 0) }
}

#endif
