#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// UIScrollView's zoomable scroll container (§3.1.1 of the Apple UI Reimplementation Guide): a
// `UIScrollView` with `minimumZoomScale`/`maximumZoomScale`, `bouncesZoom`, `zooming` and pan with
// the exact scroll physics from Scrollable.swift (0.998/ms decay, 0.55 rubber band, fitted bounce
// springs). Compose has no direct equivalent (`Modifier.transformable` + nested `scroll`), so this
// is the UIKit port: focal-point pinch anchoring, zoom rubber banding, double-tap zoom, edge
// bounce, centering when the scaled content is smaller than the viewport, and handoff to an outer
// HorizontalPager / NavigationStack / scroll container through the host's pan arbitration.
//
// The whole transform lives in one `graphicsLayer` whose block reads `ZoomableState`'s backing
// states: zooming and panning run in the draw phase — 0 recompositions and 0 re-recordings of the
// content per frame.

// MARK: - ZoomableState

/// The state of a zoomable scroll container (`UIScrollView`'s zoom + pan state). All observable
/// properties are backed by `MutableState` and are read inside `graphicsLayer`/layout placement, so
/// animating them never recomposes the zoomed content.
public final class ZoomableState: @unchecked Sendable {
    // Observable, draw-phase backing states.
    let scaleState = mutableStateOf(CGFloat(1))
    let offsetState = mutableStateOf(CGPoint.zero)
    let minScaleState = mutableStateOf(CGFloat(1))
    let maxScaleState = mutableStateOf(CGFloat(4))
    let doubleTapScaleState = mutableStateOf(CGFloat(2.5))
    let bouncesZoomState = mutableStateOf(true)
    let viewportState = mutableStateOf(CGSize.zero)
    let contentState = mutableStateOf(CGSize.zero)
    let zoomingState = mutableStateOf(false)
    let panningState = mutableStateOf(false)

    /// Un-rubber-banded pinch scale (`rawScale` in §3.1.1). Equals `zoomScale` whenever the scale
    /// is inside `[minScale, maxScale]`.
    var rawScale: CGFloat = 1
    /// Raw content offset in scaled content points; may sit outside the valid range while the user
    /// drags or a fling overshoots (the drawn offset is the rubber-banded one, like UIScrollView).
    var rawOffset: CGPoint = .zero
    /// The frame clock of the composition that created this state (animations). Pointer handlers
    /// run on the main thread (the pointer executor drains there), so token bookkeeping is safe.
    var clock: FrameClock?
    weak var taskScope: TaskScope?
    var animationToken = 0
    var animationTask: Task<Void, Never>?

    public init(minScale: CGFloat = 1, maxScale: CGFloat = 4, doubleTapScale: CGFloat = 2.5, bouncesZoom: Bool = true) {
        minScaleState.value = minScale
        maxScaleState.value = maxScale
        doubleTapScaleState.value = doubleTapScale
        bouncesZoomState.value = bouncesZoom
    }

    /// The current effective scale, including rubber-band stretch during an active pinch.
    public var zoomScale: CGFloat {
        get { scaleState.value }
        set { rawScale = newValue; scaleState.value = newValue; publish() }
    }
    /// The scroll offset in scaled content points (`UIScrollView.contentOffset`).
    public var contentOffset: CGPoint {
        get { offsetState.value }
        set { rawOffset = newValue; publish() }
    }
    public var minScale: CGFloat {
        get { minScaleState.value } set { minScaleState.value = newValue; publish() }
    }
    public var maxScale: CGFloat {
        get { maxScaleState.value } set { maxScaleState.value = newValue; publish() }
    }
    public var doubleTapScale: CGFloat {
        get { doubleTapScaleState.value } set { doubleTapScaleState.value = newValue }
    }
    public var bouncesZoom: Bool {
        get { bouncesZoomState.value } set { bouncesZoomState.value = newValue }
    }
    public private(set) var viewportSize: CGSize { get { viewportState.value } set { viewportState.value = newValue } }
    /// The unscaled base content size (what the content measured at, before any zoom).
    public private(set) var contentSize: CGSize { get { contentState.value } set { contentState.value = newValue } }
    public var isZooming: Bool { zoomingState.value }
    public var isPanning: Bool { panningState.value }

    // MARK: Geometry (§3.1.1)

