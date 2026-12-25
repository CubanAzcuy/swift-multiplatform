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
// Modified for SwiftMultiplatform: translated to Swift: nodes that came or changed with a composition, dealt with once it is applied. Part of FocusOwner.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

extension FocusOwner {
    /// This node came with the composition: it hears its first state once that is applied.
    func scheduleInvalidation(_ node: FocusEventModifierNode) {
        if focusEventNodes.isEmpty { scheduleInvalidation() }
        focusEventNodes.append(Weak(node))
    }
    /// A target, or what decides whether one can have the focus, came or changed.
    func scheduleInvalidation() {
        guard !isInvalidationScheduled else { return }
        isInvalidationScheduled = true
        root.rootOwner?.onDrawRequested()
    }

    /// After every composition that was applied.
    func invalidateNodes() {
        guard isInvalidationScheduled else { return }
        isInvalidationScheduled = false
        let nodes = focusEventNodes
        focusEventNodes = []
        guard let active = focused else {
            for n in nodes { if let e = n.value as? FocusEventModifierNode, e.isAttached { e.onFocusEvent(.inactive) } }
            return
        }
        guard isInTree(active) else {      // movable content on its way: later
            focusEventNodes = nodes; isInvalidationScheduled = !nodes.isEmpty
            return
        }
        active.invalidateFocus()
        recordPath()
        guard !nodes.isEmpty else { return }
        let state = active.focusState
        var states: [ObjectIdentifier: FocusState] = [:]
        for (i, step) in path.enumerated() { for e in step.events { if let e = e.value { states[ObjectIdentifier(e)] = !state.isFocused ? .inactive : i == 0 ? state : .activeParent } } }
        for n in nodes {
            if let e = n.value as? FocusEventModifierNode, e.isAttached { e.onFocusEvent(states[ObjectIdentifier(e)] ?? .inactive) }
        }
    }
}
#endif
