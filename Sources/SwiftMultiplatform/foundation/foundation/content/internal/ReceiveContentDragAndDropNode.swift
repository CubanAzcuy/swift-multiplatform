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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

func ReceiveContentDragAndDropNode(_ receiveContentConfiguration: ReceiveContentConfiguration,
                                   dragAndDropRequestPermission: @escaping (DragAndDropEvent) -> Void) -> ModifierNode & DragAndDropTargetModifierNode {
    // Any drag may come: the kinds of what the receivers around it take aren't known.
    dragAndDropTargetModifierNode(shouldStartDragAndDrop: { _ in true }, target: Target(receiveContentConfiguration, dragAndDropRequestPermission))
}

private final class Target: DragAndDropTarget {
    let configuration: ReceiveContentConfiguration, requestPermission: (DragAndDropEvent) -> Void
    init(_ c: ReceiveContentConfiguration, _ r: @escaping (DragAndDropEvent) -> Void) { configuration = c; requestPermission = r }
    func onStarted(_ event: DragAndDropEvent) { configuration.receiveContentListener.onDragStart() }
    func onEnded(_ event: DragAndDropEvent) { configuration.receiveContentListener.onDragEnd() }
    func onEntered(_ event: DragAndDropEvent) { configuration.receiveContentListener.onDragEnter() }
    func onExited(_ event: DragAndDropEvent) { configuration.receiveContentListener.onDragExit() }
    func onDrop(_ event: DragAndDropEvent) -> Bool {
        requestPermission(event)
        guard let content = event.toTransferableContent() else { return false }
        return configuration.onCommitContent(content)
    }
}

extension DragAndDropEvent {
    func toTransferableContent() -> TransferableContent? {
#if canImport(UIKit)
        let entry = ClipEntry(itemProviders)
#else
        guard let clipData else { return nil }
        let entry = ClipEntry(clipData)
#endif
        return TransferableContent(clipEntry: entry, clipMetadata: entry.clipMetadata, source: .dragAndDrop)
    }
}
#endif
