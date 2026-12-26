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
// Modified for SwiftMultiplatform: translated to Swift, on draggable2D and nested scrolling. A trackpad's pans and the mouse wheel are taken on Android and Linux.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

#if os(Android) || os(Linux)
/// The wheel on a `scrollable2D` (MouseWheel2DScrollingLogic): as DesktopWheelScroll, both ways at once. Distances are points,
/// positive toward the end.
@MainActor
final class DesktopWheelScroll2D {
    /// Who heard the event now being handled, and its size.
    static var heard: (logic: ScrollingLogic2D, size: CGSize)?
    let logic: ScrollingLogic2D
    private var left = CGPoint.zero, speed: CGFloat = 0, last = 0.0, idleSince = 0.0

    init(_ logic: ScrollingLogic2D) { self.logic = logic; logic.dragStarted() }

    /// Whether `logic` takes `points` of the wheel at `p`: it can go that way, and nothing that scrolls inside it can.
    static func takes(_ logic: ScrollingLogic2D, _ points: CGPoint, at p: CGPoint, on root: LayoutNode) -> Bool {
        guard logic.state?.canScroll(CGPoint(x: -points.x, y: -points.y)) == true else { return false }
        let vertical = abs(points.y) >= abs(points.x)
        let inner = NonTouchScrollingLogic.chain(at: p, on: root, vertical: vertical, delta: vertical ? points.y : points.x, clock: nil)
        return inner?.entries.contains { if case .connection(let c) = $0 { return c === logic } else { return false } } != true
    }

    func add(_ delta: CGPoint, precise: Bool, now: Double) {
        left.x += delta.x; left.y += delta.y
        idleSince = 0
        let size = hypot(left.x, left.y)
        if precise { dispatch(size); speed = 0 }
        else {
            if speed == 0 { dispatch(min(size, 6)); last = now }
            let rest = hypot(left.x, left.y)
            speed = rest > 0 ? rest / min(max(rest.rounded(), 1), 100) : 0
        }
    }
    /// `distance` of what is left, its way.
    private func dispatch(_ distance: CGFloat) {
        let size = hypot(left.x, left.y)
        guard distance > 0, size > 0 else { return }
        let part = min(distance / size, 1), d = CGPoint(x: left.x * part, y: left.y * part)
        left.x -= d.x; left.y -= d.y
        logic.scrollByWheel(CGPoint(x: -d.x, y: -d.y))         // the state counts the way a finger goes
    }
    /// One frame at `now` milliseconds; false when the scroll is over.
    func step(_ now: Double) -> Bool {
        if hypot(left.x, left.y) > 0.5 {
            dispatch(speed * CGFloat(max(0, now - last)))
            last = now
            return true
        }
        left = .zero; speed = 0
        if idleSince == 0 { idleSince = now }
        if now - idleSince < 50 { return true }
        logic.wheelStopped()
        return false
    }
    func stop() { left = .zero; logic.wheelStopped() }
}
#endif

public extension Modifier {
    /// Scrolls both ways at once. A finger moving down and right gives positive points to `state`.
    __consuming func scrollable2D(_ state: Scrollable2DState, enabled: Bool = true, overscrollEffect: OverscrollEffect? = nil, flingBehavior: FlingBehavior? = nil,
                      interactionSource: MutableInteractionSource? = nil) -> Modifier {
        composed { m in
            let logic = remember { ScrollingLogic2D() }
            logic.state = state; logic.flingBehavior = flingBehavior; logic.enabled = enabled
            logic.clock = Composer.current?.composition.recomposer?.frameClock
            logic.overscroll = overscrollEffect
            var m = m
            #if os(Android) || os(Linux)
            if enabled {
                m = m.pointerInput(ObjectIdentifier(logic)) { try await logic.receiveTrackpad($0) }
                    .pointerInput(ObjectIdentifier(logic)) { try await logic.hearWheel($0) }
            }
            #endif
            return m.nestedScroll(logic, dispatcher: logic.dispatcher)
                .draggable2D(logic, enabled: enabled, interactionSource: interactionSource, onDragStarted: { _ in logic.dragStarted() },
                             onDragStopped: { logic.dragStopped($0) })
                // TalkBack and VoiceOver scroll it.
                .semantics {
                    guard enabled else { return }
                    $0.scrollBy { x, y in
                        Task { @MainActor in _ = await logic.semanticsScrollBy(CGPoint(x: x, y: y)) }
                        return true
                    }
                    $0.scrollByOffset { await logic.semanticsScrollBy($0) }
                }
        }
    }
}

