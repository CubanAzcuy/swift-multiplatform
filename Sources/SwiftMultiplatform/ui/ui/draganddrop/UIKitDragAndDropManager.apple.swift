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
// Modified for SwiftMultiplatform: Apple's half: UIKit notices the long press, lifts and drops with its own animations.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime

#if !os(tvOS)
final class UIKitDragAndDropManager: NSObject, DragAndDropManager, UIDragInteractionDelegate, UIDropInteractionDelegate {
    weak var view: ComposeView?
    private lazy var rootDragAndDropNode = DragAndDropNode(root: self) { [weak self] in self?.roots ?? [] }
    private var roots: [LayoutNode] { view.map { $0.overlayNodes.reversed() + [$0.rootNode] } ?? [] }
    private var interestedTargets: [DragAndDropNode] = []
    private var lifted: Scope?

    init(view: ComposeView) { self.view = view }

    let isRequestDragAndDropTransferRequired = false
    func requestDragAndDropTransfer(_ node: DragAndDropNode, _ offset: CGPoint?) {}
    func registerTargetInterest(_ target: DragAndDropNode) { if !isInterestedTarget(target) { interestedTargets.append(target) } }
    func isInterestedTarget(_ target: DragAndDropNode) -> Bool { interestedTargets.contains { $0 === target } }

    // MARK: Source

    final class Scope: DragAndDropStartTransferScope {
        let view: ComposeView
        fileprivate(set) var data: DragAndDropTransferData?, decoration: (size: CGSize, draw: (DrawScope) -> Void)?
        fileprivate var rect = CGRect.zero
        init(_ view: ComposeView) { self.view = view }
        func startDragAndDropTransfer(_ transferData: DragAndDropTransferData, decorationSize: CGSize, drawDragDecoration: @escaping (DrawScope) -> Void) -> Bool {
            data = transferData; decoration = (decorationSize, drawDragDecoration); return true
        }
        /// The node as it is on the screen lifts.
        func start(_ transferData: DragAndDropTransferData) { data = transferData; decoration = nil }
    }

    func dragInteraction(_ interaction: UIDragInteraction, itemsForBeginning session: UIDragSession) -> [UIDragItem] {
        guard let view else { return [] }
        let p = session.location(in: view)
        guard let node = roots.lazy.compactMap({ $0.innermostNode(DragAndDropNode.self, at: p) { $0.onStartTransfer != nil }?.0 }).first else { return [] }
        let scope = Scope(view), at = node.requireLayoutCoordinates()
        node.startDragAndDropTransfer(scope, at.rootToLocal(p)) { scope.data != nil }
        guard let data = scope.data else { return [] }
        scope.rect = at.boundsInRoot
        lifted = scope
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
    func dragInteraction(_ interaction: UIDragInteraction, session: UIDragSession, didEndWith operation: UIDropOperation) { lifted = nil }

    func dragInteraction(_ interaction: UIDragInteraction, previewForLifting item: UIDragItem, session: UIDragSession) -> UITargetedDragPreview? {
        guard let view, let lifted, !lifted.rect.isEmpty else { return nil }
        let target = UIDragPreviewTarget(container: view, center: CGPoint(x: lifted.rect.midX, y: lifted.rect.midY)), params = UIDragPreviewParameters()
        if let d = lifted.decoration {
            guard let picture = view.picture(d.size, d.draw) else { return nil }
            let image = UIImageView(image: UIImage(cgImage: picture, scale: view.contentScaleFactor, orientation: .up))
            image.frame = CGRect(origin: .zero, size: d.size)
            params.backgroundColor = .clear
            return UITargetedDragPreview(view: image, parameters: params, target: target)
        }
        guard let snap = view.resizableSnapshotView(from: lifted.rect, afterScreenUpdates: false, withCapInsets: .zero) else { return nil }
        snap.frame = CGRect(origin: .zero, size: lifted.rect.size)
        params.visiblePath = UIBezierPath(roundedRect: snap.bounds, cornerRadius: 12)
        return UITargetedDragPreview(view: snap, parameters: params, target: target)
    }

    // MARK: Target

    func dropInteraction(_ interaction: UIDropInteraction, canHandle session: UIDropSession) -> Bool {
        guard let view else { return false }
        let e = DragAndDropEvent(session.location(in: view), session)
        if !interestedTargets.isEmpty { rootDragAndDropNode.onEnded(e); interestedTargets = [] }
        let accepted = rootDragAndDropNode.acceptDragAndDropTransfer(e)
        for t in interestedTargets { t.onStarted(e) }
        return accepted
    }
    func dropInteraction(_ interaction: UIDropInteraction, sessionDidEnter session: UIDropSession) {
        guard let view else { return }
        rootDragAndDropNode.onEntered(DragAndDropEvent(session.location(in: view), session))
    }
    func dropInteraction(_ interaction: UIDropInteraction, sessionDidUpdate session: UIDropSession) -> UIDropProposal {
        guard let view else { return UIDropProposal(operation: .cancel) }
        rootDragAndDropNode.onMoved(DragAndDropEvent(session.location(in: view), session))
        return UIDropProposal(operation: !rootDragAndDropNode.hasEligibleDropTarget ? .forbidden : (session.localDragSession != nil ? .move : .copy))
    }
    func dropInteraction(_ interaction: UIDropInteraction, sessionDidExit session: UIDropSession) {
        guard let view else { return }
        rootDragAndDropNode.onExited(DragAndDropEvent(session.location(in: view), session))
    }
    func dropInteraction(_ interaction: UIDropInteraction, performDrop session: UIDropSession) {
        guard let view else { return }
        _ = rootDragAndDropNode.onDrop(DragAndDropEvent(session.location(in: view), session))
    }
    func dropInteraction(_ interaction: UIDropInteraction, sessionDidEnd session: UIDropSession) {
        guard let view else { return }
        rootDragAndDropNode.onEnded(DragAndDropEvent(session.location(in: view), session))
        interestedTargets = []
    }
}
#endif
#endif
