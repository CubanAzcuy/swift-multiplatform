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
        searchChildren(focused, direction, onFound) || searchBeyondBounds(direction) { searchChildren(focused, direction, onFound) }
    }

    private func searchChildren(_ focused: FocusTargetNode, _ direction: FocusDirection, _ onFound: (FocusTargetNode) -> Bool) -> Bool {
        let children = focusChildren
        if let i = children.firstIndex(where: { $0 === focused }) {
            if direction == .next {
                for child in children[(i + 1)...] where child.forwardFocusSearch(onFound) { return true }
            } else {
                for child in children[..<i].reversed() where child.backwardFocusSearch(onFound) { return true }
            }
        }
        if direction == .next || !canFocus || virtualRoots != nil { return false }
        return onFound(self)
    }

    /// The nearest list this target lies in; a list's own focus group, last in its chain, lies in it too.
    private var beyondBoundsLayoutParent: BeyondBoundsLayout? {
        guard virtualRoots == nil, let node = owner else { return nil }
        if let l = node.beyondBoundsLayout, node.focusTargetsInChain.last === self { return l }
        var n = node.isOverlay ? nil : node.parent
        while let x = n {
            if let l = x.beyondBoundsLayout { return l }
            n = x.isOverlay ? nil : x.parent
        }
        return nil
    }

    /// BeyondBoundsLayout.kt: more items, one by one, while `search` finds nothing. Only by the outermost target in a list.
    func searchBeyondBounds(_ direction: FocusDirection, _ search: () -> Bool) -> Bool {
        guard let list = beyondBoundsLayoutParent, focusParent?.beyondBoundsLayoutParent !== list else { return false }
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
        let before = focusOwner?.focused
        return list.layout(way) { (scope) -> Bool? in
            if focusOwner?.focused !== before { return true }      // an item took the focus itself
            let found = search()
            return found || !scope.hasMoreContent ? found : nil
        } ?? false
    }

    private func pickChildForForwardSearch(_ onFound: (FocusTargetNode) -> Bool) -> Bool {
        focusChildren.contains { $0.forwardFocusSearch(onFound) }
    }
    private func pickChildForBackwardSearch(_ onFound: (FocusTargetNode) -> Bool) -> Bool {
        focusChildren.reversed().contains { $0.backwardFocusSearch(onFound) }
    }
}
#endif
