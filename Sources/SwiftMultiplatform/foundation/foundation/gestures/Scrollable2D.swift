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
// Modified for SwiftMultiplatform: translated to Swift, on draggable2D and nested scrolling. A trackpad's pans are taken on Android and Linux; a mouse wheel scrolls one axis at a time and doesn't come here.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Modifier {
    /// Scrolls both ways at once. A finger moving down and right gives positive points to `state`.
    func scrollable2D(_ state: Scrollable2DState, enabled: Bool = true, overscrollEffect: OverscrollEffect? = nil, flingBehavior: FlingBehavior? = nil,
                      interactionSource: MutableInteractionSource? = nil) -> Modifier {
        composed { m in
            let logic = remember { ScrollingLogic2D() }
            logic.state = state; logic.flingBehavior = flingBehavior; logic.enabled = enabled
            logic.clock = Composer.current?.composition.recomposer?.frameClock
            logic.overscroll = overscrollEffect
            var m = m
            #if os(Android) || os(Linux)
            if enabled { m = m.pointerInput(ObjectIdentifier(logic)) { try await logic.receiveTrackpad($0) } }
            #endif
            return m.nestedScroll(logic, dispatcher: logic.dispatcher)
                .draggable2D(logic, enabled: enabled, interactionSource: interactionSource, onDragStarted: { _ in logic.dragStarted() },
                             onDragStopped: { logic.dragStopped($0) })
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
    private var run: Task<Void, Never>?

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
