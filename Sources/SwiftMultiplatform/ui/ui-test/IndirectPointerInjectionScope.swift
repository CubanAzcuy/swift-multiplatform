/*
 * Copyright 2026 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; positions and the pad's size are CGPoint and CGSize; events go straight to the focus owner
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif
import SwiftMultiplatformRuntime

/// Compose's IndirectPointerInjectionScope: gestures on a touch pad that is not the screen. Positions are the pad's own, from its
/// top left.
public final class IndirectPointerInjectionScope: InjectionScope {
    let context: InjectionContext
    public let inputDeviceSize: CGSize
    public let indirectPointerEventPrimaryDirectionalMotionAxis: IndirectPointerEventPrimaryDirectionalMotionAxis

    init(_ context: InjectionContext, _ inputDeviceSize: CGSize, _ axis: IndirectPointerEventPrimaryDirectionalMotionAxis) {
        self.context = context
        self.inputDeviceSize = inputDeviceSize
        indirectPointerEventPrimaryDirectionalMotionAxis = axis
    }

    public var visibleSize: CGSize { context.bounds.size }
    public var viewConfiguration: ViewConfiguration { context.viewConfiguration }
    public func advanceEventTime(_ millis: Int64 = TouchInjectionScope.eventPeriodMillis) { context.advanceEventTime(millis) }

    public var inputDeviceWidth: CGFloat { inputDeviceSize.width }
    public var inputDeviceHeight: CGFloat { inputDeviceSize.height }
    public var inputDeviceLeft: CGFloat { 0 }
    public var inputDeviceTop: CGFloat { 0 }
    public var inputDeviceRight: CGFloat { inputDeviceWidth == 0 ? 0 : inputDeviceWidth - 1 }
    public var inputDeviceBottom: CGFloat { inputDeviceHeight == 0 ? 0 : inputDeviceHeight - 1 }
    public var inputDeviceCenterX: CGFloat { inputDeviceWidth / 2 }
    public var inputDeviceCenterY: CGFloat { inputDeviceHeight / 2 }
    public var inputDeviceTopLeft: CGPoint { CGPoint(x: inputDeviceLeft, y: inputDeviceTop) }
    public var inputDeviceTopCenter: CGPoint { CGPoint(x: inputDeviceCenterX, y: inputDeviceTop) }
    public var inputDeviceTopRight: CGPoint { CGPoint(x: inputDeviceRight, y: inputDeviceTop) }
    public var inputDeviceCenterLeft: CGPoint { CGPoint(x: inputDeviceLeft, y: inputDeviceCenterY) }
    public var inputDeviceCenter: CGPoint { CGPoint(x: inputDeviceCenterX, y: inputDeviceCenterY) }
    public var inputDeviceCenterRight: CGPoint { CGPoint(x: inputDeviceRight, y: inputDeviceCenterY) }
    public var inputDeviceBottomLeft: CGPoint { CGPoint(x: inputDeviceLeft, y: inputDeviceBottom) }
    public var inputDeviceBottomCenter: CGPoint { CGPoint(x: inputDeviceCenterX, y: inputDeviceBottom) }
    public var inputDeviceBottomRight: CGPoint { CGPoint(x: inputDeviceRight, y: inputDeviceBottom) }

    // Low-level
    public func currentPosition(_ pointerId: Int = 0) -> CGPoint? { context.input.indirectPointers[pointerId] }

    private func inside(_ p: CGPoint) -> Bool {
        context.input.check(p.x >= -0.01 && p.x <= inputDeviceSize.width + 0.01 && p.y >= -0.01 && p.y <= inputDeviceSize.height + 0.01,
                            "Position \(p) is outside of the indirect pointer input device bounds \(inputDeviceSize)")
    }

    public func down(_ pointerId: Int = 0, _ position: CGPoint) {
        guard inside(position), context.input.check(currentPosition(pointerId) == nil,
            "Cannot send DOWN event, an indirect gesture is already in progress for pointer \(pointerId)") else { return }
        // As Compose: a touch on the screen ends, and what moved is told before the next finger comes down.
        context.cancelTouch()
        if context.input.indirectMoved { send(2, -1) }
        context.input.indirectPointers[pointerId] = position
        send(context.input.indirectPointers.count == 1 ? 0 : 5, pointerId)
    }
    public func down(_ position: CGPoint) { down(0, position) }

    public func updatePointerTo(_ pointerId: Int = 0, _ position: CGPoint) {
        guard inside(position), context.input.check(currentPosition(pointerId) != nil,
            "Cannot move pointer \(pointerId), it is not active in the current gesture") else { return }
        context.input.indirectPointers[pointerId] = position
        context.input.indirectMoved = true
    }
    public func updatePointerTo(_ position: CGPoint) { updatePointerTo(0, position) }
    public func updatePointerBy(_ pointerId: Int = 0, _ delta: CGPoint) {
        let current = currentPosition(pointerId) ?? .zero
        updatePointerTo(pointerId, CGPoint(x: current.x + delta.x, y: current.y + delta.y))
    }
    public func updatePointerBy(_ delta: CGPoint) { updatePointerBy(0, delta) }

    public func move(delayMillis: Int64 = TouchInjectionScope.eventPeriodMillis) {
        guard context.input.check(!context.input.indirectPointers.isEmpty, "Cannot send MOVE event, no gesture is in progress") else { return }
        context.advanceEventTime(delayMillis)
        send(2, -1)
    }
    /// `historicalCoordinates`: for every pointer that is down, in the order of their ids, its positions at
    /// `relativeHistoricalTimes`, which are negative (before the move) and not older than the last event.
    public func moveWithHistoryMultiPointer(relativeHistoricalTimes times: [Int64], historicalCoordinates: [[CGPoint]],
                                            delayMillis: Int64 = TouchInjectionScope.eventPeriodMillis) {
        guard context.input.check(!context.input.indirectPointers.isEmpty, "Cannot send MOVE event, no gesture is in progress"),
              context.input.check(times.allSatisfy { $0 < 0 && $0 >= -delayMillis }, "Relative historical times are negative and not before the previous event: \(times)"),
              context.input.check(historicalCoordinates.count == context.input.indirectPointers.count && historicalCoordinates.allSatisfy { $0.count == times.count },
                                  "One list of positions for every pointer, as long as the list of times"),
              historicalCoordinates.allSatisfy({ $0.allSatisfy(inside) }) else { return }
        context.advanceEventTime(delayMillis)
        send(2, -1, history: times.indices.map { j in (context.uptime + times[j], historicalCoordinates.map { $0[j] }) })
    }
    public func moveWithHistory(relativeHistoricalTimes: [Int64], historicalCoordinates: [CGPoint], delayMillis: Int64 = TouchInjectionScope.eventPeriodMillis) {
        moveWithHistoryMultiPointer(relativeHistoricalTimes: relativeHistoricalTimes, historicalCoordinates: [historicalCoordinates], delayMillis: delayMillis)
    }
    public func moveTo(_ pointerId: Int = 0, _ position: CGPoint, delayMillis: Int64 = TouchInjectionScope.eventPeriodMillis) {
        updatePointerTo(pointerId, position)
        move(delayMillis: delayMillis)
    }
    public func moveTo(_ position: CGPoint, delayMillis: Int64 = TouchInjectionScope.eventPeriodMillis) { moveTo(0, position, delayMillis: delayMillis) }
    public func moveBy(_ pointerId: Int = 0, _ delta: CGPoint, delayMillis: Int64 = TouchInjectionScope.eventPeriodMillis) {
        updatePointerBy(pointerId, delta)
        move(delayMillis: delayMillis)
    }
    public func moveBy(_ delta: CGPoint, delayMillis: Int64 = TouchInjectionScope.eventPeriodMillis) { moveBy(0, delta, delayMillis: delayMillis) }

    public func up(_ pointerId: Int = 0) {
        guard context.input.check(currentPosition(pointerId) != nil, "Cannot send UP event for pointer \(pointerId), it is not active in the current gesture") else { return }
        send(context.input.indirectPointers.count == 1 ? 1 : 6, pointerId)
        context.input.indirectPointers[pointerId] = nil
    }

    public func cancel(delayMillis: Int64 = TouchInjectionScope.eventPeriodMillis) {
        guard context.input.check(!context.input.indirectPointers.isEmpty, "Cannot send CANCEL event, no gesture is in progress") else { return }
        context.advanceEventTime(delayMillis)
        context.cancelIndirectPointer()
    }

    /// `action`: MotionEvent's, as the converter of a real pad's events takes it.
    private func send(_ action: Int, _ changed: Int, history: [(uptime: Int64, positions: [CGPoint])] = []) {
        context.input.indirectMoved = false
        let fingers = context.input.indirectPointers.sorted { $0.key < $1.key }.map { (id: $0.key, position: $0.value, pressure: CGFloat(1)) }
        guard let event = context.input.indirectConverter.convert(action, changed: changed, fingers: fingers, uptime: context.uptime,
                                                                  axis: indirectPointerEventPrimaryDirectionalMotionAxis, history: history) else { return }
        PointerTimeoutClock.advance(to: Double(context.test.mainClock.nanos) / 1e9)
        _ = context.view.focusOwner.dispatchIndirectPointerEvent(event)
        context.test.pump()
    }

    // Gestures
    public func click(_ position: CGPoint? = nil) {
        down(position ?? inputDeviceCenter)
        move()
        up()
    }
    public func longClick(_ position: CGPoint? = nil, durationMillis: Int64? = nil) {
        let duration = durationMillis ?? viewConfiguration.longPressTimeoutMillis + 100
        guard context.input.check(duration >= viewConfiguration.longPressTimeoutMillis, "A long click lasts at least \(viewConfiguration.longPressTimeoutMillis) ms") else { return }
        swipe(start: position ?? inputDeviceCenter, end: position ?? inputDeviceCenter, durationMillis: duration)
    }
    public func doubleClick(_ position: CGPoint? = nil, delayMillis: Int64? = nil) {
        let delay = delayMillis ?? (viewConfiguration.doubleTapMinTimeMillis + viewConfiguration.doubleTapTimeoutMillis) / 2
        guard context.input.check(delay >= viewConfiguration.doubleTapMinTimeMillis && delay < viewConfiguration.doubleTapTimeoutMillis, "The time between the clicks of a double click") else { return }
        click(position); advanceEventTime(delay); click(position)
    }
    public func swipe(start: CGPoint, end: CGPoint, durationMillis: Int64 = 200) {
        swipe(durationMillis: durationMillis) { t in
            let f = CGFloat(t) / CGFloat(durationMillis)
            return CGPoint(x: start.x + (end.x - start.x) * f, y: start.y + (end.y - start.y) * f)
        }
    }
    public func swipe(durationMillis: Int64 = 200, keyTimes: [Int64] = [], curve: @escaping (Int64) -> CGPoint) {
        multiTouchSwipe([curve], durationMillis: durationMillis, keyTimes: keyTimes)
    }
    public func multiTouchSwipe(_ curves: [(Int64) -> CGPoint], durationMillis: Int64 = 200, keyTimes: [Int64] = []) {
        guard context.input.check(durationMillis >= 1, "The duration is at least 1 millisecond, not \(durationMillis)"),
              context.input.check(keyTimes.allSatisfy { (0...durationMillis).contains($0) } && zip(keyTimes, keyTimes.dropFirst()).allSatisfy { $0 <= $1 }, "keyTimes: sorted, within the duration") else { return }
        for (i, c) in curves.enumerated() { down(i, c(0)) }
        var from: Int64 = 0
        while from < durationMillis {
            let to = keyTimes.first { $0 > from } ?? durationMillis
            let steps = max(1, Int((Double(to - from) / Double(TouchInjectionScope.eventPeriodMillis)).rounded()))
            var last = from
            for step in 1...steps {
                let t = from + Int64((Double(to - from) * Double(step) / Double(steps)).rounded())
                for (i, c) in curves.enumerated() { updatePointerTo(i, c(t)) }
                move(delayMillis: t - last)
                last = t
            }
            from = to
        }
        for i in curves.indices { up(i) }
    }
    public func pinch(start0: CGPoint, end0: CGPoint, start1: CGPoint, end1: CGPoint, durationMillis: Int64 = 400) {
        func line(_ a: CGPoint, _ b: CGPoint) -> (Int64) -> CGPoint {
            { t in let f = CGFloat(t) / CGFloat(durationMillis); return CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f) }
        }
        multiTouchSwipe([line(start0, end0), line(start1, end1)], durationMillis: durationMillis)
    }
    /// Without a duration, as long as ending at `endVelocity` takes.
    public func swipeWithVelocity(start: CGPoint, end: CGPoint, endVelocity: CGFloat, durationMillis: Int64? = nil) {
        let duration = durationMillis ?? VelocityPathFinder.calculateDefaultDuration(start, end, endVelocity)
        guard context.input.check(duration >= 40, "At least 40 ms: a velocity needs 3 events") else { return }
        let path = VelocityPathFinder(startPosition: start, endPosition: end, endVelocity: endVelocity, durationMillis: duration)
        swipe(durationMillis: duration) { path.calculateOffsetForTime($0) }
    }
    public func swipeUp(startY: CGFloat, endY: CGFloat, durationMillis: Int64 = 200) {
        guard context.input.check(startY >= endY, "startY=\(startY) needs to be greater than or equal to endY=\(endY)") else { return }
        swipe(start: CGPoint(x: inputDeviceCenterX, y: startY), end: CGPoint(x: inputDeviceCenterX, y: endY), durationMillis: durationMillis)
    }
    public func swipeDown(startY: CGFloat, endY: CGFloat, durationMillis: Int64 = 200) {
        guard context.input.check(startY <= endY, "startY=\(startY) needs to be less than or equal to endY=\(endY)") else { return }
        swipe(start: CGPoint(x: inputDeviceCenterX, y: startY), end: CGPoint(x: inputDeviceCenterX, y: endY), durationMillis: durationMillis)
    }
    public func swipeLeft(startX: CGFloat, endX: CGFloat, durationMillis: Int64 = 200) {
        guard context.input.check(startX >= endX, "startX=\(startX) needs to be greater than or equal to endX=\(endX)") else { return }
        swipe(start: CGPoint(x: startX, y: inputDeviceCenterY), end: CGPoint(x: endX, y: inputDeviceCenterY), durationMillis: durationMillis)
    }
    public func swipeRight(startX: CGFloat, endX: CGFloat, durationMillis: Int64 = 200) {
        guard context.input.check(startX <= endX, "startX=\(startX) needs to be less than or equal to endX=\(endX)") else { return }
        swipe(start: CGPoint(x: startX, y: inputDeviceCenterY), end: CGPoint(x: endX, y: inputDeviceCenterY), durationMillis: durationMillis)
    }
}

extension InjectionContext {
    func cancelIndirectPointer() {
        guard !input.indirectPointers.isEmpty else { return }
        input.indirectPointers = [:]
        input.indirectConverter = IndirectPointerConverter()
        view.focusOwner.dispatchIndirectPointerCancel()
        test.pump()
    }
}
#endif
