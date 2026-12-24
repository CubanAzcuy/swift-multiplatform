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
// Modified for SwiftMultiplatform: translated to Swift. DragAndDropEvent and DragAndDropTransferData are in the file of each platform.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's DragAndDropStartTransferScope: starts the transfer of a drag.
public protocol DragAndDropStartTransferScope {
    /// Starts the drag with what it carries. `decorationSize` and `drawDragDecoration` are the picture under the finger.
    /// False when it couldn't start.
    @discardableResult
    func startDragAndDropTransfer(_ transferData: DragAndDropTransferData, decorationSize: CGSize,
                                  drawDragDecoration: @escaping (DrawScope) -> Void) -> Bool
}

/// Compose's DragAndDropTarget.
public protocol DragAndDropTarget: AnyObject {
    /// Something was dropped here. True when it was taken.
    func onDrop(_ event: DragAndDropEvent) -> Bool
    /// A drag began that this target takes part in.
    func onStarted(_ event: DragAndDropEvent)
    func onEntered(_ event: DragAndDropEvent)
    func onMoved(_ event: DragAndDropEvent)
    func onExited(_ event: DragAndDropEvent)
    /// The drag changed in another way than by moving, its keys for one.
    func onChanged(_ event: DragAndDropEvent)
    /// The drag is over, dropped or not.
    func onEnded(_ event: DragAndDropEvent)
}
public extension DragAndDropTarget {
    func onStarted(_ event: DragAndDropEvent) {}
    func onEntered(_ event: DragAndDropEvent) {}
    func onMoved(_ event: DragAndDropEvent) {}
    func onExited(_ event: DragAndDropEvent) {}
    func onChanged(_ event: DragAndDropEvent) {}
    func onEnded(_ event: DragAndDropEvent) {}
}
#endif
