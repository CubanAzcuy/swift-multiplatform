/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. The size comes from the list around the node, so the modifiers need no scope; LazyItemScope's
// `animateItem` is in LazyItemAnimation.swift.
#if canImport(UIKit) || os(Android) || os(Linux)
#if canImport(UIKit)
import Foundation
#else
import SwiftMultiplatformFoundation
#endif

public extension Modifier {
    /// Compose's `fillParentMaxSize`: as large as the lazy list around this item, without its content padding.
    __consuming func fillParentMaxSize(_ fraction: CGFloat = 1) -> Modifier { then(ParentSizeElement(fraction: fraction, width: true, height: true)) }
    __consuming func fillParentMaxWidth(_ fraction: CGFloat = 1) -> Modifier { then(ParentSizeElement(fraction: fraction, width: true, height: false)) }
    __consuming func fillParentMaxHeight(_ fraction: CGFloat = 1) -> Modifier { then(ParentSizeElement(fraction: fraction, width: false, height: true)) }
}

private struct ParentSizeElement: ModifierNodeElement {
    let fraction: CGFloat, width: Bool, height: Bool
    func create() -> ParentSizeNode { ParentSizeNode(self) }
    func update(_ node: ParentSizeNode) { node.element = self; node.owner?.requestLayout() }
}

private final class ParentSizeNode: ModifierNode, LayoutModifierNode {
    var element: ParentSizeElement
    init(_ e: ParentSizeElement) { element = e }

    func measure(_ measurable: Measurable, _ constraints: Constraints) -> MeasureResult {
        var node = owner
        while let n = node, n.lazyItemOf == nil { node = n.parent }
        let parent = node?.lazyItemOf?.parentSize.value ?? CGSize(width: CGFloat.infinity, height: .infinity)
        var c = constraints
        if element.width, parent.width.isFinite { c.minW = PixelGrid.round(parent.width * element.fraction); c.maxW = c.minW }
        if element.height, parent.height.isFinite { c.minH = PixelGrid.round(parent.height * element.fraction); c.maxH = c.minH }
        let placeable = measurable.measure(c)
        return layout(placeable.width, placeable.height) { _ in placeable.place(x: 0, y: 0) }
    }
}
#endif
