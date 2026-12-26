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
    /// Called when the focus state of the next focus target, or of one of those inside, changes.
    __consuming func onFocusChanged(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                        _ onFocusChanged: @escaping (FocusState) -> Void) -> Modifier {
        then(FocusChangedElement(onFocusChanged: memoLambda(file, line, column, onFocusChanged)))
    }
}

private struct FocusChangedElement: ModifierNodeElement {
    let onFocusChanged: Lambda<(FocusState) -> Void>
    func create() -> FocusChangedNode { FocusChangedNode(onFocusChanged) }
    func update(_ node: FocusChangedNode) { node.onFocusChanged = onFocusChanged }
}

private final class FocusChangedNode: ModifierNode, FocusEventModifierNode {
    var onFocusChanged: Lambda<(FocusState) -> Void>
    private var focusState: FocusState?
    init(_ f: Lambda<(FocusState) -> Void>) { onFocusChanged = f }
    func onFocusEvent(_ focusState: FocusState) {
        if self.focusState == focusState { return }
        self.focusState = focusState
        onFocusChanged.fn(focusState)
    }
}
#endif
