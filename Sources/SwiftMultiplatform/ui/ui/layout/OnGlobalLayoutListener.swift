/*
 * Copyright 2024 The Android Open Source Project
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

public extension ModifierNode {
    /// Like `registerOnLayoutRectChanged`, but `callback` also hears of layouts that left this element where it was.
    func registerOnGlobalLayoutListener(throttleMillis: Int, debounceMillis: Int, _ callback: @escaping (RelativeLayoutBounds) -> Void) -> RegistrationHandle {
        let root = requireLayoutNode().rootOwner
        guard let root else { preconditionFailure("registerOnGlobalLayoutListener needs an attached node.") }
        let e = root.positionWatch.rects.register(self, throttleMillis: throttleMillis, debounceMillis: debounceMillis, callback)
        e.everyLayout = true
        root.onLayoutRequested()
        return e
    }
}
#endif