final class ScrollingLogic2D: Draggable2DState, NestedScrollConnection {
    var state: Scrollable2DState?
    var flingBehavior: FlingBehavior?
    var overscroll: OverscrollEffect?
    var enabled = true
    var clock: FrameClock?
    let dispatcher = NestedScrollDispatcher()
    private(set) var isFlinging = false
    var isMoving: Bool { state?.isScrollInProgress == true || overscroll?.isInProgress == true }
    private var run: Task<Void, Never>?

    /// Compose's `semanticsScrollBy`: animated, through the parents and the overscroll as a drag goes. Returns what was used.
    @MainActor func semanticsScrollBy(_ offset: CGPoint) async -> CGPoint {
        var used = CGPoint.zero
        await state?.scroll(.default) { [self] s in
            var given = CGPoint.zero
            await animate(typeConverter: TwoWayConverter<CGPoint>.point, initialValue: CGPoint.zero, targetValue: offset) { v, _ in
                let taken = scrollWithOverscroll(CGPoint(x: v.x - given.x, y: v.y - given.y), .userInput) { s.scrollBy($0) }
                given.x += taken.x; given.y += taken.y
            }
            used = given
        }
        return used
    }

    /// The parents first, then the state, then the parents again.
    private func performScroll(_ delta: CGPoint, _ source: NestedScrollSource, _ scrollBy: (CGPoint) -> CGPoint) -> CGPoint {
        let pre = dispatcher.dispatchPreScroll(delta, source: source)
        let left = CGPoint(x: delta.x - pre.x, y: delta.y - pre.y)
        let own = scrollBy(left)
        let post = dispatcher.dispatchPostScroll(consumed: own, available: CGPoint(x: left.x - own.x, y: left.y - own.y), source: source)
        return CGPoint(x: pre.x + own.x + post.x, y: pre.y + own.y + post.y)
    }

    /// Through the effect, when there is something to scroll that way.
    private func scrollWithOverscroll(_ delta: CGPoint, _ source: NestedScrollSource, _ scrollBy: (CGPoint) -> CGPoint) -> CGPoint {
        guard let overscroll, state?.canScroll(delta) == true else { return performScroll(delta, source, scrollBy) }
        return overscroll.applyToScroll(delta, source: source) { performScroll($0, source, scrollBy) }
    }

    // Dragging: holds the state's scroll until the finger leaves.
    private var drags: AsyncStream<Void>.Continuation?
    private var scope: Scroll2DScope?
    private var waiting = CGPoint.zero
    func dragStarted() {
        drags?.finish()
        let (held, c) = AsyncStream<Void>.makeStream()
        drags = c; scope = nil; waiting = .zero
        assumeMainActor {
            run?.cancel()
            run = Task { @MainActor [weak self] in
                await self?.state?.scroll(.userInput) { s in
                    guard let self else { return }
                    self.scope = s
                    if self.waiting != .zero { let w = self.waiting; self.waiting = .zero; self.dispatchRawDelta(w) }
                    for await _ in held {}
                    self.scope = nil
                }
            }
        }
    }
    func dispatchRawDelta(_ delta: CGPoint) {
        guard let scope else { waiting.x += delta.x; waiting.y += delta.y; return }
        _ = scrollWithOverscroll(delta, .userInput) { scope.scrollBy($0) }
    }
    /// A wheel's step: no overscroll, as a wheel stops at the end.
    func scrollByWheel(_ delta: CGPoint) {
        guard let scope else { waiting.x += delta.x; waiting.y += delta.y; return }
        _ = performScroll(delta, .userInput) { scope.scrollBy($0) }
    }
    func dragStopped(_ velocity: Velocity) {
        drags?.finish(); drags = nil
        assumeMainActor {
            let drag = run
            run = Task { @MainActor [weak self] in await drag?.value; if !Task.isCancelled { await self?.onScrollStopped(velocity) } }
        }
    }

    @MainActor func onScrollStopped(_ velocity: Velocity) async {
        if let overscroll, state?.canScroll(CGPoint(x: velocity.x, y: velocity.y)) == true {
            await overscroll.applyToFling(velocity) { await nestedFling($0) }
        } else {
            _ = await nestedFling(velocity)
        }
    }

