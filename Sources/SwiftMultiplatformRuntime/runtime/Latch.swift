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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux) || os(WASI)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif

/// A gate tasks wait at while it is closed.
final class Latch: @unchecked Sendable {
    private let lock = NSLock()
    private var awaiters: [(id: Int, continuation: CheckedContinuation<Void, Error>)] = []
    private var lastAwaiter = 0
    private var open = true

    var isOpen: Bool { lock.lock(); defer { lock.unlock() }; return open }

    func closeLatch() { lock.lock(); open = false; lock.unlock() }

    func openLatch() {
        lock.lock()
        if open { lock.unlock(); return }
        let resume = awaiters
        awaiters.removeAll()
        open = true
        lock.unlock()
        for a in resume { a.continuation.resume() }
    }

    func await() async throws {
        if isOpen { return }
        lock.lock()
        lastAwaiter += 1
        let id = lastAwaiter
        lock.unlock()
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in
                lock.lock()
                if Task.isCancelled { lock.unlock(); c.resume(throwing: CancellationError()) }
                else if open { lock.unlock(); c.resume() }
                else { awaiters.append((id, c)); lock.unlock() }
            }
        } onCancel: {
            lock.lock()
            let i = awaiters.firstIndex { $0.id == id }
            let cancelled = i.map { awaiters.remove(at: $0).continuation }
            lock.unlock()
            cancelled?.resume(throwing: CancellationError())
        }
    }
}
