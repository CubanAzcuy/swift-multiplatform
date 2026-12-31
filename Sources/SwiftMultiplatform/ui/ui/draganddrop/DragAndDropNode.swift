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
// Modified for SwiftMultiplatform: translated to Swift, without the deprecated DragAndDropModifierNode. An unspecified offset is nil; the functions begin small, as a protocol has their name. A target is hit where it can be seen: what a scrolling container cuts off gets no drops.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's DragAndDropSourceModifierNode: a node that drags can start from.
public protocol DragAndDropSourceModifierNode: LayoutAwareModifierNode {
    /// Whether to call `requestDragAndDropTransfer` when the user begins to drag. False where the system does it (iPhone, iPad and Mac).
    var isRequestDragAndDropTransferRequired: Bool { get }
    /// Asks for a drag from this node. `offset`: where in it, nil when that isn't known.
    func requestDragAndDropTransfer(_ offset: CGPoint?)
}

/// Compose's DragAndDropTargetModifierNode: a node that takes drops.
public protocol DragAndDropTargetModifierNode: LayoutAwareModifierNode {}

/// Compose's `DragAndDropSourceModifierNode(onStartTransfer)`, for `delegate` in a node of your own.
public func dragAndDropSourceModifierNode(_ onStartTransfer: @escaping (DragAndDropStartTransferScope, CGPoint?) -> Void) -> ModifierNode & DragAndDropSourceModifierNode {
    DragAndDropNode(onStartTransfer: onStartTransfer)
}

/// Compose's `DragAndDropTargetModifierNode(shouldStartDragAndDrop, target)`, for `delegate` in a node of your own.
public func dragAndDropTargetModifierNode(shouldStartDragAndDrop: @escaping (DragAndDropEvent) -> Bool, target: DragAndDropTarget) -> ModifierNode & DragAndDropTargetModifierNode {
    DragAndDropNode(onDropTargetValidate: { shouldStartDragAndDrop($0) ? target : nil })
}

