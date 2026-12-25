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
// Modified for SwiftMultiplatform: translated to Swift; the drag it detects is given as closures, and scroll containers have a node of their own here.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What the detector drags: a `draggable`, or a scroll container.
struct IndirectDrag {
    var orientation: Orientation?
    var startDragImmediately: () -> Bool = { false }
    var started: (CGPoint) -> Void
    /// In points: the way the finger went, along `orientation`.
    var dragged: (CGPoint) -> Void
    /// Points a second.
    var stopped: (Velocity) -> Void
    var cancelled: () -> Void
}

/// Drag detection for the indirect pointer: slop, pickup after somebody else consumed, velocity.
final class IndirectPointerInputDragCycleDetector {
    private enum State {
        case awaitDown(awaitTouchSlop: Bool?, consumedOnInitial: Bool)
        case awaitTouchSlop(initialDown: IndirectPointerInputChange, pointer: PointerId, total: CGPoint, verifyConsumptionInFinalPass: Bool)
        case awaitGesturePickup(initialDown: IndirectPointerInputChange, pointer: PointerId)
        case dragging(pointer: PointerId)
    }
    var drag: IndirectDrag
    private var state = State.awaitDown(awaitTouchSlop: nil, consumedOnInitial: false)
    private var listening = false
    private var velocityTracker = VelocityTracker()
    private var viewConfiguration = ViewConfiguration()
    init(_ drag: IndirectDrag) { self.drag = drag }

    func process(_ event: IndirectPointerEvent, pass: PointerEventPass, viewConfiguration: ViewConfiguration) {
        self.viewConfiguration = viewConfiguration
        let axis = event.primaryDirectionalMotionAxis
        switch state {
        case let .awaitDown(awaitTouchSlop, consumedOnInitial):
            guard !event.changes.isEmpty, event.changes.allSatisfy(\.changedToDownIgnoreConsumed) else { return }
            let down = event.changes[0], slop = awaitTouchSlop ?? !drag.startDragImmediately()
            var consumed = consumedOnInitial
            if pass == .initial, !slop { down.consume(); consumed = true }
            state = .awaitDown(awaitTouchSlop: slop, consumedOnInitial: consumed)
            if pass == .main {
                if slop { state = .awaitTouchSlop(initialDown: down, pointer: down.id, total: .zero, verifyConsumptionInFinalPass: false) }
                else if consumed {
                    start(down, slopTrigger: down, axis: axis, over: .zero)
                    send(down, axis: axis, amount: .zero)
                    state = .dragging(pointer: down.id)
                }
            }
        case let .awaitTouchSlop(initialDown, pointer, total, verify):
            if pass == .initial { return }
            var id = pointer
            var change = event.changes.first { $0.id == pointer }
            if change == nil {
                guard let other = event.changes.first(where: \.pressed) else { reset(); return }
                id = other.id; change = other
            }
            guard let change else { return }
            if pass == .main {
                if change.isConsumed { state = .awaitGesturePickup(initialDown: initialDown, pointer: id) }
                else if change.changedToUpIgnoreConsumed {
                    if let other = event.changes.first(where: \.pressed) { state = .awaitTouchSlop(initialDown: initialDown, pointer: other.id, total: total, verifyConsumptionInFinalPass: verify) }
                    else { reset() }
                } else {
                    let d = positionChange(change, axis)
                    let sum = CGPoint(x: total.x + d.x, y: total.y + d.y)
                    if let over = overSlop(sum) {
                        change.consume()
                        start(initialDown, slopTrigger: change, axis: axis, over: over)
                        send(change, axis: axis, amount: over)
                        state = .dragging(pointer: change.id)
                    } else {
                        state = .awaitTouchSlop(initialDown: initialDown, pointer: id, total: sum, verifyConsumptionInFinalPass: true)
                    }
                }
            } else if verify {
                state = change.isConsumed ? .awaitGesturePickup(initialDown: initialDown, pointer: id)
                    : .awaitTouchSlop(initialDown: initialDown, pointer: id, total: total, verifyConsumptionInFinalPass: false)
            }
        case let .awaitGesturePickup(initialDown, pointer):
            guard pass == .final else { return }
            if !event.changes.contains(where: \.pressed) { reset() }
            else if event.changes.allSatisfy({ !$0.isConsumed }) {
                let now = axisPosition(event.changes[0].position, axis), was = axisPosition(initialDown.position, axis)
                state = .awaitTouchSlop(initialDown: initialDown, pointer: pointer, total: CGPoint(x: now.x - was.x, y: now.y - was.y), verifyConsumptionInFinalPass: false)
            }
        case let .dragging(pointer):
            guard pass == .main, let change = event.changes.first(where: { $0.id == pointer }) else { return }
            if change.changedToUpIgnoreConsumed {
                if let other = event.changes.first(where: \.pressed) { state = .dragging(pointer: other.id); return }
                if !change.isConsumed { stop(change, axis: axis) } else { cancel() }
                reset(keep: true)
            } else if change.isConsumed {
                cancel()
            } else {
                let d = positionChange(change, axis)
                if d != .zero { send(change, axis: axis, amount: d); change.consume() }
            }
        }
    }

    /// The gesture is over, without a fling (resetDragDetectionState).
    func resetDragDetectionState() { reset() }
    private func reset(keep: Bool = false) {
        state = .awaitDown(awaitTouchSlop: nil, consumedOnInitial: false)
        if !keep { cancel() }
    }

