/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: AndroidEdgeEffectOverscrollEffect translated to Swift, for one axis; the edge effects themselves and the
// drawing (EdgeEffectWrapper, StretchOverscrollNode, GlowOverscrollNode) are on the Kotlin side, in AndroidOverscroll.android.kt.

#if os(Android)   // Android only
import SwiftMultiplatformRuntime

/// Compose's effect on Android: the content stretches (Android 12), or the edge glows.
public struct AndroidOverscrollFactory: OverscrollFactory {
    /// The colour of the glow before Android 12, as 0xAARRGGBB; the stretch has none.
    var glowColor: UInt32 = 0xff666666
    /// Where the glow begins at each edge: left, top, right, bottom, in points; empty for none. `glowMirrors`: left and right are start and end.
    var glowPadding: [CGFloat] = [], glowMirrors = false
    public init() {}
    public func createOverscrollEffect() -> OverscrollEffect { AndroidEdgeEffectOverscrollEffect(glowColor, padding: glowPadding, mirrors: glowMirrors) }
}

/// Compose's `rememberPlatformOverscrollFactory(glowColor, glowDrawPadding)`: Android's effect with a themed glow, which begins
/// `glowDrawPadding` inside the edges.
public func rememberPlatformOverscrollFactory(glowColor: Color, glowDrawPadding: PaddingValues = PaddingValues.Zero) -> AndroidOverscrollFactory {
    var factory = AndroidOverscrollFactory()
    factory.glowColor = glowColor.toArgb()
    if glowDrawPadding != PaddingValues.Zero {
        factory.glowPadding = [glowDrawPadding.left, glowDrawPadding.top, glowDrawPadding.right, glowDrawPadding.bottom]
        factory.glowMirrors = glowDrawPadding.isRelative
    }
    return factory
}

/// What Swift asks of an edge effect in Kotlin (`OverscrollEffects.change`).
enum EdgeCall: Int32 { case pull, distance, absorb, release, isFinished, finish, releaseWithOppositeDelta, invalidate, absorbToRelax, glowColor, glowPadding }
nonisolated(unsafe) var changeEdge: (_ id: Int32, _ what: EdgeCall, _ side: Int32, _ a: Float, _ b: Float) -> Float = { _, _, _, _, _ in 0 }

final class AndroidEdgeEffectOverscrollEffect: LayerOverscrollEffect {
    private static var next: Int32 = 1
    let id: Int32
    @WeakNode private var host: LayoutNode?
    @WeakNode private var layer: RenderNode?
    private var vertical = true
    /// Whether a scroll cycle is in progress: a scroll that was not yet followed by a fling.
    private var scrollCycleInProgress = false

    /// Not yet told to Kotlin; nil for the default.
    private var glowColor: UInt32?
    private let padding: [CGFloat], mirrors: Bool
    /// The direction the padding was told for.
    private var paddedFor: LayoutDirection?
    init(_ color: UInt32 = 0xff666666, padding: [CGFloat] = [], mirrors: Bool = false) {
        id = Self.next; Self.next += 1
        glowColor = color == 0xff666666 ? nil : color
        self.padding = padding; self.mirrors = mirrors
    }
    deinit { Freed.lock.lock(); Freed.edges.append(id); Freed.lock.unlock() }

    func attach(to node: LayoutNode?, layer: RenderNode?, vertical: Bool) {
        host = node; self.vertical = vertical
        // In halves: a float holds 16 bits exactly.
        if let c = glowColor { glowColor = nil; _ = call(.glowColor, 0, Float(c >> 16), Float(c & 0xffff)) }
        if !padding.isEmpty, let direction = node?.layoutDirection, direction != paddedFor {
            paddedFor = direction
            let swap = mirrors && direction == .rtl
            for (side, value) in [padding[swap ? 2 : 0], padding[1], padding[swap ? 0 : 2], padding[3]].enumerated() {
                _ = call(.glowPadding, Int32(side), Float(value * PixelGrid.scale))
            }
        }
        if self.layer !== layer { self.layer = layer; layer?.edges = id; layer?.markDirty() }
    }

