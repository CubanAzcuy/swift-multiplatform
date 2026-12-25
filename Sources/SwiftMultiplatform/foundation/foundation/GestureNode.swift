/*
 * Copyright 2026 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; the connection is found on the node itself, without a delegate node, and scroll containers are asked apart (LayoutNode.isInsideScrollContainer).
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What a gesture handler is doing with the pointer that is down.
enum GestureState { case idle, waiting, recognized }

/// A node that coordinates its gesture with others around it: draggable and scrollable here; clickable keeps its own press.
protocol GestureConnection: AnyObject { var gestureState: GestureState { get } }

extension ScrollableModifierNode: GestureConnection {
    var gestureState: GestureState { enabled ? .waiting : .idle }
}

/// `Modifier.draggable` is a pointer input handler that says it is one (GestureClaim.connection).
extension SuspendingPointerInputNode: GestureConnection {
    var gestureState: GestureState { claims.contains(.connection) ? .waiting : .idle }
}

extension LayoutNode {
    /// The gesture connections of this element and of those around it, innermost first, until `block` says no (traverseAncestorGestures).
    func traverseAncestorGestures(_ block: (GestureConnection) -> Bool) {
        var n: LayoutNode? = self
        while let node = n {
            for k in node.modifier.elements.indices.reversed() {
                for case let c as GestureConnection in node.slots[k]?.custom?.flattened ?? [] where !block(c) { return }
            }
            n = node.parent
        }
    }
    /// An ancestor gesture that may still take the pointer that came down (hasWaitingParent).
    var hasWaitingParent: Bool {
        var waiting = false
        traverseAncestorGestures { c in waiting = c.gestureState == .waiting; return !waiting }
        return waiting
    }
}
#endif
