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
// Modified for SwiftMultiplatform: translated to Swift, with the search of spatial/RectManager.kt. Points instead of pixels.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension ModifierNode {
    /// Focuses what lies in the rectangle, given in the root's coordinates: the least deep target inside this element. False when the focused one lies there already.
    @discardableResult
    func requestFocusForChildInRootBounds(left: CGFloat, top: CGFloat, right: CGFloat, bottom: CGFloat) -> Bool {
        let container = requireLayoutNode(), rect = CGRect(x: left, y: top, width: right - left, height: bottom - top)
        var best: (target: FocusTargetNode, depth: Int)?, blocked = false
        func visit(_ n: LayoutNode, _ depth: Int) {
            guard !blocked, n.isPlaced else { return }
            if depth > 0, let t = n.allModifierNodes.first(where: { $0 is FocusTargetNode }) as? FocusTargetNode,
               n.elementRect(n.chainIndex(of: t)).intersects(rect) {
                if t.focusOwner?.focused === t { blocked = true; return }
                if best == nil || depth < best!.depth { best = (t, depth) }
            }
            for c in n.children { visit(c, depth + 1) }
        }
        // The container itself, focused and in the rectangle, is reason enough to leave the focus (findFocusableNodeFromRect).
        if let f = container.allModifierNodes.first(where: { $0 is FocusTargetNode }) as? FocusTargetNode,
           f.focusOwner?.focused === f, container.elementRect(container.chainIndex(of: f)).intersects(rect) { return false }
        visit(container, 0)
        return !blocked && best?.target.requestFocus() ?? false
    }
    /// The same with a rectangle in this element's own coordinates.
    @discardableResult
    func requestFocusForChildInLocalBounds(left: CGFloat, top: CGFloat, right: CGFloat, bottom: CGFloat) -> Bool {
        let o = requireLayoutCoordinates().positionInRoot
        return requestFocusForChildInRootBounds(left: o.x + left, top: o.y + top, right: o.x + right, bottom: o.y + bottom)
    }
}
#endif