package final class DragAndDropNode: ModifierNode, TraversableNode, DragAndDropSourceModifierNode, DragAndDropTargetModifierNode, DragAndDropTarget {
    private enum Key { case dragAndDrop }
    let onStartTransfer: ((DragAndDropStartTransferScope, CGPoint?) -> Void)?
    private let onDropTargetValidate: ((DragAndDropEvent) -> DragAndDropTarget?)?
    /// The root of all of them: what to look through.
    private let roots: (() -> [LayoutNode])?
    private weak var manager: DragAndDropManager?
    package var traverseKey: AnyHashable { Key.dragAndDrop }

    private var lastChildDragAndDropModifierNode: DragAndDropNode?
    private var thisDragAndDropTarget: DragAndDropTarget?
    /// Whether a drop now would go to a target.
    var hasEligibleDropTarget: Bool { lastChildDragAndDropModifierNode != nil || thisDragAndDropTarget != nil }

    init(onStartTransfer: ((DragAndDropStartTransferScope, CGPoint?) -> Void)? = nil, onDropTargetValidate: ((DragAndDropEvent) -> DragAndDropTarget?)? = nil) {
        self.onStartTransfer = onStartTransfer; self.onDropTargetValidate = onDropTargetValidate; roots = nil
    }
    init(root manager: DragAndDropManager, _ roots: @escaping () -> [LayoutNode]) { onStartTransfer = nil; onDropTargetValidate = nil; self.roots = roots; self.manager = manager }

    private var dragAndDropManager: DragAndDropManager? { manager ?? owner?.rootOwner?.dragAndDropManager }
    private var isIn: Bool { roots != nil || isAttached }

    package override func onDetach() { thisDragAndDropTarget = nil; lastChildDragAndDropModifierNode = nil }

    // MARK: Source

    package var isRequestDragAndDropTransferRequired: Bool { dragAndDropManager?.isRequestDragAndDropTransferRequired ?? false }
    package func requestDragAndDropTransfer(_ offset: CGPoint?) {
        precondition(onStartTransfer != nil)
        dragAndDropManager?.requestDragAndDropTransfer(self, offset)
    }

    /// Asks this source and then those in it for a drag, until one starts it.
    func startDragAndDropTransfer(_ scope: DragAndDropStartTransferScope, _ offset: CGPoint?, isTransferStarted: () -> Bool) {
        guard isAttached else { return }
        let own = requireLayoutCoordinates()
        traverseSelfAndDescendants { node in
            guard node.isAttached else { return .skipSubtreeAndContinueTraversal }
            guard let start = node.onStartTransfer else { return .continueTraversal }
            if let offset {
                let at = node.requireLayoutCoordinates(), local = at.localPositionOf(own, offset)
                guard CGRect(origin: .zero, size: at.size).contains(local) else { return .continueTraversal }
                start(scope, local)
            } else { start(scope, nil) }
            return isTransferStarted() ? .cancelTraversal : .continueTraversal
        }
    }

    // MARK: Target

    /// Asks every node below whether it wants this drag.
    func acceptDragAndDropTransfer(_ startEvent: DragAndDropEvent) -> Bool {
        var handled = false
        traverseSelfAndDescendants { node in
            guard node.isIn else { return .skipSubtreeAndContinueTraversal }
            node.thisDragAndDropTarget = node.onDropTargetValidate?(startEvent)
            if node.thisDragAndDropTarget != nil { dragAndDropManager?.registerTargetInterest(node); handled = true }
            return .continueTraversal
        }
        return handled
    }

    package func onStarted(_ event: DragAndDropEvent) {
        if let t = thisDragAndDropTarget { t.onStarted(event) } else { lastChildDragAndDropModifierNode?.onStarted(event) }
    }
    package func onEntered(_ event: DragAndDropEvent) {
        if let t = thisDragAndDropTarget { t.onEntered(event) } else { lastChildDragAndDropModifierNode?.onEntered(event) }
    }
    package func onMoved(_ event: DragAndDropEvent) {
        let current = lastChildDragAndDropModifierNode
        let new: DragAndDropNode? = current?.contains(event.positionInRoot) == true ? current
            : firstDescendantOrNull { dragAndDropManager?.isInterestedTarget($0) == true && $0.contains(event.positionInRoot) }
        if let new, current == nil {
            // Into a child: this one is left.
            new.dispatchEntered(event)
            thisDragAndDropTarget?.onExited(event)
        } else if new == nil, let current {
            thisDragAndDropTarget?.dispatchEntered(event)
            current.onExited(event)
        } else if new !== current {
            new?.dispatchEntered(event)
            current?.onExited(event)
        } else if let new {
            new.onMoved(event)
        } else {
            thisDragAndDropTarget?.onMoved(event)
        }
        lastChildDragAndDropModifierNode = new
    }
    package func onChanged(_ event: DragAndDropEvent) {
        if let t = thisDragAndDropTarget { t.onChanged(event) } else { lastChildDragAndDropModifierNode?.onChanged(event) }
    }
    package func onExited(_ event: DragAndDropEvent) {
        thisDragAndDropTarget?.onExited(event)
        lastChildDragAndDropModifierNode?.onExited(event)
        lastChildDragAndDropModifierNode = nil
    }
    package func onDrop(_ event: DragAndDropEvent) -> Bool {
        if let c = lastChildDragAndDropModifierNode { return c.onDrop(event) }
        return thisDragAndDropTarget?.onDrop(event) ?? false
    }
    package func onEnded(_ event: DragAndDropEvent) {
        traverseSelfAndDescendants { node in
            guard node.isIn else { return .skipSubtreeAndContinueTraversal }
            node.thisDragAndDropTarget?.onEnded(event)
            node.thisDragAndDropTarget = nil
            node.lastChildDragAndDropModifierNode = nil
            return .continueTraversal
        }
    }

    private func contains(_ positionInRoot: CGPoint) -> Bool {
        guard isAttached else { return false }
        let c = requireLayoutCoordinates()
        return c.isAttached && c.boundsInRoot.contains(positionInRoot)
    }

    private func traverseSelfAndDescendants(_ block: (DragAndDropNode) -> TraversalDecision) {
        guard block(self) == .continueTraversal else { return }
        descend(block)
    }
    private func descend(_ block: (DragAndDropNode) -> TraversalDecision) {
        let visit = { (n: TraversableNode) in block(n as! DragAndDropNode) }
        if let roots { traverse(traverseKey, roots(), visit) } else { traverseDescendants(traverseKey, visit) }
    }
    private func firstDescendantOrNull(_ fits: (DragAndDropNode) -> Bool) -> DragAndDropNode? {
        guard isIn else { return nil }
        var match: DragAndDropNode?
        descend { if fits($0) { match = $0; return .cancelTraversal }; return .continueTraversal }
        return match
    }
}

private extension DragAndDropTarget {
    func dispatchEntered(_ event: DragAndDropEvent) { onEntered(event); onMoved(event) }
}
#endif
