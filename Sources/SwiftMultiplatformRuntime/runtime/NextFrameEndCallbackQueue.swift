/*
 * Copyright 2025 The Android Open Source Project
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
#if os(Android) || os(Linux) || os(WASI)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif

/// What runs when the next frame is over (`scheduleFrameEndCallback`).
final class NextFrameEndCallbackQueue: @unchecked Sendable {
    private let lock = NSLock()
    private var awaiters: [(id: Int, action: () -> Void)] = []
    private var lastAwaiter = 0
    private var isFrameOngoing = false
    private var cancelled = false
    /// The first callback waits and no frame is running: one has to be asked for.
    var onNewAwaiters: (() -> Void)?

    var hasAwaiters: Bool { lock.lock(); defer { lock.unlock() }; return !awaiters.isEmpty }

    func scheduleFrameEndCallback(_ action: @escaping () -> Void) -> CancellationHandle {
        lock.lock()
        if cancelled { lock.unlock(); return OneShotCancellationHandle() }
        lastAwaiter += 1
        let id = lastAwaiter, first = awaiters.isEmpty && !isFrameOngoing
        awaiters.append((id, action))
        lock.unlock()
        if first { onNewAwaiters?() }
        return OneShotCancellationHandle { [weak self] in
            guard let self else { return }
            lock.lock()
            awaiters.removeAll { $0.id == id }
            lock.unlock()
        }
    }

    func markFrameStarted() { lock.lock(); isFrameOngoing = true; lock.unlock() }

    func markFrameComplete() {
        lock.lock()
        isFrameOngoing = false
        if awaiters.isEmpty { lock.unlock(); return }
        let ready = awaiters
        awaiters.removeAll()
        lock.unlock()
        for a in ready { a.action() }
    }

    func cancel() {
        lock.lock()
        cancelled = true
        awaiters.removeAll()
        lock.unlock()
    }
}
