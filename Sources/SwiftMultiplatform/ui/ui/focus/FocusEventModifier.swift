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
// Modified for SwiftMultiplatform: translated to Swift, without the deprecated FocusEventModifier.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Modifier {
    /// Called on every focus event, also without a change.
    __consuming func onFocusEvent(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                      _ onFocusEvent: @escaping (FocusState) -> Void) -> Modifier {
        then(FocusEventElement(onFocusEvent: memoLambda(file, line, column, onFocusEvent)))
    }
}

private struct FocusEventElement: ModifierNodeElement {
    let onFocusEvent: Lambda<(FocusState) -> Void>
    func create() -> FocusEventNode { FocusEventNode(onFocusEvent) }
    func update(_ node: FocusEventNode) { node.onFocusEvent = onFocusEvent }
}

private final class FocusEventNode: ModifierNode, FocusEventModifierNode {
    var onFocusEvent: Lambda<(FocusState) -> Void>
    init(_ f: Lambda<(FocusState) -> Void>) { onFocusEvent = f }
    func onFocusEvent(_ focusState: FocusState) { onFocusEvent.fn(focusState) }
}
#endif
