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

/// Takes back something that was asked for.
public protocol CancellationHandle: AnyObject {
    func cancel()
}

/// Cancels once.
final class OneShotCancellationHandle: CancellationHandle {
    private var action: (() -> Void)?
    private let lock = NSLock()
    init(_ action: (() -> Void)? = nil) { self.action = action }
    func cancel() {
        lock.lock()
        let run = action
        action = nil
        lock.unlock()
        run?()
    }
}
