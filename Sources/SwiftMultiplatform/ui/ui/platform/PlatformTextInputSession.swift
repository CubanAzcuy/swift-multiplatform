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
// Modified for SwiftMultiplatform: translated to Swift, for every platform: a view has one input session, and a new request ends the one before.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// The end of the chain: what really starts and stops the keyboard of one view.
final class TextInputSessionOwner: PlatformTextInputSessionScope {
    unowned let view: ComposeView
    private var current: (id: Int, stop: () -> Void, continuation: AsyncStream<Void>.Continuation)?
    private var count = 0
    init(_ view: ComposeView) { self.view = view }

    var isReadyForConnection: Bool { current != nil }

    @MainActor func startInputMethod(_ request: any PlatformTextInputMethodRequest) async throws -> Never {
        end()
        try Task.checkCancellation()
        count += 1
        let id = count
        let (stream, continuation) = AsyncStream<Void>.makeStream()
        let stop = view.startInput(request)
        current = (id, stop, continuation)
        for await _ in stream {}
        if current?.id == id { current = nil; stop() }
        throw CancellationError()
    }

    /// Stops the running session now: a built-in field takes the keyboard without one.
    func end() {
        guard let c = current else { return }
        current = nil
        c.stop(); c.continuation.finish()
    }

    /// A session through `chain` for a built-in field; cancel the task to end it.
    func launch(_ chain: ChainedPlatformTextInputInterceptor, _ request: any PlatformTextInputMethodRequest) -> Task<Void, Never> {
        Task { @MainActor [self] in
            do { try await chain.textInputSession(view) { session in try await session.startInputMethod(request) } } catch {}
        }
    }
}
#endif
