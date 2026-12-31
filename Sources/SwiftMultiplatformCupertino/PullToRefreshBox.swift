/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

/// Compose's PullToRefreshBox with the iOS refresh control.
public func PullToRefreshBox(isRefreshing: Bool, onRefresh: @escaping () -> Void, _ modifier: Modifier = .empty,
                             state: PullToRefreshState? = nil, enabled: Bool = true,
                             indicator: ((PullToRefreshState, Bool) -> Void)? = nil,
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                             content: @escaping () -> Void) {
    guard let c = Composer.current else { preconditionFailure("PullToRefreshBox outside composition") }
    let key = siteKey(file, line, column)
    let refresh = c.rememberCallback(key &+ 1, onRefresh)
    let ptr = state ?? c.rememberImpl(key &+ 2, keys: []) { PullToRefreshState() }
    ptr.onRefresh = { refresh.fn() }
    ptr.enabled = enabled
    ptr.clock = c.composition.recomposer?.frameClock
    restartable(key, [isRefreshing, modifier, enabled, ObjectIdentifier(ptr)] as [Any] + [content as Any, indicator as Any]) {
        LaunchedEffect(isRefreshing) { _ in await ptr.refreshingChanged(isRefreshing) }
        Box(modifier.clipToBounds().nestedScroll(ptr).onSizeChanged { ptr.containerHeight = max(1, $0.height) }) {
            // Indicator in the revealed gap (drawn under the content's top edge).
            Box(Modifier.fillMaxWidth().offset { CGPoint(x: 0, y: max(0, ptr.offset - 20) / 2 - 2) }, contentAlignment: .topCenter) {
                // Its own scope: it follows the pull, the content doesn't have to.
                restartable(key &+ 3, [ObjectIdentifier(ptr), isRefreshing, indicator as Any]) {
                    if let indicator { indicator(ptr, isRefreshing) } else { PullToRefreshDefaults.Indicator(ptr, isRefreshing) }
                }
            }
            Box(Modifier.fillMaxSize().offset { CGPoint(x: 0, y: ptr.offset) }) { content() }
        }
    }
}

extension PullToRefreshDefaults {
    /// The iOS spinner: spokes appear with the pull, spin once refreshing.
    public static func Indicator(_ state: PullToRefreshState, _ isRefreshing: Bool) {
        let fraction = min(1, state.distanceFraction)
        let visible = isRefreshing || state.offset > 1
        ActivityIndicator(Modifier.alpha(visible ? 1 : 0), isAnimating: isRefreshing,
                          progress: isRefreshing ? nil : fraction)
    }
}
#endif
