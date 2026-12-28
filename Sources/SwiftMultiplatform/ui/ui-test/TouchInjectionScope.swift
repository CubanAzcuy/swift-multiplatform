/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif

/// Compose's TouchInjectionScope: touch gestures in the node's local coordinates (points), on the virtual
/// clock. Events reach pointerInput handlers through the same dispatcher as real touches; a drag that a
/// real UIPanGestureRecognizer would take (past the touch slop, nothing claiming that direction, a
/// scrollable under the finger) cancels the handlers and drives the scroll chain, as on device.
/// Touch state that persists across `performTouchInput` blocks, like Compose's MultiModalInjectionScope
/// (whose pressed pointers survive from one injected-event block to the next). Positions are in the
/// root view's coordinates; each scope translates from its node's local bounds.
final class PersistentTouchState {
    var pointers: [Int: CGPoint] = [:]
    var downAt: [Int: CGPoint] = [:]
    var chain: ScrollChain?
    var vertical = true
    var panRejected = false
    var tracker = VelocityTracker()
    var lastMove: Int64 = 0
    /// Where the pointers were in the last event.
    var sent: [Int: CGPoint] = [:]

    /// What ComposeView.gestureRecognizerShouldBegin + onPan(.began) do for a real pan.
    func maybeStartPan(_ id: Int, in view: ComposeView) {
        guard chain == nil, !panRejected, let start = downAt[id], let p = pointers[id] else { return }
        let t = CGPoint(x: p.x - start.x, y: p.y - start.y)
        guard hypot(t.x, t.y) >= TouchInjectionScope.touchSlop else { return }
        let d = view.pointerDispatcher
        if d.consumedMovement { panRejected = true; return }
        let horizontal = abs(t.x) > abs(t.y)
        let root = view.rootNode, n = pointers.count
        if MainActor.assumeIsolated({ d.claimsPan(at: start, translation: t, horizontal: horizontal, touches: n, root: root) }) {
            panRejected = true; return
        }
        vertical = !horizontal
        var entries = view.rootNode.scrollChain(at: start, vertical: vertical)
        if entries.isEmpty { vertical.toggle(); entries = view.rootNode.scrollChain(at: start, vertical: vertical) }
        let vert = vertical, clock = view.recomposer.frameClock
        guard let c = MainActor.assumeIsolated({ ScrollChain(entries: entries, vertical: vert, clock: clock) }) else { panRejected = true; return }
        // UIKit cancels the view's touches when the pan recognizes; Android's handlers go on, with the finger consumed.
        d.takeDrag(by: view.rootNode.owningNode(of: c.target, at: start, vertical: vert), pointer: PointerId(value: -200 + id))
        MainActor.assumeIsolated { c.begin() }
        chain = c
        // The pan's translation starts at recognition: the slop distance isn't scrolled.
    }

    func reset() {
        pointers.removeAll()
        sent.removeAll()
        downAt.removeAll()
        chain = nil
        vertical = true
        panRejected = false
        tracker = VelocityTracker()
    }
}

public final class TouchInjectionScope: InjectionScope {
    let context: InjectionContext
    /// The node's bounds in the view.
    public var visibleBounds: CGRect { context.bounds }
    /// Compose's default time between injected move events.
    public static let eventPeriodMillis: Int64 = 16
    /// UIPanGestureRecognizer's recognition distance (points).
    public static let touchSlop: CGFloat = 10

    var test: ComposeUiTest { context.test }
    var view: ComposeView { context.view }
    var state: PersistentTouchState { context.input.touch }

    init(_ context: InjectionContext) { self.context = context }

    public var visibleSize: CGSize { visibleBounds.size }
    public var viewConfiguration: ViewConfiguration { context.viewConfiguration }

    private func toRoot(_ p: CGPoint) -> CGPoint { context.toRoot(p) }
    private var uptime: Int64 { context.uptime }

    private func send(history: [Int: [HistoricalChange]] = [:]) {
        // Timeouts (long press, control hold) count from this event: the clock may lag after an idle wait.
        PointerTimeoutClock.advance(to: Double(test.mainClock.nanos) / 1e9)
        let inputs = state.pointers.map { PointerInputDispatcher.Input(id: PointerId(value: -200 + $0.key), position: $0.value, pressed: true,
                                                           pressure: 1, type: .touch, altitude: nil, azimuth: nil, historical: history[$0.key] ?? []) }
        view.pointerDispatcher.process(inputs, uptime: uptime, platform: nil)
        state.sent = state.pointers
    }

    // Low-level
    /// Where the pointer is, in the node's coordinates; nil while it is not down.
    public func currentPosition(_ pointerId: Int = 0) -> CGPoint? { state.pointers[pointerId].map(context.toLocal) }

