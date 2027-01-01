/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. A class of its own for controls that decide themselves when they can be reached (`isReachable`).
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

package class FocusTargetNode: ModifierNode, FocusTargetModifierNode, ObserverModifierNode {
    package var focusability = Focusability.always {
        didSet {
            guard focusability != oldValue, isAttached, let o = focusOwner, o.focused === self, !focusability.canFocus else { return }
            _ = o.clearFocus(forced: true, refreshFocusEvents: true)
        }
    }
    var onFocusChange: ((_ previous: FocusState, _ current: FocusState) -> Void)?
    /// Set on the node a search starts from, which stands for the root of these windows.
    var virtualRoots: [LayoutNode]?
    fileprivate var isProcessingCustomExit = false, isProcessingCustomEnter = false
    /// Which child had the focus last: its key, and its place among those with the same key.
    var previouslyFocusedChild: [Int]?
    var focusRestorationEntry: (() -> Void)?

    /// What the control itself says to being focused, now and when the system's focus engine asks before the first key.
    var isReachable: Bool { true }
    var isReachableForSystem: Bool { isReachable }

    package var focusState: FocusState {
        guard isAttached, let o = focusOwner, let active = o.focused else { return .inactive }
        if active === self { return o.isFocusCaptured ? .captured : .active }
        return isFocusAncestor(of: active) ? .activeParent : .inactive
    }

    /// The modifiers between this target and the one above it, nearest first; those further up are the other one's.
    func fetchFocusProperties(forSystem: Bool = false) -> FocusProperties {
        let p = FocusProperties()
        guard virtualRoots == nil, owner != nil else { p.canFocus = false; return p }
        p.canFocus = forSystem ? focusability != .never && isReachableForSystem : focusability.canFocus && isReachable
        visitSelfAndAncestorsUntilTarget { ($0 as? FocusPropertiesModifierNode)?.applyFocusProperties(p) }
        #if os(tvOS)
        // `focusBlocked` alone counts for everything inside.
        var n = owner
        while let x = n {
            for case let b as FocusBlockNode in x.allModifierNodes where b.blocked() { p.canFocus = false; return p }
            n = x.parent
        }
        #endif
        return p
    }

    /// Of `self` out to the next target: the modifiers put together with it, then those before it, then those around the elements above.
    func visitSelfAndAncestorsUntilTarget(_ visit: (ModifierNode) -> Void) {
        func outermost(_ m: ModifierNode) -> ModifierNode { var m = m; while let p = m.delegatingParent { m = p }; return m }
        guard let node = owner else { return }
        let me = outermost(self)
        var n: LayoutNode? = node
        while let x = n {
            var list = x.allModifierNodes
            if x === node, let i = list.lastIndex(where: { outermost($0) === me }) { list.removeSubrange((i + 1)...) }
            for m in list.reversed() where m !== self {
                if m is FocusTargetNode { if outermost(m) === me { continue }; return }
                visit(m)
            }
            n = x.isOverlay ? nil : x.parent
        }
    }

    var canFocus: Bool { isAttached && fetchFocusProperties().canFocus }
    /// Whether the system's focus engine may stop here.
    var canFocusFromSystem: Bool { isAttached && fetchFocusProperties(forSystem: true).canFocus }

    @discardableResult package func requestFocus() -> Bool { requestFocus(.enter) }
    @discardableResult package func requestFocus(_ focusDirection: FocusDirection) -> Bool {
        guard isAttached else { return false }
        if fetchFocusProperties().canFocus { return assignFocus(focusDirection) }
        return findChildCorrespondingToFocusEnter(focusDirection) { $0.assignFocus(focusDirection) }
    }
    private func assignFocus(_ focusDirection: FocusDirection) -> Bool {
        switch performCustomRequestFocus(focusDirection) {
        case .none: return performRequestFocus()
        case .redirected: return true
        case .cancelled, .redirectCancelled: return false
        }
    }

    package func onObservedReadsChanged() { invalidateFocus() }

    package override func onReset() {
        if focusState.isFocused { focusOwner?.clearFocus(force: true) }
    }
    package override func onDetach() {
        if let o = focusOwner, o.focused === self { _ = o.clearFocus(forced: true, refreshFocusEvents: true) }
        previouslyFocusedChild = nil
        // A page that leaves is saved after its nodes are gone, in the same turn: what this one had to say stays until then.
        if let forget = focusRestorationEntry { Task { @MainActor in forget() } }
        focusRestorationEntry = nil
    }

    /// Where the focus is: in `relativeTo`'s coordinates, else in its own. Not clipped by what scrolls it.
    func fetchFocusRect(_ relativeTo: LayoutCoordinates? = nil) -> CGRect {
        guard let c = coordinates else { return .zero }
        let p = fetchFocusProperties()
        if p.hasFocusRect {
            guard let relativeTo else { return p.focusRect }
            let o = relativeTo.localPositionOf(c, .zero)
            return p.focusRect.offsetBy(dx: o.x, dy: o.y)
        }
        return relativeTo?.localBoundingBoxOf(c, clipBounds: false) ?? CGRect(origin: .zero, size: c.size)
    }

    /// nil: nothing of its own. The block may have moved the focus, which counts as a destination.
    private func fetchCustomEnterOrExit(_ focusDirection: FocusDirection, _ enterOrExit: (FocusProperties, FocusEnterExitScope) -> Void) -> CustomDestinationResult {
        let p = fetchFocusProperties(), scope = FocusEnterExitScope(focusDirection)
        let before = focusOwner?.focused
        enterOrExit(p, scope)
        let after = focusOwner?.focused
        if scope.isCanceled { return .cancelled }
        return before !== after && after != nil ? .redirected : .none
    }
    func fetchCustomEnter(_ focusDirection: FocusDirection) -> CustomDestinationResult {
        if isProcessingCustomEnter { return .none }
        isProcessingCustomEnter = true
        defer { isProcessingCustomEnter = false }
        return fetchCustomEnterOrExit(focusDirection) { $0.onEnter($1) }
    }
    func fetchCustomExit(_ focusDirection: FocusDirection) -> CustomDestinationResult {
        if isProcessingCustomExit { return .none }
        isProcessingCustomExit = true
        defer { isProcessingCustomExit = false }
        return fetchCustomEnterOrExit(focusDirection) { $0.onExit($1) }
    }

    func invalidateFocus() {
        guard focusState.isFocused else { return }
        var can = false
        observeReads { can = fetchFocusProperties().canFocus }
        if !can { focusOwner?.clearFocus(force: true) }
    }
}

struct FocusTargetElement: ModifierNodeElement {
    func create() -> FocusTargetNode { FocusTargetNode() }
    func update(_ node: FocusTargetNode) {}
}
#endif
