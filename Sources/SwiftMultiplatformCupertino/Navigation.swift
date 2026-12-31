#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

// NavigationStack / NavigationLink / navigation bar, with UINavigationController's motion: pages slide in
// on the measured push spring (ζ 1.17, k 750) while the page below moves 30 % the other way, the back swipe
// follows the finger from the leading edge, and a large title collapses into the inline title as content
// scrolls (nested scroll), snapping to expanded/collapsed when the scroll settles.

public enum NavigationBarTitleDisplayMode: Equatable {
    /// Large for the root page, inline for pushed pages.
    case automatic, large, inline
}

/// One page: its bar configuration (set by `NavigationTitle` / `ToolbarItems` from inside the page).
public final class NavigationPage {
    let id: Int
    /// The root of a split view's column (`ColumnStack`), and whether the column's content is a NavigationStack of its own.
    var isColumn = false
    let holdsStack = mutableStateOf(false)
    let content: () -> Void
    let title = mutableStateOf(Optional<String>.none)
    let displayMode = mutableStateOf(NavigationBarTitleDisplayMode.automatic)
    let trailing = mutableStateOf(Optional<() -> Void>.none, policy: neverEqualPolicy())
    let leading = mutableStateOf(Optional<() -> Void>.none, policy: neverEqualPolicy())
    let barHidden = mutableStateOf(false)
    let subtitle = mutableStateOf(Optional<String>.none)
    let barSlide = BarSlideConnection()
    /// How far an inspector beside the page is open: the trailing items then stand 10 pt further in, on its panel.
    let inspector = mutableStateOf(Optional<() -> CGFloat>.none, policy: neverEqualPolicy())
    /// The content's own background (a grouped list), shown behind the bar too.
    let background = mutableStateOf(Optional<Color>.none)
    let search = mutableStateOf(Optional<() -> Void>.none, policy: neverEqualPolicy())
    /// Whether a search field is docked in the bar (adds to the content's top inset).
    let hasSearch = mutableStateOf(false)
    let bottomBar = mutableStateOf(Optional<() -> Void>.none, policy: neverEqualPolicy())
    /// Height of the bar at rest (with the large title and a docked search field); lists start below it.
    let barHeight = mutableStateOf(CGFloat(0))
    let bottomToolbarHeight = mutableStateOf(CGFloat(0))
    let titleMenu = mutableStateOf([MenuItem](), policy: neverEqualPolicy()), hasTitleMenu = mutableStateOf(false)
    let topEdge = mutableStateOf(ScrollEdgeEffectStyle.automatic), bottomEdge = mutableStateOf(ScrollEdgeEffectStyle.automatic)
    let safeTop = mutableStateOf(Optional<() -> Void>.none, policy: neverEqualPolicy()), safeBottom = mutableStateOf(Optional<() -> Void>.none, policy: neverEqualPolicy())
    /// A TV's search takes the title's row and more.
    let tvSearch = mutableStateOf(false)
    let safeTopHeight = mutableStateOf(CGFloat(0)), safeBottomHeight = mutableStateOf(CGFloat(0))
    let contentAnchor = NodeAnchor()
    /// The search field sits in the bottom toolbar rather than under the title.
    let searchInToolbar = mutableStateOf(false)
    /// Whether this page may put its search field at the bottom of the screen (iOS 26, compact width, no tab bar) and whether the
    /// field itself allows it.
    let bottomSearchFits = mutableStateOf(false), searchMayDock = mutableStateOf(false)
    let hasBottomBar = mutableStateOf(false)
    let largeTitle = mutableStateOf(false)
    /// SwiftUI on iPhone (iOS 26.5): the field floats at the bottom, but stays under the title beside a tab bar or a bottom toolbar.
    var searchDocked: Bool {
        hasSearch.value && !searchInToolbar.value && bottomSearchFits.value && searchMayDock.value && !hasBottomBar.value && !toolbar(.bottomBar).hasItems.value
    }
    /// The user is searching in the docked field: it stays so without the keyboard, until the X is tapped. The bar makes room for the list.
    let searching = mutableStateOf(false), searchHidBar = mutableStateOf(false)
    /// 0 = at rest, 1 = searching.
    let searchMotion = Animatable(Float(0), converter: .float)
    /// How much further up the content stands while searching; `searchListSpace` is the space a list then puts above its first row.
    var searchShift: CGFloat = 0, searchListSpace: CGFloat = 0
    let searchExtras = mutableStateOf(Optional<SearchExtras>.none, policy: neverEqualPolicy())
    var endSearch: () -> Void = {}
    /// How far the content is drawn from where it is laid out, on its way between the two.
    var searchOffset: CGFloat { (searchShift - searchListSpace) * ((searching.value ? 1 : 0) - CGFloat(searchMotion.asState.value)) }
    var searchUnderTitle: Bool { hasSearch.value && !searchInToolbar.value && !searchDocked && !searchInBar && !searchTucked }
    /// A split view's sidebar shows no field until its list is pulled down (SwiftUI, iPadOS 26.5).
    var isSidebar = false
    let searchRevealed = mutableStateOf(false)
    var searchTucked: Bool { isSidebar && !searchRevealed.value }
    /// On a Mac and in a wide window of an iPad the field stands at the end of the bar (not with scopes or suggestions, which
    /// need room below it).
    var endsWithSearch = false
    /// An iPad's field in the bar is wider while it is being typed in.
    let barSearchFocused = mutableStateOf(false)
    var searchInBar: Bool { endsWithSearch && hasSearch.value && searchMayDock.value && !searchInToolbar.value }
    private var toolbars: [ToolbarPlacement: ToolbarEntries] = [:]
    func toolbar(_ p: ToolbarPlacement) -> ToolbarEntries {
        if let t = toolbars[p] { return t }
        let t = ToolbarEntries(); toolbars[p] = t
        return t
    }
    let titleCollapse = LargeTitleConnection()
    let edgeTone = ScrollEdgeTone(), bottomEdgeTone = ScrollEdgeTone()
    let backButtonHidden = mutableStateOf(false)
    let presentation: NavigationPresentation
    /// Its bar, which a zoom leaves where it is.
    let barAnchor = NodeAnchor()
    /// The cell it zooms out of.
    var zoom: GlassKey?
    /// How it moves, when something else moves it (HostedPages.swift).
    var hostedMotion: (@MainActor () -> NavBarTransition)?
    /// Hears of the bar's buttons that have an id.
    var onAction: ((String) -> Void)?
    /// `BackHandler`s inside the page.
    let back = BackDispatcher()
    init(id: Int, presentation: NavigationPresentation = .push, content: @escaping () -> Void) {
        self.id = id; self.presentation = presentation; self.content = content
    }
}

/// Hides the bar while the content is dragged up (UINavigationController.hidesBarsOnSwipe, iOS 26.5): after about 30 pt it leaves on a spring of its
/// own, whatever the finger does; dragged down quickly it comes back when the finger lifts. The content keeps its place where it can and moves with the bar at its top.
final class BarSlideConnection: NestedScrollConnection {
    static let content: CGFloat = CupertinoMetrics.navBarHeight, away: CGFloat = 30
    /// It comes back when the finger lifts after moving down at least this fast on the whole (Apple's: 50 pt at 510 pt/s do, 34 at 340 don't, nor 120 at 175).
    static let back: CGFloat = 420
    private var began = 0.0, moved = 0.0
    /// Critically damped springs, as 1/s.
    static let hide: CGFloat = 24.7, show: CGFloat = 21
    let on = mutableStateOf(false)
    /// 0 = there, 1 = gone.
    private let slide = mutableStateOf(CGFloat(0))
    var height: CGFloat = 0
    weak var scope: TaskScope?
    weak var page: NavigationPage?
    /// Scrolls the page's list without moving what is on the screen.
    var scrollBy: ((CGFloat) -> Void)?
    private(set) var isHidden = false
    private var dragged: CGFloat = 0, speed: CGFloat = 0, runs = 0
    var shown: CGFloat { on.value ? slide.value : 0 }
    func reset() { runs += 1; isHidden = false; speed = 0; slide.value = 0 }

    func onPreScroll(_ available: CGPoint, source: NestedScrollSource) -> CGPoint {
        guard on.untrackedValue, source == .userInput, available.y != 0 else { return .zero }
        moved = CACurrentMediaTime()
        if dragged == 0 || dragged * available.y < 0 { dragged = 0; began = moved }
        dragged += available.y
        if !isHidden, dragged < -Self.away { MainActor.assumeIsolated { set(true) } }
        return .zero
    }
    @MainActor func onPreFling(_ available: Velocity) async -> Velocity {
        let d = dragged; dragged = 0
        if on.untrackedValue, isHidden, d > 32, d > Self.back * CGFloat(moved - began) { set(false) }
        return .Zero
    }
    @MainActor func set(_ hidden: Bool) {
        guard hidden != isHidden, let scope else { return }
        isHidden = hidden; runs += 1
        let run = runs, end: CGFloat = hidden ? 1 : 0, w = hidden ? Self.hide : Self.show, a = slide.untrackedValue - end, b = speed + w * a
        _ = scope.launch { [weak self] in
            let began = await withFrameNanos()
            while let self, run == runs, !Task.isCancelled {
                let t = CGFloat(await withFrameNanos() - began) / 1e9, fall = exp(-w * t)
                guard run == runs else { return }
                var v = end + (a + b * t) * fall
                speed = (b - w * (a + b * t)) * fall
                if abs(v - end) < 0.002 { v = end; speed = 0 }
                // The content moves with the bar; the list scrolls the other way as far as it can, so that it stays where it is.
                let step = v - slide.untrackedValue
                slide.value = v
                scrollBy?(-Self.content * step)
                if v == end { return }
            }
        }
    }
}

/// Collapses the large title (52 pt) before the content scrolls up, and expands it when the content is
/// pulled down at its top. Snaps to the nearer end after a fling, as UINavigationBar.
final class LargeTitleConnection: NestedScrollConnection, OverscrollFollower {
    /// A subtitle takes 18.7 pt more.
    let hasSubtitle = mutableStateOf(false)
    var height: CGFloat { CupertinoMetrics.largeTitleHeight + (hasSubtitle.value ? 18.67 : 0) }
    /// The row of an inline title below an iPad's tabs.
    static let row: CGFloat = 54
    /// Content sliding under the bar over which the scroll-edge glass and hairline fade in (iOS 26).
    static let edgeRange: CGFloat = 20
    /// How far a throw travels per pt/s (UIScrollView's normal deceleration, 0.998 per ms).
    static let throwTime: CGFloat = 0.499
    static let slowRelease: CGFloat = 300
    let collapsed = Animatable(Float(0), converter: .float)
    /// The rubber band of the list being scrolled. Pulled down, the title moves with the list and grows a little; it reads
    /// the list's own displacement, so the two can't part, neither under the finger nor while springing back.
    private let pulled = mutableStateOf(Optional<IOSOverscrollEffect>.none)
    /// Points of content scrolled beneath the bar's bottom edge (drives the scroll-edge glass).
    let underBar = Animatable(Float(0), converter: .float)
    var enabled = true
    /// How far the page's list is scrolled. The title follows the list itself, so it also collapses when code scrolls.
    var position: (() -> CGFloat)?
    private var listAway: Bool { (position?() ?? 0) > 0.5 }
    var value: CGFloat { enabled && listAway ? height : CGFloat(collapsed.asState.value) }
    /// Before a gesture takes over from code that scrolled.
    private func catchUp() {
        guard enabled, listAway else { return }
        MainActor.assumeIsolated { if CGFloat(collapsed.value) < height { collapsed.snapTo(Float(height)) } }
    }
    var stretchValue: CGFloat { max(0, pulled.value?.displacement ?? 0) }
    @MainActor func follow(_ effect: IOSOverscrollEffect) { if pulled.untrackedValue !== effect { pulled.value = effect } }
    /// 0…1 scroll-edge appearance progress (read in the draw phase only).
    var edgeProgress: CGFloat { min(1, max(0, position?() ?? CGFloat(underBar.asState.value)) / Self.edgeRange) }

    func onPreScroll(_ available: CGPoint, source: NestedScrollSource) -> CGPoint {
        guard enabled, available.y < 0 else { return .zero }
        catchUp()
        // A list still pulled past its top goes back first; only what is left over collapses the title.
        let up = -available.y - MainActor.assumeIsolated { max(0, -(pulled.untrackedValue?.raw ?? 0)) }
        let current = CGFloat(collapsed.value)
        let use = min(height - current, up)
        guard use > 0 else { return .zero }
        MainActor.assumeIsolated { collapsed.snapTo(Float(current + use)) }
        return CGPoint(x: 0, y: -use)
    }

    func onPostScroll(consumed: CGPoint, available: CGPoint, source: NestedScrollSource) -> CGPoint {
        // Tracked regardless of `enabled` (inline bars fade their glass in from scroll 0). The child's
        // consumption is real content motion: past the bar's bottom edge it feeds the scroll-edge glass.
        let d = consumed.y
        if d > 0, available.y > 0, enabled, position != nil, CGFloat(collapsed.value) < height {
            MainActor.assumeIsolated { collapsed.snapTo(Float(height)) }      // the list just arrived at its top
        } else { catchUp() }
        if d < 0 {
            MainActor.assumeIsolated { underBar.snapTo(underBar.asState.value + Float(-d)) }
        } else if d > 0 {
            MainActor.assumeIsolated { underBar.snapTo(max(0, underBar.asState.value - Float(d))) }
        }
        guard enabled, available.y > 0 else { return .zero }
        let current = CGFloat(collapsed.value)
        let use = min(current, available.y)
        guard use > 0 else { return .zero }
        MainActor.assumeIsolated { collapsed.snapTo(Float(current - use)) }
        return CGPoint(x: 0, y: use)
    }

