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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

enum DragAndDropSourceDefaults {
    /// The mouse drags at once, a finger after a long press.
    static let defaultStartDetector: DragAndDropStartDetector = { input, request in
        try await input.awaitEachGesture { scope in
            let down = try await scope.awaitFirstDown(requireUnconsumed: false, pass: .initial)
            if down.type == .mouse {
                guard try await scope.awaitTouchSlopOrCancellation(down.id, { change, _ in change.consume() }) != nil else { return }
                request(down.position)
            } else {
                guard try await scope.awaitLongPressOrCancellation(down.id) != nil else { return }
                request(down.position)
                try await scope.consumeUntilUp()
            }
        }
    }
}

/// Keeps what the node draws in a layer, which is the picture under the finger.
final class CacheDrawScopeDragShadowCallback: ModifierNode, DrawModifierNode {
    private var graphicsLayer = GraphicsLayer()
    /// A list uses a row's nodes again.
    override func onAttach() { if graphicsLayer.isReleased { graphicsLayer = GraphicsLayer() } }
    func draw(_ scope: ContentDrawScope) {
        graphicsLayer.record(scope) { _ in scope.drawContent() }
        scope.drawLayer(graphicsLayer)
    }
    override func onDetach() { graphicsLayer.release() }
    func start(_ scope: DragAndDropStartTransferScope, _ data: DragAndDropTransferData) {
        guard let picture = graphicsLayer.pictureNow() else { return }
        if let s = scope as? AndroidDragAndDropManager.Scope { _ = s.start(data, picture) }
        else { scope.startDragAndDropTransfer(data, decorationSize: graphicsLayer.size) { $0.drawImage(picture) } }
    }
}
#endif
