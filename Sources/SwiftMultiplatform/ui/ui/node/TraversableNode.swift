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
// Modified for SwiftMultiplatform: translated to Swift. The forms for a node's own kind are methods of the protocol, those with a key are on every node.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A node that others find up or down the tree by its key.
public protocol TraversableNode: ModifierNode {
    var traverseKey: AnyHashable { get }
}

public enum TraversalDecision {
    case continueTraversal, skipSubtreeAndContinueTraversal, cancelTraversal
    public static let ContinueTraversal = continueTraversal, SkipSubtreeAndContinueTraversal = skipSubtreeAndContinueTraversal, CancelTraversal = cancelTraversal
}
public typealias TraverseDescendantsAction = TraversalDecision

public extension ModifierNode {
    /// The nearest node above with this key, of any class.
    func findNearestAncestor(_ key: AnyHashable) -> TraversableNode? {
        var found: TraversableNode?
        traverseAncestors(key) { found = $0; return false }
        return found
    }
    /// Nodes above with this key, nearest first, until `block` says false. Nodes before this one in its own chain are above it.
    func traverseAncestors(_ key: AnyHashable, _ block: (TraversableNode) -> Bool) {
        guard let start = owner else { return }
        var node: LayoutNode? = start, first = true
        while let n = node {
            var before = !first
            for m in n.allModifierNodes.reversed() {
                if first, m === self { before = true; continue }
                guard before, let t = m as? TraversableNode, t.traverseKey == key else { continue }
                if !block(t) { return }
            }
            first = false
            node = n.parent
        }
    }
    /// The first traversable node of each branch below, where it has this key. Stops when `block` says false.
    func traverseChildren(_ key: AnyHashable, _ block: (TraversableNode) -> Bool) {
        guard let start = owner else { return }
        var stopped = false
        func visit(_ n: LayoutNode, after: ModifierNode?) {
            var skipping = after != nil
            for m in n.allModifierNodes {
                if skipping { if m === after { skipping = false }; continue }
                guard let t = m as? TraversableNode else { continue }
                if t.traverseKey == key, !block(t) { stopped = true }
                return
            }
            for c in n.children where !stopped { visit(c, after: nil) }
        }
        visit(start, after: self)
    }
    /// Nodes below with this key, depth first.
    func traverseDescendants(_ key: AnyHashable, _ block: (TraversableNode) -> TraversalDecision) {
        guard let start = owner else { return }
        traverse(key, [start], after: self, block)
    }
}

/// The same for nodes of this node's own class and key.
public extension TraversableNode {
    func findNearestAncestor() -> Self? {
        var found: Self?
        traverseAncestors { found = $0; return false }
        return found
    }
    func traverseAncestors(_ block: (Self) -> Bool) {
        traverseAncestors(traverseKey) { n in own(n).map(block) ?? true }
    }
    func traverseChildren(_ block: (Self) -> Bool) {
        traverseChildren(traverseKey) { n in own(n).map(block) ?? true }
    }
    func traverseDescendants(_ block: (Self) -> TraversalDecision) {
        traverseDescendants(traverseKey) { n in own(n).map(block) ?? .continueTraversal }
    }
}
extension TraversableNode {
    fileprivate func own(_ n: TraversableNode) -> Self? { type(of: n) == type(of: self) ? n as? Self : nil }
}
extension ModifierNode {
    /// Everything with this key in these trees; with `after`, only what comes after that node.
    func traverse(_ key: AnyHashable, _ roots: [LayoutNode], after: ModifierNode? = nil, _ block: (TraversableNode) -> TraversalDecision) {
        var cancelled = false
        func visit(_ n: LayoutNode, skipUntil: ModifierNode?) {
            var skipping = skipUntil != nil
            for m in n.allModifierNodes {
                if skipping { if m === skipUntil { skipping = false }; continue }
                guard let t = m as? TraversableNode, t.traverseKey == key else { continue }
                switch block(t) {
                case .continueTraversal: break
                case .skipSubtreeAndContinueTraversal: return
                case .cancelTraversal: cancelled = true; return
                }
            }
            for c in n.children where !cancelled { visit(c, skipUntil: nil) }
        }
        for r in roots where !cancelled { visit(r, skipUntil: after) }
    }
}
#endif