    /// Centering inset along one axis: when the scaled content is smaller than the viewport it sits
    /// centered, and the valid offset range is `0 ... max(0, scaledSize - viewportSize)`.
    @inline(__always) func centeringInset(_ scaled: CGFloat, _ viewport: CGFloat) -> CGFloat { max(0, (viewport - scaled) / 2) }
    @inline(__always) func maxOffset(_ scaled: CGFloat, _ viewport: CGFloat) -> CGFloat { max(0, scaled - viewport) }

    /// Whether an axis can pan/bounce: zoomed in (so the user can move the content even if the base
    /// content would fit), or the base content overflows the viewport on that axis.
    /// Zoomed in, or with content that overflows.
    var canPan: Bool {
        bounceable(axis: contentSize.width, viewport: viewportSize.width, scale: zoomScale)
            || bounceable(axis: contentSize.height, viewport: viewportSize.height, scale: zoomScale)
    }

    func bounceable(axis: CGFloat, viewport: CGFloat, scale: CGFloat) -> Bool {
        scale > minScaleState.untrackedValue + 0.001 || axis > viewport
    }

    /// UIScrollView's zoom rubber band: outside the bounds the effective scale resists following
    /// `rawScale` asymptotically. Measured on UIScrollView (iOS 26.5, `testNativeZoomBand`): `d = 1`, `c = 1`, so past the
    /// greatest scale it is `max · (2 − max / raw)`.
    func effectiveScale(_ raw: CGFloat) -> CGFloat {
        let minS = minScaleState.untrackedValue, maxS = maxScaleState.untrackedValue
        if raw > maxS {
            return bouncesZoomState.untrackedValue
                ? maxS * (1 + IOSOverscrollEffect.rubberBand(raw / maxS - 1, 1, c: 1))
                : maxS
        }
        if raw < minS {
            return bouncesZoomState.untrackedValue
                ? minS * (1 - IOSOverscrollEffect.rubberBand(1 - raw / minS, 1, c: 1))
                : minS
        }
        return raw
    }

    /// The drawn offset along one axis: rubber-banded past an edge (UIScrollView's bounce), hard
    /// clamped where the axis can't pan at all.
    func drawnOffset(_ raw: CGFloat, content: CGFloat, viewport: CGFloat, scale: CGFloat) -> CGFloat {
        let maxO = maxOffset(scale * content, viewport)
        if !bounceable(axis: content, viewport: viewport, scale: scale) {
            return min(max(0, raw), maxO)
        }
        if raw < 0 { return IOSOverscrollEffect.rubberBand(raw, max(1, viewport)) }
        if raw > maxO { return maxO + IOSOverscrollEffect.rubberBand(raw - maxO, max(1, viewport)) }
        return raw
    }

    /// Clamps an offset into the valid range (used where UIScrollView clamps instead of bouncing,
    /// e.g. the offset of a pinch whose scale is being driven).
    func clampedOffset(_ o: CGFloat, content: CGFloat, viewport: CGFloat, scale: CGFloat) -> CGFloat {
        min(max(0, o), maxOffset(scale * content, viewport))
    }

    /// Recomputes the drawn (observable) offset from the raw one and publishes the scale. Only
    /// called on the main thread.
    func publish() {
        let s = effectiveScale(rawScale)
        scaleState.value = s
        let vp = viewportState.value, cs = contentState.value
        offsetState.value = CGPoint(
            x: drawnOffset(rawOffset.x, content: cs.width, viewport: vp.width, scale: s),
            y: drawnOffset(rawOffset.y, content: cs.height, viewport: vp.height, scale: s))
    }

    func setViewport(_ size: CGSize) {
        if viewportState.untrackedValue != size {
            viewportState.value = size
            publish()
        }
    }
    func setContentSize(_ size: CGSize) {
        if contentState.untrackedValue != size {
            contentState.value = size
            publish()
        }
    }

    /// Per-axis content point under a viewport position: `viewport = inset - offset + scale * point`.
    func contentPoint(at viewport: CGPoint, scale: CGFloat) -> CGPoint {
        let vp = viewportState.value, cs = contentState.value
        return CGPoint(
            x: (viewport.x - centeringInset(scale * cs.width, vp.width) + rawOffset.x) / scale,
            y: (viewport.y - centeringInset(scale * cs.height, vp.height) + rawOffset.y) / scale)
    }