    /// The parents before and after; returns what is left.
    @MainActor private func nestedFling(_ velocity: Velocity) async -> Velocity {
        let pre = await dispatcher.dispatchPreFling(velocity)
        let available = Velocity(velocity.x - pre.x, velocity.y - pre.y)
        let left = await doFlingAnimation(available)
        let post = await dispatcher.dispatchPostFling(consumed: Velocity(available.x - left.x, available.y - left.y), available: left)
        return Velocity(left.x - post.x, left.y - post.y)
    }

    /// One throw along the direction of `available`; its points go to both axes.
    @MainActor func doFlingAnimation(_ available: Velocity) async -> Velocity {
        let speed = hypot(available.x, available.y)
        guard speed > 0, let state else { return available }
        let way = CGPoint(x: available.x / speed, y: available.y / speed)
        var left = speed
        isFlinging = true
        defer { isFlinging = false }
        await state.scroll(.default) { [self] s in
            let along = AlongScope { d in
                guard dispatcher.node?.isAttached == true else { return 0 }
                let used = scrollWithOverscroll(CGPoint(x: way.x * d, y: way.y * d), .sideEffect) { s.scrollBy($0) }
                return hypot(used.x, used.y) * (d < 0 ? -1 : 1)
            }
            left = await (flingBehavior ?? ScrollableDefaults.flingBehavior()).performFling(along, initialVelocity: speed, clock: clock)
        }
        return Velocity(way.x * left, way.y * left)
    }
    private final class AlongScope: ScrollScope {
        let by: (CGFloat) -> CGFloat
        init(_ by: @escaping (CGFloat) -> CGFloat) { self.by = by }
        func scrollBy(_ pixels: CGFloat) -> CGFloat { by(pixels) }
    }

    #if os(Android) || os(Linux)
    /// A two finger swipe that nothing inside took (Trackpad2DScrollingLogic): the content goes the other way than the pan counts.
    @PointerInputActor func receiveTrackpad(_ scope: PointerInputScope) async throws {
        try await scope.awaitPointerEventScope { events in
            var way = CGPoint.zero, scrolling = false
            // Removed or disabled mid swipe: no end will come.
            defer { if scrolling { self.dragStopped(.Zero) } }
            let tracker = VelocityTracker()
            while true {
                let e = try await events.awaitPointerEvent()
                guard e.type == .panStart || e.type == .panMove || e.type == .panEnd, let c = e.changes.first else { continue }
                let delta = CGPoint(x: -c.panOffset.x, y: -c.panOffset.y)
                if !scrolling {
                    guard !c.isConsumed, delta != .zero, assumeMainActor({ self.state?.canScroll(delta) == true }) else { continue }
                    scrolling = true; way = .zero; tracker.resetTracking(); dragStarted()
                }
                c.consume()
                way.x += delta.x; way.y += delta.y
                tracker.addPosition(timeMillis: Double(c.uptimeMillis), position: way)
                if delta != .zero { dispatchRawDelta(delta) }
                if e.type == .panEnd { scrolling = false; dragStopped(tracker.calculateVelocity()) }
            }
        }
    }
    #endif

    #if os(Android) || os(Linux)
    /// The wheel: the innermost scrollable2D that an event nobody consumed passes is remembered for the host.
    @PointerInputActor func hearWheel(_ scope: PointerInputScope) async throws {
        try await scope.awaitPointerEventScope { events in
            while true {
                let e = try await events.awaitPointerEvent()
                guard e.type == .scroll, let c = e.changes.first, !c.isConsumed else { continue }
                let size = events.size
                assumeMainActor { if DesktopWheelScroll2D.heard == nil { DesktopWheelScroll2D.heard = (self, size) } }
            }
        }
    }
    /// The wheel's scroll is over: no fling (shouldBeTriggeredByMouseWheel is for flings that settle somewhere).
    func wheelStopped() { drags?.finish(); drags = nil }
    #endif

    // What a scroll container inside has left over (ScrollableNestedScrollConnection).
    func onPostScroll(consumed: CGPoint, available: CGPoint, source: NestedScrollSource) -> CGPoint {
        guard enabled, let state, !state.isScrollInProgress else { return .zero }
        return state.dispatchRawDelta(available)
    }
    @MainActor func onPostFling(consumed: Velocity, available: Velocity) async -> Velocity {
        guard enabled else { return .Zero }
        let left = await doFlingAnimation(available)
        return Velocity(available.x - left.x, available.y - left.y)
    }
}
#endif
