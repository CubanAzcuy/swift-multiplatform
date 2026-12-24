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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Hears a crown or knob while something inside has the focus.
public protocol RotaryInputModifierNode: ModifierNode {
    func onRotaryScrollEvent(_ event: RotaryScrollEvent) -> Bool
    func onPreRotaryScrollEvent(_ event: RotaryScrollEvent) -> Bool
}

extension FocusOwner {
    func dispatchRotary(_ e: RotaryScrollEvent) -> Bool {
        focusedPath(RotaryInputModifierNode.self, pre: { $0.onPreRotaryScrollEvent(e) }, post: { $0.onRotaryScrollEvent(e) })
    }
}
#endif