    @MainActor func onPreFling(_ available: Velocity) async -> Velocity {
        // Let go half open, the title goes to an end in one movement, never a throw and then a second move. Measured on
        // SwiftUI: a slow release goes to the nearer end from where it is, though the throw alone would have carried it
        // further (20 pt in at 250 pt/s opens again); a fast one is decided by where the throw would end.
        let from = CGFloat(collapsed.value), v = -available.y
        guard enabled, stretchValue == 0, from > 0, from < height, v > 0 || (position?() ?? CGFloat(underBar.value)) < 0.5 else { return .Zero }
        let end = abs(v) < Self.slowRelease ? from : from + v * Self.throwTime
        guard end > 0, end < height else { return .Zero }
        await collapsed.animateTo(end > height / 2 ? Float(height) : 0, animationSpec: CupertinoMotion.viewSpring,
                                  initialVelocity: abs(v) < Self.slowRelease ? 0 : Float(v))
        return available
    }

    @MainActor func onPostFling(consumed: Velocity, available: Velocity) async -> Velocity {
        let v = CGFloat(collapsed.value)
        if v > 0, v < height {
            await collapsed.animateTo(v > height / 2 ? Float(height) : 0, animationSpec: CupertinoMotion.viewSpring)
        }
        return .Zero
    }
}

/// Drives a NavigationStack: push/pop with animation (SwiftUI's NavigationPath, UINavigationController).
///
/// `pages` is always where the stack is heading: it changes at once, and a page on its way out lives on in `outgoing`
/// until it has left the screen. So a push, pop, swipe or path change may arrive while another is still animating.
public final class NavigationController {
    let pages = mutableStateOf([NavigationPage]())
    /// The popped page, while it slides out.
    let outgoing = mutableStateOf(Optional<NavigationPage>.none)
    /// Presence of the page that moves (`moving`): 1 = settled, 0 = off screen.
    let progress = Animatable(Float(1), converter: .float)
    let dragging = mutableStateOf(false)
    var width: CGFloat = 390, height: CGFloat = 800
    /// Right to left: pages come from the left, and the way back is to the left.
    var mirrored = false
    var forward: CGFloat { mirrored ? -1 : 1 }
    var nextId = 1
    /// The stack got shorter other than through its path.
    var onPathPop: ((_ depth: Int) -> Void)?
    weak var scope: TaskScope?
    /// Leaving the root page (`NavigationStack(onBack:)`).
    var onExit: (() -> Void)?
    var rootPresentation = NavigationPresentation.push
    var returnsAfterExit = true
    /// The pages are something else's (HostedPages.swift): it takes them off.
    var onHostedPop: ((_ count: Int) -> Void)?
    /// Whether something in the pages took a swipe's back.
    var onHostedBack: (() -> Bool)?
    /// Whose handlers a swipe asks when the pages are something else's.
    var hostedScope: (() -> BackScope?)?
    /// A PredictiveBackHandler has the swipe: the pages stand still.
    private var predictive: BackDispatcher?, predicted: CGFloat = 0
    lazy var coverScroll = CoverScrollConnection(self)
    // The zoom (ZoomTransition.swift): the cells, the one that is lifted over the pages, how far the page is pulled and where it is held.
    var zoomSources: [GlassKey: ZoomSource] = [:], lifted: ZoomSource?, cellFrame: CGRect?
    let zoomPull = Animatable(Float(0), converter: .float)
    var liftedBars: [LayoutNode] = []
    /// Two fingers hold the page: how far they went from where they began.
    var zoomPinches = false, zoomReleased: CGFloat = 0
    let zoomShift = mutableStateOf(CGPoint.zero)
    var zoomVertical = false, zoomFinger = CGPoint.zero, canZoom = false, screenRadius: CGFloat = 0, origin = CGPoint.zero

    public init() {}

    public var depth: Int { pages.value.count }
    public var canGoBack: Bool { !pages.value.isEmpty || onExit != nil }

    /// The page that moves in a transition; nil = the root.
    var moving: NavigationPage? { outgoing.value ?? pages.value.last }
    /// The page it uncovers or covers; nil = the root.
    var under: NavigationPage? { outgoing.value != nil ? pages.value.last : pages.value.dropLast().last }

    /// Pushes a page (UINavigationController.pushViewController(animated: true)); `.cover` slides it up instead.
    @MainActor
    public func push(presentation: NavigationPresentation = .push, transition: NavigationTransition = .automatic, animated: Bool = true, _ content: @escaping () -> Void) {
        let page = NavigationPage(id: nextId, presentation: presentation, content: content)
        if canZoom { page.zoom = transition.key }
        dropZoomSource(); zoomPull.snapTo(0)
        nextId += 1
        outgoing.value = nil
        dragging.value = false
        pages.value.append(page)
        guard animated, !CupertinoMotion.reduceMotion, let scope else { progress.snapTo(1); return }
        progress.snapTo(0)
        if page.zoom != nil { liftZoomSource() }
        _ = scope.launch { [self] in await progress.animateTo(1, animationSpec: page.zoom != nil ? ZoomMotion.spec : CupertinoMotion.navigation) }
    }

    /// Pops the top page, or `count` pages at once, with the slide-out animation.
    @MainActor
    public func pop(_ count: Int = 1, animated: Bool = true) { pop(count, animated: animated, velocity: 0) }

    @MainActor
    public func popToRoot() { pop(pages.value.count) }

    @MainActor
    func pop(_ count: Int, animated: Bool, velocity: Float) {
        guard count > 0, let top = pages.value.last else { return }
        if let onHostedPop { return onHostedPop(min(count, pages.value.count)) }
        // A page that is itself still leaving is dropped; one still arriving turns round where it is.
        let from = outgoing.value == nil ? progress.value : 1
        dragging.value = false
        pages.value.removeLast(min(count, pages.value.count))
        onPathPop?(pages.value.count)
        guard animated, !CupertinoMotion.reduceMotion, let scope else {
            outgoing.value = nil
            progress.snapTo(1); zoomPull.snapTo(0); dropZoomSource()
            return
        }
        outgoing.value = top
        progress.snapTo(from)
        if top.zoom != nil, lifted == nil { liftZoomSource() }
        _ = scope.launch { [self] in
            await progress.animateTo(0, animationSpec: top.zoom != nil ? ZoomMotion.spec : CupertinoMotion.navigation, initialVelocity: velocity)
            guard outgoing.value === top else { return }           // overtaken by another transition
            outgoing.value = nil
            progress.snapTo(1)
            zoomPull.snapTo(0); dropZoomSource()
        }
    }

    /// What the back button, the swipes and `LocalDismiss` do: the page's `BackHandler`, else pop, else leave the root.
    @MainActor
    public func goBack() { goBack(velocity: 0) }

    @MainActor
    private func goBack(velocity: Float) {
        if let onHostedBack, onHostedBack() { settle(velocity: velocity); return }
        if let page = pages.value.last ?? root, page.back.goBack() { settle(velocity: velocity); return }
        if !pages.value.isEmpty { pop(1, animated: true, velocity: velocity) } else { exit(velocity: velocity) }
    }

    weak var root: NavigationPage?

    @MainActor
    private func exit(velocity: Float) {
        guard let onExit else { return settle(velocity: velocity) }
        guard dragging.value, let scope else { dragging.value = false; return onExit() }    // a tap: the host animates
        dragging.value = false
        _ = scope.launch { [self] in
            await progress.animateTo(0, animationSpec: CupertinoMotion.navigation, initialVelocity: velocity)
            onExit()
            guard returnsAfterExit else { return }
            // Still here (the host kept the screen): come back into view.
            _ = await withFrameNanos(); _ = await withFrameNanos()
            progress.snapTo(1)
        }
    }

    @MainActor
    private func settle(velocity: Float) {
        dragging.value = false
        if zoomPull.value > 0 { _ = scope?.launch { [self] in await zoomPull.animateTo(0, animationSpec: ZoomMotion.spec) } }
        guard progress.value != 1 else { return }
        _ = scope?.launch { [self] in
            await progress.animateTo(1, animationSpec: CupertinoMotion.navigation, initialVelocity: velocity)
        }
    }

    /// `.automatic` takes the previous page's mode (UINavigationItem.LargeTitleDisplayMode), large at the root.
    func isLargeTitle(_ page: NavigationPage) -> Bool {
        var stack = pages.value
        if let o = outgoing.value { stack.append(o) }
        guard var i = stack.firstIndex(where: { $0 === page }) else { return page.displayMode.value != .inline }
        while stack[i].displayMode.value == .automatic {
            // A cover starts over, like a stack of its own.
            guard stack[i].presentation == .push else { return true }
            guard i > 0 else { return root?.displayMode.value != .inline }
            i -= 1
        }
        return stack[i].displayMode.value == .large
    }

    // MARK: Swipe

    /// The finger takes the top page (also one still arriving).
    @MainActor func beginDrag(_ axis: NavigationPresentation) -> Bool {
        if pages.value.last?.zoom != nil {
            guard outgoing.value == nil, progress.value > 0.98 else { return false }
            zoomVertical = axis == .cover; zoomPinches = false; dragging.value = true
            return true
        }
        guard canGoBack, outgoing.value == nil, (pages.value.last?.presentation ?? rootPresentation) == axis else { return false }
        let hosted = hostedScope?()
        // Not a cover, which its list pulls down step by step.
        if axis == .push, let d = hosted?.dispatcher ?? (pages.value.last ?? root)?.back, d.startPredictiveBack(swipeEvent(0), inside: hosted) {
            predictive = d; predicted = 0
            return true
        }
        progress.snapTo(progress.value)
        dragging.value = true
        return true
    }
    private func swipeEvent(_ p: CGFloat) -> BackEventCompat {
        BackEventCompat(touchX: 0, touchY: 0, progress: Float(p), swipeEdge: BackEventCompat.EDGE_LEFT)
    }
    private func extent(_ axis: NavigationPresentation) -> CGFloat { max(1, axis == .push ? width : height) }
    @MainActor func drag(by d: CGFloat, axis: NavigationPresentation) {
        if let predictive {
            predicted = max(0, min(1, predicted + d / extent(axis)))
            return predictive.progressBack(swipeEvent(predicted))
        }
        guard dragging.value else { return }
        if pages.value.last?.zoom != nil { return zoomPull.snapTo(max(0, zoomPull.value + Float(d))) }
        progress.snapTo(Float(max(0, min(1, CGFloat(progress.value) - d / extent(axis)))))
    }
    /// `velocity` in pt/s along the way out; nil = cancelled. UIKit: completes when thrown that way, or released past the
    /// middle and not thrown back.
    @MainActor func endDrag(velocity: CGFloat?, axis: NavigationPresentation) {
        if let d = predictive {
            predictive = nil
            // The rule for pages, below.
            if let v = velocity, v > 300 || (predicted > 0.5 && v > -300) { d.goBack(from: .swipe) } else { d.cancelBack() }
            return
        }
        guard dragging.value else { return }
        if pages.value.last?.zoom != nil { return releaseZoom(velocity: velocity) }
        let v = velocity ?? 0, relative = Float(-v / extent(axis))
        if velocity != nil, v > 300 || (progress.value < 0.5 && v > -300) { goBack(velocity: relative) }
        else { settle(velocity: relative) }
    }
}

public let LocalNavigationController = staticCompositionLocalOf { Optional<NavigationController>.none }
public let LocalNavigationPage = staticCompositionLocalOf { Optional<NavigationPage>.none }
/// SwiftUI's `@Environment(\.dismiss)`: pops the current page, or dismisses the sheet it is in.
public let LocalDismiss = staticCompositionLocalOf { DismissAction.none }

/// SwiftUI's `DismissAction` (`@Environment(\.dismiss)`): call it, `dismiss()`. Equal while it belongs to the same
/// presentation, so providing it again doesn't count as a new value: a static local that changes forces
/// every scope under it to re-run (a fresh closure each time re-ran whole pages on every push).
public struct DismissAction: Equatable {
    final class Handle { var action: () -> Void; init(_ a: @escaping () -> Void) { action = a } }
    let handle: Handle
    public func callAsFunction() { handle.action() }
    public static func == (a: Self, b: Self) -> Bool { a.handle === b.handle }
    public static let none = DismissAction(handle: Handle({}))
}

/// A DismissAction stable for this call site; `action` is refreshed on every run (latest captures).
func rememberDismissAction(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                           _ action: @escaping () -> Void) -> DismissAction {
    let h = remember(file: file, line: line, column: column) { DismissAction.Handle(action) }
    h.action = action
    return DismissAction(handle: h)
}

/// Holds the latest closure behind a stable identity (for closure-valued static locals).
final class LatestAction<A> { var action: (A) -> Void; init(_ a: @escaping (A) -> Void) { action = a } }

/// SwiftUI's `NavigationStack { root }`. Push with `NavigationLink`, or `LocalNavigationController.current?.push`.
/// `onBack` gives the root page a back button and swipe too, for a stack inside other navigation.
public func NavigationStack(controller: NavigationController? = nil, modifier: Modifier = .empty,
                            presentation: NavigationPresentation = .push, swipeToGoBack: Bool = true, onBack: (() -> Void)? = nil,
                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                            root: @escaping () -> Void) {
    let own = remember(file: file, line: line, column: column) { NavigationController() }
    let nav = controller ?? own
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    nav.scope = scope
    nav.onExit = onBack
    nav.rootPresentation = presentation
    let rootPage = remember(file: file, line: line, column: column) { NavigationPage(id: 0, content: root) }
    NavigationHost(nav: nav, rootPage: rootPage, rootContent: root, modifier: modifier, swipeOffRoot: onBack != nil && swipeToGoBack,
                   file: file, line: line, column: column)
}

/// Whether the stack is being brought up to date with its path.
private enum SyncingPath { case no, yes }