    private func axisPosition(_ p: CGPoint, _ axis: IndirectPointerEventPrimaryDirectionalMotionAxis) -> CGPoint {
        guard let o = drag.orientation, axis != .none else { return p }
        let d = axis == .x ? p.x : p.y
        return o == .horizontal ? CGPoint(x: d, y: 0) : CGPoint(x: 0, y: d)
    }
    private func positionChange(_ c: IndirectPointerInputChange, _ axis: IndirectPointerEventPrimaryDirectionalMotionAxis) -> CGPoint {
        let now = axisPosition(c.position, axis), was = axisPosition(c.previousPosition, axis)
        return CGPoint(x: now.x - was.x, y: now.y - was.y)
    }
    /// The way past the slop, or nil while it is inside (TouchSlopDetector).
    private func overSlop(_ total: CGPoint) -> CGPoint? {
        let slop = viewConfiguration.touchSlop * PixelGrid.scale
        switch drag.orientation {
        case .horizontal: return abs(total.x) >= slop ? CGPoint(x: total.x - (total.x > 0 ? slop : -slop), y: 0) : nil
        case .vertical: return abs(total.y) >= slop ? CGPoint(x: 0, y: total.y - (total.y > 0 ? slop : -slop)) : nil
        case nil:
            let d = (total.x * total.x + total.y * total.y).squareRoot()
            return d >= slop && d > 0 ? CGPoint(x: total.x - total.x / d * slop, y: total.y - total.y / d * slop) : nil
        }
    }
    private func points(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x / PixelGrid.scale, y: p.y / PixelGrid.scale) }
    private func track(_ c: IndirectPointerInputChange, _ axis: IndirectPointerEventPrimaryDirectionalMotionAxis) {
        velocityTracker.addPosition(timeMillis: Double(c.uptimeMillis), position: points(axisPosition(c.position, axis)))
    }
    private func start(_ down: IndirectPointerInputChange, slopTrigger: IndirectPointerInputChange, axis: IndirectPointerEventPrimaryDirectionalMotionAxis, over: CGPoint) {
        velocityTracker = VelocityTracker()
        track(down, axis)
        let p = axisPosition(slopTrigger.position, axis)
        listening = true
        drag.started(points(CGPoint(x: p.x - over.x, y: p.y - over.y)))
    }
    private func send(_ c: IndirectPointerInputChange, axis: IndirectPointerEventPrimaryDirectionalMotionAxis, amount: CGPoint) {
        // PixelSensibility. After a cancel nothing more is sent: the drag is over, whatever the finger does.
        guard listening, abs(drag.orientation == .horizontal ? amount.x : drag.orientation == .vertical ? amount.y : max(abs(amount.x), abs(amount.y))) > 2 else { return }
        track(c, axis)
        drag.dragged(points(amount))
    }
    private func stop(_ c: IndirectPointerInputChange, axis: IndirectPointerEventPrimaryDirectionalMotionAxis) {
        guard listening else { return }
        track(c, axis)
        let most = viewConfiguration.maximumFlingVelocity
        let v = velocityTracker.calculateVelocity(maximumVelocity: Velocity(most, most))
        velocityTracker.resetTracking()
        listening = false
        drag.stopped(v)
    }
    private func cancel() {
        guard listening else { return }
        listening = false
        drag.cancelled()
    }
}

/// A `draggable` is a pointer input handler here: it says what the indirect pointer drags (IndirectDrag).
extension SuspendingPointerInputNode: IndirectPointerInputModifierNode {
    public func onIndirectPointerEvent(_ event: IndirectPointerEvent, pass: PointerEventPass) {
        ensureStarted()
        indirectDrag?.process(event, pass: pass, viewConfiguration: viewConfiguration)
    }
    public func onCancelIndirectPointerInput() { indirectDrag?.resetDragDetectionState() }
}

/// Stands for one way a scroll container scrolls (Scrollable is a DragGestureNode).
final class IndirectScrollNode: ModifierNode, IndirectPointerInputModifierNode {
    private var detector: IndirectPointerInputDragCycleDetector!
    private var chain: ScrollChain?
    weak var clock: FrameClock?

    init(_ node: LayoutNode, _ vertical: Bool) {
        super.init()
        owner = node
        clock = node.rootOwner?.frameClock
        // Dragging the pad one way shows what comes after, as a touch the other way would.
        detector = IndirectPointerInputDragCycleDetector(IndirectDrag(
            orientation: vertical ? .vertical : .horizontal,
            started: { [weak self] _ in assumeMainActor { self?.begin(vertical) } },
            dragged: { [weak self] d in assumeMainActor { self?.chain?.dispatchDrag(vertical ? d.y : d.x) } },
            stopped: { [weak self] v in assumeMainActor { self?.end(vertical ? v.y : v.x) } },
            cancelled: { [weak self] in assumeMainActor { self?.end(0) } }))
    }
    @MainActor private func begin(_ vertical: Bool) {
        guard let node = owner else { return }
        let entries = ScrollChainEntry.ancestors(of: node, below: nil).filter {
            if case .scrollable(_, let v) = $0 { return v == vertical } else { return true }
        }
        chain = ScrollChain(entries: entries, vertical: vertical, clock: clock)
        chain?.begin()
    }
    @MainActor private func end(_ velocity: CGFloat) { chain?.release(velocity: velocity); chain = nil }
    func onIndirectPointerEvent(_ event: IndirectPointerEvent, pass: PointerEventPass) {
        detector.process(event, pass: pass, viewConfiguration: owner.map { LocalViewConfiguration.value(in: $0.compositionLocals) } ?? ViewConfiguration())
    }
    func onCancelIndirectPointerInput() { detector.resetDragDetectionState() }
}
#endif
