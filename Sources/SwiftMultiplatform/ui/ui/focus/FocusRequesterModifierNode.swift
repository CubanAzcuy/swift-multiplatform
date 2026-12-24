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

/// A node of your own that moves the focus into what it wraps.
public protocol FocusRequesterModifierNode: ModifierNode {}

public extension FocusRequesterModifierNode {
    /// Focuses the first focus target below this node.
    @discardableResult func requestFocus() -> Bool { focusTargetsBelow.contains { $0.requestFocus() } }

    /// Holds the focus on the focused target below this node until `freeFocus`.
    @discardableResult func captureFocus() -> Bool {
        guard let t = focusTargetsBelow.first(where: { $0.focusState.isFocused }) else { return false }
        t.captured = true
        t.focusOwner?.notifyAll()
        return true
    }
    /// Lets go of a captured focus; the target stays focused.
    @discardableResult func freeFocus() -> Bool {
        guard let t = focusTargetsBelow.first(where: { $0.focusState.isFocused }) else { return false }
        if t.captured { t.captured = false; t.focusOwner?.notifyAll() }
        return true
    }
}

extension ModifierNode {
    /// Compose's `visitSelfAndChildren(Nodes.FocusTarget)`: this node, the next target in its chain, else the nearest one on each branch.
    var focusTargetsBelow: [FocusTargetNode] {
        if let t = self as? FocusTargetNode { return [t] }
        guard let node = owner else { return [] }
        let list = node.allModifierNodes
        if let i = list.firstIndex(where: { $0 === self }), let t = list[(i + 1)...].first(where: { $0 is FocusTargetNode }) as? FocusTargetNode { return [t] }
        var out: [FocusTargetNode] = []
        func visit(_ n: LayoutNode) {
            if let t = n.allModifierNodes.first(where: { $0 is FocusTargetNode }) as? FocusTargetNode { out.append(t) } else { n.children.forEach(visit) }
        }
        node.children.forEach(visit)
        return out
    }
}
#endif