    // MARK: Gesture input (called from pointer handlers, which run on the main thread)

    func beginGesture() {
        MainActor.assumeIsolated {
            animationToken += 1
            animationTask?.cancel()
            animationTask = nil
        }
    }

    /// One pinch event: scale change `zoom`, centroid pan `dp`, centroid `c` in viewport coordinates.
    /// The content point under the fingers stays locked to the moving centroid (§3.1.1):
    /// `o1 = inset1 + (s1/s0) * (c - inset0 + o0) - c - dp`.
    func applyPinch(zoom: CGFloat, pan: CGPoint, centroid: CGPoint) {
        let vp = viewportState.value, cs = contentState.value
        let s0 = effectiveScale(rawScale)
        rawScale = max(rawScale * zoom, 0.0001)
        let s1 = effectiveScale(rawScale)
        let r = s1 / s0
        let i0 = CGPoint(x: centeringInset(s0 * cs.width, vp.width), y: centeringInset(s0 * cs.height, vp.height))
        let i1 = CGPoint(x: centeringInset(s1 * cs.width, vp.width), y: centeringInset(s1 * cs.height, vp.height))
        rawOffset = CGPoint(
            x: clampedOffset(i1.x + r * (centroid.x - i0.x + rawOffset.x) - centroid.x - pan.x,
                             content: cs.width, viewport: vp.width, scale: s1),
            y: clampedOffset(i1.y + r * (centroid.y - i0.y + rawOffset.y) - centroid.y - pan.y,
                             content: cs.height, viewport: vp.height, scale: s1))
        zoomingState.value = true
        publish()
    }

    /// One single-finger pan event: `delta` is the finger movement (points); the offset moves the
    /// other way, stretching past the edges (rubber band applies to the drawn offset).
    func applyPan(_ delta: CGPoint) {
        let vp = viewportState.value, cs = contentState.value, s = effectiveScale(rawScale)
        let x = rawOffset.x - delta.x, y = rawOffset.y - delta.y
        rawOffset = CGPoint(
            x: bounceable(axis: cs.width, viewport: vp.width, scale: s) ? x : clampedOffset(x, content: cs.width, viewport: vp.width, scale: s),
            y: bounceable(axis: cs.height, viewport: vp.height, scale: s) ? y : clampedOffset(y, content: cs.height, viewport: vp.height, scale: s))
        panningState.value = true
        publish()
    }

    func endZoomGesture() {
        zoomingState.value = false
        panningState.value = false
        // Over-zoomed / under-zoomed: spring the scale back to the clamped bound and the offset back
        // into range simultaneously (critically damped, stiffness 260).
        let minS = minScaleState.untrackedValue, maxS = maxScaleState.untrackedValue
        let target = min(max(rawScale, minS), maxS)
        guard bouncesZoomState.untrackedValue, target != rawScale else { rawScale = target; publish(); return }
        let targetOffset = CGPoint(
            x: clampedOffset(rawOffset.x, content: contentState.value.width, viewport: viewportState.value.width, scale: target),
            y: clampedOffset(rawOffset.y, content: contentState.value.height, viewport: viewportState.value.height, scale: target))
        MainActor.assumeIsolated {
            animationToken += 1
            animationTask?.cancel()
            animationTask = Task { [weak self] in
                guard let self else { return }
                await self.animate(scale: target, offset: targetOffset, omega: DampedSpring(omega: 260.0.squareRoot(), zeta: 1).omega)
            }
        }
    }

    /// Release of a single-finger pan: `velocity` is the finger velocity in points/s.
    func endPanGesture(velocity: CGPoint) {
        panningState.value = false
        // The last finger of a pinch, or a touch that stopped the spring back: the scale still has to go home.
        if rawScale < minScaleState.untrackedValue || rawScale > maxScaleState.untrackedValue { return endZoomGesture() }
        let s = effectiveScale(rawScale)
        // Raw-space velocity: the offset moves against the finger.
        let v = CGPoint(x: -velocity.x, y: -velocity.y)
        MainActor.assumeIsolated {
            animationToken += 1
            let token = animationToken
            animationTask?.cancel()
            if let scope = taskScope {
                animationTask = scope.launch { [weak self] in await self?.settlePan(velocity: v, scale: s, token: token) }
            } else {
                animationTask = Task { @MainActor [weak self] in await self?.settlePan(velocity: v, scale: s, token: token) }
            }
        }
    }

