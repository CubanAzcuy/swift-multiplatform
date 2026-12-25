/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift: what an app can ask of a node. The walks over the chain are in LayoutNode.swift, as our nodes are lists.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension ModifierNode {
    /// Only while the node is attached.
    func requireDensity() -> Density { LocalDensity.value(in: requireLayoutNode().compositionLocals) }
    func requireLayoutDirection() -> LayoutDirection { requireLayoutNode().layoutDirection }
    internal func requireLayoutNode() -> LayoutNode {
        guard let owner else { preconditionFailure("Cannot obtain the layout node. Is the ModifierNode attached?") }
        return owner
    }

    /// Compose's `requireView()`: the view the node is drawn in. A UIView on Apple's systems.
    func requireView() -> ComposeView {
        guard let v = requireLayoutNode().rootOwner as? ComposeView else { preconditionFailure("The ModifierNode isn't in a ComposeView.") }
        return v
    }
    /// Compose's `dispatchDraw(scope)`: what the node, or each of its delegates, draws, drawn into `scope`.
    func dispatchDraw(_ scope: ContentDrawScope) {
        for d in drawNodes { d.draw(scope) }
    }
    /// Compose's `requestAutofill()`: asks the autofill service what it has for this node. On Apple's systems nothing asks
    /// for that: the keyboard offers what fits a text field itself.
    func requestAutofill() {
        #if os(Android) || os(Linux)
        let node = requireLayoutNode()
        guard let view = node.rootOwner as? ComposeView else { return }
        let px = PixelGrid.scale, r = node.shownRect(node.frame, upTo: nil)
        view.ime(.autofillRequest, Int(node.semanticsId), Int(r.minX * px), Int(r.minY * px),
                 Int(min(r.width * px, 32767)) << 16 | Int(min(r.height * px, 65535)))
        #endif
    }
    /// Compose's `requireGraphicsContext()`: makes graphics layers that outlive a composition.
    func requireGraphicsContext() -> any GraphicsContext { LocalGraphicsContext.value(in: requireLayoutNode().compositionLocals) }
    /// Compose's `dispatchOnScrollChanged`: something here scrolled by other means than a layout, so whoever listens for positions
    /// hears of them again.
    func dispatchOnScrollChanged(_ delta: CGPoint) { requireLayoutNode().rootOwner?.positionWatch.layerMoved() }
    /// Measures and draws everything from here down again.
    func invalidateSubtree() {
        invalidateMeasurementForSubtree()
        invalidateDrawForSubtree()
    }
    func invalidateMeasurementForSubtree() {
        guard isAttached, let owner else { return }
        owner.forEachInSubtree { $0.requestLayout() }
    }
    func invalidateDrawForSubtree() {
        guard isAttached, let owner else { return }
        owner.forEachInSubtree { $0.invalidateAllDrawing() }
    }
}

extension LayoutNode {
    func forEachInSubtree(_ block: (LayoutNode) -> Void) {
        block(self)
        for c in children { c.forEachInSubtree(block) }
    }
}
#endif