    public func down(_ pointerId: Int = 0, _ position: CGPoint) {
        guard context.input.check(state.pointers[pointerId] == nil, "Cannot send DOWN event, a gesture is already in progress for pointer \(pointerId)") else { return }
        context.endCursorForTouch()
        if !state.pointers.isEmpty, state.pointers != state.sent { move(delayMillis: 0) }      // as Compose: moves first
        let p = toRoot(position)
        if state.pointers.isEmpty { state.tracker = VelocityTracker(); state.chain = nil; state.panRejected = false }
        state.pointers[pointerId] = p
        state.downAt[pointerId] = p
        state.tracker.addPosition(timeMillis: Double(uptime), position: p)
        send()
        test.pump()
    }
    public func down(_ position: CGPoint) { down(0, position) }

    /// Moves the pointer without sending an event; `move` sends it.
    public func updatePointerTo(_ pointerId: Int = 0, _ position: CGPoint) {
        guard context.input.check(!state.pointers.isEmpty, "Cannot move pointers, no gesture is in progress"),
              context.input.check(state.pointers[pointerId] != nil, "Cannot move pointer \(pointerId), it is not active in the current gesture") else { return }
        state.pointers[pointerId] = toRoot(position)
    }
    public func updatePointerTo(_ position: CGPoint) { updatePointerTo(0, position) }
    public func updatePointerBy(_ pointerId: Int = 0, _ delta: CGPoint) {
        let cur = currentPosition(pointerId) ?? .zero
        updatePointerTo(pointerId, CGPoint(x: cur.x + delta.x, y: cur.y + delta.y))
    }
    public func updatePointerBy(_ delta: CGPoint) { updatePointerBy(0, delta) }

    /// Sends one move event with every pointer where it now is.
    public func move(delayMillis: Int64 = eventPeriodMillis) { move(delayMillis: delayMillis, times: [], history: [:]) }

    /// Compose's moveWithHistoryMultiPointer: a move event that also carries where each pointer (by id) was on the way, at times
    /// before the event (negative, at most `delayMillis` back).
    public func moveWithHistoryMultiPointer(relativeHistoricalTimes: [Int64], historicalCoordinates: [[CGPoint]], delayMillis: Int64 = eventPeriodMillis) {
        for (i, t) in relativeHistoricalTimes.enumerated() {
            guard context.input.check(t < 0, "Relative historical times should be negative, in order to be in the past(offset \(i) was: \(t))"),
                  context.input.check(t >= -delayMillis, "Relative historical times should not be earlier than the previous event "
                    + "(offset \(i) was: \(t), \(-delayMillis))") else { return }
        }
        guard context.input.check(historicalCoordinates.count >= state.pointers.count
                                && historicalCoordinates.allSatisfy { $0.count == relativeHistoricalTimes.count },
                               "Every pointer needs a historical coordinate for each historical time") else { return }
        var history: [Int: [CGPoint]] = [:]
        for (id, points) in zip(state.pointers.keys.sorted(), historicalCoordinates) { history[id] = points.map(toRoot) }
        move(delayMillis: delayMillis, times: relativeHistoricalTimes, history: history)
    }
    /// Compose's moveWithHistory: the same for one pointer.
    public func moveWithHistory(relativeHistoricalTimes: [Int64], historicalCoordinates: [CGPoint], delayMillis: Int64 = eventPeriodMillis) {
        moveWithHistoryMultiPointer(relativeHistoricalTimes: relativeHistoricalTimes, historicalCoordinates: [historicalCoordinates], delayMillis: delayMillis)
    }

    private func move(delayMillis: Int64, times: [Int64], history: [Int: [CGPoint]]) {
        guard context.input.check(!state.pointers.isEmpty, "Cannot send MOVE event, no gesture is in progress") else { return }
        test.mainClock.advanceTimeBy(delayMillis, ignoreFrameDuration: true)
        let moved = state.pointers.keys.filter { state.pointers[$0] != state.sent[$0] }
        let id = moved.min() ?? state.pointers.keys.min()!
        let p = state.pointers[id]!, old = state.sent[id] ?? p
        for (t, h) in zip(times, history[id] ?? []) { state.tracker.addPosition(timeMillis: Double(uptime + t), position: h) }
        state.tracker.addPosition(timeMillis: Double(uptime), position: p); state.lastMove = uptime
        if let c = state.chain {
            if view.pointerDispatcher.keepsScrolled { send() }
            let d = -(state.vertical ? p.y - old.y : p.x - old.x)
            MainActor.assumeIsolated { c.dispatchDrag(d) }
            state.sent = state.pointers
            test.pump()
            return
        }
        // Android's list takes the move that passes the slop before the handlers hear of it, so they have it consumed.
        if view.pointerDispatcher.keepsScrolled { state.maybeStartPan(id, in: view) }
        send(history: history.mapValues { points in zip(times, points).map { HistoricalChange(uptimeMillis: uptime + $0, position: $1) } })
        if !view.pointerDispatcher.keepsScrolled { state.maybeStartPan(id, in: view) }
        test.pump()
    }

