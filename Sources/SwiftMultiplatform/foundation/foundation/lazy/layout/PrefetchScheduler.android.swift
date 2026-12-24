/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. The view's frames come from ComposeView.frame, and the main queue is the handler.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation

/// Runs prefetches in what is left of a frame, and goes on in the next one when the time is up.
final class AndroidPrefetchScheduler: PriorityPrefetchScheduler {
    static let shared = AndroidPrefetchScheduler()
    private var prefetchRequests = PrefetchQueue()
    private var prefetchScheduled = false, waitsForFrame = false
    private let scope = Scope()
    /// When the last frame began, and the shortest time between two frames.
    private var frameStartTimeNanos: Int64 = 0, frameIntervalNs: Int64 = 16_666_667
    private var lastDrawingTimeNanos: Int64 = 0

    final class Scope: PrefetchRequestScope {
        var nextFrameTimeNs: Int64 = 0
        func availableTimeNanos() -> Int64 { max(0, nextFrameTimeNs - nanoTime()) }
    }

    func scheduleLowPriorityPrefetch(_ r: PrefetchRequest) { prefetchRequests.add(r, high: false); startExecution() }
    func scheduleHighPriorityPrefetch(_ r: PrefetchRequest) { prefetchRequests.add(r, high: true); startExecution() }

    private func startExecution() {
        guard !prefetchScheduled else { return }
        prefetchScheduled = true
        post()
    }

    private func post() { DispatchQueue.main.async { MainActor.assumeIsolated { self.run() } } }

    private func run() {
        guard !prefetchRequests.isEmpty else { prefetchScheduled = false; return }
        var viewDrawTimeNanos = frameStartTimeNanos
        if nanoTime() - viewDrawTimeNanos > 2 * frameIntervalNs {           // nothing drew for two frames
            // A frame that is only late shows itself before this is looked at again.
            guard lastDrawingTimeNanos == viewDrawTimeNanos else { lastDrawingTimeNanos = viewDrawTimeNanos; return post() }
            viewDrawTimeNanos = nanoTime()
        }
        scope.nextFrameTimeNs = viewDrawTimeNanos + frameIntervalNs
        var scheduleForNextFrame = false
        while !prefetchRequests.isEmpty {
            // It may ask for more while it runs.
            var queue = prefetchRequests
            prefetchRequests = PrefetchQueue()
            let more = scope.availableTimeNanos() <= 0 || queue.runFirst(scope)
            queue.append(prefetchRequests)
            prefetchRequests = queue
            if more { scheduleForNextFrame = true; break }
        }
        if scheduleForNextFrame { waitsForFrame = true; ComposeView.current?.requestFrame() } else { prefetchScheduled = false }
    }

    /// A frame begins.
    func doFrame(_ nanos: Int64) {
        let between = nanos - frameStartTimeNanos
        if between > 4_000_000, between < frameIntervalNs { frameIntervalNs = between }
        frameStartTimeNanos = nanos
        if waitsForFrame { waitsForFrame = false; post() }
    }
}
#endif
