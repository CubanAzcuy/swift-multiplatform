/*
 * Copyright 2023 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     https://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift. One element with or without a picture of your own.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What finds out that a drag begins; `request` starts it at a place in the node.
typealias DragAndDropStartDetector = @PointerInputActor (PointerInputScope, _ request: @escaping (CGPoint?) -> Void) async throws -> Void

public extension Modifier {
    /// Compose's `dragAndDropSource { offset in DragAndDropTransferData? }`: a long press (or dragging with the mouse) lifts what is
    /// here and drags it. `offset` is where it was pressed; nil starts nothing. The picture under the finger is the content itself.
    __consuming func dragAndDropSource(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                           transferData: @escaping (CGPoint) -> DragAndDropTransferData?) -> Modifier {
        then(DragAndDropSourceElement(drawDragDecoration: nil, transferData: memoLambda(file, line, column, transferData)))
    }

    /// The same with a picture of your own under the finger, as large as what is here.
    __consuming func dragAndDropSource(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                           drawDragDecoration: @escaping (DrawScope) -> Void,
                           transferData: @escaping (CGPoint) -> DragAndDropTransferData?) -> Modifier {
        then(DragAndDropSourceElement(drawDragDecoration: memoLambda(file, line, column, drawDragDecoration),
                                      transferData: memoLambda(file, line, column &+ 10_000, transferData)))
    }
}

private struct DragAndDropSourceElement: ModifierNodeElement {
    let drawDragDecoration: LambdaBox<(DrawScope) -> Void>?
    let transferData: LambdaBox<(CGPoint) -> DragAndDropTransferData?>
    static func == (a: Self, b: Self) -> Bool { a.drawDragDecoration === b.drawDragDecoration && a.transferData === b.transferData }
    func create() -> DragAndDropSourceNode { DragAndDropSourceNode(drawDragDecoration, transferData) }
    func update(_ n: DragAndDropSourceNode) { n.drawDragDecoration = drawDragDecoration; n.transferData = transferData }
    func inspectableProperties(_ info: inout InspectorInfo) {
        info.name = drawDragDecoration == nil ? "dragSourceWithDefaultPainter" : "dragSource"
        info.properties.append(("drawDragDecoration", drawDragDecoration as Any)); info.properties.append(("transferData", transferData))
    }
}

final class DragAndDropSourceNode: DelegatingNode, MeasuredSizeAwareModifierNode {
    var drawDragDecoration: LambdaBox<(DrawScope) -> Void>? { didSet { if (oldValue == nil) != (drawDragDecoration == nil) { updateShadow() } } }
    var transferData: LambdaBox<(CGPoint) -> DragAndDropTransferData?>
    private var size = CGSize.zero
    private var source: (ModifierNode & DragAndDropSourceModifierNode)!
    private var inputModifierNode: ModifierNode?
    private var shadow: CacheDrawScopeDragShadowCallback?

    init(_ draw: LambdaBox<(DrawScope) -> Void>?, _ data: LambdaBox<(CGPoint) -> DragAndDropTransferData?>) {
        drawDragDecoration = draw; transferData = data
        super.init()
        source = dragAndDropSourceModifierNode { [unowned self] scope, offset in
            guard let data = transferData.fn(offset ?? CGPoint(x: CGFloat.nan, y: .nan)) else { return }
            if let d = drawDragDecoration { scope.startDragAndDropTransfer(data, decorationSize: size, drawDragDecoration: d.fn) }
            else { shadow?.start(scope, data) }
        }
        let n: ModifierNode = source
        delegate(n)
        updateShadow()
    }
    private func updateShadow() {
        if let s = shadow { undelegate(s); shadow = nil }
        if drawDragDecoration == nil { shadow = delegate(CacheDrawScopeDragShadowCallback()) }
    }
    override func onAttach() {
        guard source.isRequestDragAndDropTransferRequired, inputModifierNode == nil else { return }
        inputModifierNode = delegate(SuspendingPointerInputNode(keys: [0]) { [unowned self] input in
            try await DragAndDropSourceDefaults.defaultStartDetector(input) { [weak self] in self?.source.requestDragAndDropTransfer($0) }
        })
    }
    override func onDetach() {
        if let n = inputModifierNode { undelegate(n); inputModifierNode = nil }
    }
    func onRemeasured(_ size: CGSize) { self.size = size }
}
#endif
