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
// Modified for SwiftMultiplatform: translated to Swift. Clearing goes along the path the focused target had when it was still in the tree.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

extension FocusTargetNode {
    /// Requests the focus for this node: what loses it hears so first, from the inside out, then what gets it, from the outside in.
    func performRequestFocus() -> Bool {
        guard let focusOwner else { return false }
        let previousActive = focusOwner.focused, previousState = focusState
        if previousActive === self {
            FocusPathStep(self).dispatch(previousState, previousState, focusOwner)
            return true
        }
        let old = previousActive == nil ? [] : focusOwner.currentPath()
        var previousAncestors = Array(old.dropFirst())
        var ancestors: [FocusTargetNode] = [], shouldClearPrevious = true
        for a in focusAncestors {
            if let i = previousAncestors.firstIndex(where: { $0.target.value === a }) { previousAncestors.remove(at: i) } else { ancestors.append(a) }
            if a === previousActive { shouldClearPrevious = false }
        }
        if shouldClearPrevious, previousActive != nil, focusOwner.isFocusCaptured { return false }     // held

        // grantFocus
        observeReads { _ = fetchFocusProperties() }
        focusOwner.focusGranted(to: self)
        defer { focusOwner.focusMoved() }
        var isStillHere: Bool { focusOwner.focused === self }

        if shouldClearPrevious { old.first?.dispatch(.active, .inactive, focusOwner) }
        for a in previousAncestors.reversed() {
            guard isStillHere else { return false }
            a.dispatch(.activeParent, .inactive, focusOwner)
        }
        for a in ancestors.reversed() {
            guard isStillHere else { return false }
            FocusPathStep(a).dispatch(a === previousActive ? .active : .inactive, .activeParent, focusOwner)
        }
        guard isStillHere else { return false }
        FocusPathStep(self).dispatch(previousState, .active, focusOwner)
        guard isStillHere else { return false }
        focusOwner.showFocused(self)
        return true
    }

    /// Holds the focus until `freeFocus`; only the focused target can.
    func captureFocus() -> Bool {
        let s = focusState
        guard s.isFocused, let focusOwner else { return false }
        if s.isCaptured { return true }
        focusOwner.isFocusCaptured = true
        FocusPathStep(self).dispatch(.active, .captured, focusOwner)
        return true
    }
    func freeFocus() -> Bool {
        let s = focusState
        guard s.isFocused, let focusOwner else { return false }
        guard s.isCaptured else { return true }
        focusOwner.isFocusCaptured = false
        FocusPathStep(self).dispatch(.captured, .active, focusOwner)
        return true
    }

    /// Asks the groups the focus would leave, then those it would come into.
    func performCustomRequestFocus(_ focusDirection: FocusDirection) -> CustomDestinationResult {
        let s = focusState
        if s.isFocused { return .none }
        if s.hasFocus { return activeChild?.performCustomClearFocus(focusDirection) ?? .none }
        guard let parent = focusParent else { return focusOwner?.performCustomClearFocus(focusDirection, inWindowOf: self) ?? .none }
        let p = parent.focusState
        if p.isCaptured { return .cancelled }
        if p.isFocused { return parent.fetchCustomEnter(focusDirection) }
        let r = parent.performCustomRequestFocus(focusDirection)
        return p.hasFocus || r != .none ? r : parent.fetchCustomEnter(focusDirection)
    }

    func performCustomClearFocus(_ focusDirection: FocusDirection) -> CustomDestinationResult {
        let s = focusState
        if s.isCaptured { return .cancelled }
        if s.isFocused || !s.hasFocus { return .none }
        let r = activeChild?.performCustomClearFocus(focusDirection) ?? .none
        return r != .none ? r : fetchCustomExit(focusDirection)
    }
}

enum CustomDestinationResult { case none, cancelled, redirected, redirectCancelled }

/// A target and the modifiers that hear of its events.
struct FocusPathStep {
    let target: Weak<FocusTargetNode>
    let events: [Weak<ModifierNode>]
    init(_ t: FocusTargetNode) {
        target = Weak(t)
        var e: [Weak<ModifierNode>] = []
        t.visitSelfAndAncestorsUntilTarget { if $0 is FocusEventModifierNode { e.append(Weak($0)) } }
        events = e
    }

    /// dispatchFocusCallbacks: stops when one of them moves the focus.
    func dispatch(_ previous: FocusState, _ new: FocusState, _ focusOwner: FocusOwner) {
        let active = focusOwner.focused
        if previous != new, let t = target.value { t.onFocusChange?(previous, new) }
        for e in events {
            guard active === focusOwner.focused else { return }
            if let e = e.value as? FocusEventModifierNode, e.isAttached { e.onFocusEvent(new) }
        }
    }
}
#endif
