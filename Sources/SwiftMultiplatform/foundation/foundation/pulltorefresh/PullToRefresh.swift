/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit

// Pull to refresh with UIRefreshControl's behaviour on Compose's PullToRefreshBox API: the content
// rubber-bands down, spokes of the spinner appear as you pull, refresh begins *during* the pull once the
// threshold is crossed (light haptic), and the content rests at the spinner's height until
// `isRefreshing` goes false, then springs back. Wired through nested scroll like Compose's.

/// UIRefreshControl metrics (points).
public enum PullToRefreshDefaults {
    /// Displayed pull at which refreshing starts.
    public static var threshold: CGFloat = 108
    /// Content offset held while refreshing.
    public static var refreshingOffset: CGFloat = 60
    /// Refresh on release instead of during the pull (Material behaviour).
    public static var triggerOnRelease = false
}

public final class PullToRefreshState: NestedScrollConnection {
    /// Resting offset (0, or refreshingOffset while refreshing); animated.
    let baseState = mutableStateOf(CGFloat(0))
    /// Unresisted pull beyond the base.
    let rawState = mutableStateOf(CGFloat(0))
    package var containerHeight: CGFloat = 600
    var isRefreshing = false
    package var enabled = true
    package var onRefresh: () -> Void = {}
    private var triggered = false
    private var settleToken = 0
    package weak var clock: FrameClock?

    public init() {}

    /// Distance the content is displaced (observable; read in layout/draw).
    public var offset: CGFloat { baseState.value + Self.rubberBand(rawState.value, containerHeight) }
    /// Pull progress toward the threshold (1 = refresh triggers).
    public var distanceFraction: CGFloat { offset / PullToRefreshDefaults.threshold }
    public var isAnimating: Bool { settleToken > 0 }

    static func rubberBand(_ x: CGFloat, _ d: CGFloat) -> CGFloat {
        guard x > 0 else { return 0 }
        return (1 - 1 / (x * 0.55 / max(1, d) + 1)) * d
    }

    // MARK: NestedScrollConnection (finger-direction sign: y > 0 = pulling down)

    public func onPreScroll(_ available: CGPoint, source: NestedScrollSource) -> CGPoint {
        // Pushing back up while stretched: shrink the pull before the list scrolls.
        guard available.y < 0, rawState.untrackedValue > 0 else { return .Zero }
        let used = min(-available.y, rawState.untrackedValue)
        rawState.value = rawState.untrackedValue - used
        return CGPoint(x: 0, y: -used)
    }

    public func onPostScroll(consumed: CGPoint, available: CGPoint, source: NestedScrollSource) -> CGPoint {
        guard enabled, source == .UserInput, available.y > 0 else { return .Zero }
        settleToken += 1                                   // a drag interrupts a settle
        rawState.value = rawState.untrackedValue + available.y
        if !PullToRefreshDefaults.triggerOnRelease { checkTrigger() }
        return CGPoint(x: 0, y: available.y)
    }

    @MainActor public func onPreFling(_ available: Velocity) async -> Velocity {
        guard rawState.untrackedValue > 0 else { return .Zero }
        if PullToRefreshDefaults.triggerOnRelease { checkTrigger() }
        await settle(to: (isRefreshing || triggered) ? PullToRefreshDefaults.refreshingOffset : 0)
        guard triggered, !isRefreshing else { return available }
        // An onRefresh that started nothing: two frames for a recomposition to say otherwise, then hide, as Compose does.
        for _ in 0..<2 { _ = await clock?.awaitFrame() }
        if triggered, !isRefreshing, rawState.untrackedValue == 0 { triggered = false; await settle(to: 0) }
        return available                                   // the pull takes the whole release
    }

    @MainActor public func onPostFling(consumed: Velocity, available: Velocity) async -> Velocity { .Zero }

    private func checkTrigger() {
        guard !triggered, !isRefreshing,
              baseState.untrackedValue + Self.rubberBand(rawState.untrackedValue, containerHeight) >= PullToRefreshDefaults.threshold
        else { return }
        triggered = true
        MainActor.assumeIsolated { Haptics.impact(.light) }
        onRefresh()
    }

    /// isRefreshing changed: hold at the spinner height, or spring back once done.
    @MainActor package func refreshingChanged(_ refreshing: Bool) async {
        isRefreshing = refreshing
        if refreshing {
            if rawState.untrackedValue == 0 { await settle(to: PullToRefreshDefaults.refreshingOffset) }
        } else {
            triggered = false
            if rawState.untrackedValue == 0 { await settle(to: 0) }
        }
    }

    /// UIScrollView's bounce: critically damped spring, ω = 10 (the same as the overscroll bounce).
    @MainActor private func settle(to target: CGFloat) async {
        settleToken += 1
        let my = settleToken
        let from = offset
        rawState.value = 0
        baseState.value = from
        _ = await animateScalar(from: from, to: target, velocity: 0, spec: .spring(dampingRatio: 1, stiffness: 100),
                                clock: clock, isCurrent: { [weak self] in self?.settleToken == my }) { [weak self] v in
            guard let self, self.settleToken == my else { return }
            self.baseState.value = v
        }
        if settleToken == my { baseState.value = target; settleToken = 0 }
    }
}

public func rememberPullToRefreshState(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> PullToRefreshState {
    remember(file: file, line: line, column: column) { PullToRefreshState() }
}

#endif
