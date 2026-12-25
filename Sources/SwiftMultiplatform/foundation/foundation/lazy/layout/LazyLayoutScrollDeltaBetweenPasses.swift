/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

private let DeltaThresholdForScrollAnimation: CGFloat = 1

/// What a lookahead pass scrolled back by (the content got shorter at its end) is scrolled to gradually by the approach passes: this is
/// what is still to go, added to the approach pass's scroll position.
final class LazyLayoutScrollDeltaBetweenPasses {
    private(set) var scrollDeltaBetweenPasses: CGFloat = 0
    var isActive: Bool { scrollDeltaBetweenPasses != 0 }
    private var velocity: [Float] = [0]
    private var job: Task<Void, Never>?

    /// `delta`: how far the lookahead pass scrolled back, in points. `invalidate` asks for an approach pass.
    @MainActor
    func updateScrollDeltaForApproach(_ delta: CGFloat, clock: FrameClock?, invalidate: @escaping () -> Void) {
        guard delta > DeltaThresholdForScrollAnimation, clock != nil else { return }
        let running = job != nil
        job?.cancel()
        if !running { velocity = [0] }
        scrollDeltaBetweenPasses = (running ? scrollDeltaBetweenPasses : 0) + delta
        let engine = SpecEngine(spec: .spring(stiffness: Spring.StiffnessMediumLow), start: [Float(scrollDeltaBetweenPasses)], end: [0],
                                startVelocity: velocity, threshold: 0.5)
        var current: [Float] = [Float(scrollDeltaBetweenPasses)]
        job = Task { @MainActor [weak self] in
            var start: Int64?, last: Int64 = 0
            while let clock {
                let now = await clock.awaitFrame()
                guard !Task.isCancelled, let self else { return }
                if start == nil { start = now; last = now }
                let dt = Float(min(now - last, 33_333_333)) / 1e9
                last = now
                var v = self.velocity
                let step = engine.value(elapsedNanos: now - start!, dt: dt, current: current, velocity: &v)
                self.velocity = v
                current = step.value
                self.scrollDeltaBetweenPasses = step.finished ? 0 : CGFloat(current[0])
                invalidate()
                if step.finished { break }
            }
            if !Task.isCancelled { self?.job = nil }
        }
    }

    func stop() {
        job?.cancel()
        job = nil
        scrollDeltaBetweenPasses = 0
        velocity = [0]
    }
}
#endif
