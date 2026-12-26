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
// Modified for SwiftMultiplatform: translated to Swift: the scope is FocusProperties itself.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

@available(*, deprecated, renamed: "FocusProperties")
public typealias FocusOrder = FocusProperties

public extension Modifier {
    @available(*, deprecated, message: "Use focusProperties() instead")
    __consuming func focusOrder(_ focusOrderReceiver: @escaping (FocusProperties) -> Void) -> Modifier { focusProperties(focusOrderReceiver) }
    @available(*, deprecated, message: "Use focusRequester() instead")
    __consuming func focusOrder(_ focusRequester: FocusRequester) -> Modifier { self.focusRequester(focusRequester) }
    @available(*, deprecated, message: "Use focusProperties() and focusRequester() instead")
    __consuming func focusOrder(_ focusRequester: FocusRequester, _ focusOrderReceiver: @escaping (FocusProperties) -> Void) -> Modifier {
        self.focusRequester(focusRequester).focusProperties(focusOrderReceiver)
    }
}
#endif