/// SwiftUI's value-driven `NavigationStack(path: $path) { root }` + `.navigationDestination(for:)`: the path
/// is the source of truth; `NavigationLink(value:)` appends to it, Back removes the last value.
/// `transition` is the destination's `.navigationTransition(_:)`: how the page of a value comes and goes.
public func NavigationStack<T: Hashable>(path: some BindingConvertible<[T]>, modifier: Modifier = .empty,
                                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                         transition: @escaping (T) -> NavigationTransition = { _ in .automatic },
                                         root: @escaping () -> Void, destination: @escaping (T) -> Void) {
    let b = path.binding
    let nav = remember(file: file, line: line, column: column) { NavigationController() }
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    nav.scope = scope
    let shown = remember(file: file, line: line, column: column) { Ref([(value: T, page: Int)]()) }     // a link may push pages between them
    let synced = remember(file: file, line: line, column: column) { Ref(false) }
    let values = b.wrappedValue
    let syncing = remember(file: file, line: line, column: column) { Ref(SyncingPath.no) }
    nav.onPathPop = { _ in
        guard syncing.value == .no else { return }          // the path already says what is on top
        let live = Set(nav.pages.value.map(\.id))
        shown.value.removeAll { !live.contains($0.page) }
        if b.value.count > shown.value.count { b.wrappedValue = Array(b.value.prefix(shown.value.count)) }
    }
    SideEffect {
        MainActor.assumeIsolated {
            // Sync the page stack with the path (common prefix kept; extra values pushed; missing popped).
            var common = 0
            while common < min(values.count, shown.value.count), values[common] == shown.value[common].value { common += 1 }
            let drop = shown.value.count - common
            // Down to the page of the first value that is gone, with the pages a link put on top.
            let toPop = drop == 0 ? 0 : nav.pages.value.firstIndex(where: { $0.id == shown.value[common].page }).map { nav.pages.value.count - $0 } ?? 0
            // The first sync (launch, or a path restored by rememberSaveable / a deep link) builds the stack without
            // animation, as UIKit state restoration does. Of several new pages only the last one slides in.
            let animated = synced.value, added = Array(values.dropFirst(common))
            shown.value.removeLast(drop)
            if toPop > 0 {
                syncing.value = .yes
                nav.pop(toPop, animated: animated && added.isEmpty)
                syncing.value = .no
            }
            for (i, v) in added.enumerated() {
                nav.push(transition: transition(v), animated: animated && i == added.count - 1) { destination(v) }
                shown.value.append((v, nav.pages.value.last?.id ?? 0))
            }
            synced.value = true
        }
    }
    let rootPage = remember(file: file, line: line, column: column) { NavigationPage(id: 0, content: root) }
    let append = remember(file: file, line: line, column: column) { LatestAction<AnyHashable> { _ in } }
    append.action = { v in if let t = v as? T { b.wrappedValue = b.value + [t] } }
    CompositionLocalProvider(LocalNavigationPathAppend.provides(append)) {
        NavigationHost(nav: nav, rootPage: rootPage, rootContent: root, modifier: modifier, file: file, line: line, column: column)
    }
}


/// The stack around a split view's column. As in SwiftUI, a NavigationStack inside the column is the column's stack: this one then
/// has no bar, no ground and no insets, unless something outside the inner stack declares a title or items.
func ColumnStack(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, root: @escaping () -> Void) {
    let nav = remember(file: file, line: line, column: column) { NavigationController() }
    nav.scope = rememberCoroutineScope(file: file, line: line, column: column)
    let rootPage = remember(file: file, line: line, column: column) { NavigationPage(id: 0, content: root) }
    rootPage.isColumn = true
    NavigationHost(nav: nav, rootPage: rootPage, rootContent: root, modifier: .empty, file: file, line: line, column: column)
}
/// The column's page around this content, and the sheet it is in: a stack in a sheet opened from the column is not the column's.
struct ColumnPage: Equatable {
    let page: NavigationPage, sheet: SheetState?
    static func == (a: Self, b: Self) -> Bool { a.page === b.page && a.sheet === b.sheet }
}
let LocalColumnPage = staticCompositionLocalOf { Optional<ColumnPage>.none }

let LocalNavigationPathAppend = staticCompositionLocalOf { Optional<LatestAction<AnyHashable>>.none }

func NavigationHost(nav: NavigationController, rootPage: NavigationPage, rootContent: @escaping () -> Void, modifier: Modifier,
                    swipeOffRoot: Bool = false, file: StaticString, line: UInt, column: UInt) {
    let saveable = rememberSaveableStateHolder(file: file, line: line, column: column)
    let width = remember(file: file, line: line, column: column) { mutableStateOf(CGFloat(390)) }
    // This body runs only when NavigationStack's caller recomposes (new root closure): count it, so the root
    // page re-runs then and only then. Transition state is read in the scope below, whose re-runs (push/pop
    // start and end) must not re-run page content — SwiftUI doesn't re-evaluate a covered page on push.
    let rootGeneration = remember(file: file, line: line, column: column) { Ref(0) }
    rootGeneration.value &+= 1
    let gen = rootGeneration.value
    let dismiss = rememberDismissAction(file: file, line: line, column: column) { MainActor.assumeIsolated { nav.goBack() } }
    nav.root = rootPage
    let columnPage = LocalColumnPage.current.flatMap { $0.sheet === LocalSheet.current ? $0.page : nil }
    DisposableEffect(columnPage.map { ObjectIdentifier($0) }, file: file, line: line, column: column &+ 17) { [weak columnPage] in
        columnPage?.holdsStack.value = true
        return { columnPage?.holdsStack.value = false }
    }
    // While composing, so that the column's own bar isn't there for a frame.
    if let columnPage, !columnPage.holdsStack.value { columnPage.holdsStack.value = true }
    // The outermost stack of a tab goes back to its root when the tab is tapped again; for a split view, the column's own.
    if let tab = LocalTabHome.current, LocalNavigationController.current == nil || columnPage != nil {
        SideEffect { if !rootPage.holdsStack.value { tab.stack = nav } }
    }
    // Hosts (UIKit's own back gesture, a hardware key) see this stack through the dispatcher around it.
    // Leaving the root is the host's own business.
    backHandler(isEnabled: { !nav.pages.value.isEmpty || rootPage.back.canGoBack }, file: file, line: line, column: column &+ 16) { MainActor.assumeIsolated { nav.goBack() } }
    restartable(siteKey(file, line, column &+ 11), [ObjectIdentifier(nav), gen, swipeOffRoot]) {
    let pages = [rootPage] + nav.pages.value
    let stack = pages + (nav.outgoing.value.map { [$0] } ?? [])
    // Derived: this scope re-runs when a transition starts and ends, not on each of its frames.
    let transitioningState = remember(file: file, line: line, column: column &+ 13) {
        derivedStateOf { nav.outgoing.value != nil || nav.zoomPull.asState.value > 0 || nav.progress.isRunning || nav.dragging.value || nav.progress.asState.value < 1 }
    }
    let transitioning = transitioningState.value
    let visibleFrom = max(0, stack.count - (transitioning ? 2 : 1))
    // Native views of the page underneath are cut where the incoming page covers it (they sit above Compose).
    let hostRect = remember(file: file, line: line, column: column &+ 14) { Ref(CGRect.zero) }
    let covers = remember(file: file, line: line, column: column &+ 15) { Ref([Int: () -> CGRect?]()) }
    func cover(for page: NavigationPage) -> () -> CGRect? {
        if let c = covers.value[page.id] { return c }
        let c: () -> CGRect? = { [weak nav, weak page] in
            guard let nav, let page else { return nil }
            guard let top = nav.moving, top !== page else { return nil }
            let r = hostRect.value
            if top.zoom != nil { return nav.zoomFrame.offsetBy(dx: r.minX, dy: r.minY) }
            if top.presentation == .cover {
                let y = r.height * (1 - CGFloat(nav.progress.asState.value))
                return CGRect(x: r.minX, y: r.minY + y, width: r.width, height: r.height - y)
            }
            let x = r.width * (1 - CGFloat(nav.progress.asState.value))
            return CGRect(x: nav.mirrored ? r.minX : r.minX + x, y: r.minY, width: r.width - x, height: r.height)
        }
        covers.value[page.id] = c
        return c
    }
    covers.value = covers.value.filter { id in stack.contains { $0.id == id.key } }
    // Interactive back (iOS 26: from anywhere on the page, not only the edge). On the host, which doesn't move:
    // the page itself slides under the finger. Pages' own handlers come first (child-first), and horizontal
    // scrollers that can still scroll back win (GestureClaim.yieldsToScroll).
    nav.mirrored = LocalLayoutDirection.current == .rtl
    let topStyle = pages.count > 1 ? pages.last!.presentation : nav.rootPresentation
    let backSwipe: Modifier = pages.count > 1 || swipeOffRoot
        ? Modifier.pointerInput("nav-back-swipe", ObjectIdentifier(nav), topStyle) { s in try await s.detectInteractiveBack(nav) }
            .then(pages.last!.zoom != nil ? Modifier.pointerInput("nav-zoom-pull", ObjectIdentifier(nav)) { s in try await s.detectInteractiveBack(nav, .cover) }
                .pointerInput("nav-zoom-pinch", ObjectIdentifier(nav)) { s in try await s.detectZoomPinch(nav) } : .empty)
            .then(topStyle == .cover || pages.last!.zoom != nil ? Modifier.nestedScroll(nav.coverScroll) : .empty)
        : .empty
    // A page on its way is cut at the stack's sides. At rest a split view's column isn't, so that a background extension reaches
    // under the sidebar and the inspector.
    let ground = LocalColorScheme.current.background
    let zoomsNow = transitioning && stack.last!.zoom != nil
    SideEffect { MainActor.assumeIsolated { if zoomsNow { nav.liftBars() } else { nav.dropBars() } } }
    nav.canZoom = !Mac.isOn && !TV.isOn
    if nav.canZoom, let v = LocalView.current { nav.screenRadius = MainActor.assumeIsolated { ScreenCorner.radius(v.window) } }
    let cut = LocalMacSplit.current == nil ? Modifier.empty.clipToBounds()
        : Modifier.empty.graphicsLayer { $0.clip = nav.progress.asState.value < 1 }
    Box(modifier.fillMaxSize().then(cut).onSizeChanged { width.value = $0.width; nav.width = $0.width; nav.height = $0.height }
            .onGloballyPositioned { hostRect.value = $0.layoutRect; nav.origin = $0.layoutRect.origin }.then(backSwipe)
            // Around the page that a zoom makes smaller.
            .drawBehind { s in
                guard nav.moving?.zoom != nil, nav.zoomMoves else { return }
                let k = 1 - Float(ZoomMotion.dim) * max(0, min(1, nav.progress.asState.value))
                s.drawRect(Color(ground.r * k, ground.g * k, ground.b * k))
            }) {
        CompositionLocalProvider(LocalNavigationController.provides(nav), LocalColorScheme.provides(LocalColorScheme.current.insideContainer)) {
            for i in visibleFrom..<stack.count {
                let page = stack[i]
                let isMoving = i == stack.count - 1
                let backTitle: String? = i > 0 ? (stack[i - 1].title.value ?? "Back") : nil
                key(page.id) {
                    // The remote can't go to a page that is covered.
                    let zooms = stack.last!.zoom != nil
                    // The page is laid out as large as the stack; a zoom only draws it smaller and cuts it at the bottom.
                    let zoomed: Modifier = page.zoom == nil ? .empty : Modifier.empty.graphicsLayer { g in
                        guard isMoving, nav.zoomMoves else { return }
                        let r = nav.zoomFrame, k = r.width / max(1, nav.width)
                        g.transformOrigin = TransformOrigin(0, 0)
                        g.translationX = r.minX; g.translationY = r.minY; g.scaleX = k; g.scaleY = k
                        g.clip = true; g.shape = .continuous(nav.zoomRadius / k); g.shadowElevation = 24 * max(0, min(1, 2 * CGFloat(nav.progress.asState.value) - 0.4))
                    }.layout { m, c in
                        let p = m.measure(.fixed(width: c.maxW, height: c.maxH))
                        let r = isMoving && nav.zoomMoves ? nav.zoomFrame : CGRect(x: 0, y: 0, width: c.maxW, height: c.maxH)
                        return layout(c.maxW, min(c.maxH, r.height * c.maxW / max(1, r.width))) { _ in p.place(x: 0, y: 0) }
                    }.graphicsLayer { if isMoving { $0.alpha = ZoomMotion.pageAlpha(CGFloat(nav.progress.asState.value)) } }
                    Box(Modifier.empty.zIndex(CGFloat(i)).then(zoomed).fillMaxSize().then(TV.isOn ? Modifier.empty.focusBlocked { !isMoving } : .empty)
                            .graphicsLayer {
                                let p = CGFloat(nav.progress.asState.value)
                                let w = width.value
                                let style = i == 0 && isMoving ? nav.rootPresentation : stack.last!.presentation
                                if zooms {
                                    if !isMoving { let k = 1 - ZoomMotion.shrink * max(0, min(1, p)); $0.scaleX = k; $0.scaleY = k }
                                } else if isMoving {
                                    guard p < 1 else { return }
                                    if style == .push { $0.translationX = w * (1 - p) * nav.forward } else { $0.translationY = nav.height * (1 - p) }
                                    if i > 0 { $0.shadowElevation = 16 }
                                } else if i == stack.count - 2, style == .push {
                                    $0.translationX = -w * CupertinoMotion.navigationParallax * p * nav.forward
                                }
                            }
                            .drawWithContent { s in
                                s.drawContent()
                                if !isMoving {   // the page underneath dims slightly while covered
                                    let p = CGFloat(nav.progress.asState.value)
                                    if p > 0 { s.drawRect(Color(0, 0, 0, Float((zooms ? ZoomMotion.dim : 0.1) * min(1, p)))) }
                                }
                            }) {
                        saveable.SaveableStateProvider(page.id) {
                            CompositionLocalProvider(LocalNavigationPage.provides(page), LocalDismiss.provides(dismiss),
                                                     LocalInteropCover.provides(cover(for: page)), LocalBackDispatcher.provides(page.back)) {
                                // Own scope with stable inputs: skips when only the transition changed.
                                restartable(siteKey(file, line, column &+ 12),
                                            [page.id, i == 0, backTitle ?? "", i == 0 ? gen : 0]) {
                                    PageScaffold(page: page, isRoot: i == 0, showsBack: i > 0 || nav.onExit != nil,
                                                 backTitle: backTitle, nav: nav,
                                                 contentVersion: i == 0 ? gen : 0,
                                                 content: i == 0 ? rootContent : page.content)
                                }
                            }
                        }
                    }
                }
            }
            // The cell, over the page that grows out of it, and the bars, which stay where they are.
            Box(Modifier.empty.fillMaxSize().zIndex(CGFloat(stack.count + 1)).drawBehind { s in
                guard nav.moving?.zoom != nil else { return }
                if nav.zoomMoves, let layer = nav.lifted?.anchor.layoutNode?.isolationLayer { s.recorder.addLayer(layer) }
                for bar in nav.liftedBars { if let layer = bar.isolationLayer { s.recorder.addLayer(layer) } }
            }) {}
        }
    }
    }
}

