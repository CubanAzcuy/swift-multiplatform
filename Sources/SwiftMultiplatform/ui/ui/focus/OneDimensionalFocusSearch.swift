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
// Modified for SwiftMultiplatform: translated to Swift. Lazy lists have no focus group of their own, so the lists to search beyond are those between the focused child and the searching node.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

extension FocusTargetNode {
    func oneDimensionalFocusSearch(_ direction: FocusDirection, _ onFound: (FocusTargetNode) -> Bool) -> Bool {
        direction == .next ? forwardFocusSearch(onFound) : backwardFocusSearch(onFound)
    }

    private func forwardFocusSearch(_ onFound: (FocusTargetNode) -> Bool) -> Bool {
        let state = searchState
        if state.hasFocus && !state.isFocused {
            guard let child = activeChild else { return false }
            return child.forwardFocusSearch(onFound) || generateAndSearchChildren(child, .next, onFound)
        }
        if state.isFocused { return pickChildForForwardSearch(onFound) }
        return canFocus ? onFound(self) : pickChildForForwardSearch(onFound)
    }

    private func backwardFocusSearch(_ onFound: (FocusTargetNode) -> Bool) -> Bool {
        let state = searchState
        if state.hasFocus && !state.isFocused {
            guard let child = activeChild else { return false }
            let s = child.searchState
            if s.isFocused { return generateAndSearchChildren(child, .previous, onFound) }
            return child.backwardFocusSearch(onFound) || generateAndSearchChildren(child, .previous, onFound) || (child.canFocus && onFound(child))
        }
        if state.isFocused { return pickChildForBackwardSearch(onFound) }
        return pickChildForBackwardSearch(onFound) || (canFocus ? onFound(self) : false)
    }

    private func generateAndSearchChildren(_ focused: FocusTargetNode, _ direction: FocusDirection, _ onFound: (FocusTargetNode) -> Bool) -> Bool {
        if searchBeyondBounds(of: focused, direction, { list in searchChildren(focused, direction, within: list, onFound) }) { return true }
        return searchChildren(focused, direction, within: nil, onFound)
    }

    private func searchChildren(_ focused: FocusTargetNode, _ direction: FocusDirection, within list: LayoutNode?, _ onFound: (FocusTargetNode) -> Bool) -> Bool {
        let children = focusChildren(within: list)
        if let i = children.firstIndex(where: { $0 === focused }) {
            if direction == .next {
                for child in children[(i + 1)...] where child.forwardFocusSearch(onFound) { return true }
            } else {
                for child in children[..<i].reversed() where child.backwardFocusSearch(onFound) { return true }
            }
        }
        if list != nil || direction == .next || !canFocus || virtualRoots != nil { return false }
        return onFound(self)
    }

    func focusChildren(within list: LayoutNode?) -> [FocusTargetNode] {
        guard let list else { return focusChildren }
        return focusChildren.filter { $0.owner?.isDescendant(of: list) == true }
    }

    /// Goes through the lazy lists around `focused`, inside this node, from the inside out: what each shows, then item by item past it.
    func searchBeyondBounds(of focused: FocusTargetNode, _ direction: FocusDirection, _ search: (LayoutNode) -> Bool) -> Bool {
        let way: BeyondBoundsLayoutDirection
        switch direction {
        case .up: way = .above
        case .down: way = .below
        case .left: way = .left
        case .right: way = .right
        case .next: way = .after
        case .previous: way = .before
        default: return false
        }
        let top = owner
        var n = focused.owner?.isOverlay == true ? nil : focused.owner?.parent
        while let x = n {
            if let l = x.beyondBoundsLayout {
                if search(x) { return true }
                let before = focused.focusOwner?.focused
                if l.layout(way, { (scope) -> Bool? in
                    if focused.focusOwner?.focused !== before { return true }      // an item took the focus itself
                    let found = search(x)
                    return found || !scope.hasMoreContent ? found : nil
                }) == true { return true }
            }
            if x === top || x.isOverlay { break }
            n = x.parent
        }
        return false
    }

    private func pickChildForForwardSearch(_ onFound: (FocusTargetNode) -> Bool) -> Bool {
        focusChildren.contains { $0.forwardFocusSearch(onFound) }
    }
    private func pickChildForBackwardSearch(_ onFound: (FocusTargetNode) -> Bool) -> Bool {
        focusChildren.reversed().contains { $0.backwardFocusSearch(onFound) }
    }
}
#endif
