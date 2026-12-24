/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit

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

    func reset() {
        pointers.removeAll()
        downAt.removeAll()
        chain = nil
        vertical = true
        panRejected = false
        tracker = VelocityTracker()
    }
}

public final class TouchInjectionScope {
    let test: ComposeUiTest
    let view: ComposeView
    /// The node's bounds in the view.
    public let visibleBounds: CGRect
    /// Compose's default time between injected move events.
    public static let eventPeriodMillis: Int64 = 16
    /// UIPanGestureRecognizer's recognition distance (points).
    public static let touchSlop: CGFloat = 10

    var state: PersistentTouchState { test.touchState }

    init(test: ComposeUiTest, view: ComposeView, bounds: CGRect) {
        self.test = test; self.view = view; visibleBounds = bounds
    }

    // Geometry (local points)
    public var width: CGFloat { visibleBounds.width }
    public var height: CGFloat { visibleBounds.height }
    public var left: CGFloat { 0 }
    public var top: CGFloat { 0 }
    public var right: CGFloat { width == 0 ? 0 : width - 1 }
    public var bottom: CGFloat { height == 0 ? 0 : height - 1 }
    public var center: CGPoint { CGPoint(x: width / 2, y: height / 2) }
    public var centerX: CGFloat { width / 2 }
    public var centerY: CGFloat { height / 2 }
    public var topLeft: CGPoint { .zero }
    public var topCenter: CGPoint { CGPoint(x: centerX, y: 0) }
    public var topRight: CGPoint { CGPoint(x: right, y: 0) }
    public var centerLeft: CGPoint { CGPoint(x: 0, y: centerY) }
    public var centerRight: CGPoint { CGPoint(x: right, y: centerY) }
    public var bottomLeft: CGPoint { CGPoint(x: 0, y: bottom) }
    public var bottomCenter: CGPoint { CGPoint(x: centerX, y: bottom) }
    public var bottomRight: CGPoint { CGPoint(x: right, y: bottom) }
    public func percentOffset(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: width * x, y: height * y) }

    private func toRoot(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + visibleBounds.minX, y: p.y + visibleBounds.minY) }
    private var uptime: Int64 { test.mainClock.currentTime }

    private func send() {
        // Timeouts (long press, control hold) count from this event: the clock may lag after an idle wait.
        PointerTimeoutClock.advance(to: Double(test.mainClock.nanos) / 1e9)
        let inputs = state.pointers.map { PointerInputDispatcher.Input(id: PointerId(value: -100 - $0.key), position: $0.value, pressed: true,
                                                           pressure: 1, type: .touch, altitude: nil, azimuth: nil) }
        view.pointerDispatcher.process(inputs, uptime: uptime, platform: nil)
    }

    // Low-level
    public func down(_ pointerId: Int = 0, _ position: CGPoint) {
        let p = toRoot(position)
        if state.pointers.isEmpty { state.tracker = VelocityTracker(); state.chain = nil; state.panRejected = false }
        state.pointers[pointerId] = p
        state.downAt[pointerId] = p
        state.tracker.addPosition(timeMillis: Double(uptime), position: p)
        send()
        test.pump()
    }
    public func down(_ position: CGPoint) { down(0, position) }

    public func moveTo(_ pointerId: Int = 0, _ position: CGPoint, delayMillis: Int64 = eventPeriodMillis) {
        test.mainClock.advanceTimeBy(delayMillis, ignoreFrameDuration: true)
        let p = toRoot(position)
        let old = state.pointers[pointerId] ?? p
        state.pointers[pointerId] = p
        state.tracker.addPosition(timeMillis: Double(uptime), position: p); state.lastMove = uptime
        if let c = state.chain {
            let d = -(state.vertical ? p.y - old.y : p.x - old.x)
            MainActor.assumeIsolated { c.dispatchDrag(d) }
            test.pump()
            return
        }
        send()
        maybeStartPan(pointerId)
        test.pump()
    }
    public func moveTo(_ position: CGPoint, delayMillis: Int64 = eventPeriodMillis) { moveTo(0, position, delayMillis: delayMillis) }
    public func moveBy(_ pointerId: Int = 0, _ delta: CGPoint, delayMillis: Int64 = eventPeriodMillis) {
        guard let cur = state.pointers[pointerId] else { return }
        moveTo(pointerId, CGPoint(x: cur.x - visibleBounds.minX + delta.x, y: cur.y - visibleBounds.minY + delta.y), delayMillis: delayMillis)
    }
    public func moveBy(_ delta: CGPoint, delayMillis: Int64 = eventPeriodMillis) { moveBy(0, delta, delayMillis: delayMillis) }

    public func up(_ pointerId: Int = 0) {
        guard let p = state.pointers[pointerId] else { return }
        if let c = state.chain, state.pointers.count == 1 {
            // A finger that rested before it lifted throws nothing.
            if uptime - state.lastMove > 40 { state.tracker.addPosition(timeMillis: Double(uptime), position: p) }
            let v = state.tracker.calculateVelocity()
            let r = -(state.vertical ? v.y : v.x)
            MainActor.assumeIsolated { c.release(velocity: r) }
            state.chain = nil
            state.pointers.removeValue(forKey: pointerId)
            test.pump()
            return
        }
        let inputs = [PointerInputDispatcher.Input(id: PointerId(value: -100 - pointerId), position: p, pressed: false, pressure: 0,
                                              type: .touch, altitude: nil, azimuth: nil)]
        view.pointerDispatcher.process(inputs, uptime: uptime, platform: nil)
        state.pointers.removeValue(forKey: pointerId)
        test.pump()
    }
    public func cancel() {
        view.pointerDispatcher.cancelAll()
        if let c = state.chain { MainActor.assumeIsolated { c.release(velocity: 0) } }
        state.chain = nil
        state.pointers.removeAll()
    }
    public func advanceEventTime(_ millis: Int64 = eventPeriodMillis) {
        test.mainClock.advanceTimeBy(millis, ignoreFrameDuration: true)
        PointerTimeoutClock.advance(to: Double(test.mainClock.nanos) / 1e9)
        test.pump()
    }

    /// What ComposeView.gestureRecognizerShouldBegin + onPan(.began) do for a real pan.
    private func maybeStartPan(_ id: Int) {
        guard state.chain == nil, !state.panRejected, let start = state.downAt[id], let p = state.pointers[id] else { return }
        let t = CGPoint(x: p.x - start.x, y: p.y - start.y)
        guard hypot(t.x, t.y) >= Self.touchSlop else { return }
        let d = view.pointerDispatcher
        if d.consumedMovement { state.panRejected = true; return }
        let horizontal = abs(t.x) > abs(t.y)
        let root = view.rootNode, n = state.pointers.count
        if MainActor.assumeIsolated({ d.claimsPan(at: start, translation: t, horizontal: horizontal, touches: n, root: root) }) {
            state.panRejected = true; return
        }
        state.vertical = !horizontal
        var entries = view.rootNode.scrollChain(at: start, vertical: state.vertical)
        if entries.isEmpty { state.vertical.toggle(); entries = view.rootNode.scrollChain(at: start, vertical: state.vertical) }
        let vert = state.vertical, clock = view.recomposer.frameClock
        guard let c = MainActor.assumeIsolated({ ScrollChain(entries: entries, vertical: vert, clock: clock) }) else { state.panRejected = true; return }
        d.cancelAll()        // UIKit cancels the view's touches when the pan recognizes
        MainActor.assumeIsolated { c.begin() }
        state.chain = c
        // The pan's translation starts at recognition: the slop distance isn't scrolled.
    }

    // Gestures
    /// Moves nothing, but lets time go by and sends an event.
    public func move(delayMillis: Int64 = eventPeriodMillis) {
        for (id, p) in state.pointers { moveTo(id, CGPoint(x: p.x - visibleBounds.minX, y: p.y - visibleBounds.minY), delayMillis: delayMillis); break }
    }
    public func click(_ position: CGPoint? = nil) {
        down(position ?? center)
        move()
        up()
    }
    public func longClick(_ position: CGPoint? = nil, durationMillis: Int64 = ViewConfiguration().longPressTimeoutMillis + 100) {
        precondition(durationMillis >= ViewConfiguration().longPressTimeoutMillis, "A long click lasts at least \(ViewConfiguration().longPressTimeoutMillis) ms")
        swipe(start: position ?? center, end: position ?? center, durationMillis: durationMillis)
    }
    public func doubleClick(_ position: CGPoint? = nil, delayMillis: Int64 = (ViewConfiguration().doubleTapMinTimeMillis + ViewConfiguration().doubleTapTimeoutMillis) / 2) {
        precondition(delayMillis >= ViewConfiguration().doubleTapMinTimeMillis && delayMillis < ViewConfiguration().doubleTapTimeoutMillis, "The time between the clicks of a double click")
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
                    test.mainClock.advanceTimeBy(t - last, ignoreFrameDuration: true)
                    for (i, c) in curves.enumerated() { state.pointers[i] = toRoot(c(t)) }
                    send(); test.pump()
                }
                last = t
            }
            from = to
        }
        for i in curves.indices { up(i) }
    }
    public func swipeUp(startY: CGFloat? = nil, endY: CGFloat? = nil, durationMillis: Int64 = 200) {
        swipe(start: CGPoint(x: centerX, y: startY ?? bottom), end: CGPoint(x: centerX, y: endY ?? top), durationMillis: durationMillis)
    }
    public func swipeDown(startY: CGFloat? = nil, endY: CGFloat? = nil, durationMillis: Int64 = 200) {
        swipe(start: CGPoint(x: centerX, y: startY ?? top), end: CGPoint(x: centerX, y: endY ?? bottom), durationMillis: durationMillis)
    }
    public func swipeLeft(startX: CGFloat? = nil, endX: CGFloat? = nil, durationMillis: Int64 = 200) {
        swipe(start: CGPoint(x: startX ?? right, y: centerY), end: CGPoint(x: endX ?? left, y: centerY), durationMillis: durationMillis)
    }
    public func swipeRight(startX: CGFloat? = nil, endX: CGFloat? = nil, durationMillis: Int64 = 200) {
        swipe(start: CGPoint(x: startX ?? left, y: centerY), end: CGPoint(x: endX ?? right, y: centerY), durationMillis: durationMillis)
    }
    /// A swipe that ends with `endVelocity` (points/s), as Compose's swipeWithVelocity. Without a duration, as long as that takes.
    public func swipeWithVelocity(start: CGPoint, end: CGPoint, endVelocity: CGFloat, durationMillis: Int64? = nil) {
        let duration = durationMillis ?? VelocityPathFinder.calculateDefaultDuration(start, end, endVelocity)
        precondition(duration >= 40, "At least 40 ms: a velocity needs 3 events")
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
