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

// Modified for SwiftMultiplatform: translated to Swift; the filter is a modifier node, and MotionEvent is PlatformTouchEvent.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

public extension Modifier {
    /// Compose's `pointerInteropFilter`: `onTouchEvent` gets Android's touch events, and says on the first whether it wants the rest.
    __consuming func pointerInteropFilter(requestDisallowInterceptTouchEvent: RequestDisallowInterceptTouchEvent? = nil,
                              _ onTouchEvent: @escaping (PlatformTouchEvent) -> Bool) -> Modifier {
        then(PointerInteropFilterElement(request: requestDisallowInterceptTouchEvent, onTouchEvent: onTouchEvent))
    }

    /// Sees every touch, hover and wheel event of the element and what is inside, before they do, and takes none of them.
    __consuming func motionEventSpy(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                        _ watcher: @escaping (PlatformTouchEvent) -> Void) -> Modifier {
        let spy = SpyBox(memoLambda(file, line, column, watcher))      // the running handler sees the newest one
        return then(SuspendingPointerInputElement(keys: [spy.id], shareWithSiblings: false) { [spy] scope in
            scope.interceptOutOfBoundsChildEvents = true
            try await scope.awaitPointerEventScope { await_ in
                while true { if let e = try await await_.awaitPointerEvent(.initial).platformEvent { spy.watcher.fn(e) } }
            }
        })
    }
}

private struct SpyBox: @unchecked Sendable {
    let watcher: Lambda<(PlatformTouchEvent) -> Void>
    let id = "motionEventSpy"
    init(_ watcher: Lambda<(PlatformTouchEvent) -> Void>) { self.watcher = watcher }
}

/// Function to request that the parents not intercept touches: what `pointerInteropFilter` is given.
public final class RequestDisallowInterceptTouchEvent {
    weak var pointerInteropFilter: PointerInteropFilterNode?
    public init() {}
    public func callAsFunction(_ disallowIntercept: Bool) { pointerInteropFilter?.disallowIntercept = disallowIntercept }
}

private struct PointerInteropFilterElement: ModifierNodeElement {
    let request: RequestDisallowInterceptTouchEvent?
    let onTouchEvent: (PlatformTouchEvent) -> Bool
    static func == (a: Self, b: Self) -> Bool { false }       // the lambda may capture something else
    func hash(into h: inout Hasher) { if let request { h.combine(ObjectIdentifier(request)) } }
    func create() -> PointerInteropFilterNode { let n = PointerInteropFilterNode(onTouchEvent); n.seesHover = true; n.request = request; return n }
    func update(_ node: PointerInteropFilterNode) { node.onTouchEvent = onTouchEvent; node.request = request }
}

/// Similar to a pointer input modifier, but it hands events on to Android code.
final class PointerInteropFilterNode: ModifierNode, PointerInputModifierNode {
    var onTouchEvent: (PlatformTouchEvent) -> Bool
    init(_ onTouchEvent: @escaping (PlatformTouchEvent) -> Bool) { self.onTouchEvent = onTouchEvent }
    var request: RequestDisallowInterceptTouchEvent? {
        didSet { if oldValue?.pointerInteropFilter === self { oldValue?.pointerInteropFilter = nil }; request?.pointerInteropFilter = self }
    }
    /// The app's own filter hears of a mouse that passes over it; an embedded view gets hover from Android itself.
    var seesHover = false
    /// Android's event in this pointer event was for an Android view, and what it moved doesn't count as Compose's.
    static var suppressMovementConsumption = false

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
        let isPanStartOrEnd = event.type == .panStart || event.type == .panEnd
        let isMoveEvent = !isPanStartOrEnd && changes.allSatisfy { !$0.changedToDownIgnoreConsumed && !$0.changedToUpIgnoreConsumed }
        let isPan = isPanStartOrEnd || event.type == .panMove
        if isMoveEvent, !isPan, !seesHover, !changes.contains(where: \.pressed) { return }       // a mouse that only passes over it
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
            if changes.allSatisfy(\.changedToUpIgnoreConsumed) || event.type == .panEnd { startOver() }
            if dispatchedInInitialPass, isMoveEvent {
                // If the motion event that was sent during the initial pass was consumed, Compose claimed it, so we stop.
                if changes.contains(where: \.isConsumed), !disallowIntercept { stopDispatching(event) } else { changes.forEach { $0.consume() } }
            }
        }
    }

    /// A scroll container of this library's took the drag: the view hears no more of it.
    func taken() {
        if state == .dispatching { emptyCancelMotionEventScope { _ = onTouchEvent($0) }; state = .notDispatching }
    }

    func onCancelPointerInput() {
        if state == .dispatching { emptyCancelMotionEventScope { _ = onTouchEvent($0) } }
        startOver()
    }
    override func onDetach() { onCancelPointerInput() }

    /// Resets all of our state to be ready for a "new event stream".
    private func startOver() { state = .unknown; disallowIntercept = false; dispatchedInInitialPass = false }

    private func dispatchToView(_ event: PointerEvent, shouldConsume: Bool) {
        if event.changes.contains(where: \.isConsumed) { stopDispatching(event); return }     // no longer for the Android view
        event.toMotionEventScope(rootOffsetPx) { motionEvent in
            // For the first ACTION_DOWN the answer says whether the view wants the rest.
            if motionEvent.actionMasked == PlatformTouchEvent.ACTION_DOWN {
                state = onTouchEvent(motionEvent) ? .dispatching : .notDispatching
            } else { _ = onTouchEvent(motionEvent) }
        }
        if state == .dispatching {
            if shouldConsume { event.changes.forEach { $0.consume() } }
            Self.suppressMovementConsumption = !disallowIntercept
        }
    }
    private func stopDispatching(_ event: PointerEvent) {
        if state == .dispatching { event.toCancelMotionEventScope(rootOffsetPx) { _ = onTouchEvent($0) } }
        state = .notDispatching
    }
    private var rootOffsetPx: CGPoint {
        guard isAttached else { return .zero }
        let p = requireLayoutCoordinates().localToRoot(.zero)
        return CGPoint(x: p.x * PixelGrid.scale, y: p.y * PixelGrid.scale)
    }
}
#endif
