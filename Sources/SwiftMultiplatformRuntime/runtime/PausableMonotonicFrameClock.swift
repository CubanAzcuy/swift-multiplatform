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
// Modified for SwiftMultiplatform: translated to Swift.

/// A clock that can hold its frames back: while paused, `awaitFrame` waits and only then asks the clock under it.
public final class PausableMonotonicFrameClock: MonotonicFrameClock, @unchecked Sendable {
    private let frameClock: any MonotonicFrameClock
    private let latch = Latch()

    public init(_ frameClock: any MonotonicFrameClock) { self.frameClock = frameClock }

    public var isPaused: Bool { !latch.isOpen }
    /// Frames already asked for still come.
    public func pause() { latch.closeLatch() }
    public func resume() { latch.openLatch() }

    @MainActor
    public func awaitFrame<R>(_ onFrame: @escaping @MainActor (Int64) -> R) async throws -> R {
        try await latch.await()
        return try await frameClock.awaitFrame(onFrame)
    }
}
