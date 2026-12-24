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

/// The listener that a text field or a drop target gives content to.
class ReceiveContentConfiguration {
    let receiveContentListener: ReceiveContentListener
    init(_ l: ReceiveContentListener) { receiveContentListener = l }
    /// True when some of it was used.
    func onCommitContent(_ transferableContent: TransferableContent) -> Bool {
        receiveContentListener.onReceive(transferableContent) !== transferableContent
    }
}

let ModifierLocalReceiveContent = modifierLocalOf { nil as ReceiveContentConfiguration? }

extension ModifierLocalModifierNode {
    func getReceiveContentConfiguration() -> ReceiveContentConfiguration? { isAttached ? current(ModifierLocalReceiveContent) : nil }
}

/// Always the node's newest listener, and after it those around it.
final class DynamicReceiveContentConfiguration: ReceiveContentConfiguration {
    init(_ node: ReceiveContentNode) { super.init(Listener(node)) }

    private final class Listener: ReceiveContentListener {
        private weak var node: ReceiveContentNode?
        /// How many targets the drag is in: this one, and those inside it, which tell of theirs.
        private var nodeEnterCount = 0
        init(_ node: ReceiveContentNode) { self.node = node }
        private var parent: ReceiveContentListener? { node?.getReceiveContentConfiguration()?.receiveContentListener }

        func onDragStart() { nodeEnterCount = 0; node?.receiveContentListener.onDragStart() }
        func onDragEnd() { node?.receiveContentListener.onDragEnd(); nodeEnterCount = 0 }
        func onDragEnter() {
            nodeEnterCount += 1
            if nodeEnterCount == 1 { node?.receiveContentListener.onDragEnter() }
            parent?.onDragEnter()
        }
        func onDragExit() {
            let previous = nodeEnterCount
            nodeEnterCount = max(nodeEnterCount - 1, 0)
            if nodeEnterCount == 0, previous > 0 { node?.receiveContentListener.onDragExit() }
            parent?.onDragExit()
        }
        func onReceive(_ transferableContent: TransferableContent) -> TransferableContent? {
            guard let node, let remaining = node.receiveContentListener.onReceive(transferableContent) else { return nil }
            guard let parent else { return remaining }
            return parent.onReceive(remaining)
        }
    }
}
#endif
