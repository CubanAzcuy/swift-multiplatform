/*
 * Copyright 2021 The Android Open Source Project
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

@available(*, deprecated, message: "Use BringIntoViewModifierNode instead")
public protocol BringIntoViewResponder: AnyObject {
    /// Where the part will be when `bringChildIntoView` is done: what the parents then show.
    func calculateRectForParent(_ localRect: CGRect) -> CGRect
    @MainActor func bringChildIntoView(_ localRect: @escaping () -> CGRect?) async
}

public extension Modifier {
    @available(*, deprecated, message: "Use BringIntoViewModifierNode instead")
    __consuming func bringIntoViewResponder(_ responder: BringIntoViewResponder) -> Modifier {
        then(BringIntoViewResponderElement(responder: responder, rect: { [weak responder] in responder?.calculateRectForParent($0) ?? $0 },
                                           bring: { [weak responder] in await responder?.bringChildIntoView($0) }))
    }
}

/// Holds closures and not the responder: Swift warns about every use of a deprecated type.
struct BringIntoViewResponderElement: ModifierNodeElement {
    let responder: AnyObject, rect: (CGRect) -> CGRect, bring: @MainActor (@escaping () -> CGRect?) async -> Void
    static func == (a: Self, b: Self) -> Bool { a.responder === b.responder }
    func create() -> BringIntoViewResponderNode { BringIntoViewResponderNode(self) }
    func update(_ node: BringIntoViewResponderNode) { node.element = self }
}
final class BringIntoViewResponderNode: ModifierNode, BringIntoViewModifierNode {
    var element: BringIntoViewResponderElement
    init(_ e: BringIntoViewResponderElement) { element = e }

    @MainActor func bringIntoView(_ childCoordinates: LayoutCoordinates, boundsProvider: @escaping () -> CGRect?) async {
        let local: () -> CGRect? = { [weak self] in
            guard let self, self.isAttached, childCoordinates.isAttached, let rect = boundsProvider() else { return nil }
            let at = self.requireLayoutCoordinates().localPositionOf(childCoordinates, .zero)
            return rect.offsetBy(dx: at.x, dy: at.y)
        }
        let e = element
        let own = Task { @MainActor in await e.bring(local) }
        await withTaskCancellationHandler { await bringIntoView { local().map(e.rect) }; await own.value } onCancel: { own.cancel() }
    }
}
#endif
