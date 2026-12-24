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
// Modified for SwiftMultiplatform: translated to Swift. The view's listener and the shadow are in Kotlin (ui/draganddrop/ComposeDragShadowBuilder.android.kt).
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

final class AndroidDragAndDropManager: DragAndDropManager {
    private unowned let view: ComposeView
    private lazy var rootDragAndDropNode = DragAndDropNode(root: self) { [unowned view] in view.overlayNodes.reversed() + [view.rootNode] }
    private var interestedTargets: [DragAndDropNode] = []
    init(_ view: ComposeView) { self.view = view }

    let isRequestDragAndDropTransferRequired = true

    /// What the running drag gave its own app.
    nonisolated(unsafe) private static var localState: Any?

    final class Scope: DragAndDropStartTransferScope {
        let view: ComposeView
        fileprivate(set) var isTransferStarted = false
        init(_ view: ComposeView) { self.view = view }
        func startDragAndDropTransfer(_ transferData: DragAndDropTransferData, decorationSize: CGSize, drawDragDecoration: @escaping (DrawScope) -> Void) -> Bool {
            let s = view.scale, w = Int((decorationSize.width * s).rounded(.up)), h = Int((decorationSize.height * s).rounded(.up))
            guard let image = ImageBitmap(width: max(w, 1), height: max(h, 1)) else { return false }
            CanvasDrawScope().draw(Density(density: s), .ltr, Canvas(image), decorationSize, drawDragDecoration)
            return start(transferData, image)
        }
        func start(_ transferData: DragAndDropTransferData, _ shadow: ImageBitmap) -> Bool {
            AndroidDragAndDropManager.localState = transferData.localState
            isTransferStarted = view.startDrag(shadow.id, transferData.clipData.encoded, Int32(truncatingIfNeeded: transferData.flags))
            return isTransferStarted
        }
    }

    func requestDragAndDropTransfer(_ node: DragAndDropNode, _ offset: CGPoint?) {
        let scope = Scope(view)
        node.startDragAndDropTransfer(scope, offset) { scope.isTransferStarted }
    }

    /// `action` is DragEvent's ACTION_DRAG_…; `clip` has the things themselves only with a drop. `local`: from this app.
    func onDrag(_ action: Int32, _ position: CGPoint, _ clip: ClipData?, local: Bool) -> Bool {
        let event = DragAndDropEvent(position, clip?.description, action == 3 ? clip : nil, local ? Self.localState : nil)
        switch action {
        case 1:
            let accepted = rootDragAndDropNode.acceptDragAndDropTransfer(event)
            for t in interestedTargets { t.onStarted(event) }
            return accepted
        case 3: return rootDragAndDropNode.onDrop(event)
        case 5: rootDragAndDropNode.onEntered(event)
        case 2: rootDragAndDropNode.onMoved(event)
        case 6: rootDragAndDropNode.onExited(event)
        case 4:
            rootDragAndDropNode.onEnded(event)
            interestedTargets = []
            if local { Self.localState = nil }
        default: break
        }
        return false
    }
    func registerTargetInterest(_ target: DragAndDropNode) { if !isInterestedTarget(target) { interestedTargets.append(target) } }
    func isInterestedTarget(_ target: DragAndDropNode) -> Bool { interestedTargets.contains { $0 === target } }
}
#endif
