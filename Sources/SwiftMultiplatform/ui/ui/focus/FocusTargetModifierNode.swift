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
// Modified for SwiftMultiplatform: translated to Swift. A function can't share its name with the protocol, so the two that make a node start with a small letter.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// The node of a focus target.
public protocol FocusTargetModifierNode: ModifierNode {
    var focusState: FocusState { get }
    @discardableResult func requestFocus(_ focusDirection: FocusDirection) -> Bool
    /// When it may be focused.
    var focusability: Focusability { get set }
}

/// A focus target to `delegate` to in a node of your own.
public func focusTargetModifierNode(focusability: Focusability = .Always, onFocusChange: ((_ previous: FocusState, _ current: FocusState) -> Void)? = nil) -> FocusTargetModifierNode {
    let n = FocusTargetNode()
    n.focusability = focusability
    n.onFocusChange = onFocusChange
    return n
}

public extension FocusTargetModifierNode {
    @discardableResult func requestFocus() -> Bool { requestFocus(.enter) }

    /// The rectangle of what has the focus in here, in this node's coordinates; nil without the focus.
    func getFocusedRect() -> CGRect? {
        guard isAttached, focusState.hasFocus else { return nil }
        if focusState.isFocused { return (self as? FocusTargetNode)?.fetchFocusRect() }
        return coordinates.flatMap { focusOwner?.focused?.fetchFocusRect($0) }
    }
}
#endif