    /// Fling (0.998/ms exponential decay), handing leftover velocity at an edge into the edge
    /// spring; a release while stretched bounces straight back on the release spring.
    @MainActor private func settlePan(velocity: CGPoint, scale: CGFloat, token: Int) async {
        let vp = viewportState.value, cs = contentState.value
        // Side by side: a slanted flick goes on slanted.
        async let x: Void = settleAxis(true, velocity: velocity.x, content: cs.width, viewport: vp.width, scale: scale, token: token)
        async let y: Void = settleAxis(false, velocity: velocity.y, content: cs.height, viewport: vp.height, scale: scale, token: token)
        _ = await (x, y)
        guard token == animationToken else { return }
        panningState.value = false
        publish()
    }

    @MainActor private func settleAxis(_ horizontal: Bool, velocity: CGFloat, content: CGFloat, viewport: CGFloat, scale: CGFloat, token: Int) async {
        guard token == animationToken, !Task.isCancelled else { return }
        let raw = horizontal ? rawOffset.x : rawOffset.y
        if raw < -0.5 || raw > maxOffset(scale * content, viewport) + 0.5 {
            await bounce(axis: horizontal, velocity: velocity, spring: IOSOverscrollEffect.releaseSpring, token: token)
            return
        }
        guard bounceable(axis: content, viewport: viewport, scale: scale), abs(velocity) > 50 else { snapAxis(horizontal); return }
        let left = await DecayFlingBehavior().performFling(AxisScope(state: self, horizontal: horizontal), initialVelocity: velocity, clock: clock)
        guard token == animationToken, !Task.isCancelled else { return }
        if abs(left) > 50 {
            await bounce(axis: horizontal, velocity: left, spring: IOSOverscrollEffect.edgeSpring, token: token)
        } else {
            snapAxis(horizontal)
        }
    }

    /// Moves the raw offset by `pixels` (positive = toward the end = offset increasing), consuming
    /// only what fits before the edge; the rest stays as leftover fling velocity. Returns consumed.
    func scrollAxis(horizontal: Bool, _ pixels: CGFloat) -> CGFloat {
        let s = effectiveScale(rawScale)
        let vp = viewportState.value, cs = contentState.value
        let content = horizontal ? cs.width : cs.height
        let viewport = horizontal ? vp.width : vp.height
        let maxO = maxOffset(s * content, viewport)
        var raw = horizontal ? rawOffset.x : rawOffset.y
        guard pixels != 0 else { return 0 }
        let dir: CGFloat = pixels > 0 ? 1 : -1
        let room: CGFloat
        if dir > 0 { room = raw >= maxO ? 0 : maxO - raw } else { room = raw <= 0 ? 0 : raw }
        var consumed = min(abs(pixels), room)
        if !bounceable(axis: content, viewport: viewport, scale: s) { consumed = min(abs(pixels), max(0, room)) }
        raw += dir * consumed
        if horizontal { rawOffset.x = raw } else { rawOffset.y = raw }
        publish()
        return dir * consumed
    }

    /// Snaps a raw axis into its valid range (no bounce left to do).
    private func snapAxis(_ horizontal: Bool) {
        let s = effectiveScale(rawScale)
        let vp = viewportState.value, cs = contentState.value
        if horizontal {
            rawOffset.x = clampedOffset(rawOffset.x, content: cs.width, viewport: vp.width, scale: s)
        } else {
            rawOffset.y = clampedOffset(rawOffset.y, content: cs.height, viewport: vp.height, scale: s)
        }
        publish()
    }

    /// Damped spring on one axis from the current raw position toward the clamped bound.
    @MainActor private func bounce(axis horizontal: Bool, velocity: CGFloat, spring: DampedSpring, token: Int) async {
        panningState.value = true
        let before = horizontal ? rawOffset.x : rawOffset.y
        snapAxis(horizontal)
        let target = horizontal ? rawOffset.x : rawOffset.y
        let x0 = before - target
        var first: Int64?
        while !Task.isCancelled, token == animationToken {
            let now = await frame(clock)
            guard token == animationToken else { return }
            if first == nil { first = now }
            let t = CGFloat(now - first!) / 1e9
            let (x, v) = spring.state(x0: x0, v0: velocity, t: t)
            if horizontal { rawOffset.x = target + x } else { rawOffset.y = target + x }
            publish()
            if abs(x) < 0.25, abs(v) < 5, t > 0.05 { break }
        }
        if token == animationToken { snapAxis(horizontal) }
    }

