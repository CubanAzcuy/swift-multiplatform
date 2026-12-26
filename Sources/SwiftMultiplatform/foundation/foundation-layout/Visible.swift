/*
 * Copyright 2025 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. What isn't placed is left out of semantics and focus by the tree itself.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Modifier {
    /// Hides the content while it keeps its size and its state.
    __consuming func visible(_ visible: Bool) -> Modifier { then(VisibilityElement(visible: visible)) }
}

private struct VisibilityElement: ModifierNodeElement {
    let visible: Bool
    func create() -> VisibilityNode { let n = VisibilityNode(); n.visible = visible; return n }
    func update(_ node: VisibilityNode) {
        if node.visible != visible { node.visible = visible; node.owner?.requestLayout() }
    }
}

private final class VisibilityNode: ModifierNode, LayoutModifierNode {
    var visible = true
    func measure(_ measurable: Measurable, _ c: Constraints) -> MeasureResult {
        let p = measurable.measure(c), visible = visible
        return layout(p.width, p.height) { _ in if visible { p.place(x: 0, y: 0) } }
    }
}
#endif
