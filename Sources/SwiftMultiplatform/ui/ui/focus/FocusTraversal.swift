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
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

extension LayoutNode {
    var focusTargetsInChain: [FocusTargetNode] { allModifierNodes.compactMap { $0 as? FocusTargetNode } }
    /// The order focus goes through the children.
    private var focusOrder: [LayoutNode] {
        if case .lazyColumn = kind, let host = lazyHost { return host.focusOrder }
        return drawOrder
    }
    /// A popup or dialog is a window of its own, and what isn't placed can't be found.
    fileprivate func collectFocusTargets(into out: inout [FocusTargetNode]) {
        for c in focusOrder where !c.isOverlay && c.isPlaced {
            if let t = c.focusTargetsInChain.first { out.append(t) } else { c.collectFocusTargets(into: &out) }
        }
    }
}

enum CustomFocusSearch { case cancel, redirect, usual, to(FocusRequester) }

extension FocusTargetNode {
    /// The custom destination of the focused target in this direction. Its own layout direction counts, where Compose takes the window's.
    func customFocusSearch(_ focusDirection: FocusDirection) -> CustomFocusSearch {
        let p = fetchFocusProperties(), rtl = searchDirection == .rtl
        let r: FocusRequester
        switch focusDirection {
        case .next: r = p.next
        case .previous: r = p.previous
        case .up: r = p.up
        case .down: r = p.down
        case .left:
            let sided = rtl ? p.end : p.start
            r = sided === FocusRequester.Default ? p.left : sided
        case .right:
            let sided = rtl ? p.start : p.end
            r = sided === FocusRequester.Default ? p.right : sided
        case .enter, .exit:
            let scope = FocusEnterExitScope(focusDirection), before = focusOwner?.focused
            if focusDirection == .enter { p.onEnter(scope) } else { p.onExit(scope) }
            return scope.isCanceled ? .cancel : before !== focusOwner?.focused ? .redirect : .usual
        }
        return r === FocusRequester.Cancel ? .cancel : r === FocusRequester.Default ? .usual : .to(r)
    }

    /// From the root. nil when a custom destination cancelled the move.
    func focusSearch(_ focusDirection: FocusDirection, _ active: FocusTargetNode?, _ previouslyFocusedRect: CGRect?, _ onFound: (FocusTargetNode) -> Bool) -> Bool? {
        switch focusDirection {
        case .next, .previous: return oneDimensionalFocusSearch(focusDirection, onFound)
        case .left, .right, .up, .down: return twoDimensionalFocusSearch(focusDirection, previouslyFocusedRect, onFound)
        case .enter: return active?.twoDimensionalFocusSearch(active?.searchDirection == .rtl ? .left : .right, previouslyFocusedRect, onFound)
        case .exit: return active?.focusAncestors.first { $0.canFocus }.map(onFound) ?? false
        }
    }

    /// The nearest targets inside, on every branch.
    var focusChildren: [FocusTargetNode] {
        var out: [FocusTargetNode] = []
        if let virtualRoots {
            for root in virtualRoots { if let t = root.focusTargetsInChain.first { out.append(t) } else { root.collectFocusTargets(into: &out) } }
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
    /// The targets around this one, from the inside out.
    var focusAncestors: [FocusTargetNode] {
        var out: [FocusTargetNode] = [], p = focusParent
        while let x = p { out.append(x); p = x.focusParent }
        return out
    }
    func isFocusAncestor(of t: FocusTargetNode) -> Bool {
        guard let mine = owner, let its = t.owner else { return false }
        if mine === its {
            let list = mine.focusTargetsInChain
            guard let a = list.firstIndex(where: { $0 === self }), let b = list.firstIndex(where: { $0 === t }) else { return false }
            return a < b
        }
        var n = its.isOverlay ? nil : its.parent
        while let x = n { if x === mine { return true }; n = x.isOverlay ? nil : x.parent }
        return false
    }
    /// The focus state as the search sees it; the root of a search has the focus when anything in its windows has.
    var searchState: FocusState {
        guard let virtualRoots else { return focusState }
        guard let f = virtualRoots.first?.focusOwner?.focused, let w = f.window else { return .inactive }
        return virtualRoots.contains { $0 === w } ? .activeParent : .inactive
    }
    /// The child that has the focus, or something inside it.
    var activeChild: FocusTargetNode? {
        guard searchState == .activeParent, let f = focusOwner?.focused ?? virtualRoots?.first?.focusOwner?.focused else { return nil }
        let up = [f] + f.focusAncestors
        if virtualRoots != nil { return up.last }
        return up.firstIndex { $0 === self }.flatMap { $0 > 0 ? up[$0 - 1] : nil }
    }
    var activeNode: FocusTargetNode? {
        guard searchState.hasFocus else { return nil }
        return focusOwner?.focused ?? virtualRoots?.first?.focusOwner?.focused
    }
    /// The popup or dialog it is in, else the root.
    var window: LayoutNode? {
        var n = owner
        while let x = n { if x.isOverlay || x.parent == nil { return x }; n = x.parent }
        return nil
    }
    /// Where the target is in the root, for the 2D search.
    var focusRect: CGRect {
        if let virtualRoots { return virtualRoots.first?.frame ?? .zero }
        guard isAttached, let root = owner?.treeRoot.coordinates else { return .zero }
        return fetchFocusRect(root)         // as seen: with what layers move, scale and turn
    }

    /// The window's, as Compose's (`owner.layoutDirection`); Apple keeps the element's own.
    private var searchDirection: LayoutDirection? {
        #if os(Android) || os(Linux)
        return owner?.treeRoot.layoutDirection
        #else
        return owner?.layoutDirection
        #endif
    }
}

private extension LayoutNode {
    var treeRoot: LayoutNode {
        var n = self
        while let p = n.parent { n = p }
        return n
    }
    var focusOwner: FocusOwner? { (rootOwner as? FocusOwnerProvider)?.focusOwner }
}
#endif
