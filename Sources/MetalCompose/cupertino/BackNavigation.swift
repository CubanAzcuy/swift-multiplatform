#if canImport(UIKit)
import UIKit

// Going back: one action behind the bar's back button, the swipes and code (`LocalDismiss`), which a `BackHandler` can
// take over, and `NavigationScaffold`, the iOS header with those gestures for apps with their own navigation.

/// How a page arrives, and which way it leaves (UINavigationController push, UIModalPresentationFullScreen).
public enum NavigationPresentation: Equatable {
    /// Slides in from the trailing side; swiping right from anywhere takes it back.
    case push
    /// Slides up over the page; swiping down (or pulling its content down at the top) takes it back.
    case cover
}

/// Compose's `OnBackPressedDispatcher`: the enabled handlers, the innermost last.
public final class BackDispatcher {
    final class Handler { var isEnabled: () -> Bool = { false }; var action: () -> Void = {} }
    private var handlers: [Handler] = []
    /// Someone inside would take a back action (so a host's own back gesture should stand down).
    public var canGoBack: Bool { handlers.contains { $0.isEnabled() } }
    /// Runs the innermost enabled handler; false when there is none.
    @discardableResult public func goBack() -> Bool {
        guard let h = handlers.last(where: { $0.isEnabled() }) else { return false }
        h.action()
        return true
    }
    func add(_ h: Handler) { handlers.append(h) }
    func remove(_ h: Handler) { handlers.removeAll { $0 === h } }
}
public let LocalBackDispatcher = staticCompositionLocalOf { Optional<BackDispatcher>.none }

/// Compose's `BackHandler(enabled) { … }`: while it is composed and enabled, the back button, the back swipe and
/// `LocalDismiss` run `onBack` instead of leaving the page ("Discard changes?").
public func BackHandler(enabled: Bool = true, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                        onBack: @escaping () -> Void) {
    backHandler(isEnabled: { enabled }, file: file, line: line, column: column, onBack: onBack)
}

/// `isEnabled` is asked when a back action arrives, so it needs no recomposition to change.
func backHandler(isEnabled: @escaping () -> Bool, file: StaticString, line: UInt, column: UInt, onBack: @escaping () -> Void) {
    guard let dispatcher = LocalBackDispatcher.current else { return }
    let handler = remember(file: file, line: line, column: column) { BackDispatcher.Handler() }
    SideEffect { handler.isEnabled = isEnabled; handler.action = onBack }
    DisposableEffect(ObjectIdentifier(dispatcher), file: file, line: line, column: column) {
        dispatcher.add(handler)
        return { dispatcher.remove(handler) }
    }
}

/// The iOS header (inline or large title, back button, bar items) over `content`, for a screen shown by your own
/// navigation. `onBack` runs after the back button, the swipe in the direction of `presentation`, or `LocalDismiss`;
/// remove the screen in it. Inside a `NavigationStack` use `NavigationTitle` and `ToolbarItems` in the page instead.
public func NavigationScaffold(_ title: String, displayMode: NavigationBarTitleDisplayMode = .automatic,
                               modifier: Modifier = .empty, presentation: NavigationPresentation = .push,
                               swipeToGoBack: Bool = true, onBack: (() -> Void)? = nil,
                               leading: (() -> Void)? = nil, trailing: (() -> Void)? = nil,
                               file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                               content: @escaping () -> Void) {
    NavigationStack(modifier: modifier, presentation: presentation, swipeToGoBack: swipeToGoBack, onBack: onBack,
                    file: file, line: line, column: column) {
        NavigationTitle(title, displayMode: displayMode)
        ToolbarItems(leading: leading, trailing: trailing)
        content()
    }
}

/// Pulling a cover's content down at its top drags the page; pushing back up returns it first.
final class CoverScrollConnection: NestedScrollConnection {
    unowned let nav: NavigationController
    init(_ nav: NavigationController) { self.nav = nav }

    func onPreScroll(_ available: CGPoint, source: NestedScrollSource) -> CGPoint {
        MainActor.assumeIsolated {
            guard source == .userInput, nav.dragging.value, available.y < 0 else { return .zero }
            let use = min(-available.y, nav.pages.value.last?.zoom != nil ? CGFloat(nav.zoomPull.value) : CGFloat(1 - nav.progress.value) * nav.height)
            nav.drag(by: -use, axis: .cover)
            return CGPoint(x: 0, y: -use)
        }
    }
    func onPostScroll(consumed: CGPoint, available: CGPoint, source: NestedScrollSource) -> CGPoint {
        MainActor.assumeIsolated {
            guard source == .userInput, available.y > 0, nav.dragging.value || nav.beginDrag(.cover) else { return .zero }
            nav.drag(by: available.y, axis: .cover)
            return CGPoint(x: 0, y: available.y)
        }
    }
    @MainActor func onPreFling(_ available: Velocity) async -> Velocity {
        guard nav.dragging.value else { return .Zero }
        nav.endDrag(velocity: available.y, axis: .cover)
        return available
    }
}

