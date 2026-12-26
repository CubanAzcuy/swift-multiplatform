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

public extension Modifier {
    /// Compose's `contentReceiver`: content that is dropped here, or pasted or typed into a text field inside, goes to the listener.
    /// Of several receivers around each other the inner one gets it first, and the next gets what that one leaves.
    __consuming func contentReceiver(_ receiveContentListener: ReceiveContentListener) -> Modifier {
        then(ReceiveContentElement(listener: receiveContentListener, id: ObjectIdentifier(receiveContentListener)))
    }
    /// The same with only `onReceive`.
    __consuming func contentReceiver(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                         _ onReceive: @escaping (TransferableContent) -> TransferableContent?) -> Modifier {
        let l = memoLambda(file, line, column, onReceive)
        return then(ReceiveContentElement(listener: LambdaListener(l), id: ObjectIdentifier(l)))
    }
}

private final class LambdaListener: ReceiveContentListener {
    let l: LambdaBox<(TransferableContent) -> TransferableContent?>
    init(_ l: LambdaBox<(TransferableContent) -> TransferableContent?>) { self.l = l }
    func onReceive(_ transferableContent: TransferableContent) -> TransferableContent? { l.fn(transferableContent) }
}

private struct ReceiveContentElement: ModifierNodeElement {
    let listener: ReceiveContentListener, id: ObjectIdentifier
    static func == (a: Self, b: Self) -> Bool { a.id == b.id }
    func create() -> ReceiveContentNode { ReceiveContentNode(listener) }
    func update(_ n: ReceiveContentNode) { n.receiveContentListener = listener }
    func inspectableProperties(_ info: inout InspectorInfo) { info.name = "receiveContent" }
}

final class ReceiveContentNode: DelegatingNode, ModifierLocalModifierNode {
    var receiveContentListener: ReceiveContentListener
    var providedLocals: [ObjectIdentifier: Any] = [:]
    /// What the text fields inside and the drop target give content to.
    private(set) var configuration: ReceiveContentConfiguration?
    init(_ listener: ReceiveContentListener) {
        receiveContentListener = listener
        super.init()
        let configuration = DynamicReceiveContentConfiguration(self)
        self.configuration = configuration
        provide(ModifierLocalReceiveContent, configuration)
        let n: ModifierNode = ReceiveContentDragAndDropNode(configuration) { dragAndDropRequestPermission($0) }
        delegate(n)
    }
}
#endif
