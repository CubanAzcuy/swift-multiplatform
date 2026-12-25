/*
 * Copyright 2026 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; the host hands it each pan instead of a coroutine reading them from a channel.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation

/// A two finger swipe on a trackpad: one scroll container has it from the first move to PanEnd, along its own way.
@MainActor
final class TrackpadScrollingLogic {
    private var chain: ScrollChain?
    private var velocityTracker = DifferentialVelocityTracker()

    nonisolated init() {}

    func takesOver(at p: CGPoint, on root: LayoutNode) -> Bool {
        chain.map { NonTouchScrollingLogic.takesOver($0, at: p, on: root) } ?? false
    }

    /// `pan` in points, positive toward the end. True when a container scrolls with it.
    func onScrollingEvent(_ pan: CGPoint, at p: CGPoint, on root: LayoutNode, uptime: Int64, clock: FrameClock?) -> Bool {
        if chain == nil {
            let vertical = abs(pan.y) >= abs(pan.x), delta = NonTouchScrollingLogic.component(pan, vertical: vertical)
            guard delta != 0, let c = NonTouchScrollingLogic.chain(at: p, on: root, vertical: vertical, delta: delta, clock: clock) else { return false }
            c.begin()
            chain = c
            velocityTracker = DifferentialVelocityTracker()
        }
        guard let chain else { return false }
        let delta = NonTouchScrollingLogic.component(pan, vertical: chain.vertical)
        velocityTracker.addDelta(uptime, CGPoint(x: delta, y: 0))
        if delta != 0 { chain.dispatchDrag(delta) }
        return true
    }

    /// PanEnd flings; a new swipe or a finger ends it without.
    func onScrollStopped(fling: Bool) {
        chain?.release(velocity: fling ? velocityTracker.calculateVelocity().x : 0)
        chain = nil
    }
}
#endif
#endif
