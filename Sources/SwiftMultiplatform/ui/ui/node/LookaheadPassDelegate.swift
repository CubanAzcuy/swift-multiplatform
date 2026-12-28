/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: a node in a LookaheadScope keeps here what Compose's LookaheadPassDelegate and the lookahead fields of LayoutNodeLayoutDelegate hold. A node outside a scope has none. The two passes share the node's fields: the results of the pass that isn't running are parked here.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What one pass of measure and placement leaves on a node.
struct PassResults {
    var measured: CGSize = .zero, measuredRaw: CGSize = .zero, frame: CGRect = .zero
    var lastConstraints: Constraints?
    var needsMeasure = true, needsPlacement = true
    var chainSizes: [CGSize] = [], childOffsets: [CGPoint] = [], blockOffsets: [CGPoint] = [], chainOffsets: [CGPoint] = []
    var chainLines: [Int: [AlignmentLine: CGFloat]]?
    var layoutResult: MeasureResult?
    var textLayout: TextLayoutResult?
    var placeLater: [Int: MeasureResult]?
    var unplacedMask: UInt64 = 0, offsetsToAsk: UInt64 = 0
    var lastMeasureContext: MeasureContext?
}

final class LookaheadPassDelegate: Linked {
    let link = NodeLink()
    deinit { link.own = nil }
    @WeakNode var node: LayoutNode?
    /// The outermost LookaheadScope root this node belongs to (set by each lookahead pass).
    @WeakNode var scope: LayoutNode?
    /// The node whose lookahead pass this one is in: the scope root, or in a `LookaheadScope`, whose node is virtual, the child of it.
    @WeakNode var top: LayoutNode?
    /// The other pass's results; while `swapped`, those of the approach pass, and the node's fields are the lookahead's.
    var parked = PassResults()
    var swapped = false
    /// The lookahead pass measured this node, so the approach pass has to as well.
    var measuredInPass = false
    /// The subtree has an approach modifier; or it or something above has one, so its two passes can ask different things of it
    /// and each keeps its own results. Otherwise both are asked the same, and it is measured once.
    var approachInSubtree = false, twoPass = false
    // Of `top`: something asked for layout (not just an approach frame), the constraints of the last lookahead pass, and
    // whether one runs now.
    var dirty = true
    var constraints: Constraints?
    var isLookingAhead = false
    /// Size and position (relative to the scope root) of the node, of its approach elements and of its chain.
    var size: CGSize?
    var position: CGPoint?
    var elements: [Int: CGRect] = [:]
    var offsets: [CGPoint] = [], sizes: [CGSize] = []
    var approachConstraints: [Int: Constraints] = [:]
    var approachInner: [Int: Constraints] = [:]
    /// Approach elements measured inside with the lookahead's constraints: they are where they go.
    var arrived: Set<Int> = []
    /// The part of the chain to measure with the constraints of the lookahead pass.
    var forced: Int?

    init(_ node: LayoutNode) { self.node = node; link.own = self }
}

/// A modifier that answers the lookahead pass otherwise than the pass after it, as an animated size does: a LookaheadScope around one runs
/// both passes. (Compose always runs both.)
protocol LookaheadAwareModifierNode: ModifierNode {}

private struct LookaheadAwareElement: ModifierNodeElement {
    final class Node: ModifierNode, LookaheadAwareModifierNode {}
    func create() -> Node { Node() }
    func update(_ node: Node) {}
}
extension Modifier {
    /// For a `layout { }` that asks which pass it is in.
    __consuming func lookaheadAware() -> Modifier { then(LookaheadAwareElement()) }
}
#endif