extension PointerInputScope {
    /// The interactive way back, moving the page with the finger 1:1: rightward for a push, from anywhere on the page
    /// (iOS 26), downward for a cover. It completes when thrown, or released past the middle.
    /// A page that zooms goes both ways: `axis`.
    func detectInteractiveBack(_ nav: NavigationController, _ axis: NavigationPresentation? = nil) async throws {
        let axis = axis ?? assumeMainActor { nav.moving?.presentation ?? nav.rootPresentation }
        let horizontal = axis == .push
        claimGestures([horizontal ? .horizontal : .vertical, .yieldsToScroll])
        try await awaitEachGesture { scope in
            let down = try await scope.awaitFirstDown(requireUnconsumed: false)
            assumeMainActor { if !nav.dragging.value { nav.zoomFinger = down.position } }
            // A scroller under the finger that can still scroll back takes the swipe.
            if ComposeView.gestureDebug { NSLog("MCGESTURE back down axis=%@ can=%d", "\(axis)", self.scrollContainerCanScroll(at: down.position, horizontal: horizontal, fingerTowardStart: true) ? 1 : 0) }
            if self.scrollContainerCanScroll(at: down.position, horizontal: horizontal, fingerTowardStart: true) { return }
            func along(_ p: CGPoint) -> CGFloat { horizontal ? p.x : p.y }
            var overSlop: CGFloat = 0
            let drag = try await scope.awaitTouchSlopOrCancellation(down.id, orientation: horizontal ? .horizontal : .vertical) { change, over in
                guard along(over) > 0 else { return }          // the other way: not ours
                change.consume(); overSlop = along(over)
            }
            if ComposeView.gestureDebug { NSLog("MCGESTURE back slop %d", drag == nil ? 0 : 1) }
            guard let drag, assumeMainActor({ nav.beginDrag(axis) }) else { return }
            let tracker = VelocityTracker()
            tracker.addPosition(timeMillis: Double(drag.uptimeMillis), position: drag.position)
            assumeMainActor { nav.drag(by: overSlop, axis: axis) }
            let ended = try await scope.drag(drag.id) { change in
                tracker.addPosition(timeMillis: Double(change.uptimeMillis), position: change.position)
                let d = along(change.positionChange())
                MainActor.assumeIsolated { nav.drag(by: d, axis: axis) }
                change.consume()
            }
            let v = tracker.calculateVelocity()
            assumeMainActor { nav.endDrag(velocity: ended ? (horizontal ? v.x : v.y) : nil, axis: axis) }
        }
    }

    /// Two fingers closing on a page that zoomed in make it smaller, and it goes back into its cell when they let go.
    /// Something on the page that takes two fingers itself (a picture that zooms) comes first.
    func detectZoomPinch(_ nav: NavigationController) async throws {
        try await awaitEachGesture { scope in
            let down = try await scope.awaitFirstDown(requireUnconsumed: false)
            let slop = scope.viewConfiguration.touchSlop, tracker = VelocityTracker()
            var scale: CGFloat = 1, live = false, inner: Bool?
            var last = down.position
            while true {
                let e = try await scope.awaitPointerEvent(.initial)
                let fingers = e.changes.filter { $0.pressed }.count
                if fingers >= 2 {
                    if inner == nil { inner = self.multiTouchIsTaken(at: down.position) }
                    if inner == true { return }
                    scale *= e.calculateZoom()
                    let c = e.calculateCentroid()
                    if !live, scale < 1, (1 - scale) * e.calculateCentroidSize() > slop {
                        scale = 1
                        guard assumeMainActor({ nav.beginPinch(at: c) }) else { return }
                        live = true
                        self.claimGestures(.multiTouch)
                    }
                    last = c
                }
                if live {
                    let pull = assumeMainActor { () -> CGFloat in
                        if fingers >= 2 { nav.pinch(scale: scale, at: last) }
                        return CGFloat(nav.zoomPull.value)
                    }
                    if fingers >= 2, let t = e.changes.first?.uptimeMillis { tracker.addPosition(timeMillis: Double(t), position: CGPoint(x: 0, y: pull)) }
                    for c in e.changes { c.consume() }
                }
                if live ? fingers < 2 : fingers == 0 { break }
            }
            guard live else { return }
            let v = tracker.calculateVelocity().y
            assumeMainActor { nav.releaseZoom(velocity: v) }
            // The finger that is left doesn't scroll the page.
            while true {
                let e = try await scope.awaitPointerEvent(.initial)
                for c in e.changes { c.consume() }
                if !e.changes.contains(where: { $0.pressed }) { return }
            }
        }
    }
}
#endif
