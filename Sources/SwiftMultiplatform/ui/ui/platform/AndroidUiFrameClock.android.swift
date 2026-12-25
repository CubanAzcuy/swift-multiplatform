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
// Modified for SwiftMultiplatform: translated to Swift: Choreographer is reached over JNI.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

#if os(Android)   // Android only
/// Compose's AndroidUiFrameClock: frames from one of Android's Choreographers. The clock of a composition is the
/// Recomposer's; this is for code that wants a Choreographer's frames by name.
public final class AndroidUiFrameClock: MonotonicFrameClock, @unchecked Sendable {
    public let choreographer: JavaObject
    public init(_ choreographer: JavaObject) { self.choreographer = choreographer }

    @MainActor public func awaitFrame<R>(_ onFrame: @escaping @MainActor (Int64) -> R) async throws -> R {
        let frame = FrameClock()
        let callback = JavaObject.listener("android.view.Choreographer$FrameCallback") { _, args in
            if case .long(let nanos)? = args.first { frame.sendFrame(nanos) }
            return .null
        }
        guard let callback else { throw CancellationError() }
        // The frame can't come before we wait for it: it is sent on this same thread.
        choreographer.call("postFrameCallback", .object(callback))
        do { return try await frame.awaitFrame(onFrame) }
        catch {
            choreographer.call("removeFrameCallback", .object(callback))
            throw error
        }
    }
}
#endif
#endif
