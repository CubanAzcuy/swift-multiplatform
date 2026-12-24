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

/// How long a prefetch may run (Compose's PrefetchRequestScope).
public protocol PrefetchRequestScope: AnyObject {
    /// Until the next frame begins; without end while nothing moves.
    func availableTimeNanos() -> Int64
}

/// Runs prefetches in what is left of a frame, and goes on in the next one when the time is up.
final class AndroidPrefetchScheduler: PrefetchScheduler {
    static let shared = AndroidPrefetchScheduler()
    private var prefetchRequests: [(PrefetchRequestScope) -> Bool] = []
    private var prefetchScheduled = false, waitsForFrame = false
    private let scope = Scope()
    /// When the last frame began, and the shortest time between two frames.
    private var frameStartTimeNanos: Int64 = 0, frameIntervalNs: Int64 = 16_666_667

    final class Scope: PrefetchRequestScope {
        var isFrameIdle = false, nextFrameTimeNs: Int64 = 0
        func availableTimeNanos() -> Int64 { isFrameIdle ? .max : max(0, nextFrameTimeNs - nanoTime()) }
    }

    func schedulePrefetch(_ work: @escaping () -> Void) { schedulePrefetch(request: { _ in work(); return false }) }

    /// `request` returns whether it has more to do.
    func schedulePrefetch(request: @escaping (PrefetchRequestScope) -> Bool) {
        prefetchRequests.append(request)
        guard !prefetchScheduled else { return }
        prefetchScheduled = true
        post()
    }

    private func post() { DispatchQueue.main.async { MainActor.assumeIsolated { self.run() } } }

    private func run() {
        guard !prefetchRequests.isEmpty else { prefetchScheduled = false; return }
        scope.isFrameIdle = nanoTime() > frameStartTimeNanos + 2 * frameIntervalNs        // nothing drew for two frames
        scope.nextFrameTimeNs = frameStartTimeNanos + frameIntervalNs
        var scheduleForNextFrame = false
        while !prefetchRequests.isEmpty, !scheduleForNextFrame {
            guard scope.availableTimeNanos() > 0 else { scheduleForNextFrame = true; break }
            if prefetchRequests[0](scope) { scheduleForNextFrame = true } else { prefetchRequests.removeFirst() }
            scope.isFrameIdle = false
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

/// What the parts of a prefetch took for items of one kind: a part starts only when it is likely to fit (Compose's Averages).
final class PrefetchAverages {
    var resumeTimeNanos: Int64 = 0, pauseTimeNanos: Int64 = 0, applyTimeNanos: Int64 = 0, measureTimeNanos: Int64 = 0
    func save(_ time: Int64, _ part: ReferenceWritableKeyPath<PrefetchAverages, Int64>) {
        let current = self[keyPath: part]
        self[keyPath: part] = current == 0 ? time : current / 4 * 3 + time / 4
    }
}

func nanoTime() -> Int64 { Int64(CACurrentMediaTime() * 1e9) }
#endif
