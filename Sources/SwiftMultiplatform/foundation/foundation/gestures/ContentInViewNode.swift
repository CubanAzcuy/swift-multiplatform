/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Scroll containers are no modifier nodes here: one of these is made for a container while something in it
// asks to be seen (BringIntoView.swift), on Android and Linux. It works in screen direction, so there is no reverseDirection; a reversed layout says so when its viewport shrinks.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

private let MinScrollThreshold: CGFloat = 0.5

/// Keeps what is asked for in view: one animation per container, aimed again after every frame, so a target that moves is followed.
@MainActor
final class ContentInViewNode {
    private let vertical: Bool
    private let spec: BringIntoViewSpec
    private let viewportSize: () -> CGSize
    private let bringIntoViewRequests = BringIntoViewRequestPriorityQueue()
    private(set) var isAnimationRunning = false

    private var trackingFocusedChild = false
    private var focusedRect: (() -> CGRect?)?

    init(vertical: Bool, spec: BringIntoViewSpec, viewportSize: @escaping () -> CGSize) {
        self.vertical = vertical; self.spec = spec; self.viewportSize = viewportSize
    }

    /// Where `localRect` will be when it is in view.
    func calculateRectForParent(_ localRect: CGRect) -> CGRect {
        let offset = relocationOffset(localRect)
        return localRect.offsetBy(dx: -offset.x, dy: -offset.y)
    }

    /// Returns when the part is in view; false when it was given up. `launch` starts the animation when none runs.
    @discardableResult
    func bringChildIntoView(_ localRect: @escaping () -> CGRect?, launch: @escaping () -> Void) async -> Bool {
        guard let rect = localRect(), !isMaxVisible(rect) else { return true }
        var request: BringIntoViewRequestPriorityQueue.Request?
        return await withTaskCancellationHandler {
            await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
                let r = BringIntoViewRequestPriorityQueue.Request(localRect) { c.resume(returning: $0) }
                request = r
                if Task.isCancelled { return r.resume(false) }
                if bringIntoViewRequests.enqueue(r), !isAnimationRunning {
                    isAnimationRunning = true
                    launch()
                }
            }
        } onCancel: {
            Task { @MainActor [bringIntoViewRequests] in
                if let r = request { bringIntoViewRequests.remove(r)?.resume(false) }
            }
        }
    }

    /// Compose's onRemeasured: a focused child that was in view and that a shrunk viewport clips is kept in view. `focused` is its
    /// rect in the viewport; `reverse`: the content is anchored at the far end.
    func onRemeasured(_ previous: CGSize, _ size: CGSize, reverse: Bool, focused: @escaping () -> CGRect?, launch: () -> Void) {
        let old = vertical ? previous.height : previous.width, new = vertical ? size.height : size.width
        guard new < old, !isAnimationRunning, !trackingFocusedChild, let rect = focused() else { return }
        let shift = reverse ? old - new : 0
        guard isMaxVisible(rect, in: previous), !isMaxVisible(shifted(rect, shift), in: size) else { return }
        trackingFocusedChild = true
        focusedRect = focused
        adjustment = shift
        isAnimationRunning = true
        launch()
    }
    private var adjustment: CGFloat = 0
    private func shifted(_ rect: CGRect, _ by: CGFloat) -> CGRect { rect.offsetBy(dx: vertical ? 0 : -by, dy: vertical ? -by : 0) }

    /// Nothing will scroll (a finger has the container).
    func giveUp() {
        bringIntoViewRequests.cancelAndRemoveAll()
        isAnimationRunning = false
        trackingFocusedChild = false
    }

    /// The animation: `scroll` moves the container forward and returns how far it went.
    func animate(_ awaitFrame: () async -> Int64, scroll: (CGFloat) -> CGFloat, isOver: () -> Bool = { false }) async {
        let animationState = UpdatableAnimationState(spec.scrollAnimationSpec)
        var cancelled = false
        animationState.value = Float(calculateScrollDelta(adjustment))
        adjustment = 0
        await animationState.animateToZero(awaitFrame, beforeFrame: { delta in
            guard !cancelled, !isOver() else { cancelled = true; animationState.value = 0; return }
            // Not all of it was consumed: the container is at its end.
            if abs(scroll(CGFloat(delta))) < abs(CGFloat(delta)) - 0.01 { cancelled = true }
        }, afterFrame: {
            if cancelled { animationState.value = 0; return }
            bringIntoViewRequests.resumeAndRemoveWhile { $0.map { isMaxVisible($0) } ?? true }
            if trackingFocusedChild, focusedRect?().map({ isMaxVisible($0) }) == true { trackingFocusedChild = false }
            animationState.value = Float(calculateScrollDelta())
        })
        if cancelled || Task.isCancelled || isOver() { bringIntoViewRequests.cancelAndRemoveAll() } else { bringIntoViewRequests.resumeAndRemoveAll() }
        isAnimationRunning = false
        trackingFocusedChild = false
    }

    private func calculateScrollDelta(_ adjustment: CGFloat = 0) -> CGFloat {
        guard let rect = findBringIntoViewRequest() ?? (trackingFocusedChild ? focusedRect?() : nil) else { return 0 }
        let offset = relocationOffset(shifted(rect, adjustment))
        return vertical ? offset.y : offset.x
    }

    /// The largest request that fits the viewport, or the smallest one when none does.
    private func findBringIntoViewRequest() -> CGRect? {
        var found: CGRect?
        let size = viewportSize()
        bringIntoViewRequests.forEachFromSmallest { bounds in
            guard let bounds else { return true }
            if vertical ? bounds.height <= size.height : bounds.width <= size.width { found = bounds; return true }
            found = found ?? bounds
            return false
        }
        return found
    }

    private func isMaxVisible(_ rect: CGRect, in size: CGSize? = nil) -> Bool {
        let offset = relocationOffset(rect, in: size)
        return abs(offset.x) <= MinScrollThreshold && abs(offset.y) <= MinScrollThreshold
    }

    func relocationOffset(_ childBounds: CGRect, in containerSize: CGSize? = nil) -> CGPoint {
        let size = containerSize ?? viewportSize()
        return vertical
            ? CGPoint(x: 0, y: spec.calculateScrollDistance(offset: childBounds.minY, size: childBounds.height, containerSize: size.height))
            : CGPoint(x: spec.calculateScrollDistance(offset: childBounds.minX, size: childBounds.width, containerSize: size.width), y: 0)
    }
}
#endif