/// The page: navigation bar (inline title, optional large title, back button, toolbar items) over content.
func PageScaffold(page: NavigationPage, isRoot: Bool, showsBack: Bool, backTitle: String?, nav: NavigationController,
                  contentVersion: Int = 0, hosted: Bool = false, onBack: (() -> Void)? = nil, content: @escaping () -> Void) {
    let colors = LocalColorScheme.current
    // SwiftUI (iOS 26.5) makes no room for a large title a page hasn't got, and for no bar at all where there is nothing to put in it.
    // Derived: the title and items are written after each composition of the content, which must not run this again.
    let titled = remember(page.id) { derivedStateOf { !(page.title.value ?? "").isEmpty } }
    let filled = remember(page.id) { derivedStateOf {
        page.leading.value != nil || page.trailing.value != nil || page.safeTop.value != nil || page.hasSearch.value || page.hasTitleMenu.value
            || [ToolbarPlacement.topBarLeading, .topBarTrailing, .principal, .primaryAction, .secondaryAction].contains { page.toolbar($0).hasItems.value }
    } }
    // A hosted page that declares nothing has no bar, no ground and no insets.
    let declares = remember(page.id) { derivedStateOf {
        titled.value || filled.value || !(page.subtitle.value ?? "").isEmpty || page.toolbar(.bottomBar).hasItems.value
            || page.bottomBar.value != nil || page.safeBottom.value != nil
    } }
    let plain = (hosted || page.holdsStack.value) && !declares.value
    let mac = Mac.isOn, tv = TV.isOn, split = LocalMacSplit.current, role = LocalPadRole.current, large = !mac && !tv && role != .sidebar && titled.value && nav.isLargeTitle(page)          // a Mac's title stands in its toolbar
    let searching = page.searching.value
    page.titleCollapse.enabled = large && !searching
    if page.largeTitle.value != large { page.largeTitle.value = large }
    page.isSidebar = !mac && role == .sidebar
    let pulled = remember { derivedStateOf { page.titleCollapse.stretchValue > 30 } }
    if page.isSidebar, page.hasSearch.value, pulled.value { SideEffect { if !page.searchRevealed.value { page.searchRevealed.value = true } } }
    page.endsWithSearch = mac || (Pad.isWide && role == nil && LocalSheet.current == nil)
    let fits = !mac && CupertinoMetrics.isGlass && LocalConfiguration.current.horizontalSizeClass != .regular && LocalTabPageBackground.current == nil
    if page.bottomSearchFits.value != fits { page.bottomSearchFits.value = fits }
    let bg = role == .sidebar ? Color(0, 0, 0, 0) : page.background.value ?? (mac ? LocalMacPageGround.current ?? Mac.ground(colors.isDark) : colors.background)
    // The content scrolls UNDER the bar (iOS 26): the bar is an overlay and the content is inset by the
    // bar's rest height (bar + large title + search field), so nothing is covered at rest. Nothing clips,
    // so scrolled items slide behind the bar for the scroll-edge glass to blur. Background full-bleed; bar
    // and content clear the horizontal safe area (iPad's floating sidebar, the landscape notch).
    let sheet = LocalSheet.current
    // `systemBars`, not `safeDrawing`: that has the keyboard in it, and the page would recompose on every frame of the keyboard's way.
    let status = LocalStatusBarCleared.current ? LocalSheetBarInset.current : WindowInsets.systemBars.top - LocalTabsSafeArea.current      // 62 with a Dynamic Island, its status bar is 54
    // A split view's columns keep the bar's row (measured), a sheet's and a tab view's pages too (not measured).
    let bare = !mac && !tv && !showsBack && split == nil && role == nil && LocalSheet.current == nil && LocalPadTabs.current?.isUp.value != true
        && !titled.value && !filled.value
    if mac { MacTitlebar(!plain && !page.barHidden.value && !LocalStatusBarCleared.current && (split?.isSidebar != true || split?.onSheet == true)) }
    let barFull = plain ? 0 : status + (bare ? 0 : mac ? (split?.isSidebar == true && split?.onSheet != true ? MacToolbar.sidebarTop : MacToolbar.height) : tv ? (page.tvSearch.value ? 0 : TV.titleBar) : CupertinoMetrics.navBarHeight)
        + (large ? page.titleCollapse.height : showsBack && !tv && Pad.isWide && LocalPadTabs.current?.isUp.value == true ? LargeTitleConnection.row : 0)
        + (page.searchUnderTitle ? (CupertinoMetrics.isGlass ? 60 : 44) : 0)
        + (page.barHidden.value ? 0 : page.safeTopHeight.value)
    let extras = searching && page.searchDocked ? page.searchExtras.value : nil
    let scoped = extras.map { $0.selection != nil && !$0.scopes.isEmpty && $0.typed() } ?? false
    // The scope bar takes 44 pt under the status bar.
    let barRest = plain ? 0 : searching ? status + (scoped ? 44 : 0) : barFull
    page.searchShift = barFull - status
    if page.hasSearch.value {
        LaunchedEffect(searching) { _ in
            if !searching { page.searchHidBar.value = false }
            await page.searchMotion.animateTo(searching ? 1 : 0, animationSpec: GlassContainerState.flow)
            if searching { page.searchHidBar.value = true }
        }
    }
    let tabBackground = LocalTabPageBackground.current
    let pageBar = split?.isSidebar == true ? nil : LocalMacPageBar.current, hasBar = !page.barHidden.value
    SideEffect {
        if plain { return }
        if let t = tabBackground, t.value != bg { t.value = bg }
        if let pageBar, pageBar.value != hasBar { pageBar.value = hasBar }
    }
    if page.barHeight.value != barRest { page.barHeight.value = barRest }
    let cleared = LocalStatusBarCleared.current, sheetInset = LocalSheetBarInset.current
    Box(plain ? Modifier.fillMaxSize() : Modifier.fillMaxSize().sheetBackground(bg, sheet).windowInsetsPadding(WindowInsets.systemBars.only(.horizontal))) {
        Box(plain ? Modifier.fillMaxSize() : Modifier.fillMaxSize().padding(top: barRest).consumeWindowInsets(WindowInsets.systemBars.only(.top)).nestedScroll(page.titleCollapse).nestedScroll(page.barSlide)
                .then(page.barSlide.on.value ? Modifier.offset { CGPoint(x: 0, y: -BarSlideConnection.content * page.barSlide.shown) } : .empty).then(NodeAnchor.Element(anchor: page.contentAnchor))
                .then(page.hasSearch.value ? Modifier.graphicsLayer { $0.translationY = page.searchOffset } : .empty)) {
            // The page's own scope: a NavigationTitle / toolbarBackground / displayMode write re-runs the bar
            // above, not the page body that made it.
            CompositionLocalProvider(LocalStatusBarCleared.provides(!plain || cleared), LocalSheetBarInset.provides(plain ? sheetInset : 0),
                                     LocalNavigationPage.provides(plain ? nil : page),
                                     LocalColumnPage.provides(page.isColumn ? ColumnPage(page: page, sheet: sheet) : nil)) {
                MacPageText(!plain) { restartable(siteKey(#fileID, #line, #column), [page.id, contentVersion], content) }
            }
        }
        PageSlot(page.bottomBar, [colors]) { bottom in BottomBar(content: bottom) }
        PageSlot(page.safeBottom, [colors, ObjectIdentifier(page)]) { content in BottomSafeBar(page, background: bg, content: content) }
        if let suggestions = extras?.suggestions {
            Box(Modifier.fillMaxSize().background(colors.background).padding(top: status)) {
                CompositionLocalProvider(LocalContentColor.provides(currentTint)) { List(style: .plain) { suggestions() } }
            }
        }
        BottomToolbarParts(page)
        if !page.barHidden.value, !plain {
            CompositionLocalProvider(LocalNavigationPage.provides(page)) {
            let slides = page.barSlide.on.value
            Box(Modifier.empty.fillMaxWidth().zIndex(1).then(NodeAnchor.Element(anchor: page.barAnchor))
                    .then(slides ? Modifier.onSizeChanged { page.barSlide.height = $0.height }.offset { CGPoint(x: 0, y: -page.barSlide.height * page.barSlide.shown) } : .empty)) {
            NavigationBar(page: page, isRoot: !showsBack || tv || page.backButtonHidden.value, large: large, backTitle: backTitle, background: role == .sidebar ? PadSplitLook.ground(colors.isDark) : bg, statusBar: status, nav: nav) {
                MainActor.assumeIsolated { if let onBack { onBack() } else { nav.goBack() } }
            }
            }
            }
        }
        SearchScopeBar(page, shown: scoped, top: status + 2)
    }
}

/// The scopes of a phone's search, in the place of the bar: one capsule of glass with a gray one on the chosen scope (SwiftUI, iOS 26.5: 370 x 32 on a
/// 402 pt phone, 4 pt inside, 15 pt text). It comes and goes as the bar's items do.
private func SearchScopeBar(_ page: NavigationPage, shown: Bool, top: CGFloat) {
    let presence = rememberPresence(shown, enter: GlassContainerState.flow, exit: GlassContainerState.flow, file: #fileID, line: #line, column: #column)
    let last = remember { Ref<([String], Binding<Int>)?>(nil) }
    if let e = page.searchExtras.value, let s = e.selection, !e.scopes.isEmpty { last.value = (e.scopes, s) }
    guard presence.isComposed, let (titles, selection) = last.value else { return }
    let dark = LocalColorScheme.current.isDark, label = LocalColorScheme.current.label, chosen = max(0, min(titles.count - 1, selection.wrappedValue)), n = CGFloat(titles.count)
    let place = animateValueAsState(Float(chosen), converter: .float, animationSpec: GlassContainerState.flow)
    let rtl = LocalLayoutDirection.current == .rtl      // the first scope is then at the right
    CompositionLocalProvider(LocalNavigationBarGlass.provides(true), LocalBarEdgeTone.provides(page.edgeTone)) {
    Box(Modifier.fillMaxWidth().padding(start: 16, top: top, end: 16)
            .graphicsLayer { let k = CGFloat(presence.value); $0.alpha = max(0, min(1, k)); $0.scaleX = 0.92 + 0.08 * k; $0.scaleY = $0.scaleX; $0.compositingStrategy = .modulateAlpha }) {
        Row(Modifier.fillMaxWidth().height(32).glassEffect(.capsule, interactive: true, tone: nil, bar: true)
                .drawBehind { s in
                    let w = s.size.width / n
                    s.drawCapsule(dark ? Color(1, 1, 1, 0.16) : Color(0, 0, 0, 0.085), topLeft: CGPoint(x: 4 + (rtl ? n - 1 - CGFloat(place.value) : CGFloat(place.value)) * w, y: 4), size: CGSize(width: w - 8, height: s.size.height - 8))
                }
                .semantics { $0.collectionInfo = CollectionInfo(rowCount: 1, columnCount: titles.count) }) {
            for (i, title) in titles.enumerated() {
                key(i) {
                    let press = rememberCallback { selection.wrappedValue = i }
                    Box(Modifier.weight(1).fillMaxHeight().clickable(press, enabled: shown, role: .tab).semantics { $0.selected = i == chosen; $0.contentDescription = title }, contentAlignment: .center) {
                        Text(title, size: 15, color: label, overflow: .ellipsis, maxLines: 1)
                    }
                }
            }
        }
    }
    }
}

/// Reads a bar slot that the page's content fills from a SideEffect (toolbar items, search, bottom bar)
/// in its own restart scope: the content writes a fresh closure after every composition, and reading it in
/// the page's scope would recompose the page, run the SideEffect again and never settle.
func PageSlot(_ slot: MutableState<(() -> Void)?>, _ params: [Any] = [],
              file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
              _ body: @escaping (@escaping () -> Void) -> Void) {
    restartable(siteKey(file, line, column), [ObjectIdentifier(slot) as Any] + params) {
        if let content = slot.value { body(content) }
    }
}

/// The bar of `SafeAreaBar(edge: .bottom)`, above the home indicator.
func BottomSafeBar(_ page: NavigationPage, background: Color, content: @escaping () -> Void) {
    let dark = LocalColorScheme.current.isDark, below = LocalBottomBarInset.current > 0 ? LocalBottomBarInset.current : WindowInsets.navigationBars.bottom
    Box(Modifier.fillMaxSize(), contentAlignment: .bottomCenter) {
        Box(Modifier.fillMaxWidth().drawBehind { s in
                let collapse = page.titleCollapse
                // The same effect as under the top bar, mirrored: it reaches 24 pt past the bar.
                drawBarEdge(s, style: page.bottomEdge.value, background: background, rect: CGRect(x: 0, y: -24, width: s.size.width, height: s.size.height + 24),
                            solid: below + 4, top: false, dark: dark, alpha: collapse.position == nil ? 0 : 1, past: 24, tone: page.bottomEdgeTone)
            }.padding(bottom: below).onSizeChanged { let h = $0.height - below; if page.safeBottomHeight.value != h { page.safeBottomHeight.value = h } },
            contentAlignment: .center) { content() }
    }
}

/// The soft or hard edge under or over a bar.
func drawBarEdge(_ s: DrawScope, style: ScrollEdgeEffectStyle, background: Color, rect: CGRect, solid: CGFloat, top: Bool, dark: Bool, alpha: CGFloat,
                 past: CGFloat, tone: ScrollEdgeTone? = nil) {
    guard style == .hard else { return s.drawScrollEdge(background, rect: rect, solid: solid, top: top, dark: dark, alpha: alpha, past: past, tone: tone) }
    s.drawHardScrollEdge(background, rect: rect, dark: dark, alpha: alpha)
}

/// UIToolbar at the bottom of a pushed page: a 49 pt bar (iOS 26: a floating glass capsule) above the
/// home indicator, items spread with flexible spaces.
func BottomBar(content: @escaping () -> Void) {
    let colors = LocalColorScheme.current
    let bottom = LocalBottomBarInset.current
    let glass = CupertinoMetrics.isGlass
    Box(Modifier.fillMaxSize(), contentAlignment: .bottomCenter) {
        Row(Modifier.fillMaxWidth()
                .then(glass ? Modifier.padding(horizontal: 20).padding(bottom: bottom + 21).height(54).glassEffect(.rounded(percent: 50)).padding(horizontal: 20)
                            : Modifier.background(colors.secondaryBackground.copy(alpha: 0.94)).padding(bottom: bottom).height(49).padding(horizontal: 16))
                .semantics { $0.paneTitle = "Toolbar" },
            horizontalArrangement: .spaceBetween, verticalAlignment: .center) {
            content()
        }
    }
}

/// SwiftUI's `.toolbar { ToolbarItemGroup(placement: .bottomBar) { … } }`.
public func BottomToolbar(_ content: @escaping () -> Void) {
    guard let page = declaringPage else { return }
    SideEffect { page.bottomBar.value = content; if !page.hasBottomBar.value { page.hasBottomBar.value = true } }
    DisposableEffect(page.id) { { page.bottomBar.value = nil; page.hasBottomBar.value = false } }
}

/// The bottom toolbar made of `ToolbarItem`s: glass capsules floating 28 pt from the edges.
func BottomToolbarParts(_ page: NavigationPage, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let entries = page.toolbar(.bottomBar), colors = LocalColorScheme.current, inset = LocalBottomBarInset.current
    restartable(siteKey(file, line, column), [ObjectIdentifier(page) as Any, colors, inset]) {
        _ = entries.version.value
        let docked = page.searchDocked
        guard docked || !entries.list.isEmpty else { return }
        let glass = CupertinoMetrics.isGlass, safe = WindowInsets.navigationBars.bottom
        let below = inset > 0 ? inset : max(12, safe - 6), floats = docked || page.searchInToolbar.value
        Box(Modifier.fillMaxSize(), contentAlignment: .bottomCenter) {
            if glass, inset == 0 {
                // Content fades out behind the bar over 100 pt, from 40 pt above it (SwiftUI, iOS 26.5).
                let background = page.background.value ?? colors.background
                // It reaches down to the edge of the screen, also behind the keyboard.
                Box(Modifier.fillMaxWidth().drawBehind { s in
                    s.drawScrollEdge(background, rect: CGRect(origin: .zero, size: s.size), solid: max(0, s.size.height - 100), top: false, dark: colors.isDark, alpha: 1)
                }.then(floats ? Modifier.empty.aboveKeyboard(gap: 12, rest: below) : .padding(bottom: below)).height(48 + 40)) {}
            }
            Row(Modifier.fillMaxWidth()
                    .then(glass ? (floats ? Modifier.empty.aboveKeyboard(gap: 12, rest: below) : .padding(bottom: below)).then(SearchMargins(page: page))
                                : Modifier.background(colors.secondaryBackground.copy(alpha: 0.94)).padding(bottom: max(inset, safe)).padding(horizontal: 16))
                    .semantics { $0.paneTitle = "Toolbar" },
                spacing: docked || page.searching.value ? 0 : 8, verticalAlignment: .center) {
                if docked {
                    ToolbarSearchField(page, height: 48, glass: true)
                    SearchCloseButton(page)
                } else { ToolbarParts(page, .bottomBar) }
            }
        }
    }
}

private extension Modifier {
    /// `gap` above the keyboard, or `rest` above the bottom edge if that is higher.
    __consuming func aboveKeyboard(gap: CGFloat, rest: CGFloat) -> Modifier {
        let insets = LocalWindowInsetsHolder.current            // layout follows the keyboard without recomposing
        return self.layout { measurable, constraints in
            let keyboard = insets.ime.bottom, below = keyboard > 0 ? max(keyboard + gap, rest) : rest
            let p = measurable.measure(constraints)
            return SwiftMultiplatform.layout(p.width, p.height + below) { _ in p.place(x: 0, y: 0) }
        }
    }
}

/// A floating bar stands 28 pt from the edges, a search field in use 12 pt (SwiftUI, iOS 26.5).
private func SearchMargins(page: NavigationPage) -> Modifier {
    Modifier.empty.layout { measurable, constraints in
        let side = 28 - 16 * min(1, max(0, CGFloat(page.searchMotion.asState.value)))
        let p = measurable.measure(Constraints(minW: max(0, constraints.minW - 2 * side), maxW: max(0, constraints.maxW - 2 * side), minH: constraints.minH, maxH: constraints.maxH))
        return layout(p.width + 2 * side, p.height) { _ in p.place(x: side, y: 0) }
    }
}

/// The round X that comes out of the docked search field while it is in use: 48 pt, 12 pt beside it.
func SearchCloseButton(_ page: NavigationPage) {
    let gone = remember { derivedStateOf { !page.searching.value && page.searchMotion.asState.value < 0.01 } }
    guard !gone.value else { return }
    let cb = rememberCallback { page.endSearch() }
    func shown() -> CGFloat { min(1, max(0, CGFloat(page.searchMotion.asState.value))) }
    Box(Modifier.empty.layout { measurable, _ in
            let p = measurable.measure(.fixed(width: 48, height: 48))
            return layout(60 * shown(), 48) { _ in p.placeRelative(x: 60 * shown() - 48, y: 0) }     // the gap is towards the field
        }) {
        Box(Modifier.size(48).graphicsLayer {
                    let s = max(0, shown() * 2 - 1)
                    $0.alpha = min(1, s * 2); $0.scaleX = 0.5 + 0.5 * s; $0.scaleY = $0.scaleX
                }
                .glassEffect(.circle, interactive: true, tone: nil, bar: true)
                .clickable(cb, role: .button).semantics { $0.contentDescription = "Close" }, contentAlignment: .center) {
            Icon(systemName: "xmark", contentDescription: nil, pointSize: 17, weight: .medium, scale: .large, tint: GlassInk.label(LocalColorScheme.current.isDark, symbol: true))
        }
    }
}

/// The top bar's `ToolbarItem`s, in their own scope.
func TopToolbarParts(_ page: NavigationPage, _ placement: ToolbarPlacement, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let entries = page.toolbar(placement)
    restartable(siteKey(file, line, column), [ObjectIdentifier(page) as Any, placement, LocalColorScheme.current]) {
        _ = entries.version.value
        var more = false
        if placement == .topBarTrailing { let s = page.toolbar(.secondaryAction); _ = s.version.value; more = !s.list.isEmpty }
        if !entries.list.isEmpty || more { Row(spacing: 12, verticalAlignment: .center) { ToolbarParts(page, placement) } }
    }
}

/// Collects the keyboard toolbar's items by call site (recompositions replace, never duplicate).
final class KeyboardToolbarCollector {
    private var entries: [(key: Int, entry: KeyboardToolbarItem)] = []
    func upsert(_ key: Int, _ entry: KeyboardToolbarItem) {
        if let i = entries.firstIndex(where: { $0.key == key }) { entries[i].entry = entry } else { entries.append((key, entry)) }
        KeyboardToolbarItems.shared.replace(entries.map(\.entry))
    }
    func remove(_ key: Int) {
        entries.removeAll { $0.key == key }
        KeyboardToolbarItems.shared.replace(entries.map(\.entry))
    }
}

/// The keyboard toolbar being composed (ToolbarButtons register with it instead of rendering).
let LocalKeyboardToolbar = staticCompositionLocalOf { Optional<KeyboardToolbarCollector>.none }

/// SwiftUI's `.toolbar { ToolbarItemGroup(placement: .keyboard) { … } }`: items in the bar above the
/// keyboard. The content is measured but never placed — `ToolbarButton`s register themselves as system
/// toolbar items (a Done button is appended) shown as the focused text field's `inputAccessoryView`.
public func KeyboardToolbar(_ content: @escaping () -> Void) {
    let collector = remember { KeyboardToolbarCollector() }
    CompositionLocalProvider(LocalKeyboardToolbar.provides(collector)) {
        Box(Modifier.layout { measurable, _ in
                _ = measurable.measure(Constraints(maxW: 0, maxH: 0))
                return layout(0, 0) { _ in }
            }) {
            content()
        }
    }
}

/// Set while a glass `NavigationBar` composes its item slots: `ToolbarButton` then draws as an
/// interactive glass capsule instead of a plain text/icon button.
public let LocalNavigationBarGlass = staticCompositionLocalOf { false }

/// A search tab's field: `Searchable` on its page puts it into the tab bar.
final class TabBarSearch { let content = mutableStateOf(Optional<() -> Void>.none, policy: neverEqualPolicy()) }
let LocalTabBarSearch = staticCompositionLocalOf { Optional<TabBarSearch>.none }
let LocalSearchOnGlass = staticCompositionLocalOf { false }

/// What a docked search shows away from its field: the scope bar at the top once something is typed, and the suggestions, which
/// take the whole page (SwiftUI, iOS 26.5).
struct SearchExtras {
    var scopes: [String], selection: Binding<Int>?, typed: () -> Bool, suggestions: (() -> Void)?
}

extension NavigationPage {
    /// The page's search left its content.
    func removeSearch() {
        search.value = nil; searchExtras.value = nil; hasSearch.value = false
    }
    func installSearch(inTabBar tabBar: TabBarSearch?, docks: Bool, extras: SearchExtras? = nil, _ bar: @escaping () -> Void) {
        if let tabBar { tabBar.content.value = bar; return }
        search.value = bar
        if extras != nil || searchExtras.value != nil { searchExtras.value = extras }
        if searchMayDock.value != docks { searchMayDock.value = docks }
        if !hasSearch.value { hasSearch.value = true }
    }
}

/// SwiftUI's `SearchFieldPlacement` (the placements this port lays out).
public enum SearchFieldPlacement: Hashable { case automatic, navigationBarDrawer }

/// SwiftUI's `.searchable(text:placement:prompt:)`. On iPhone with iOS 26 the field floats at the bottom of the screen; beside a
/// tab bar or a bottom toolbar, with `.navigationBarDrawer`, or with scopes or suggestions, it is docked under the large title, with UISearchBar's cancel button. Extended with `.searchTokens` (removable
/// capsule chips inside the field), `.searchScopes` (a segmented scope bar directly under the field,
/// shown while the search is active) and `.searchSuggestions` (shown below the bar while the field is
/// focused). Every extension parameter defaults, so `Searchable(text:prompt:onSubmit:)` keeps its shape.
public func Searchable(text: some BindingConvertible<String>, placement: SearchFieldPlacement = .automatic, prompt: String = "Search", onSubmit: (() -> Void)? = nil,
                       suggestions: (() -> Void)? = nil,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    guard let page = declaringPage else { return }
    if TV.isOn {
        let b = text.binding
        SideEffect {
            page.safeTop.value = { TVSearch(text: b, prompt: prompt, suggestions: suggestions, onSubmit: onSubmit, file: file, line: line, column: column) }
            if !page.tvSearch.value { page.tvSearch.value = true }
        }
        return
    }
    let tabBar = LocalTabBarSearch.current
    let b = text.binding
    let wide = Pad.isWide
    DisposableEffect(page.id) { { page.removeSearch() } }
    SideEffect {
        page.installSearch(inTabBar: tabBar, docks: placement == .automatic && (suggestions == nil || !wide),
                           extras: suggestions.map { SearchExtras(scopes: [], selection: nil, typed: { !b.wrappedValue.isEmpty }, suggestions: $0) }) {
            SearchableBar(text: b, placeholder: prompt, tokens: nil, scopeTitles: [],
                          scopeSelection: nil, suggestions: suggestions, onSubmit: onSubmit,
                          file: file, line: line, column: column)
        }
    }
}

public func Searchable(text: some BindingConvertible<String>, placement: SearchFieldPlacement = .automatic, prompt: String = "Search",
                       tokens: some BindingConvertible<[String]>,
                       scopes: ([String], Binding<Int>)? = nil,
                       onSubmit: (() -> Void)? = nil,
                       suggestions: (() -> Void)? = nil,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    guard let page = declaringPage else { return }
    if TV.isOn {
        let b = text.binding
        SideEffect {
            page.safeTop.value = { TVSearch(text: b, prompt: prompt, tokens: tokens.binding, scopes: scopes, suggestions: suggestions, onSubmit: onSubmit, file: file, line: line, column: column) }
            if !page.tvSearch.value { page.tvSearch.value = true }
        }
        return
    }
    let tabBar = LocalTabBarSearch.current
    let b = text.binding
    let tokensB = tokens.binding
    let scopeSelection = scopes?.1
    let scopeTitles = scopes?.0 ?? []
    let wide = Pad.isWide
    DisposableEffect(page.id) { { page.removeSearch() } }
    SideEffect {
        page.installSearch(inTabBar: tabBar, docks: placement == .automatic && (suggestions == nil || !wide),
                           extras: SearchExtras(scopes: scopeTitles, selection: scopeSelection,
                                                typed: { !b.wrappedValue.isEmpty || !tokensB.wrappedValue.isEmpty }, suggestions: suggestions)) {
            SearchableBar(text: b, placeholder: prompt, tokens: tokensB, scopeTitles: scopeTitles,
                          scopeSelection: scopeSelection, suggestions: suggestions, onSubmit: onSubmit,
                          file: file, line: line, column: column)
        }
    }
}

public func Searchable(text: some BindingConvertible<String>, prompt: String = "Search",
                       scopes: ([String], some BindingConvertible<Int>),
                       onSubmit: (() -> Void)? = nil,
                       suggestions: (() -> Void)? = nil,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    guard let page = declaringPage else { return }
    if TV.isOn {
        let b = text.binding
        SideEffect {
            page.safeTop.value = { TVSearch(text: b, prompt: prompt, scopes: (scopes.0, scopes.1.binding), suggestions: suggestions, onSubmit: onSubmit, file: file, line: line, column: column) }
            if !page.tvSearch.value { page.tvSearch.value = true }
        }
        return
    }
    let tabBar = LocalTabBarSearch.current
    let b = text.binding
    let scopeSelection = scopes.1.binding
    let scopeTitles = scopes.0
    let wide = Pad.isWide
    DisposableEffect(page.id) { { page.removeSearch() } }
    SideEffect {
        page.installSearch(inTabBar: tabBar, docks: !wide || suggestions == nil,
                           extras: SearchExtras(scopes: scopeTitles, selection: scopeSelection, typed: { !b.wrappedValue.isEmpty }, suggestions: suggestions)) {
            SearchableBar(text: b, placeholder: prompt, tokens: nil, scopeTitles: scopeTitles,
                          scopeSelection: scopeSelection, suggestions: suggestions, onSubmit: onSubmit,
                          file: file, line: line, column: column)
        }
    }
}

/// The docked search bar: the field (with token capsules inside the capsule), the scope bar while the
/// search is active, and the suggestions slot while the field is focused. Mirrors `SearchField`'s look.
private func SearchableBar(text: Binding<String>, placeholder: String, tokens: Binding<[String]>?,
                           scopeTitles: [String], scopeSelection: Binding<Int>?, suggestions: (() -> Void)?,
                           onSubmit: (() -> Void)?,
                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let b = text
    let value = b.wrappedValue
    let tokenCount = tokens?.wrappedValue.count ?? 0
    let colors = LocalColorScheme.current
    let typography = LocalTypography.current
    let focused = remember(file: file, line: line, column: column) { mutableStateOf(false) }
    let focus = LocalFocusManager.current
    let glass = CupertinoMetrics.isGlass
    let bare = LocalSearchOnGlass.current               // in the tab bar the glass is already there
    let docked = bare && LocalNavigationPage.current?.searchDocked == true
    let mac = Mac.isOn, body = mac ? Mac.text(.large) : typography.body
    let atEnd = bare && !mac && LocalNavigationPage.current?.searchInBar == true     // an iPad's bar
    if atEnd, let page = LocalNavigationPage.current {
        let inUse = focused.value
        SideEffect { if page.barSearchFocused.value != inUse { page.barSearchFocused.value = inUse } }
    }
    let h: CGFloat = mac ? (bare ? MacToolbar.item : 28) : bare ? 48 : glass ? 44 : 36
    let chipH: CGFloat = mac ? 20 : glass ? 28 : 24
    let active = focused.value || !value.isEmpty || tokenCount > 0
    // The same for a phone's field in the bottom bar.
    let inBottomBar = bare && !mac && !Pad.isWide && LocalNavigationPage.current?.searchInToolbar.value == true
    if docked || inBottomBar, let page = LocalNavigationPage.current {
        let inUse = focused.value
        SideEffect {
            page.endSearch = {
                b.wrappedValue = ""; tokens?.wrappedValue = []
                focus.clearFocus()
                page.searching.value = false
            }
            if inUse, !page.searching.value { page.searching.value = true }
        }
    }
    Column(Modifier.fillMaxWidth(), spacing: 8) {
        Row(Modifier.fillMaxWidth(), spacing: 8, verticalAlignment: .center) {
            Row(Modifier.weight(1).height(h)
                    .then(bare ? .empty : Modifier.background(colors.tertiaryFill, shape: glass ? .rounded(percent: 50) : .continuous(10)))
                    .padding(start: docked ? 18 : atEnd ? 16 : mac ? 10 : bare ? 15 : glass ? 12 : 8, end: docked ? 17 : 8), horizontalArrangement: .exactly(docked ? 8 : atEnd ? 6.5 : mac ? 5 : glass ? 7 : 6), verticalAlignment: .center) {
                Icon(systemName: "magnifyingglass", contentDescription: nil, pointSize: mac ? 13 : 17, weight: glass && !docked ? .medium : .regular, tint: glass ? colors.label : colors.secondaryLabel)
                // Token capsules between the magnifier and the text (UISearchToken).
                if let tokens, tokenCount > 0 {
                    Row(Modifier.clipToBounds(), spacing: 4, verticalAlignment: .center) {
                        for (i, token) in tokens.wrappedValue.enumerated() {
                            Row(Modifier.height(chipH)
                                    .background(colors.fill, shape: .rounded(percent: 50))
                                    .padding(start: 10, end: 6)
                                    .semantics { $0.contentDescription = "\(token), token" },
                                spacing: 3, verticalAlignment: .center) {
                                Text(token, style: typography.footnote, color: colors.label, maxLines: 1)
                                Box(Modifier.size(18).clickable(interactionSource: nil, indication: nil, role: .button) {
                                        var v = tokens.wrappedValue; guard i < v.count else { return }
                                        v.remove(at: i); tokens.wrappedValue = v
                                    }
                                    .semantics { $0.contentDescription = "Remove \(token)" },
                                    contentAlignment: .center) {
                                    Icon(systemName: "xmark.circle.fill", contentDescription: nil, pointSize: 12,
                                         tint: colors.secondaryLabel)
                                }
                            }
                        }
                    }
                }
                var style = body
                style.color = mac ? Mac.label(colors.isDark) : colors.label
                BasicTextField(value: value, onValueChange: { b.wrappedValue = $0 },
                               modifier: Modifier.weight(1).onFocusChanged { if focused.value != $0.isFocused { focused.value = $0.isFocused } }
                                   .semantics { $0.contentDescription = placeholder; $0.textPlaceholder = placeholder; $0.isSearchField = true },
                               textStyle: style,
                               keyboardOptions: KeyboardOptions(autoCorrectEnabled: false, imeAction: .search, showsSuggestions: true),
                               keyboardActions: KeyboardActions(onSearch: { onSubmit?() }),
                               singleLine: true, cursorBrush: .solid(currentTint),
                               decorationBox: { inner in
                                   Box(Modifier.fillMaxWidth(), contentAlignment: .centerStart) {
                                       if value.isEmpty && tokenCount == 0 {
                                           Text(placeholder, style: body, color: docked ? GlassInk.placeholder(colors.isDark) : colors.secondaryLabel, maxLines: 1)
                                       }
                                       inner()
                                   }
                               }, file: file, line: line, column: column)
                if !value.isEmpty || tokenCount > 0 {
                    Box(Modifier.size(24).clickable(interactionSource: nil, indication: nil, role: .button) {
                            b.wrappedValue = ""
                            if let tokens { tokens.wrappedValue = [] }
                        }
                        .semantics { $0.contentDescription = "Clear text" }, contentAlignment: .center) {
                        Icon(systemName: "xmark.circle.fill", contentDescription: nil, pointSize: docked || atEnd ? 17 : 16, tint: docked || atEnd ? GlassInk.label(colors.isDark, symbol: false) : colors.tertiaryLabel)
                    }
                }
            }
            if focused.value && !glass {
                Box(Modifier.clickable(interactionSource: nil, indication: nil, role: .button) { b.wrappedValue = ""; focus.clearFocus() }) {
                    Text("Cancel", style: typography.body, color: currentTint)
                }
            }
        }
        // Scope bar: a segmented control directly under the field while the search is active.
        // With the field in an iPad's bar SwiftUI shows no scope bar, typing or not (iPadOS 26.5).
        // (A docked field has them on the page: `SearchExtras`.)
        if scopeSelection != nil, !scopeTitles.isEmpty, !atEnd, !docked {
            AnimatedVisibility(active,
                               enter: fadeIn(animationSpec: CupertinoMotion.easeInOut(0.2)) +
                                      expandVertically(animationSpec: CupertinoMotion.easeInOut(0.2), expandFrom: .top),
                               exit: shrinkVertically(animationSpec: CupertinoMotion.easeInOut(0.2), shrinkTowards: .top) +
                                     fadeOut(animationSpec: CupertinoMotion.easeInOut(0.2))) { _ in
                SegmentedControl(selection: scopeSelection!, segments: scopeTitles)
            }
        }
        // Suggestions: below the bar while the field is focused.
        if let suggestions, !docked {
            AnimatedVisibility(focused.value,
                               enter: fadeIn(animationSpec: CupertinoMotion.easeInOut(0.2)) +
                                      expandVertically(animationSpec: CupertinoMotion.easeInOut(0.2), expandFrom: .top),
                               exit: shrinkVertically(animationSpec: CupertinoMotion.easeInOut(0.2), shrinkTowards: .top) +
                                     fadeOut(animationSpec: CupertinoMotion.easeInOut(0.2))) { _ in
                Column(Modifier.fillMaxWidth().padding(bottom: 4)) { suggestions() }
            }
        }
    }
}

/// Where a page's bar items are in a push / pop (UINavigationBar): the bar stays put while the pages slide,
/// so items counter-translate against their page; titles slide and cross-fade.
struct NavBarTransition {
    /// The page's own translation (undone for items that stay fixed).
    var pageShift: CGFloat = 0
    /// 1 = fully shown (idle, or arrived); 0 = gone.
    var presence: CGFloat = 1
    /// Direction the title travels as it leaves: +1 toward the trailing edge (incoming page), −1 toward the
    /// back button (the page underneath).
    var titleTravel: CGFloat = 0
    /// The incoming page is the first one pushed over the root (the back button appears with it).
    var backAppears = false
    var stays = false

    @MainActor static func of(_ page: NavigationPage, _ nav: NavigationController?) -> NavBarTransition {
        if let hosted = page.hostedMotion { return hosted() }
        guard let nav else { return NavBarTransition() }
        let p = CGFloat(nav.progress.asState.value), w = nav.width
        // The root sliding off, and covers, take their whole bar along.
        guard p < 1, let moving = nav.moving, moving.presentation == .push || moving.zoom != nil else { return NavBarTransition() }
        let under = nav.under
        // A zoom's bars stand still and turn into each other.
        if moving.zoom != nil {
            if moving === page { return NavBarTransition(presence: p, titleTravel: 1, backAppears: under == nil && nav.onExit == nil, stays: true) }
            return under === page || (under == nil && page === nav.root) ? NavBarTransition(presence: 1 - p, titleTravel: -1, stays: true) : NavBarTransition()
        }
        if moving === page {
            return NavBarTransition(pageShift: w * (1 - p) * nav.forward, presence: p, titleTravel: 1, backAppears: under == nil && nav.onExit == nil)
        }
        if under === page || (under == nil && page === nav.root) {
            return NavBarTransition(pageShift: -w * CupertinoMotion.navigationParallax * p * nav.forward, presence: 1 - p, titleTravel: -1)
        }
        return NavBarTransition()
    }
}

extension Modifier {
    /// A bar item in a navigation transition: stays fixed on screen, slides `travel` × its title offset and
    /// fades with the page's presence.
    __consuming func navBarItem(_ page: NavigationPage, _ nav: NavigationController?, slide: CGFloat = 0, fades: Bool = true,
                    alpha: (@MainActor (NavBarTransition) -> CGFloat)? = nil) -> Modifier {
        graphicsLayer { l in
            MainActor.assumeIsolated {
                let t = NavBarTransition.of(page, nav)
                guard t.presence < 1 else { return }
                l.translationX = -t.pageShift + (t.stays ? 0 : slide * (nav?.forward ?? 1) * t.titleTravel * (1 - t.presence))
                if let alpha { l.alpha = alpha(t) }
                else if fades { l.alpha = t.titleTravel > 0 ? t.presence * t.presence : t.presence * t.presence * t.presence }
            }
        }
    }
}

/// Titles and symbols in bars: 17 pt up to the default text size, then 19, and 21 at most (UINavigationBar, iOS 26.5).
enum BarText {
    static var size: CGFloat { size(LocalConfiguration.current.contentSizeCategory) }
    static func size(_ c: UIContentSizeCategory) -> CGFloat { c <= .large ? 17 : c == .extraLarge ? 19 : 21 }
}

func NavigationBar(page: NavigationPage, isRoot: Bool, large: Bool, backTitle: String?, background: Color, statusBar: CGFloat = 0,
                   nav: NavigationController? = nil, onBack: @escaping () -> Void) {
    let colors = LocalColorScheme.current
    let typography = LocalTypography.current
    let title = page.title.value ?? "", subtitle = page.subtitle.value.flatMap { $0.isEmpty ? nil : $0 }
    let glass = CupertinoMetrics.isGlass
    let mac = Mac.isOn, tv = TV.isOn, split = LocalMacSplit.current, inSidebar = split?.isSidebar == true
    let barH = tv ? (page.tvSearch.value ? 0 : TV.titleBar) : !mac ? CupertinoMetrics.navBarHeight : inSidebar && split?.onSheet != true ? MacToolbar.item : MacToolbar.height, wide = Pad.isWide, side: CGFloat = mac ? 8 : wide ? Pad.barSide : 16
    // An iPad's tabs stand in the middle of this row: the root page goes without a title, a pushed one has it a row lower.
    let tabsUp = wide && LocalPadTabs.current?.isUp.value == true
    // Without its sidebar, the detail's bar has the button that brings it back.
    let sheetSide = mac && inSidebar && split?.onSheet == true, opens = !inSidebar && split?.isHidden == true || sheetSide
    let collapse = page.titleCollapse
    // iOS 26 scroll-edge appearance: transparent at rest; content sliding under the bar fades into the page's
    // background and blurs (`drawScrollEdge`), without a hairline. Read in the draw phase only: scrolling never recomposes, re-lays out or re-records.
    let edgeGlass = glass, sheet = LocalSheet.current
    page.edgeTone.wide = Pad.isWide
    // Over strong colours the light bar is written in white, the status bar too.
    let onDim = remember { derivedStateOf { page.edgeTone.level.value != 0 && collapse.edgeProgress > 0.5 } }
    let white = !colors.isDark && edgeGlass && !tv && !mac && onDim.value, ink = white ? Color(1, 1, 1) : colors.label
    #if !os(tvOS)
    let bars = LocalSystemBars.current
    DisposableEffect(white) {
        guard white else { return {} }
        let before = bars.statusBarStyle
        bars.statusBarStyle = .lightContent
        return { bars.statusBarStyle = before }
    }
    #endif
    Column(Modifier.fillMaxWidth().zIndex(1)
            .then(edgeGlass ? Modifier.empty : Modifier.background(background))
            .drawWithContent { s in
                let gp = collapse.edgeProgress
                if edgeGlass {
                    // Full strength over the status bar, gone 24 pt below the bar.
                    let behind = sheet.map { lerp(SheetGlass.body(colors.isDark), background, Float($0.solidity)) } ?? background
                    // A hard edge ends under the items (44 pt into the 54 pt bar).
                    let style = page.topEdge.value, past: CGFloat = mac ? 0 : style != .hard ? 30 : page.safeTop.value == nil && !large && !page.searchUnderTitle ? 44 - barH : 0
                    drawBarEdge(s, style: style, background: behind, rect: CGRect(x: 0, y: 0, width: s.size.width, height: s.size.height + past),
                                solid: max(0, statusBar + 4, mac ? 38 : 0), top: true, dark: colors.isDark, alpha: gp, past: past, tone: page.edgeTone)
                }
                s.drawContent()
                if mac, !inSidebar, split?.onSheet != true { MacToolbar.rule(s, colors.isDark) }
                // Bars before iOS 26 have a hairline once the title has collapsed.
                let p: CGFloat = edgeGlass ? 0 : (large ? (collapse.value >= collapse.height ? 1 : 0) : 1)
                if p > 0 { s.drawRect(colors.separator.copy(alpha: Float(0.5 * p)), topLeft: CGPoint(x: 0, y: s.size.height - 0.5),
                                      size: CGSize(width: s.size.width, height: 0.5)) }
            }
            .padding(top: statusBar)) {
        // Searching in the docked field takes the whole bar away; only the fade over the status bar stays.
        if page.searchHidBar.value { return }
        CompositionLocalProvider(LocalNavigationBarGlass.provides(glass), LocalBarEdgeTone.provides(edgeGlass ? page.edgeTone : nil)) {
        // iOS 26: the items are 44 pt tall at the top of the 54 pt bar.
        let density = LocalDensity.current.density
        Layout(Modifier.fillMaxWidth().height(barH).padding(bottom: mac ? 0 : tv ? min(20, barH) : glass ? barH - 44 : 0)
                .then(page.hasSearch.value ? Modifier.graphicsLayer { $0.alpha = max(0, min(1, 1 - 3 * CGFloat(page.searchMotion.asState.value))) } : .empty), content: {
            // Leading: back button (iOS 26: chevron in a glass circle; earlier: chevron + previous title).
            let backChevron = LocalLayoutDirection.current == .rtl ? "chevron.right" : "chevron.left"
            Row(Modifier.padding(start: (mac && isRoot && !opens && page.leading.value == nil ? 0 : glass ? side : 8) + (mac && (split == nil || opens) ? max(0, macWindowButtons - (split?.onSheet == true && !inSidebar ? MacWindowSheet.margin : 0)) : 0))
                    .navBarItem(page, nav, alpha: { t in t.titleTravel > 0 ? (t.backAppears ? t.presence : 1) : 1 }),
                spacing: 8, verticalAlignment: .center) {
                if opens, let split { MacSidebarButton(split) }
                if !isRoot {
                    let cb = rememberCallback(onBack)
                    if glass {
                        // iOS 26: the chevron sits on a 44 pt interactive glass circle (press swell and
                        // touch-point spotlight, drawn in the draw phase).
                        BackHistory(page, nav, enabled: !mac) { open, motion in
                        Box(Modifier.size(mac ? MacToolbar.item : 44).then(motion).then(mac ? Modifier.empty.macToolGlass(.circle) : Modifier.empty.glassEffect(.circle, interactive: true, tone: nil, bar: true))
                                .then(open == nil ? Modifier.empty.clickable(cb, role: .button) : Modifier.empty.combinedClickable(indication: nil, role: .button, onLongClickLabel: "Show earlier pages", onLongClick: open, onClick: { cb() })).semantics { $0.contentDescription = backTitle ?? "Back" },
                            contentAlignment: .center) {
                            Icon(systemName: page.presentation == .cover ? "xmark" : backChevron, contentDescription: nil, pointSize: mac ? 14 : BarText.size, weight: .medium,
                                 scale: mac ? .medium : .large, tint: GlassInk.label(colors.isDark, symbol: true))
                        }
                        }
                    } else {
                        Row(Modifier.graphicsLayer { $0.alpha = cb.isPressed ? 0.3 : 1 }.clickable(cb, role: .button)
                                .semantics(mergeDescendants: true) { $0.contentDescription = backTitle ?? "Back" }
                                .padding(vertical: 10), spacing: 4, verticalAlignment: .center) {
                            Icon(systemName: backChevron, contentDescription: nil, pointSize: 20, weight: .semibold, tint: currentTint)
                            Text(backTitle ?? "Back", style: typography.body, color: currentTint, maxLines: 1)
                        }
                    }
                }
                PageSlot(page.leading, [colors]) { leading in if mac { MacToolbarGroup(content: leading) } else { leading() } }
                TopToolbarParts(page, .topBarLeading)
            }
            // Inline title: always for inline pages; fades in as the large title scrolls under. A `.principal` item replaces it.
            let principal = page.toolbar(.principal).hasItems.value
            Box(Modifier.empty
                    .navBarItem(page, nav, slide: 140)
                    .graphicsLayer {
                        $0.alpha = large && !principal ? max(0, min(1, (collapse.value - collapse.height * 0.75) / (collapse.height * 0.25))) : 1
                    }
                    .semantics { if !large { $0.heading() } }) {
                if principal { PrincipalItems(page) }
                else if page.hasTitleMenu.value, !tabsUp, !large, !mac, !tv { TitleMenuButton(page, title: title) }
                else if !(mac && inSidebar), !tabsUp, !tv, let under = subtitle { SubtitledTitle(title, under, ink: ink, mac: mac) }
                else if !(mac && inSidebar), !tabsUp, !page.tvSearch.value { Text(title, style: tv ? typography.title2 : mac ? Mac.text(.large) : TextStyle(size: BarText.size), fontWeight: mac || tv ? .bold : .semiBold, color: tv ? TV.ink(colors.isDark, colors.isDark ? 0.25 : 0.4) : ink, overflow: .ellipsis, maxLines: 1) }
            }
            Row(Modifier.padding(end: wide && inSidebar ? 4 : side).offset { CGPoint(x: wide ? -10 * (page.inspector.value?() ?? 0) : 0, y: 0) }.navBarItem(page, nav), spacing: mac ? 10 : 12, verticalAlignment: .center) {
                PageSlot(page.trailing, [colors]) { trailing in
                    if mac { MacToolbarGroup(content: trailing) } else { Row(spacing: 16, verticalAlignment: .center) { trailing() } }
                }
                TopToolbarParts(page, .topBarTrailing)
                if wide, inSidebar, let split { MacSidebarButton(split) }
                if page.searchInBar {
                    PageSlot(page.search, [colors]) { search in
                        // An iPad's, measured on SwiftUI: 248 × 44, and 288 wide with the keyboard's focus.
                        let width = animateValueAsState(Float(mac ? MacToolbar.search : page.barSearchFocused.value ? 288 : 248), converter: .float, animationSpec: Pad.spring)
                        Box(Modifier.layout { measurable, c in
                                let w = CGFloat(width.value)
                                let p = measurable.measure(Constraints(minW: w, maxW: w, minH: c.minH, maxH: c.maxH))
                                return SwiftMultiplatform.layout(w, p.height) { _ in p.place(x: 0, y: 0) }
                            }.height(mac ? MacToolbar.item : 44).then(mac ? Modifier.empty.macToolGlass(.capsule, pressable: false) : Modifier.empty.glassEffect(.capsule, interactive: true, tone: nil, bar: true))) {
                            CompositionLocalProvider(LocalSearchOnGlass.provides(true)) { search() }
                        }
                    }
                }
            }
        }) { m, c in
            // The title is centered on the bar and may grow to 12 pt from the buttons; then it moves over (SwiftUI, iOS 26.5).
            let free = Constraints(minW: 0, maxW: c.maxW, minH: 0, maxH: c.maxH), gap: CGFloat = 12
            let lead = m[0].measure(free), trail = m[2].measure(free)
            let left = max(16, lead.width + gap), right = max(16, trail.width + gap)
            let title = m[1].measure(Constraints(minW: 0, maxW: max(0, c.maxW - left - right), minH: 0, maxH: c.maxH))
            return layout(c.maxW, c.maxH) { _ in
                lead.placeRelative(x: 0, y: (c.maxH - lead.height) / 2)
                // On the Mac the title stands on the left, right after the back button.
                title.placeRelative(x: mac ? max(20, lead.width + 12) : min(max(left, floor((c.maxW - title.width) / 2 * density) / density), c.maxW - right - title.width), y: (c.maxH - title.height) / 2)
                trail.placeRelative(x: c.maxW - trail.width, y: (c.maxH - trail.height) / 2)
            }
        }
        }
        if tabsUp, !large, !isRoot {
            Box(Modifier.fillMaxWidth().height(LargeTitleConnection.row).semantics { $0.heading() }, contentAlignment: .center) {
                Text(title, style: TextStyle(size: BarText.size), fontWeight: .semiBold, color: ink, overflow: .ellipsis, maxLines: 1)
            }
        }
        if large {
            // The large title: 34 pt bold, 52 pt tall, scrolls under the bar.
            Box(Modifier.fillMaxWidth()
                    .offset { CGPoint(x: 0, y: collapse.stretchValue) }      // pulled down with the list
                    // Gone at once when a search begins, back last when it ends.
                    .then(page.hasSearch.value ? Modifier.graphicsLayer { $0.alpha = max(0, min(1, 1 - 5 * CGFloat(page.searchMotion.asState.value))) } : .empty)
                    .clipToBounds()
                    .layout { measurable, constraints in
                        let p = measurable.measure(constraints)
                        let h = max(0, collapse.height - collapse.value)
                        return layout(p.width, h) { _ in p.placeRelative(x: 0, y: h - collapse.height) }
                    }) {
                Box(Modifier.fillMaxWidth().height(collapse.height).padding(horizontal: Pad.isRoomy ? Pad.titleSide : 16)
                        .semantics { $0.heading() }, contentAlignment: .bottomStart) {
                    Text(title, modifier: Modifier.padding(bottom: subtitle == nil ? 8 : 23.3)
                            // Pull-down overscroll stretches the title about its leading-bottom corner
                            // (draw phase only: the connection's overscroll never recomposes).
                            .graphicsLayer {
                                let st = collapse.stretchValue
                                if st > 0.01 {
                                    $0.transformOrigin = TransformOrigin(0, 1)
                                    $0.scaleX = 1 + min(0.08, st / 600)
                                    $0.scaleY = 1 + min(0.08, st / 600)
                                }
                            }, size: 34, fontWeight: .bold, color: colors.label, maxLines: 1)
                    if let subtitle { Text(subtitle, modifier: .offset(y: -12.4), size: 11, fontWeight: .medium, color: colors.secondaryLabel, maxLines: 1) }
                }
            }
        }
        PageSlot(page.safeTop, [colors]) { content in
            Box(Modifier.fillMaxWidth().onSizeChanged { if page.safeTopHeight.value != $0.height { page.safeTopHeight.value = $0.height } }, contentAlignment: .center) {
                CompositionLocalProvider(LocalContentColor.provides(ink), content: content)
            }
        }
        if page.searchUnderTitle {
            PageSlot(page.search, [colors]) { search in
                Box(Modifier.fillMaxWidth().offset { CGPoint(x: 0, y: collapse.stretchValue) }
                        .padding(start: 16, top: glass ? 1 : 0, end: 16, bottom: glass ? 15 : 8)) { search() }
            }
        }
    }
}

/// The title with its subtitle in the bar (SwiftUI, iOS 26.5: 15 pt semibold over 12 pt, set a little tighter).
private func SubtitledTitle(_ title: String, _ subtitle: String, ink: Color, mac: Bool) {
    let gray = LocalColorScheme.current.secondaryLabel, dark = LocalColorScheme.current.isDark
    let k = BarText.size / 17
    var small = TextStyle(size: 12 * k); small.letterSpacing = .sp(-0.42)
    Column(horizontalAlignment: mac ? .start : .center) {
        Text(title, style: mac ? Mac.text(.large) : TextStyle(size: 15 * k), fontWeight: mac ? .bold : .semiBold, color: mac ? Mac.label(dark) : ink, overflow: .ellipsis, maxLines: 1)
        Text(subtitle, style: mac ? Mac.text(.small) : small, color: gray, overflow: .ellipsis, maxLines: 1)
    }
}

/// The back button's menu of earlier pages, the nearest first. `button` gets what opens it (nil: there is nothing to choose) and the modifier that lets
/// the button turn into the menu.
private func BackHistory(_ page: NavigationPage, _ nav: NavigationController?, enabled: Bool, button: @escaping ((() -> Void)?, Modifier) -> Void) {
    let open = remember { mutableStateOf(false) }, anchor = remember { NodeAnchor() }, motion = remember { MenuMotion() }
    motion.bar = true; motion.back = true
    guard enabled, CupertinoMetrics.isGlass, let nav, page.presentation == .push, let at = nav.pages.value.firstIndex(where: { $0 === page }) else { return button(nil, .empty) }
    let before = [nav.root].compactMap { $0 } + nav.pages.value.prefix(at)
    guard !before.isEmpty else { return button(nil, .empty) }
    let items = before.enumerated().reversed().map { i, p in
        MenuItem(p.title.value.flatMap { $0.isEmpty ? nil : $0 } ?? "Back") { MainActor.assumeIsolated { if !page.back.goBack(from: .backMenu) { nav.pop(before.count - i) } } }
    }
    Box {
        button({ CupertinoHaptics.impact(.medium); open.value = true }, Modifier.empty.then(NodeAnchor.Element(anchor: anchor)).graphicsLayer {
            let label = motion.label
            $0.alpha = label.alpha; $0.scaleX = label.scale; $0.scaleY = label.scale
        })
        BackMenu(items: items, isPresented: open.binding, motion: motion, anchor: anchor)
    }
}

/// SwiftUI's `.navigationTitle(_:)` + `.navigationBarTitleDisplayMode(_:)`, called inside the page.
public func NavigationTitle(_ title: String, displayMode: NavigationBarTitleDisplayMode = .automatic) {
    guard let page = declaringPage else { return }
    SideEffect {
        if page.title.value != title { page.title.value = title }
        if page.displayMode.value != displayMode { page.displayMode.value = displayMode }
    }
}

/// SwiftUI's `.toolbar { ToolbarItem(placement:) }`: items in the page's navigation bar.
public func ToolbarItems(leading: (() -> Void)? = nil, trailing: (() -> Void)? = nil) {
    guard let page = declaringPage else { return }
    SideEffect {
        page.leading.value = leading
        page.trailing.value = trailing
    }
    DisposableEffect(page.id) { { page.leading.value = nil; page.trailing.value = nil } }
}

/// SwiftUI's `.navigationSubtitle(_:)`, called inside the page: a small gray line under the title.
public func NavigationSubtitle(_ subtitle: String) {
    guard let page = declaringPage else { return }
    SideEffect {
        if page.subtitle.value != subtitle { page.subtitle.value = subtitle }
        if page.titleCollapse.hasSubtitle.value == subtitle.isEmpty { page.titleCollapse.hasSubtitle.value = !subtitle.isEmpty }
    }
    DisposableEffect(page.id) { { page.subtitle.value = nil; page.titleCollapse.hasSubtitle.value = false } }
}

/// UINavigationController's `hidesBarsOnSwipe` for this page (SwiftUI has no such thing): the bar leaves when the content is dragged up and comes
/// back when it is dragged down. iPhone and iPad.
public func NavigationBarHidesOnSwipe(_ hides: Bool = true) {
    guard let page = declaringPage, !Mac.isOn, !TV.isOn else { return }
    let scope = rememberCoroutineScope()
    SideEffect {
        page.barSlide.scope = scope; page.barSlide.page = page
        if page.barSlide.on.value != hides { page.barSlide.on.value = hides; if !hides { page.barSlide.reset() } }
    }
}

/// SwiftUI's `.toolbar(.hidden, for: .navigationBar)`.
public func NavigationBarHidden(_ hidden: Bool) {
    guard let page = declaringPage else { return }
    SideEffect { if page.barHidden.value != hidden { page.barHidden.value = hidden } }
    DisposableEffect(page.id) { { page.barHidden.value = false } }
}

/// SwiftUI's `.navigationBarBackButtonHidden(_:)`. The swipe stays; `BackHandler` can intercept both.
public func NavigationBarBackButtonHidden(_ hidden: Bool = true) {
    guard let page = declaringPage else { return }
    SideEffect { if page.backButtonHidden.value != hidden { page.backButtonHidden.value = hidden } }
    DisposableEffect(page.id) { { page.backButtonHidden.value = false } }
}

/// What is written on a bar's glass (SwiftUI, iOS 26.5): 243 of 255 in dark mode; in light mode symbols are 25, text is black.
enum GlassInk {
    static func label(_ dark: Bool, symbol: Bool) -> Color { dark ? Color(1, 1, 1, 0.948) : Color(0, 0, 0, symbol ? 0.9 : 1) }
    static func placeholder(_ dark: Bool) -> Color { dark ? Color(1, 1, 1, 0.67) : Color(0, 0, 0, 0.585) }
}

/// A bar button (SwiftUI `Button` in a toolbar): tint text or SF Symbol. One with an `id` tells the `NavDisplay` around it when it is
/// tapped (`NavigationEvent.action`).
public func ToolbarButton(_ title: String? = nil, systemImage: String? = nil, role: ButtonRole? = nil, enabled: Bool = true, id: String? = nil,
                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, action act: @escaping () -> Void) {
    let report = id == nil ? nil : declaringPage?.onAction
    let action = { if let id { report?(id) }; act() }
    // Inside a keyboard toolbar the button registers itself as a system toolbar item instead of rendering
    // inline (the content is never placed; see KeyboardToolbar).
    if let collector = LocalKeyboardToolbar.current {
        let entry = KeyboardToolbarItem(title: title, systemImage: systemImage, enabled: enabled, action: action)
        let key = Composer.current.map { siteKey(file, line, column) ^ Int(truncatingIfNeeded: $0.currentCompositeKeyHash) } ?? siteKey(file, line, column)
        SideEffect { collector.upsert(key, entry) }
        DisposableEffect(key, file: file, line: line, column: column) { { collector.remove(key) } }
        return
    }
    if let menu = LocalToolbarMenu.current {
        let key = Composer.current.map { siteKey(file, line, column) ^ Int(truncatingIfNeeded: $0.currentCompositeKeyHash) } ?? siteKey(file, line, column)
        SideEffect { menu.upsert(.init(key: key, title: title ?? "", systemImage: systemImage, role: role, enabled: enabled), action) }
        DisposableEffect(key, file: file, line: line, column: column) { { menu.remove(key) } }
        return
    }
    let colors = LocalColorScheme.current
    let cb = rememberCallback(file: file, line: line, column: column, action)
    let mac = Mac.isOn, dark = colors.isDark
    // Alone in a glass bar, a button looks like a group of one.
    let alone = LocalToolbarButtonLook.current == .own && LocalNavigationBarGlass.current && !mac && !TV.isOn
    let look = alone ? .shared : LocalToolbarButtonLook.current
    let onGlass = look != .own || LocalNavigationBarGlass.current
    // On iOS 26 glass the symbols are label-colored; only prominent ones carry the tint, in their glass.
    let color = !enabled ? colors.tertiaryLabel : role == .destructive ? colors.red
        : look == .prominent ? Color(1, 1, 1) : onGlass ? GlassInk.label(colors.isDark, symbol: systemImage != nil) : currentTint
    // A button with a symbol alone is called what the symbol is called.
    let spoken = title ?? systemImage.map { UIImage(systemName: $0)?.accessibilityLabel ?? $0.replacingOccurrences(of: ".", with: " ") }
    let base: Modifier
    if look != .own, mac {
        // An item of a Mac's toolbar: 36 pt, lit from edge to edge while pressed.
        base = Modifier.fillMaxHeight().drawBehind { s in if cb.isPressed { s.drawRoundRect(Mac.pressed(dark), topLeft: .zero, size: s.size, cornerRadius: s.size.height / 2) } }
            .clickable(cb, enabled: enabled, role: .button).semantics { if let spoken { $0.contentDescription = spoken } }
            .then(systemImage != nil ? Modifier.width(MacToolbar.item) : Modifier.padding(horizontal: 12))
    } else if look != .own {
        base = (alone ? Modifier.height(44).glassEffect(.capsule, interactive: enabled, tone: nil, bar: true).toolbarGroupEnds(4, min: 44) : .empty)
            .clickable(cb, enabled: enabled, role: .button).semantics { if let spoken { $0.contentDescription = spoken } }
            .fillMaxHeight().then(look == .prominent ? Modifier.widthIn(min: 44).padding(horizontal: systemImage == nil ? 14 : 0)
                                  : Modifier.padding(horizontal: systemImage == nil ? ToolbarGroupMetrics.textPadding : ToolbarGroupMetrics.itemPadding))
    } else if LocalNavigationBarGlass.current {
        // iOS 26: bar buttons are individual interactive glass capsules.
        base = Modifier.glassEffect(.rounded(percent: 50), interactive: enabled && !mac)
            .drawBehind { s in if mac, cb.isPressed { s.drawRoundRect(Mac.pressed(dark), topLeft: .zero, size: s.size, cornerRadius: s.size.height / 2) } }
            .clickable(cb, enabled: enabled, role: .button)
            .semantics { if let spoken { $0.contentDescription = spoken } }
            .then(mac && systemImage != nil ? Modifier.width(MacToolbar.item) : Modifier.padding(horizontal: 12)).heightIn(min: 36)
    } else {
        base = Modifier.graphicsLayer { $0.alpha = cb.isPressed ? 0.3 : 1 }.clickable(cb, enabled: enabled, role: .button)
            .semantics { if let spoken { $0.contentDescription = spoken } }
            .padding(vertical: 8)
    }
    Box(base, contentAlignment: .center) {
        if let systemImage {
            let up = look == .own ? 0 : remember(systemImage) { ToolbarGroupMetrics.capCentering(systemImage) }
            Icon(systemName: systemImage, contentDescription: nil, modifier: Modifier.offset(y: up), pointSize: mac ? 15 : look == .own ? 19 : BarText.size, weight: look == .own ? .regular : .medium,
                 scale: mac || look == .own ? .medium : .large, tint: color)
        } else if let title {
            Text(title, style: mac ? Mac.text() : LocalTypography.current.body, fontWeight: mac || role == .cancel || look == .shared ? .regular : .semiBold, color: color,
                 textDecoration: !mac && !TV.isOn && LocalAccessibilityManager.current.isButtonShapesEnabled ? .underline : nil)
        }
    }
}

/// SwiftUI's `NavigationLink(_:destination:)`. Inside a List section it is a row with a chevron; elsewhere a
/// tint-colored text button.
public func NavigationLink(_ title: String, systemImage: String? = nil, iconColor: Color? = nil, value: String? = nil,
                           presentation: NavigationPresentation = .push, transition: NavigationTransition = .automatic, modifier: Modifier = .empty, enabled: Bool = true,
                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                           destination: @escaping () -> Void) {
    let nav = LocalNavigationController.current
    let push: () -> Void = { MainActor.assumeIsolated { nav?.push(presentation: presentation, transition: transition, destination) } }
    if LocalListContext.current?.inSection == true {
        ListRow(title: title, systemImage: systemImage, iconColor: iconColor, value: value, showsChevron: true,
                modifier: modifier, enabled: enabled, file: file, line: line, column: column, onClick: push)
    } else {
        let cb = rememberCallback(file: file, line: line, column: column, push)
        Box(modifier.graphicsLayer { $0.alpha = cb.isPressed ? 0.3 : 1 }.clickable(cb, enabled: enabled, role: .button)) {
            Text(title, color: enabled ? currentTint : LocalColorScheme.current.tertiaryLabel)
        }
    }
}

/// SwiftUI's `NavigationLink { destination } label: { … }` with any content.
public func NavigationLink(transition: NavigationTransition = .automatic, modifier: Modifier = .empty, enabled: Bool = true,
                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                           destination: @escaping () -> Void, label: () -> Void) {
    let nav = LocalNavigationController.current
    let cb = rememberCallback(file: file, line: line, column: column) { MainActor.assumeIsolated { nav?.push(transition: transition, destination) } }
    Box(modifier.graphicsLayer { $0.alpha = cb.isPressed ? 0.3 : 1 }.clickable(cb, enabled: enabled, role: .button), content: label)
}

/// SwiftUI's `NavigationLink(_:value:)` for `NavigationStack(path:)`: appends `value` to the path.
public func NavigationLink<T: Hashable>(_ title: String, value: T, systemImage: String? = nil, iconColor: Color? = nil,
                                        detail: String? = nil, modifier: Modifier = .empty, enabled: Bool = true,
                                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let append = LocalNavigationPathAppend.current
    ListRow(title: title, systemImage: systemImage, iconColor: iconColor, value: detail, showsChevron: true,
            modifier: modifier, enabled: enabled, file: file, line: line, column: column,
            onClick: { append?.action(AnyHashable(value)) })
}

/// SwiftUI's `NavigationLink(value:label:)`: any element that appends `value` to the path.
public func NavigationLink<T: Hashable>(value: T, modifier: Modifier = .empty, enabled: Bool = true,
                                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, label: () -> Void) {
    let append = LocalNavigationPathAppend.current
    let cb = rememberCallback(file: file, line: line, column: column) { append?.action(AnyHashable(value)) }
    Box(modifier.graphicsLayer { $0.alpha = cb.isPressed ? 0.3 : 1 }.clickable(cb, enabled: enabled, role: .button), content: label)
}
#endif
