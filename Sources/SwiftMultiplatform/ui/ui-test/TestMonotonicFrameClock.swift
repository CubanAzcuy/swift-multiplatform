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
// Modified for SwiftMultiplatform: translated to Swift. It drives a FrameClock in virtual time by itself (Swift has no test scheduler to take a scope from).
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif
import SwiftMultiplatformRuntime

/// A frame clock for suspending code outside a composition: a frame follows as soon as one is awaited, `frameDelayNanos` later in
/// virtual time.
///
///     let clock = TestMonotonicFrameClock()
///     await clock.run { await animatable.animateTo(1) }
public final class TestMonotonicFrameClock: @unchecked Sendable {
    public let frameDelayNanos: Int64
    public var frameDelayMillis: Int64 { frameDelayNanos / 1_000_000 }
    /// The clock `withFrameNanos` reads inside `run`.
    public let frameClock = FrameClock()
    private let onPerformTraversals: (Int64) -> Void
    /// The virtual time of the last frame.
    public private(set) var currentTimeNanos: Int64 = 0

    public init(frameDelayNanos: Int64 = 16_000_000, onPerformTraversals: @escaping (Int64) -> Void = { _ in }) {
        self.frameDelayNanos = frameDelayNanos
        self.onPerformTraversals = onPerformTraversals
        // `delay` under this clock is virtual, as under Compose's test scheduler.
        frameClock.isVirtual = true
        frameClock.virtualNanos = { [weak self] in self?.currentTimeNanos ?? 0 }
    }

    public var hasAwaiters: Bool { frameClock.hasAwaiters }

    /// Runs `block` with this clock, sending frames while it waits for them.
    @MainActor
    public func run<T>(_ block: @MainActor () async throws -> T) async rethrows -> T {
        let frames = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                if self.frameClock.hasAwaiters {
                    self.currentTimeNanos += self.frameDelayNanos
                    self.frameClock.sendFrame(self.currentTimeNanos)
                    self.onPerformTraversals(self.currentTimeNanos)
                    await Task.yield()
                } else {
                    try? await Task.sleep(nanoseconds: 1_000_000)
                }
            }
        }
        defer { frames.cancel() }
        return try await FrameClock.$current.withValue(frameClock) { try await block() }
    }
}
#endif
