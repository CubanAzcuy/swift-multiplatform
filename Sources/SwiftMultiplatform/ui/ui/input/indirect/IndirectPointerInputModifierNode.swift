/*
 * Copyright 2025 The Android Open Source Project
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

/// A node that hears the indirect pointer while it, or something inside it, has the focus.
public protocol IndirectPointerInputModifierNode: ModifierNode {
    func onIndirectPointerEvent(_ event: IndirectPointerEvent, pass: PointerEventPass)
    func onCancelIndirectPointerInput()
}

extension FocusOwner {
    /// The nodes on the focused element and around it that hear the indirect pointer, outermost first; scroll containers among them.
    private func indirectPath() -> [IndirectPointerInputModifierNode] {
        guard let f = focused, let own = f.owner else { return [] }
        var path: [IndirectPointerInputModifierNode] = [], n: LayoutNode? = own          // from the inside out
        while let x = n {
            var list = x.allModifierNodes
            if x === own, let i = list.firstIndex(where: { $0 === f }) { list.removeSubrange((i + 1)...) }
            path += list.reversed().compactMap { $0 as? IndirectPointerInputModifierNode }
            // A scroll container is a modifier without a node here: one stands in for each way it scrolls.
            for vertical in [true, false] where !x.ownScrollEntries(vertical: vertical).allSatisfy({ $0.asScrollable == nil }) {
                path.append(indirectScrollNode(x, vertical))
            }
            n = x.parent
        }
        return path.reversed()
    }

    func dispatchIndirectPointerEvent(_ event: IndirectPointerEvent) -> Bool {
        invalidateNodes()
        let path = indirectPath()
        // What was on the last path and no longer is has lost the focus: its gesture is over.
        for old in indirectLastPath where !path.contains(where: { $0 === old }) { old.onCancelIndirectPointerInput() }
        indirectLastPath = path
        for node in path { node.onIndirectPointerEvent(event, pass: .initial) }
        for node in path.reversed() { node.onIndirectPointerEvent(event, pass: .main) }
        for node in path { node.onIndirectPointerEvent(event, pass: .final) }
        return event.changes.contains { $0.isConsumed }
    }

    func dispatchIndirectPointerCancel() {
        for node in indirectLastPath { node.onCancelIndirectPointerInput() }
        indirectLastPath = []
    }
}
#endif