    // MARK: Double tap

    /// Double-tap: zoomed in → back to `minScale`, centered; zoomed out → zoom to
    /// `min(maxScale, doubleTapScale)` anchored on the tap point, clamped to valid content bounds.
    func onDoubleTap(at point: CGPoint) {
        MainActor.assumeIsolated {
            animationToken += 1
            animationTask?.cancel()
            let zoomedOut = zoomScale <= minScale + 0.01
            let s0 = zoomScale
            let target: CGFloat
            let targetOffset: CGPoint
            if zoomedOut {
                target = min(maxScale, doubleTapScale)
                let vp = viewportSize, cs = contentSize
                let i1 = CGPoint(x: centeringInset(target * cs.width, vp.width), y: centeringInset(target * cs.height, vp.height))
                // The content point under the tap stays under the tap.
                let p = contentPoint(at: point, scale: s0)
                targetOffset = CGPoint(
                    x: clampedOffset(i1.x + target * p.x - point.x, content: cs.width, viewport: vp.width, scale: target),
                    y: clampedOffset(i1.y + target * p.y - point.y, content: cs.height, viewport: vp.height, scale: target))
            } else {
                target = minScale
                // Center the content: offset 0 on both axes (the centering inset does the rest).
                targetOffset = .zero
            }
            animationTask = Task { [weak self] in
                guard let self else { return }
                await self.animate(scale: target, offset: targetOffset, omega: DampedSpring(omega: 280.0.squareRoot(), zeta: 1).omega)
            }
        }
    }

    // MARK: Programmatic zoom (UIScrollView API)

    /// `UIScrollView.setZoomScale(_:animated:)`: the point at the center of the viewport stays put.
    @MainActor public func setZoomScale(_ scale: CGFloat, animated: Bool = true) async {
        animationToken += 1
        animationTask?.cancel()
        let target = min(max(scale, minScale), maxScale)
        let vp = viewportSize, cs = contentSize
        let s0 = zoomScale
        let r = target / s0
        let i0 = CGPoint(x: centeringInset(s0 * cs.width, vp.width), y: centeringInset(s0 * cs.height, vp.height))
        let i1 = CGPoint(x: centeringInset(target * cs.width, vp.width), y: centeringInset(target * cs.height, vp.height))
        let c = CGPoint(x: vp.width / 2, y: vp.height / 2)
        let targetOffset = CGPoint(
            x: clampedOffset(i1.x + r * (c.x - i0.x + rawOffset.x) - c.x, content: cs.width, viewport: vp.width, scale: target),
            y: clampedOffset(i1.y + r * (c.y - i0.y + rawOffset.y) - c.y, content: cs.height, viewport: vp.height, scale: target))
        guard animated else {
            rawScale = target
            rawOffset = targetOffset
            publish()
            return
        }
        let task = Task { [weak self] in
            guard let self else { return }
            await self.animate(scale: target, offset: targetOffset, omega: DampedSpring(omega: 280.0.squareRoot(), zeta: 1).omega)
        }
        animationTask = task
        await task.value
    }

    /// `UIScrollView.zoom(to:animated:)`: zooms so that `rect` (in unscaled content points) fills as
    /// much of the viewport as the scale bounds allow, centered.
    @MainActor public func zoom(to rect: CGRect, animated: Bool = true) async {
        let vp = viewportSize, cs = contentSize
        guard rect.width > 0, rect.height > 0 else { return }
        let target = min(max(min(min(vp.width / rect.width, vp.height / rect.height), maxScale), minScale), maxScale)
        let targetOffset = CGPoint(
            x: clampedOffset(target * rect.midX - vp.width / 2, content: cs.width, viewport: vp.width, scale: target),
            y: clampedOffset(target * rect.midY - vp.height / 2, content: cs.height, viewport: vp.height, scale: target))
        animationToken += 1
        animationTask?.cancel()
        guard animated else {
            rawScale = target
            rawOffset = targetOffset
            publish()
            return
        }
        let task = Task { [weak self] in
            guard let self else { return }
            await self.animate(scale: target, offset: targetOffset, omega: DampedSpring(omega: 280.0.squareRoot(), zeta: 1).omega)
        }
        animationTask = task
        await task.value
    }

