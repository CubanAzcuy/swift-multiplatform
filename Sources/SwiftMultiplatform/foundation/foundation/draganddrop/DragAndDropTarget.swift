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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Modifier {
    /// Compose's `dragAndDropTarget`: things dragged here can be dropped. `shouldStartDragAndDrop` is asked when a drag begins
    /// whether this target takes part; `target` then hears of it. Remember the target, so that it stays the same one.
    __consuming func dragAndDropTarget(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                           shouldStartDragAndDrop: @escaping (DragAndDropEvent) -> Bool,
                           target: DragAndDropTarget) -> Modifier {
        then(DropTargetElement(shouldStartDragAndDrop: memoLambda(file, line, column, shouldStartDragAndDrop), target: target))
    }
}

private struct DropTargetElement: ModifierNodeElement {
    let shouldStartDragAndDrop: LambdaBox<(DragAndDropEvent) -> Bool>
    let target: DragAndDropTarget
    static func == (a: Self, b: Self) -> Bool { a.target === b.target && a.shouldStartDragAndDrop === b.shouldStartDragAndDrop }
    func create() -> DragAndDropTargetNode { DragAndDropTargetNode(shouldStartDragAndDrop, target) }
    func update(_ n: DragAndDropTargetNode) { n.update(shouldStartDragAndDrop, target) }
    func inspectableProperties(_ info: inout InspectorInfo) {
        info.name = "dropTarget"
        info.properties.append(("target", target)); info.properties.append(("shouldStartDragAndDrop", shouldStartDragAndDrop))
    }
}

private final class DragAndDropTargetNode: DelegatingNode {
    private var shouldStartDragAndDrop: LambdaBox<(DragAndDropEvent) -> Bool>
    private var target: DragAndDropTarget
    private var dragAndDropNode: ModifierNode?
    init(_ should: LambdaBox<(DragAndDropEvent) -> Bool>, _ target: DragAndDropTarget) {
        shouldStartDragAndDrop = should; self.target = target
        super.init()
        createAndAttachDragAndDropModifierNode()
    }
    func update(_ should: LambdaBox<(DragAndDropEvent) -> Bool>, _ target: DragAndDropTarget) {
        shouldStartDragAndDrop = should
        guard target !== self.target else { return }
        if let n = dragAndDropNode { undelegate(n) }
        self.target = target
        createAndAttachDragAndDropModifierNode()
    }
    private func createAndAttachDragAndDropModifierNode() {
        let n: ModifierNode = dragAndDropTargetModifierNode(shouldStartDragAndDrop: { [unowned self] in shouldStartDragAndDrop.fn($0) }, target: target)
        dragAndDropNode = delegate(n)
    }
}
#endif
