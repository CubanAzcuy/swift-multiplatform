/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// `NavigationStack`'s back swipe for pages that something else draws (SwiftMultiplatformNavigationUI's `NavDisplay`): the same
/// gesture, the same springs after letting go and the same rule for going back or returning.
public final class CupertinoBackSwipe {
    private let nav = NavigationController()
    public var scope: TaskScope? { get { nav.scope } set { nav.scope = newValue } }
    /// The swipe went back: take the page away.
    public var onBack: () -> Void = {}
    /// The page is on its way back after a swipe that did not go far enough.
    public var onCancel: () -> Void = {}
    private var wasSwiping = false
    /// The pages: their `BackHandler`s come before the swipe.
    public var backScope: BackScope?

    public init() {
        nav.returnsAfterExit = false
        nav.onHostedBack = { [unowned self] in backScope?.goBack(from: .swipe) ?? false }
        nav.hostedScope = { [unowned self] in backScope }
        nav.onExit = { [unowned self] in
            backScope?.dispatcher?.lastSource = .swipe
            onBack()
            wasSwiping = false
            MainActor.assumeIsolated { nav.progress.snapTo(1) }
        }
    }

    /// How far back the swipe is, 0 to 1; nil when there is none. Observable.
    public var progress: Float? {
        let shown = nav.progress.asState.value
        let swiping = nav.dragging.value || shown < 1
        // Not from inside the getter: whoever reads may be composing, and the callback may write state.
        if wasSwiping, !swiping { let cancel = onCancel; Task { @MainActor in cancel() } }
        wasSwiping = swiping
        return swiping ? min(1, max(0, 1 - shown)) : nil
    }

    /// Goes on the box the pages are in.
    public func modifier(enabled: Bool) -> Modifier {
        let size = Modifier.empty.onSizeChanged { [nav] in nav.width = $0.width; nav.height = $0.height }
        guard enabled else { return size }
        if Composer.current != nil { nav.mirrored = LocalLayoutDirection.current == .rtl }
        return size.pointerInput("nav-back-swipe", ObjectIdentifier(self)) { [nav] s in try await s.detectInteractiveBack(nav) }
    }
}
#endif
