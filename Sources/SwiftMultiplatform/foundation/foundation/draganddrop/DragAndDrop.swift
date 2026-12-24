/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
import UniformTypeIdentifiers

// Compose's drag and drop (dragAndDropSource / dragAndDropTarget) on UIKit's system drag and drop:
// items travel as NSItemProviders (between apps too), the lift and drop animations are UIKit's.

/// Compose's DragAndDropTransferData: what a drag carries.
public struct DragAndDropTransferData {
    public var providers: [NSItemProvider]
    /// In-app payload (UIDragItem.localObject), available to targets in the same app without loading.
    public var localObject: Any?
    public init(_ providers: [NSItemProvider], localObject: Any? = nil) { self.providers = providers; self.localObject = localObject }
    public static func text(_ s: String, localObject: Any? = nil) -> DragAndDropTransferData {
        DragAndDropTransferData([NSItemProvider(object: s as NSString)], localObject: localObject ?? s)
    }
}

/// Compose's DragAndDropEvent.
public final class DragAndDropEvent {
    /// Position in the root (ComposeView) coordinate space.
    public let positionInRoot: CGPoint
#if !os(tvOS)          // nothing can be dragged on a TV: the modifiers stay and never fire
    public let session: UIDropSession
    init(_ p: CGPoint, _ s: UIDropSession) { positionInRoot = p; session = s }
    public var localObjects: [Any] { session.items.compactMap { $0.localObject } }
    public var itemProviders: [NSItemProvider] { session.items.map { $0.itemProvider } }
    public func hasItems(conformingTo type: UTType) -> Bool { session.hasItemsConforming(toTypeIdentifiers: [type.identifier]) }
    /// Loads plain strings from the session (async, as UIKit delivers them).
    public func loadStrings(_ completion: @escaping ([String]) -> Void) {
        _ = session.loadObjects(ofClass: NSString.self) { objs in completion(objs.compactMap { $0 as? String }) }
    }
#else
    init(_ p: CGPoint) { positionInRoot = p }
#endif
}

/// Compose's DragAndDropTarget.
public protocol DragAndDropTarget: AnyObject {
    func onDrop(_ event: DragAndDropEvent) -> Bool
    func onStarted(_ event: DragAndDropEvent)
    func onEntered(_ event: DragAndDropEvent)
    func onMoved(_ event: DragAndDropEvent)
    func onExited(_ event: DragAndDropEvent)
    func onEnded(_ event: DragAndDropEvent)
}
public extension DragAndDropTarget {
    func onStarted(_ event: DragAndDropEvent) {}
    func onEntered(_ event: DragAndDropEvent) {}
    func onMoved(_ event: DragAndDropEvent) {}
    func onExited(_ event: DragAndDropEvent) {}
    func onEnded(_ event: DragAndDropEvent) {}
}

public extension Modifier {
    /// Compose's `dragAndDropSource { offset -> DragAndDropTransferData? }`: long-press lifts the node and
    /// starts a system drag. `offset` is the touch position in the node.
    func dragAndDropSource(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                           transferData: @escaping (CGPoint) -> DragAndDropTransferData?) -> Modifier {
        then(DragSourceElement(data: memoLambda(file, line, column, transferData)))
    }

    /// Compose's `dragAndDropTarget(shouldStartDragAndDrop, target)`.
    func dragAndDropTarget(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                           shouldStartDragAndDrop: @escaping (DragAndDropEvent) -> Bool,
                           target: DragAndDropTarget) -> Modifier {
        then(DropTargetElement(should: memoLambda(file, line, column, shouldStartDragAndDrop), target: target))
    }
}

struct DragSourceElement: ModifierNodeElement {
    let data: LambdaBox<(CGPoint) -> DragAndDropTransferData?>
    static func == (a: Self, b: Self) -> Bool { a.data === b.data }
    func create() -> DragSourceNode { DragSourceNode(self) }
    func update(_ n: DragSourceNode) { n.spec = self }
}
final class DragSourceNode: ModifierNode { var spec: DragSourceElement; init(_ s: DragSourceElement) { spec = s } }

struct DropTargetElement: ModifierNodeElement {
    let should: LambdaBox<(DragAndDropEvent) -> Bool>
    let target: DragAndDropTarget
    static func == (a: Self, b: Self) -> Bool { a.should === b.should && a.target === b.target }
    func create() -> DropTargetNode { DropTargetNode(self) }
    func update(_ n: DropTargetNode) { n.spec = self }
}
final class DropTargetNode: ModifierNode { var spec: DropTargetElement; init(_ s: DropTargetElement) { spec = s } }

extension LayoutNode {
    /// Innermost node carrying modifier node T under `p0` (root coordinates), with its owner.
    func innermostNode<T: ModifierNode>(_ t: T.Type, at p0: CGPoint, where fits: (T) -> Bool = { _ in true }) -> (T, LayoutNode)? {
        if isolationLayer?.props.clip == true, !frame.contains(p0) { return nil }
        let p = isolationLayer.map { $0.untransform(p0) } ?? p0
        let inner = mapThroughLayers(p, upTo: modifier.elements.count)
        for ch in drawOrder.reversed() { if let r = ch.innermostNode(t, at: inner, where: fits) { return r } }
        let elems = modifier.elements
        for k in elems.indices.reversed() {
            if case .node = elems[k], let n = slots[k]?.custom?.firstNode(T.self), fits(n),
               elementRect(k).contains(mapThroughLayers(p, upTo: k)) { return (n, self) }
        }
        return nil
    }

