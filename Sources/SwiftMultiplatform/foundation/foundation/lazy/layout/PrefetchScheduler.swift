/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Requests are objects, and the scheduler of Apple's platforms runs one after another on the main queue, after the frame.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif

/// How long a prefetch may run (Compose's PrefetchRequestScope).
public protocol PrefetchRequestScope: AnyObject {
    /// Until the next frame begins; without end where nothing is timed.
    func availableTimeNanos() -> Int64
}

/// Work to do between frames.
public protocol PrefetchRequest: AnyObject {
    /// Returns whether it has more to do: then it is called again, in the next frame.
    func execute(_ scope: PrefetchRequestScope) -> Bool
}

/// Compose's PrefetchScheduler: runs prefetch work between frames.
public protocol PrefetchScheduler: AnyObject {
    func schedulePrefetch(_ prefetchRequest: PrefetchRequest)
}

/// One that lets the list being scrolled go before the ones that only fill up what they keep.
protocol PriorityPrefetchScheduler: PrefetchScheduler {
    func scheduleLowPriorityPrefetch(_ prefetchRequest: PrefetchRequest)
    func scheduleHighPriorityPrefetch(_ prefetchRequest: PrefetchRequest)
}

extension PriorityPrefetchScheduler {
    public func schedulePrefetch(_ prefetchRequest: PrefetchRequest) { scheduleHighPriorityPrefetch(prefetchRequest) }
}

/// The requests that wait: urgent ones first, each kind in the order it came.
struct PrefetchQueue {
    private var high: [PrefetchRequest] = [], low: [PrefetchRequest] = []
    var isEmpty: Bool { high.isEmpty && low.isEmpty }
    mutating func add(_ r: PrefetchRequest, high isHigh: Bool) { if isHigh { high.append(r) } else { low.append(r) } }
    /// Runs the first one; returns whether it has more to do, and keeps it then.
    mutating func runFirst(_ scope: PrefetchRequestScope) -> Bool {
        guard let first = high.first ?? low.first else { return false }
        if first.execute(scope) { return true }
        if high.first === first { high.removeFirst() } else if low.first === first { low.removeFirst() }
        return false
    }
}

/// Default scheduler: after the current frame, on the main queue (composition is main-thread only), each step in a turn of its own.
public final class MainQueuePrefetchScheduler: PriorityPrefetchScheduler {
    public static let shared = MainQueuePrefetchScheduler()
    #if os(Android) || os(Linux)
    static let standard: PrefetchScheduler = AndroidPrefetchScheduler.shared
    #else
    static let standard: PrefetchScheduler = shared
    #endif
    private final class Scope: PrefetchRequestScope { func availableTimeNanos() -> Int64 { .max } }
    private let scope = Scope()
    private var requests = PrefetchQueue(), scheduled = false
    public init() {}
    func scheduleLowPriorityPrefetch(_ r: PrefetchRequest) { requests.add(r, high: false); post() }
    func scheduleHighPriorityPrefetch(_ r: PrefetchRequest) { requests.add(r, high: true); post() }
    private func post() {
        guard !scheduled, !requests.isEmpty else { return }
        scheduled = true
        DispatchQueue.main.async { [self] in
            scheduled = false
            var queue = requests
            requests = PrefetchQueue()                  // what it asks for meanwhile comes after what waits
            _ = queue.runFirst(scope)
            queue.append(requests)
            requests = queue
            post()
        }
    }
}

extension PrefetchQueue {
    mutating func append(_ other: PrefetchQueue) { high += other.high; low += other.low }
}
#endif
