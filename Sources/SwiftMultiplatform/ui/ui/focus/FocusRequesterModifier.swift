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
// Modified for SwiftMultiplatform: translated to Swift, without the deprecated FocusRequesterModifier.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Modifier {
    __consuming func focusRequester(_ focusRequester: FocusRequester) -> Modifier { then(FocusRequesterElement(focusRequester: focusRequester)) }
}

private struct FocusRequesterElement: ModifierNodeElement {
    let focusRequester: FocusRequester
    static func == (a: Self, b: Self) -> Bool { a.focusRequester === b.focusRequester }
    func create() -> FocusRequesterNode { FocusRequesterNode(focusRequester) }
    func update(_ node: FocusRequesterNode) {
        if node.focusRequester === focusRequester { return }
        node.focusRequester.detach(node)
        node.focusRequester = focusRequester
        focusRequester.attach(node)
    }
}

final class FocusRequesterNode: ModifierNode, FocusRequesterModifierNode {
    var focusRequester: FocusRequester
    init(_ r: FocusRequester) { focusRequester = r }
    override func onAttach() { focusRequester.attach(self) }
    override func onDetach() { focusRequester.detach(self) }
}
#endif
