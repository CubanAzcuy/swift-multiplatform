/*
 * Copyright 2022 The Android Open Source Project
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
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// The item of a lazy list around this place, to keep it composed while it is off screen: playing video, say. nil outside of one.
public let LocalPinnableContainer = compositionLocalOf { nil as PinnableContainer? }

public protocol PinnableContainer: AnyObject {
    /// Keeps the item until the handle is released, once for every `pin`.
    func pin() -> PinnedHandle
}
public protocol PinnedHandle: AnyObject {
    func release()
}
#endif