    /// Every node carrying modifier node T in the tree.
    func allNodes<T: ModifierNode>(_ t: T.Type, into out: inout [T]) {
        for k in slots.indices { if let n = slots[k]?.custom?.firstNode(T.self) { out.append(n) } }
        for c in children { c.allNodes(t, into: &out) }
    }
}

#if !os(tvOS)
final class DragAndDropBridge: NSObject, UIDragInteractionDelegate, UIDropInteractionDelegate {
    weak var view: ComposeView?
    private var liftRect: CGRect = .zero
    private var eligible: [DropTargetNode] = []
    private var hovered: DropTargetNode?

    init(view: ComposeView) { self.view = view }

    // MARK: Source

    func dragInteraction(_ interaction: UIDragInteraction, itemsForBeginning session: UIDragSession) -> [UIDragItem] {
        guard let view else { return [] }
        let p = session.location(in: view)
        guard let (node, owner) = view.rootNode.innermostNode(DragSourceNode.self, at: p),
              let data = node.spec.data.fn(CGPoint(x: p.x - owner.frame.minX, y: p.y - owner.frame.minY)) else { return [] }
        liftRect = owner.frame
        return data.providers.enumerated().map { i, provider in
            let item = UIDragItem(itemProvider: provider)
            if i == 0 { item.localObject = data.localObject }
            return item
        }
    }

    func dragInteraction(_ interaction: UIDragInteraction, willAnimateLiftWith animator: UIDragAnimating, session: UIDragSession) {
        view?.cancelGesturesForSystemDrag()
    }
    func dragInteraction(_ interaction: UIDragInteraction, sessionWillBegin session: UIDragSession) {
        view?.cancelGesturesForSystemDrag()
    }

    func dragInteraction(_ interaction: UIDragInteraction, previewForLifting item: UIDragItem, session: UIDragSession) -> UITargetedDragPreview? {
        guard let view, !liftRect.isEmpty,
              let snap = view.resizableSnapshotView(from: liftRect, afterScreenUpdates: false, withCapInsets: .zero) else { return nil }
        snap.frame = CGRect(origin: .zero, size: liftRect.size)
        let params = UIDragPreviewParameters()
        params.visiblePath = UIBezierPath(roundedRect: snap.bounds, cornerRadius: 12)
        return UITargetedDragPreview(view: snap, parameters: params,
                                     target: UIDragPreviewTarget(container: view, center: CGPoint(x: liftRect.midX, y: liftRect.midY)))
    }

    // MARK: Target

    func dropInteraction(_ interaction: UIDropInteraction, canHandle session: UIDropSession) -> Bool {
        guard let view else { return false }
        var all: [DropTargetNode] = []
        view.rootNode.allNodes(DropTargetNode.self, into: &all)
        let e = DragAndDropEvent(session.location(in: view), session)
        eligible = all.filter { $0.spec.should.fn(e) }
        for t in eligible { t.spec.target.onStarted(e) }
        return !eligible.isEmpty
    }

    func dropInteraction(_ interaction: UIDropInteraction, sessionDidUpdate session: UIDropSession) -> UIDropProposal {
        guard let view else { return UIDropProposal(operation: .cancel) }
        let p = session.location(in: view)
        let e = DragAndDropEvent(p, session)
        // The innermost of those that take it: one that doesn't is as if it weren't there.
        let target = view.rootNode.innermostNode(DropTargetNode.self, at: p) { node in self.eligible.contains { $0 === node } }?.0
        if target !== hovered {
            target?.spec.target.onEntered(e)
            target?.spec.target.onMoved(e)
            hovered?.spec.target.onExited(e)
            hovered = target
        } else {
            target?.spec.target.onMoved(e)
        }
        return UIDropProposal(operation: target == nil ? .forbidden : (session.localDragSession != nil ? .move : .copy))
    }

    func dropInteraction(_ interaction: UIDropInteraction, sessionDidExit session: UIDropSession) {
        guard let view else { return }
        hovered?.spec.target.onExited(DragAndDropEvent(session.location(in: view), session))
        hovered = nil
    }

    func dropInteraction(_ interaction: UIDropInteraction, performDrop session: UIDropSession) {
        guard let view, let t = hovered else { return }
        _ = t.spec.target.onDrop(DragAndDropEvent(session.location(in: view), session))
    }

    func dropInteraction(_ interaction: UIDropInteraction, sessionDidEnd session: UIDropSession) {
        guard let view else { return }
        let e = DragAndDropEvent(session.location(in: view), session)
        for t in eligible { t.spec.target.onEnded(e) }
        eligible = []; hovered = nil
    }
}
#endif
#endif
