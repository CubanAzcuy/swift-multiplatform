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
// Modified for SwiftMultiplatform: translated to Swift; a clock's `withFrameNanos { }` is `awaitFrame { }` here, as
// FrameClock's `withFrameNanos` is the callback form that does not wait.
#if os(Android) || os(Linux) || os(WASI)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif

/// What gives the times of frames (Compose's MonotonicFrameClock). `FrameClock` (Compose's BroadcastFrameClock) is the one
/// compositions have.
public protocol MonotonicFrameClock: AnyObject, Sendable {
    /// Runs `onFrame` in the next frame, with its time, and returns what it returns. What it writes is composed and drawn in that
    /// frame. Throws when the task is cancelled or the clock was.
    @MainActor
    func awaitFrame<R>(_ onFrame: @escaping @MainActor (Int64) -> R) async throws -> R
}

public extension MonotonicFrameClock {
    @MainActor
    func withFrameMillis<R>(_ onFrame: @escaping @MainActor (Int64) -> R) async throws -> R {
        try await awaitFrame { onFrame($0 / 1_000_000) }
    }
}

/// Runs `onFrame` in the next frame of the composition that launched the task (Compose's `withFrameNanos { }`); without a clock,
/// about 60 times a second.
@MainActor
public func withFrameNanos<R>(_ onFrame: @escaping @MainActor (Int64) -> R) async throws -> R {
    if let clock = FrameClock.current { return try await clock.awaitFrame(onFrame) }
    try await Task.sleep(nanoseconds: 16_666_667)
    return onFrame(Int64(ProcessInfo.processInfo.systemUptime * 1e9))
}

@MainActor
public func withFrameMillis<R>(_ onFrame: @escaping @MainActor (Int64) -> R) async throws -> R {
    try await withFrameNanos { onFrame($0 / 1_000_000) }
}
