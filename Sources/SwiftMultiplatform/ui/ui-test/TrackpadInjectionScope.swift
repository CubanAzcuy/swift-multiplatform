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
// Modified for SwiftMultiplatform: translated to Swift; positions are points. The pan and scale gestures are not here yet.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime

/// Compose's TrackpadInjectionScope: a trackpad's pointer in the node's local coordinates, on the virtual clock.
public final class TrackpadInjectionScope: InjectionScope {
    let context: InjectionContext
    init(_ context: InjectionContext) { self.context = context }

    public var visibleSize: CGSize { context.bounds.size }
    public var viewConfiguration: ViewConfiguration { context.viewConfiguration }
    public func advanceEventTime(_ millis: Int64 = TouchInjectionScope.eventPeriodMillis) { context.advanceEventTime(millis) }

    public var currentPosition: CGPoint { context.toLocal(context.input.cursor.lastPosition) }
    public func moveTo(_ position: CGPoint, delayMillis: Int64 = TouchInjectionScope.eventPeriodMillis) {
        advanceEventTime(delayMillis)
        context.cursorMove(context.toRoot(position), .trackpad)
    }
    public func moveBy(_ delta: CGPoint, delayMillis: Int64 = TouchInjectionScope.eventPeriodMillis) {
        moveTo(CGPoint(x: currentPosition.x + delta.x, y: currentPosition.y + delta.y), delayMillis: delayMillis)
    }
    public func updatePointerTo(_ position: CGPoint) { context.input.cursor.lastPosition = context.toRoot(position) }
    public func updatePointerBy(_ delta: CGPoint) { updatePointerTo(CGPoint(x: currentPosition.x + delta.x, y: currentPosition.y + delta.y)) }
    public func press(_ button: TrackpadButton = .Primary) { context.cursorPress(button.buttonId, .trackpad) }
    public func release(_ button: TrackpadButton = .Primary) { context.cursorRelease(button.buttonId, .trackpad) }
    public func cancel(delayMillis: Int64 = TouchInjectionScope.eventPeriodMillis) {
        advanceEventTime(delayMillis)
        context.cursorCancel(.trackpad)
    }
    public func enter(_ position: CGPoint? = nil, delayMillis: Int64 = TouchInjectionScope.eventPeriodMillis) {
        let p = position ?? currentPosition
        advanceEventTime(delayMillis)
        context.cursorEnter(context.toRoot(p), .trackpad)
    }
    public func exit(_ position: CGPoint? = nil, delayMillis: Int64 = TouchInjectionScope.eventPeriodMillis) {
        let p = position ?? currentPosition
        advanceEventTime(delayMillis)
        context.cursorExit(context.toRoot(p), .trackpad)
    }

    // Gestures
    public func click(_ position: CGPoint? = nil, button: TrackpadButton = .Primary) {
        updatePointerTo(position ?? center)
        press(button)
        release(button)
    }
    public func rightClick(_ position: CGPoint? = nil) { click(position, button: .Secondary) }
    private var doubleTapDelayMillis: Int64 { (viewConfiguration.doubleTapMinTimeMillis + viewConfiguration.doubleTapTimeoutMillis) / 2 }
    public func doubleClick(_ position: CGPoint? = nil, button: TrackpadButton = .Primary) {
        click(position, button: button)
        advanceEventTime(doubleTapDelayMillis)
        click(position, button: button)
    }
    public func tripleClick(_ position: CGPoint? = nil, button: TrackpadButton = .Primary) {
        doubleClick(position, button: button)
        advanceEventTime(doubleTapDelayMillis)
        click(position, button: button)
    }
    public func longClick(_ position: CGPoint? = nil, button: TrackpadButton = .Primary) {
        updatePointerTo(position ?? center)
        press(button)
        advanceEventTime(viewConfiguration.longPressTimeoutMillis + 100)
        release(button)
    }
    public func animateMoveTo(_ position: CGPoint, durationMillis: Int64 = 300) {
        let start = currentPosition
        animateMoveAlong(durationMillis: durationMillis) { t in
            let f = CGFloat(t) / CGFloat(durationMillis)
            return CGPoint(x: start.x + (position.x - start.x) * f, y: start.y + (position.y - start.y) * f)
        }
    }
    public func animateMoveBy(_ delta: CGPoint, durationMillis: Int64 = 300) {
        animateMoveTo(CGPoint(x: currentPosition.x + delta.x, y: currentPosition.y + delta.y), durationMillis: durationMillis)
    }
    public func animateMoveAlong(durationMillis: Int64 = 300, curve: (Int64) -> CGPoint) {
        precondition(durationMillis > 0, "Duration is 0")
        if curve(0) != currentPosition { moveTo(curve(0), delayMillis: 0) }
        let steps = max(1, Int((Double(durationMillis) / Double(eventPeriodMillis)).rounded()))
        var last: Int64 = 0
        for step in 1...steps {
            let t = Int64((Double(durationMillis) * Double(step) / Double(steps)).rounded())
            moveTo(curve(t), delayMillis: t - last)
            last = t
        }
    }
    public func dragAndDrop(_ start: CGPoint, _ end: CGPoint, button: TrackpadButton = .Primary, durationMillis: Int64 = 300) {
        updatePointerTo(start)
        press(button)
        animateMoveTo(end, durationMillis: durationMillis)
        release(button)
    }
}
#endif