    public func moveTo(_ pointerId: Int = 0, _ position: CGPoint, delayMillis: Int64 = eventPeriodMillis) {
        guard context.input.check(state.pointers[pointerId] != nil, state.pointers.isEmpty ? "Cannot move pointers, no gesture is in progress"
            : "Cannot move pointer \(pointerId), it is not active in the current gesture") else { return }
        updatePointerTo(pointerId, position)
        move(delayMillis: delayMillis)
    }
    public func moveTo(_ position: CGPoint, delayMillis: Int64 = eventPeriodMillis) { moveTo(0, position, delayMillis: delayMillis) }
    public func moveBy(_ pointerId: Int = 0, _ delta: CGPoint, delayMillis: Int64 = eventPeriodMillis) {
        let cur = currentPosition(pointerId) ?? .zero
        moveTo(pointerId, CGPoint(x: cur.x + delta.x, y: cur.y + delta.y), delayMillis: delayMillis)
    }
    public func moveBy(_ delta: CGPoint, delayMillis: Int64 = eventPeriodMillis) { moveBy(0, delta, delayMillis: delayMillis) }

    public func up(_ pointerId: Int = 0) {
        guard context.input.check(state.pointers[pointerId] != nil, state.pointers.isEmpty ? "Cannot send UP event, no gesture is in progress"
            : "Cannot send UP event for pointer \(pointerId), it is not active in the current gesture"), let p = state.pointers[pointerId] else { return }
        if let c = state.chain, state.pointers.count == 1 {
            // A finger that rested before it lifted throws nothing.
            if uptime - state.lastMove > 40 { state.tracker.addPosition(timeMillis: Double(uptime), position: p) }
            let v = state.tracker.calculateVelocity()
            let r = -(state.vertical ? v.y : v.x)
            if view.pointerDispatcher.keepsScrolled {
                view.pointerDispatcher.process([.init(id: PointerId(value: -200 + pointerId), position: p, pressed: false, pressure: 0,
                                                      type: .touch, altitude: nil, azimuth: nil)], uptime: uptime, platform: nil)
            }
            MainActor.assumeIsolated { c.release(velocity: r) }
            state.chain = nil
            state.pointers.removeValue(forKey: pointerId)
            state.sent.removeValue(forKey: pointerId)
            test.pump()
            return
        }
        let inputs = [PointerInputDispatcher.Input(id: PointerId(value: -200 + pointerId), position: p, pressed: false, pressure: 0,
                                              type: .touch, altitude: nil, azimuth: nil)]
        view.pointerDispatcher.process(inputs, uptime: uptime, platform: nil)
        state.pointers.removeValue(forKey: pointerId)
        state.sent.removeValue(forKey: pointerId)
        test.pump()
    }
    public func cancel(delayMillis: Int64 = eventPeriodMillis) {
        guard context.input.check(!state.pointers.isEmpty, "Cannot send CANCEL event, no gesture is in progress") else { return }
        context.advanceEventTime(delayMillis)
        context.cancelTouch()
    }
    public func advanceEventTime(_ millis: Int64 = eventPeriodMillis) { context.advanceEventTime(millis) }

