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
// Modified for SwiftMultiplatform: translated to Swift: the tree of focus targets, found over the layout nodes. Children come in draw order (lazy lists in item order).
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

extension LayoutNode {
    var focusTargetsInChain: [FocusTargetNode] { allModifierNodes.compactMap { $0 as? FocusTargetNode } }
    /// The order focus goes through the children. A popup or dialog is a window of its own.
    var focusOrder: [LayoutNode] {
        if case .lazyColumn = kind, let host = lazyHost { return host.focusOrder }
        return drawOrder
    }
    fileprivate func collectFocusTargets(into out: inout [FocusTargetNode]) {
        for c in focusOrder where !c.isOverlay {
            if let t = c.focusTargetsInChain.first { out.append(t) } else { c.collectFocusTargets(into: &out) }
        }
    }
}

extension FocusTargetNode {
    var focusChildren: [FocusTargetNode] {
        var out: [FocusTargetNode] = []
        if let root = virtualRoot {
            if let t = root.focusTargetsInChain.first { return [t] }
            root.collectFocusTargets(into: &out)
            return out
        }
        guard let node = owner else { return [] }
        let chain = node.focusTargetsInChain
        if let i = chain.firstIndex(where: { $0 === self }), i + 1 < chain.count { return [chain[i + 1]] }
        node.collectFocusTargets(into: &out)
        return out
    }
    var focusParent: FocusTargetNode? {
        guard let node = owner else { return nil }
        let chain = node.focusTargetsInChain
        if let i = chain.firstIndex(where: { $0 === self }), i > 0 { return chain[i - 1] }
        var n = node.isOverlay ? nil : node.parent
        while let x = n {
            if let t = x.focusTargetsInChain.last { return t }
            n = x.isOverlay ? nil : x.parent
        }
        return nil
    }
    /// The focus state as the search sees it; the root of a search has focus when anything below it has.
    var searchState: FocusState {
        if virtualRoot != nil {
            return FocusState(isFocused: false, hasFocus: focusChildren.contains { $0.searchState.isFocused || $0.searchState.hasFocus }, isCaptured: false)
        }
        return focusState
    }
    var activeChild: FocusTargetNode? { focusChildren.first { let s = $0.searchState; return s.isFocused || s.hasFocus } }
    var activeNode: FocusTargetNode? {
        var n: FocusTargetNode? = self
        while let x = n { if x.virtualRoot == nil, x.focusState.isFocused { return x }; n = x.activeChild }
        return nil
    }
    /// Where the target is, for the 2D search: not clipped by what scrolls it.
    var focusRect: CGRect {
        if let root = virtualRoot { return root.frame }
        guard let node = owner,
              let k = node.slots.firstIndex(where: { $0?.custom?.flattened.contains { $0 === self } == true }) else { return .zero }
        return node.elementRect(k)
    }
}
#endif
