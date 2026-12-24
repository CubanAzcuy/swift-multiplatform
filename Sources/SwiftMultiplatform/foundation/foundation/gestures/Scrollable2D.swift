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
// Modified for SwiftMultiplatform: translated to Swift, on draggable2D and nested scrolling. OverscrollEffect has one axis here, so there is no overscroll; a wheel and a trackpad scroll one axis at a time and don't come here.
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
    func scrollable2D(_ state: Scrollable2DState, enabled: Bool = true, flingBehavior: FlingBehavior? = nil,
                      interactionSource: MutableInteractionSource? = nil) -> Modifier {
        composed { m in
            let logic = remember { ScrollingLogic2D() }
            logic.state = state; logic.flingBehavior = flingBehavior; logic.enabled = enabled
            logic.clock = Composer.current?.composition.recomposer?.frameClock
            return m.nestedScroll(logic, dispatcher: logic.dispatcher)
                .draggable2D(logic, enabled: enabled, interactionSource: interactionSource, onDragStarted: { _ in logic.dragStarted() },
                             onDragStopped: { logic.dragStopped($0) })
        }
    }
}

final class ScrollingLogic2D: Draggable2DState, NestedScrollConnection {
    var state: Scrollable2DState?
    var flingBehavior: FlingBehavior?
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
        let pre = await dispatcher.dispatchPreFling(velocity)
        let available = Velocity(velocity.x - pre.x, velocity.y - pre.y)
        let left = await doFlingAnimation(available)
        _ = await dispatcher.dispatchPostFling(consumed: Velocity(available.x - left.x, available.y - left.y), available: left)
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
                let used = performScroll(CGPoint(x: way.x * d, y: way.y * d), .sideEffect) { s.scrollBy($0) }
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