    /// Back to `minScale`, content centered.
    @MainActor public func resetZoom(animated: Bool = true) async {
        await setZoomScale(minScale, animated: animated)
    }

    // MARK: Animation plumbing

    private func nextToken() -> Int {
        MainActor.assumeIsolated {
            animationToken += 1
            animationTask?.cancel()
            return animationToken
        }
    }

    /// Advances one frame: the composition's clock when composed (virtual in tests), else wall time.
    @MainActor private func frame(_ clock: FrameClock?) async -> Int64 {
        if let c = FrameClock.current ?? clock { return await c.awaitFrame() }
        return await withFrameNanos()
    }

    /// Animates scale and offset together on critically damped springs toward the targets
    /// (`zeta = 1`, `omega = sqrt(stiffness)`; stiffness 280 ≈ 0.35 s response).
    @MainActor func animate(scale targetScale: CGFloat, offset targetOffset: CGPoint, omega: CGFloat, token: Int? = nil) async {
        let token = token ?? animationToken
        defer { if token == animationToken { zoomingState.value = false; panningState.value = false } }
        let s0 = effectiveScale(rawScale)
        let o0 = rawOffset
        let spring = DampedSpring(omega: omega, zeta: 1)
        var first: Int64?
        while !Task.isCancelled, token == animationToken {
            let now = await frame(clock)
            guard token == animationToken else { return }
            if first == nil { first = now }
            let t = CGFloat(now - first!) / 1e9
            let s = spring.state(x0: s0 - targetScale, v0: 0, t: t).x + targetScale
            let x = spring.state(x0: o0.x - targetOffset.x, v0: 0, t: t).x + targetOffset.x
            let y = spring.state(x0: o0.y - targetOffset.y, v0: 0, t: t).x + targetOffset.y
            rawScale = s
            rawOffset = CGPoint(x: x, y: y)
            publish()
            if abs(s - targetScale) < 0.0005, abs(x - targetOffset.x) < 0.25, abs(y - targetOffset.y) < 0.25, t > 0.05 {
                break
            }
        }
        if token == animationToken {
            rawScale = targetScale
            rawOffset = targetOffset
            publish()
        }
    }
}

/// Per-axis `ScrollScope` so `DecayFlingBehavior` flings one axis of a `ZoomableState`.
private final class AxisScope: ScrollScope {
    let state: ZoomableState
    let horizontal: Bool
    init(state: ZoomableState, horizontal: Bool) { self.state = state; self.horizontal = horizontal }
    func scrollBy(_ pixels: CGFloat) -> CGFloat { state.scrollAxis(horizontal: horizontal, pixels) }
}