    // MARK: Edges. The start is the top or left one, the end the bottom or right one.

    private var start: Int32 { vertical ? 1 : 0 }
    private var end: Int32 { vertical ? 3 : 2 }
    private var length: Float { Float((vertical ? size.height : size.width) * PixelGrid.scale) }
    private var size: CGSize { layer?.bounds.size ?? .zero }
    private func call(_ what: EdgeCall, _ side: Int32, _ a: Float = 0, _ b: Float = 0) -> Float { changeEdge(id, what, side, a, b) }
    private func isStretched(_ side: Int32) -> Bool { call(.distance, side) != 0 }
    private func isAnimating(_ side: Int32) -> Bool { call(.isFinished, side) == 0 }
    private func invalidateOverscroll() { _ = call(.invalidate, 0) }

    /// Where the finger is, across the scroll axis (0…1).
    private var across: Float {
        guard let p = ScrollChain.pointer, let b = layer?.bounds, b.width > 0, b.height > 0 else { return 0.5 }
        return Float(vertical ? (p.x - b.minX) / b.width : (p.y - b.minY) / b.height)
    }
    /// `scroll` in pixels, as the finger moves. Returns what the edge used of it.
    private func pull(_ side: Int32, _ scroll: Float) -> Float {
        let sign: Float = side == start ? 1 : -1
        let along = side == 1 || side == 2 ? across : 1 - across
        let consumed = sign * call(.pull, side, sign * scroll / length, along) * length
        return isStretched(side) ? scroll : consumed
    }

    // MARK: OverscrollEffect

    /// The content stays where it is; its layer is bent.
    var displacement: CGFloat { 0 }
    var isInProgress: Bool { (0..<4).contains { isStretched($0) } }

    func hold() {
        // Compose's drag starts at once and catches the stretch with its first delta.
        scrollCycleInProgress = false
        catchStretch()
    }
    private func catchStretch() {
        guard !scrollCycleInProgress else { return }
        if isStretched(start) { _ = pull(start, 0) }
        if isStretched(end) { _ = pull(end, 0) }
        scrollCycleInProgress = true
    }

    func applyToScroll(_ d: CGFloat, source: NestedScrollSource, performScroll: (CGFloat) -> CGFloat) -> CGFloat {
        guard size.width > 0, size.height > 0 else { return performScroll(d) }
        let px = PixelGrid.scale
        let delta = Float(-d * px)                  // Compose counts the way the finger goes
        catchStretch()
        // Relax existing stretches before scrolling; a fling relaxes them faster.
        let destretchMultiplier: Float = source == .sideEffect ? 4 : 1
        let destretchDelta = delta * destretchMultiplier
        var consumed: Float = 0
        for side in [start, end] where delta != 0 && (side == start) == (delta < 0) && isStretched(side) {
            let c = pull(side, destretchDelta)
            if !isStretched(side) { _ = call(.finish, side) }
            consumed = c == destretchDelta ? delta : c / destretchMultiplier
        }
        if consumed != 0 { invalidateOverscroll() }

        let leftForDelta = delta - consumed
        // Nothing relaxed: the caller's own number, untouched by the way through pixels.
        let given = consumed == 0 ? d : CGFloat(-leftForDelta) / px
        let used = performScroll(given)
        let consumedByDelta = Float(-used * px)
        let leftForOverscroll = leftForDelta - consumedByDelta

        // Scrolling away from a stretched edge while something above still consumed: let it go.
        if leftForDelta != 0, consumedByDelta != 0, isStretched(start) || isStretched(end) { animateToReleaseIfNeeded() }

        var needsInvalidation = false
        if source == .userInput {
            if leftForOverscroll > 0.5 { _ = pull(start, leftForOverscroll); needsInvalidation = true }
            else if leftForOverscroll < -0.5 { _ = pull(end, leftForOverscroll); needsInvalidation = true }
        }
        if leftForDelta != 0 { needsInvalidation = releaseOppositeOverscroll(delta) || needsInvalidation }
        if needsInvalidation { invalidateOverscroll() }
        return consumed == 0 ? used : CGFloat(-consumed) / px + used
    }

