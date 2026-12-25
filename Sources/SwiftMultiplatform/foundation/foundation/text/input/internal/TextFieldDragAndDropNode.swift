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
// Modified for SwiftMultiplatform: translated to Swift. A target for both fields to add, and what paste and drop share.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What a text field gives its drop target.
protocol TextFieldDropHost: AnyObject {
    /// The node the receivers are looked for around.
    var dropNode: LayoutNode? { get }
    var dropEditable: Bool { get }
    var dropInteractions: MutableInteractionSource? { get }
    /// The drag is over the field, at `positionInRoot`: the cursor goes there. Nil: it left.
    func dropMoved(_ positionInRoot: CGPoint?)
    /// Takes the place of the selection.
    func dropInsert(_ text: String)
}

/// Text dragged onto a field goes in at the cursor, which follows the drag; `contentReceiver`s around the field get all
/// that comes first.
final class TextFieldDropTarget: DragAndDropTarget {
    weak var host: TextFieldDropHost?
    private var dragEnter: DragAndDropHoverInteraction.Enter?
    private var configuration: ReceiveContentConfiguration? { host?.dropNode?.receiveContentConfiguration() }

    func shouldStart(_ event: DragAndDropEvent) -> Bool {
        guard let host, host.dropEditable else { return false }
        // With a receiver any kind may come, else only text.
        if configuration != nil { return true }
        #if canImport(UIKit)
        #if os(tvOS)
        return false
        #else
        return event.hasItems(conformingTo: .text)
        #endif
        #else
        return event.clipDescription?.hasMimeType("text/*") == true
        #endif
    }
    func onEntered(_ event: DragAndDropEvent) {
        let enter = DragAndDropHoverInteraction.Enter()
        dragEnter = enter
        host?.dropInteractions?.tryEmit(enter)
        configuration?.receiveContentListener.onDragEnter()
    }
    func onMoved(_ event: DragAndDropEvent) { host?.dropMoved(event.positionInRoot) }
    func onDrop(_ event: DragAndDropEvent) -> Bool {
        emitDragExit()
        guard let host, let content = event.toTransferableContent() else { return false }
        if configuration != nil { dragAndDropRequestPermission(event) }
        receiveContent(configuration, content) { [weak host] in host?.dropInsert($0) }
        return true
    }
    func onExited(_ event: DragAndDropEvent) {
        emitDragExit()
        configuration?.receiveContentListener.onDragExit()
    }
    func onEnded(_ event: DragAndDropEvent) { emitDragExit() }
    private func emitDragExit() {
        host?.dropMoved(nil)
        if let dragEnter { host?.dropInteractions?.tryEmit(DragAndDropHoverInteraction.Exit(dragEnter)); self.dragEnter = nil }
    }
}

/// Gives `content` to the receivers around a field; the text of what they leave goes to `insert`.
func receiveContent(_ configuration: ReceiveContentConfiguration?, _ content: TransferableContent, _ insert: @escaping (String) -> Void) {
    var rest: TransferableContent? = content
    if let configuration { rest = configuration.receiveContentListener.onReceive(content) }
    guard let entry = rest?.clipEntry else { return }
    #if canImport(UIKit)
    // The items load later; the loading has to start now, while the drop or the paste lets them be read.
    let group = DispatchGroup(), providers = entry.itemProviders
    var texts = [String?](repeating: nil, count: providers.count)
    let lock = NSLock()
    for (i, p) in providers.enumerated() where p.canLoadObject(ofClass: NSString.self) {
        group.enter()
        _ = p.loadObject(ofClass: NSString.self) { s, _ in lock.lock(); texts[i] = s as? String; lock.unlock(); group.leave() }
    }
    group.notify(queue: .main) {
        let all = texts.compactMap { $0 }
        if !all.isEmpty { insert(all.joined(separator: "\n")) }
    }
    #else
    if let text = entry.readPlainText() { insert(text) }
    #endif
}

extension LayoutNode {
    /// The nearest `contentReceiver` around this node.
    func receiveContentConfiguration() -> ReceiveContentConfiguration? {
        var node: LayoutNode? = self
        while let n = node {
            for case let r as ReceiveContentNode in n.allModifierNodes.reversed() { return r.configuration }
            node = n.parent
        }
        return nil
    }
}
#endif