    // Gestures
    public func click(_ position: CGPoint? = nil) {
        down(position ?? center)
        move()
        up()
    }
    public func longClick(_ position: CGPoint? = nil, durationMillis: Int64? = nil) {
        let durationMillis = durationMillis ?? viewConfiguration.longPressTimeoutMillis + 100
        precondition(durationMillis >= viewConfiguration.longPressTimeoutMillis, "A long click lasts at least \(viewConfiguration.longPressTimeoutMillis) ms")
        swipe(start: position ?? center, end: position ?? center, durationMillis: durationMillis)
    }
    public func doubleClick(_ position: CGPoint? = nil, delayMillis: Int64? = nil) {
        let delayMillis = delayMillis ?? (viewConfiguration.doubleTapMinTimeMillis + viewConfiguration.doubleTapTimeoutMillis) / 2
        precondition(delayMillis >= viewConfiguration.doubleTapMinTimeMillis && delayMillis < viewConfiguration.doubleTapTimeoutMillis, "The time between the clicks of a double click")
        click(position); advanceEventTime(delayMillis); click(position)
    }
    /// Linear swipe from `start` to `end` over `durationMillis`, a move event every frame.
    public func swipe(start: CGPoint, end: CGPoint, durationMillis: Int64 = 200) {
        swipe(durationMillis: durationMillis) { t in
            let f = CGFloat(t) / CGFloat(durationMillis)
            return CGPoint(x: start.x + (end.x - start.x) * f, y: start.y + (end.y - start.y) * f)
        }
    }
    /// Along `curve`, given the time since the start; exactly at `keyTimes`, too.
    public func swipe(durationMillis: Int64 = 200, keyTimes: [Int64] = [], curve: @escaping (Int64) -> CGPoint) {
        multiTouchSwipe([curve], durationMillis: durationMillis, keyTimes: keyTimes)
    }
    /// A finger along each of `curves`.
    public func multiTouchSwipe(_ curves: [(Int64) -> CGPoint], durationMillis: Int64 = 200, keyTimes: [Int64] = []) {
        precondition(durationMillis >= 1, "The duration is at least 1 millisecond, not \(durationMillis)")
        precondition(keyTimes.allSatisfy { (0...durationMillis).contains($0) } && zip(keyTimes, keyTimes.dropFirst()).allSatisfy { $0 <= $1 }, "keyTimes: sorted, within the duration")
        for (i, c) in curves.enumerated() { down(i, c(0)) }
        var from: Int64 = 0
        while from < durationMillis {
            let to = keyTimes.first { $0 > from } ?? durationMillis
            let steps = max(1, Int((Double(to - from) / Double(Self.eventPeriodMillis)).rounded()))
            var last = from
            for step in 1...steps {
                let t = from + Int64((Double(to - from) * Double(step) / Double(steps)).rounded())
                if curves.count == 1 {
                    moveTo(0, curves[0](t), delayMillis: t - last)
                } else {
                    // All fingers in one event.
                    for (i, c) in curves.enumerated() { updatePointerTo(i, c(t)) }
                    move(delayMillis: t - last)
                }
                last = t
            }
            from = to
        }
        for i in curves.indices { up(i) }
    }
    public func swipeUp(startY: CGFloat? = nil, endY: CGFloat? = nil, durationMillis: Int64 = 200) {
        let from = startY ?? bottom, to = endY ?? top
        guard context.input.check(from >= to, "startY=\(from) needs to be greater than or equal to endY=\(to)") else { return }
        swipe(start: CGPoint(x: centerX, y: from), end: CGPoint(x: centerX, y: to), durationMillis: durationMillis)
    }
    public func swipeDown(startY: CGFloat? = nil, endY: CGFloat? = nil, durationMillis: Int64 = 200) {
        let from = startY ?? top, to = endY ?? bottom
        guard context.input.check(from <= to, "startY=\(from) needs to be less than or equal to endY=\(to)") else { return }
        swipe(start: CGPoint(x: centerX, y: from), end: CGPoint(x: centerX, y: to), durationMillis: durationMillis)
    }
    public func swipeLeft(startX: CGFloat? = nil, endX: CGFloat? = nil, durationMillis: Int64 = 200) {
        let from = startX ?? right, to = endX ?? left
        guard context.input.check(from >= to, "startX=\(from) needs to be greater than or equal to endX=\(to)") else { return }
        swipe(start: CGPoint(x: from, y: centerY), end: CGPoint(x: to, y: centerY), durationMillis: durationMillis)
    }
    public func swipeRight(startX: CGFloat? = nil, endX: CGFloat? = nil, durationMillis: Int64 = 200) {
        let from = startX ?? left, to = endX ?? right
        guard context.input.check(from <= to, "startX=\(from) needs to be less than or equal to endX=\(to)") else { return }
        swipe(start: CGPoint(x: from, y: centerY), end: CGPoint(x: to, y: centerY), durationMillis: durationMillis)
    }
    /// A swipe that ends with `endVelocity` (points/s), as Compose's swipeWithVelocity. Without a duration, as long as that takes.
    public func swipeWithVelocity(start: CGPoint, end: CGPoint, endVelocity: CGFloat, durationMillis: Int64? = nil) {
        let duration = durationMillis ?? VelocityPathFinder.calculateDefaultDuration(start, end, endVelocity)
        guard context.input.check(endVelocity >= 0, "Velocity cannot be \(endVelocity), it must be positive"),
              context.input.check(duration >= 40, "At least 40 ms: a velocity needs 3 events") else { return }
        let path = VelocityPathFinder(startPosition: start, endPosition: end, endVelocity: endVelocity, durationMillis: duration)
        swipe(durationMillis: duration) { path.calculateOffsetForTime($0) }
    }
    /// Two-finger pinch: each pointer moves from its start to end position (Compose's pinch).
    public func pinch(start0: CGPoint, end0: CGPoint, start1: CGPoint, end1: CGPoint, durationMillis: Int64 = 400) {
        func line(_ a: CGPoint, _ b: CGPoint) -> (Int64) -> CGPoint {
            { t in let f = CGFloat(t) / CGFloat(durationMillis); return CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f) }
        }
        multiTouchSwipe([line(start0, end0), line(start1, end1)], durationMillis: durationMillis)
    }
}
#endif
