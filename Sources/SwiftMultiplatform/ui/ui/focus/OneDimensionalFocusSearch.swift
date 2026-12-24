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
// Modified for SwiftMultiplatform: translated to Swift. Beyond-bounds search of lazy lists is replaced by their one composed line past each end.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

extension FocusTargetNode {
    func oneDimensionalFocusSearch(_ direction: FocusDirection, _ onFound: (FocusTargetNode) -> Bool) -> Bool {
        direction == .next ? forwardFocusSearch(onFound) : backwardFocusSearch(onFound)
    }

    private func forwardFocusSearch(_ onFound: (FocusTargetNode) -> Bool) -> Bool {
        let state = searchState
        if state.hasFocus && !state.isFocused {
            guard let child = activeChild else { return false }
            return child.forwardFocusSearch(onFound) || searchChildren(child, .next, onFound)
        }
        if state.isFocused { return pickChildForForwardSearch(onFound) }
        return searchProperties.canFocus ? onFound(self) : pickChildForForwardSearch(onFound)
    }

    private func backwardFocusSearch(_ onFound: (FocusTargetNode) -> Bool) -> Bool {
        let state = searchState
        if state.hasFocus && !state.isFocused {
            guard let child = activeChild else { return false }
            let s = child.searchState
            if s.isFocused { return searchChildren(child, .previous, onFound) }
            return child.backwardFocusSearch(onFound) || searchChildren(child, .previous, onFound) || (child.searchProperties.canFocus && onFound(child))
        }
        if state.isFocused { return pickChildForBackwardSearch(onFound) }
        return pickChildForBackwardSearch(onFound) || (searchProperties.canFocus ? onFound(self) : false)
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
        if direction == .next || !searchProperties.canFocus || virtualRoot != nil { return false }
        return onFound(self)
    }

    private func pickChildForForwardSearch(_ onFound: (FocusTargetNode) -> Bool) -> Bool {
        focusChildren.contains { $0.forwardFocusSearch(onFound) }
    }
    private func pickChildForBackwardSearch(_ onFound: (FocusTargetNode) -> Bool) -> Bool {
        focusChildren.reversed().contains { $0.backwardFocusSearch(onFound) }
    }
}
#endif
