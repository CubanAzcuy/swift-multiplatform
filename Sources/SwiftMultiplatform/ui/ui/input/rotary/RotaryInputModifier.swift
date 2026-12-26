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
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Modifier {
    /// Called when a crown or knob turns and this element, or something in it, has the focus; from the focused element up. Return true when it was used.
    __consuming func onRotaryScrollEvent(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                             _ onRotaryScrollEvent: @escaping (RotaryScrollEvent) -> Bool) -> Modifier {
        then(RotaryInputElement(onRotaryScrollEvent: memoLambda(file, line, column, onRotaryScrollEvent), onPreRotaryScrollEvent: nil))
    }
    /// The same on the way down: the outermost element is asked first.
    __consuming func onPreRotaryScrollEvent(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                _ onPreRotaryScrollEvent: @escaping (RotaryScrollEvent) -> Bool) -> Modifier {
        then(RotaryInputElement(onRotaryScrollEvent: nil, onPreRotaryScrollEvent: memoLambda(file, line, column, onPreRotaryScrollEvent)))
    }
}

private struct RotaryInputElement: ModifierNodeElement {
    let onRotaryScrollEvent: Lambda<(RotaryScrollEvent) -> Bool>?, onPreRotaryScrollEvent: Lambda<(RotaryScrollEvent) -> Bool>?
    func create() -> RotaryInputNode { let n = RotaryInputNode(); update(n); return n }
    func update(_ node: RotaryInputNode) { node.onEvent = onRotaryScrollEvent; node.onPreEvent = onPreRotaryScrollEvent }
}

private final class RotaryInputNode: ModifierNode, RotaryInputModifierNode {
    var onEvent: Lambda<(RotaryScrollEvent) -> Bool>?, onPreEvent: Lambda<(RotaryScrollEvent) -> Bool>?
    func onRotaryScrollEvent(_ event: RotaryScrollEvent) -> Bool { onEvent?.fn(event) ?? false }
    func onPreRotaryScrollEvent(_ event: RotaryScrollEvent) -> Bool { onPreEvent?.fn(event) ?? false }
}
#endif
