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

// Modified for SwiftMultiplatform: `onTouchEvent` gets no event but only whether it is a cancel; Kotlin still has Android's own event.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Similar to a pointer input modifier, but it hands events on to an Android view.
final class PointerInteropFilterNode: ModifierNode, PointerInputModifierNode {
    var onTouchEvent: (_ cancel: Bool) -> Bool
    init(_ onTouchEvent: @escaping (Bool) -> Bool) { self.onTouchEvent = onTouchEvent }

    /// The view asked its parents not to take the gesture away.
    var disallowIntercept = false
    private enum DispatchToViewState { case unknown, dispatching, notDispatching }
    private var state = DispatchToViewState.unknown { didSet { if state == .dispatching { Self.active = self } else if Self.active === self { Self.active = nil } } }
    /// Whether the current event was dispatched during the initial pass.
    private var dispatchedInInitialPass = false
    /// The view that has the gesture. The host asks it before a scroll container may take a drag.
    private(set) static weak var active: PointerInteropFilterNode?

    var sharePointerInputWithSiblings: Bool { true }

    func onPointerEvent(_ event: PointerEvent, pass: PointerEventPass, bounds: CGSize) {
        let changes = event.changes
        if pass == .initial { dispatchedInInitialPass = false }
        let isMoveEvent = changes.allSatisfy { !$0.changedToDownIgnoreConsumed && !$0.changedToUpIgnoreConsumed }
        if isMoveEvent, !changes.contains(where: \.pressed) { return }       // a mouse that only passes over it
        let hasUnconsumedMove = isMoveEvent && changes.allSatisfy { !$0.isConsumed }
        // If we were told to disallow intercept, or if the event was a down or up event, we dispatch to Android as early as
        // possible. If the event is a move event and we can still intercept, we dispatch after we had a chance to intercept.
        let dispatchDuringInitialTunnel = disallowIntercept || !isMoveEvent || hasUnconsumedMove
        if state != .notDispatching {
            if pass == .initial, dispatchDuringInitialTunnel {
                dispatchedInInitialPass = true
                dispatchToView(event, shouldConsume: !isMoveEvent || disallowIntercept)
            }
            // The view requested disallow during the initial pass: consume the events before they bubble up to Compose.
            if pass == .main, isMoveEvent, dispatchedInInitialPass, disallowIntercept { changes.forEach { $0.consume() } }
            if pass == .final, !dispatchDuringInitialTunnel, !dispatchedInInitialPass { dispatchToView(event, shouldConsume: true) }
        }
        if pass == .final {
            // If all of the changes were up changes, then the "event stream" has ended and we reset.
            if changes.allSatisfy(\.changedToUpIgnoreConsumed) { startOver() }
            if dispatchedInInitialPass, isMoveEvent {
                // If the motion event that was sent during the initial pass was consumed, Compose claimed it, so we stop.
                if changes.contains(where: \.isConsumed), !disallowIntercept { stopDispatching() } else { changes.forEach { $0.consume() } }
            }
        }
    }

    func onCancelPointerInput() { if state == .dispatching { _ = onTouchEvent(true); startOver() } }
    override func onDetach() { onCancelPointerInput() }

    /// Resets all of our state to be ready for a "new event stream".
    private func startOver() { state = .unknown; disallowIntercept = false; dispatchedInInitialPass = false }

    private func dispatchToView(_ event: PointerEvent, shouldConsume: Bool) {
        if event.changes.contains(where: \.isConsumed) { stopDispatching(); return }     // no longer for the Android view
        if state == .unknown, event.changes.contains(where: \.changedToDownIgnoreConsumed) {
            // For the first ACTION_DOWN the answer says whether the view wants the rest.
            state = onTouchEvent(false) ? .dispatching : .notDispatching
        } else { _ = onTouchEvent(false) }
        if state == .dispatching, shouldConsume { event.changes.forEach { $0.consume() } }
    }
    private func stopDispatching() {
        if state == .dispatching { _ = onTouchEvent(true) }
        state = .notDispatching
    }
}
#endif