/// Compose's `rememberZoomableState`.
public func rememberZoomableState(minScale: CGFloat = 1, maxScale: CGFloat = 4, doubleTapScale: CGFloat = 2.5,
                                  bouncesZoom: Bool = true,
                                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> ZoomableState {
    let s = remember(file: file, line: line, column: column) {
        ZoomableState(minScale: minScale, maxScale: maxScale, doubleTapScale: doubleTapScale, bouncesZoom: bouncesZoom)
    }
    if s.clock == nil { s.clock = Composer.current?.composition.recomposer?.frameClock }
    return s
}

// MARK: - The gesture driver

private enum ZoomableGestures {
    /// One zoomable gesture: two-finger pinch (focal-point anchored, zoom rubber banding) and
    /// single-finger pan with edge rubber banding, fling and bounce.
    static func run(_ scope: PointerInputScope, _ state: ZoomableState,
                    onSingleTapUp: @escaping (PointerInputChange) -> Void = { _ in }) async throws {
        try await scope.awaitEachGesture { ev in
            let slop = ev.viewConfiguration.touchSlop
            let maxTapMillis = ev.viewConfiguration.longPressTimeoutMillis
            state.setViewport(ev.size)
            let first = try await ev.awaitFirstDown(requireUnconsumed: false)
            state.beginGesture()
            var positions: [PointerId: CGPoint] = [first.id: first.position]
            var pastSlop = false
            var sawMultiTouch = false
            var lastUp: PointerInputChange?
            var zoomAccum: CGFloat = 1
            var panAccum = CGPoint.zero
            var pinchBegan = false
            var activeId = first.id
            let tracker = VelocityTracker()
            #if os(Android) || os(Linux)
            tracker.addPointerInputChange(first)
            #else
            tracker.addPosition(timeMillis: Double(first.uptimeMillis), position: first.position)
            #endif

            func finish(cancelled: Bool) {
                if pinchBegan {
                    state.endZoomGesture()  // springs the rubber-banded scale/offset back if needed
                } else if pastSlop {
                    #if os(Android) || os(Linux)
                    if let up = lastUp { tracker.addPointerInputChange(up) }     // rested 40 ms before the lift: no speed
                    #endif
                    let v = tracker.calculateVelocity()
                    state.endPanGesture(velocity: cancelled ? .zero : CGPoint(x: v.x, y: v.y))
                } else {
                    state.endPanGesture(velocity: .zero)
                    if !cancelled, !sawMultiTouch, let up = lastUp,
                       up.uptimeMillis - first.uptimeMillis < maxTapMillis {
                        onSingleTapUp(up)
                    }
                }
            }

            while true {
                let e = try await ev.awaitPointerEvent()
                for c in e.changes {
                    if c.pressed { positions[c.id] = c.position }
                    else { positions.removeValue(forKey: c.id); lastUp = c }
                }
                if positions.count >= 2 { sawMultiTouch = true }
                if e.changes.contains(where: { $0.isConsumed }) {
                    finish(cancelled: true)
                    return
                }
                let pressed = positions.count

                if pressed >= 2 {
                    // Pinch: zoom + centroid pan (Compose's transform detector math).
                    let zoomChange = e.calculateZoom()
                    let panChange = e.calculatePan()
                    let centroid = e.calculateCentroid(useCurrent: false)
                    if !pastSlop {
                        zoomAccum *= zoomChange
                        panAccum = CGPoint(x: panAccum.x + panChange.x, y: panAccum.y + panChange.y)
                        let centroidSize = e.calculateCentroidSize(useCurrent: false)
                        if abs(1 - zoomAccum) * centroidSize > slop || hypot(panAccum.x, panAccum.y) > slop {
                            pastSlop = true
                            pinchBegan = true
                            state.applyPinch(zoom: zoomAccum, pan: panAccum, centroid: centroid)
                        }
                    } else {
                        if !pinchBegan { pinchBegan = true }
                        state.applyPinch(zoom: zoomChange, pan: panChange, centroid: centroid)
                    }
                    if pastSlop {
                        for c in e.changes where c.positionChanged() { c.consume() }
                    }
                } else if pressed == 1 {
                    guard let change = e.changes.first(where: { $0.id == activeId && $0.pressed })
                        ?? e.changes.first(where: { $0.pressed }) else { continue }
                    if change.id != activeId {
                        // A pinch finger lifted: keep panning with the remaining one.
                        activeId = change.id
                        tracker.resetTracking()
                        pastSlop = pastSlop || pinchBegan
                        pinchBegan = false
                    }
                    let d = change.positionChange()
                    if !pastSlop {
                        panAccum = CGPoint(x: panAccum.x + d.x, y: panAccum.y + d.y)
                        let len = hypot(panAccum.x, panAccum.y)
                        if len >= slop {
                            pastSlop = true
                            // UIScrollView's pan starts at recognition: the slop distance doesn't scroll.
                            let over = CGPoint(x: panAccum.x - panAccum.x / len * slop, y: panAccum.y - panAccum.y / len * slop)
                            state.applyPan(over)
                        }
                    } else {
                        state.applyPan(d)
                    }
                    #if os(Android) || os(Linux)
                    tracker.addPointerInputChange(change)
                    #else
                    tracker.addPosition(timeMillis: Double(change.uptimeMillis), position: change.position)
                    #endif
                    // With nowhere to pan the moves are a list's or a pager's.
                    if pastSlop, state.canPan, change.positionChanged() { change.consume() }
                }

                if !e.changes.contains(where: { $0.pressed }) {
                    finish(cancelled: false)
                    return
                }
            }
        }
    }
}

// MARK: - Modifier

public extension Modifier {
    /// The zoomable scroll container's gestures and transform for `state`'s viewport (the modified
    /// node clips its content and zooms/pans it like a `UIScrollView`).
    __consuming func zoomable(_ state: ZoomableState, enabled: Bool = true,
                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        guard enabled else { return self }
        return self
            .clipToBounds()
            .onSizeChanged(file: file, line: line, column: column) { state.setViewport($0) }
            // Strong claim for two-finger pinch AND single-finger pan when zoomed/overflowing (yields
            // to outer pager/navigation when zoomed out and unable to pan further).
            .pointerInput(ObjectIdentifier(state), "zoomable-pinch") { scope in
                scope.claimGestures(.multiTouch)
            }
            .pointerInput(ObjectIdentifier(state), "zoomable-pan-claim") { scope in
                scope.claimGestures(.drag)
                scope.claimsOnly { state.canPan }
            }
            .pointerInput(ObjectIdentifier(state), "zoomable-gestures") { scope in
                var lastTapTime: Int64 = -10_000
                var lastTapPoint: CGPoint = .zero
                let minDt = scope.viewConfiguration.doubleTapMinTimeMillis
                let maxDt = scope.viewConfiguration.doubleTapTimeoutMillis
                try await ZoomableGestures.run(scope, state, onSingleTapUp: { up in
                    let dt = up.uptimeMillis - lastTapTime
                    let near = hypot(up.position.x - lastTapPoint.x, up.position.y - lastTapPoint.y) <= 28
                    if dt >= minDt, dt <= maxDt, near {
                        lastTapTime = -10_000
                        state.onDoubleTap(at: up.position)
                    } else {
                        lastTapTime = up.uptimeMillis
                        lastTapPoint = up.position
                    }
                })
            }
            .graphicsLayer(file: file, line: line, column: column) { layer in
                // Draw phase only: zooming and panning never recompose or re-record the content.
                let s = state.zoomScale
                let vp = state.viewportSize, cs = state.contentSize
                let off = state.contentOffset
                layer.scaleX = s
                layer.scaleY = s
                layer.translationX = state.centeringInset(s * cs.width, vp.width) - off.x
                layer.translationY = state.centeringInset(s * cs.height, vp.height) - off.y
                layer.transformOrigin = TransformOrigin(0, 0)
            }
    }
}

// MARK: - ZoomableBox

/// The zoomable scroll container: a clipped viewport that zooms and pans `content` with
/// `UIScrollView`'s pinch, pan, double-tap and bounce physics (§3.1.1). Fills the incoming
/// constraints, like `UIScrollView` fills its frame.
public func ZoomableBox(state: ZoomableState? = nil, minScale: CGFloat = 1, maxScale: CGFloat = 4,
                        doubleTapScale: CGFloat = 2.5, bouncesZoom: Bool = true,
                        modifier: Modifier = .empty, contentAlignment: Alignment = .center,
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                        content: @escaping () -> Void) {
    let s = state ?? rememberZoomableState(minScale: minScale, maxScale: maxScale,
                                           doubleTapScale: doubleTapScale, bouncesZoom: bouncesZoom,
                                           file: file, line: line, column: column)
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    s.taskScope = scope
    if s.clock == nil { s.clock = Composer.current?.composition.recomposer?.frameClock }
    Box(Modifier.fillMaxSize().then(modifier).zoomable(s, file: file, line: line, column: column)) {
        // Measure the zoomable content unconstrained on maxW/maxH (min = 0, max = .infinity when unbounded,
        // or the child's own sizing) so `s.contentSize` reports the content's true unscaled size (e.g. 800x900)
        // instead of clamping to the 390x844 viewport!
        Layout(file: file, line: line, column: column, content: {
            Box(contentAlignment: contentAlignment, content: content)
        }) { scope, measurables, c in
            guard let m = measurables.first else { return scope.layout(c.minW, c.minH) }
            let p = m.measure(Constraints(minW: 0, maxW: .infinity, minH: 0, maxH: .infinity))
            s.setContentSize(CGSize(width: p.width, height: p.height))
            return scope.layout(max(c.minW, min(p.width, c.maxW)),
                                max(c.minH, min(p.height, c.maxH))) { _ in
                p.place(x: 0, y: 0)
            }
        }
    }
}
#endif