    @MainActor
    func applyToFling(_ v: CGFloat, performFling: @MainActor (CGFloat) async -> CGFloat) async {
        guard size.width > 0, size.height > 0 else { _ = await performFling(v); return }
        let px = PixelGrid.scale
        let velocity = Float(-v * px)
        var consumed: Float = 0
        if velocity < 0, isStretched(start) { consumed = call(.absorbToRelax, start, velocity, length) }
        else if velocity > 0, isStretched(end) { consumed = -call(.absorbToRelax, end, -velocity, length) }
        if consumed != 0 { invalidateOverscroll() }

        let left = Float(-(await performFling(consumed == 0 ? v : CGFloat(-(velocity - consumed)) / px)) * px)
        guard !Task.isCancelled else { return }     // caught by a finger, which goes on from here
        scrollCycleInProgress = false
        if left > 0 { _ = call(.absorb, start, left.rounded()) }
        else if left < 0 { _ = call(.absorb, end, (-left).rounded()) }
        animateToReleaseIfNeeded()
    }

    // MARK: Both ways at once: each way's edges take their part around the one scroll.

    /// Runs `block` with the edges of one way.
    private func along<T>(_ way: Bool, _ block: () -> T) -> T {
        let was = vertical
        vertical = way
        defer { vertical = was }
        return block()
    }
    func applyToScroll(_ d: CGPoint, source: NestedScrollSource, performScroll: (CGPoint) -> CGPoint) -> CGPoint {
        var used = CGPoint.zero
        used.y = along(true) {
            applyToScroll(d.y, source: source) { y in
                var usedY: CGFloat = 0
                used.x = along(false) {
                    applyToScroll(d.x, source: source) { x in
                        let both = along(true) { performScroll(CGPoint(x: x, y: y)) }
                        usedY = both.y
                        return both.x
                    }
                }
                return usedY
            }
        }
        return used
    }
    @MainActor
    func applyToFling(_ v: Velocity, performFling: @MainActor (Velocity) async -> Velocity) async {
        guard size.width > 0, size.height > 0 else { _ = await performFling(v); return }
        let px = PixelGrid.scale
        var given = v
        for way in [false, true] {
            along(way) {
                let velocity = Float(-(way ? v.y : v.x) * px)
                var consumed: Float = 0
                if velocity < 0, isStretched(start) { consumed = call(.absorbToRelax, start, velocity, length) }
                else if velocity > 0, isStretched(end) { consumed = -call(.absorbToRelax, end, -velocity, length) }
                guard consumed != 0 else { return }
                invalidateOverscroll()
                let rest = CGFloat(-(velocity - consumed)) / px
                if way { given.y = rest } else { given.x = rest }
            }
        }
        let left = await performFling(given)
        guard !Task.isCancelled else { return }
        scrollCycleInProgress = false
        for way in [false, true] {
            along(way) {
                let rest = Float(-(way ? left.y : left.x) * px)
                if rest > 0 { _ = call(.absorb, start, rest.rounded()) }
                else if rest < 0 { _ = call(.absorb, end, (-rest).rounded()) }
                animateToReleaseIfNeeded()
            }
        }
    }

    private func animateToReleaseIfNeeded() {
        var needsInvalidation = false
        for side in [start, end] where isAnimating(side) {
            _ = call(.release, side)
            needsInvalidation = isAnimating(side) || needsInvalidation
        }
        if needsInvalidation { invalidateOverscroll() }
    }
    private func releaseOppositeOverscroll(_ delta: Float) -> Bool {
        let side = delta < 0 ? start : end
        guard delta != 0, isAnimating(side) else { return false }
        _ = call(.releaseWithOppositeDelta, side, delta)
        return isAnimating(side)
    }
}
#endif
