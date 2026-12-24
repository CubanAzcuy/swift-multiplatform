/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
import MetalComposeRuntime

/// `NavigationStack`'s back swipe for pages that something else draws (ComposeNavigationUI's `NavDisplay`): the same
/// gesture, the same springs after letting go and the same rule for going back or returning.
public final class CupertinoBackSwipe {
    private let nav = NavigationController()
    public var scope: TaskScope? { get { nav.scope } set { nav.scope = newValue } }
    /// The swipe went back: take the page away.
    public var onBack: () -> Void = {}
    /// The page is on its way back after a swipe that did not go far enough.
    public var onCancel: () -> Void = {}
    private var wasSwiping = false
    private let handler = BackDispatcher.Handler()
    private weak var dispatcher: BackDispatcher?

    public init() {
        nav.returnsAfterExit = false
        nav.onHostedBack = { [unowned self] in dispatcher?.goBack(inside: handler, from: .swipe) ?? false }
        nav.hostedDispatcher = { [unowned self] in dispatcher.map { ($0, handler) } }
        nav.onExit = { [unowned self] in
            dispatcher?.lastSource = .swipe
            onBack()
            wasSwiping = false
            MainActor.assumeIsolated { nav.progress.snapTo(1) }
        }
    }

    /// How far back the swipe is, 0 to 1; nil when there is none. Observable.
    public var progress: Float? {
        let shown = nav.progress.asState.value
        let swiping = nav.dragging.value || shown < 1
        if wasSwiping, !swiping { onCancel() }
        wasSwiping = swiping
        return swiping ? min(1, max(0, 1 - shown)) : nil
    }

    /// The `BackHandler` that takes a page away. Those inside the pages come before it, also for the swipe.
    public func backHandler(enabled: Bool, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, onBack: @escaping () -> Void) {
        dispatcher = LocalBackDispatcher.current
        MetalCompose.backHandler(isEnabled: { enabled }, handler: handler, file: file, line: line, column: column, onBack: onBack)
    }

    /// Goes on the box the pages are in.
    public func modifier(enabled: Bool) -> Modifier {
        let size = Modifier.empty.onSizeChanged { [nav] in nav.width = $0.width; nav.height = $0.height }
        guard enabled else { return size }
        return size.pointerInput("nav-back-swipe", ObjectIdentifier(self)) { [nav] s in try await s.detectInteractiveBack(nav) }
    }
}
#endif
