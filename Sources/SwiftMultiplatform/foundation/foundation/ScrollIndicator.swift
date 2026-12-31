#if canImport(UIKit)
import UIKit

// iOS scroll indicators (UIScrollView's auto-hiding bars). Compose draws none by default; on Apple
// platforms every scroll container shows them, so verticalScroll/horizontalScroll and the lazy layouts
// attach one. Opt out with `CompositionLocalProvider(LocalScrollIndicatorsEnabled provides false)`.

/// Whether scroll containers draw iOS scroll indicators (default true).
public let LocalScrollIndicatorsEnabled = staticCompositionLocalOf { true }

/// UIScrollView indicator metrics (iOS 17/18 points and timings).
public enum ScrollIndicatorDefaults {
    public static var thickness: CGFloat = 3
    /// Gap between the bar and the container's edge.
    public static var edgeInset: CGFloat = 3
    /// Gap at both ends of the track.
    public static var endInset: CGFloat = 3
    public static var minLength: CGFloat = 36
    /// Left free at the end where a container has bars both ways.
    public static var corner: CGFloat = 3.5
    /// Width of the bar while it is being dragged (scrubbing).
    public static var scrubbingThickness: CGFloat = 7
    /// Hold before a touch on the bar scrubs instead of scrolling.
    public static var scrubHoldDuration: CFTimeInterval = 0.2
    /// While rubber-banding the bar shrinks, down to this.
    public static var minCompressedLength: CGFloat = 7
    /// How long the bar stays after the last scroll movement, then how long it fades.
    public static var hideDelay: CFTimeInterval = 0.5
    public static var fadeDuration: CFTimeInterval = 0.25
    public static func color(dark: Bool) -> Color { dark ? Color(1, 1, 1, 0.35) : Color(0, 0, 0, 0.35) }
}

/// What the indicator needs from a scroll container, read in the draw phase (observable).
struct ScrollIndicatorGeometry {
    var viewport: CGFloat
    var content: CGFloat
    var position: CGFloat
    /// Rubber band: negative pulled past the start, positive past the end.
    var overscroll: CGFloat
    /// A finger, a fling or the wheel moves it: the bar doesn't show for scrolling by code.
    var byHand = false
    /// Free space before and after the track (bars over the container).
    var lead: CGFloat = 0
    var trail: CGFloat = 0
}

/// A large title above a container that moves up as the title goes: its height and how much of it has gone. UIKit's bar
/// stands still below the small title bar meanwhile, and what the title has moved counts as scrolled.
package let LocalScrollIndicatorTitle = compositionLocalOf { Optional<() -> (height: CGFloat, gone: CGFloat)>.none }

struct ScrollIndicatorElement: ModifierNodeElement {
    let vertical: Bool
    let dark: Bool
    let source: AnyObject
    var insets = EdgeInsets()
    /// A Mac's: 6 wide, 11 on a track under the pointer, there all the time where System Settings says so.
    var mac = false
    let geometry: () -> ScrollIndicatorGeometry?
    var title: (() -> (height: CGFloat, gone: CGFloat))?
    /// The title's height when the element was made: another one is another element, which gets the new closure.
    var titleHeight: CGFloat = 0
    /// Jumps to a position (same units as `geometry().position`): indicator scrubbing.
    var scrub: (ScrollIndicatorGeometry, CGFloat) -> Void = { _, _ in }
    static func == (a: Self, b: Self) -> Bool { a.vertical == b.vertical && a.dark == b.dark && a.source === b.source && a.insets == b.insets && a.titleHeight == b.titleHeight }
    func create() -> ScrollIndicatorNode { ScrollIndicatorNode(self) }
    func update(_ node: ScrollIndicatorNode) { node.element = self; node.invalidateDraw() }
}

final class ScrollIndicatorNode: ModifierNode, DrawModifierNode, ObserverModifierNode {
    var element: ScrollIndicatorElement
    private var lastPosition: CGFloat?
    private var lastActivity: CFTimeInterval = -.infinity
    private var link: CADisplayLink?
    /// Thumb rect from the last draw (node-local) and whether it was visible.
    private(set) var thumb: CGRect = .null
    private(set) var visible = false
    private var scrubStart: (finger: CGFloat, fraction: CGFloat, travel: CGFloat)?
    var isScrubbing: Bool { scrubStart != nil }
    /// Mac: the pointer is over the bar's lane.
    private(set) var isHovered = false
    static var alwaysShown: Bool { UserDefaults.standard.string(forKey: "AppleShowScrollBars") == "Always" }

    /// The pointer moved to `p` (root points) or left.
    func hover(_ p: CGPoint?) {
        let over = p.map { visible && lane.contains($0) } ?? false
        if over { lastActivity = CACurrentMediaTime(); startTicking() }
        if over != isHovered { isHovered = over; invalidateDraw() }
    }
    /// The side a column's bar stands on: the end of a line, so left in a right-to-left layout, as AppKit's and UIKit's.
    private var isAtLeft: Bool { element.vertical && owner?.layoutDirection == .rtl }
    private var lane: CGRect {
        guard let r = frame else { return .null }
        return element.vertical ? CGRect(x: isAtLeft ? r.minX : r.maxX - 16, y: r.minY, width: 16, height: r.height) : CGRect(x: r.minX, y: r.maxY - 16, width: r.width, height: 16)
    }
    /// A press on a Mac's bar: on the knob it drags, beside it the page goes on by a screenful.
    func press(at p: CGPoint) -> Bool {
        guard element.mac, visible, lane.contains(p), let o = frame?.origin, let g = element.geometry() else { return false }
        let at = element.vertical ? p.y - o.y : p.x - o.x, from = element.vertical ? thumb.minY : thumb.minX, to = element.vertical ? thumb.maxY : thumb.maxX
        if at < from || at > to {
            element.scrub(g, min(max(0, g.content - g.viewport), max(0, g.position + (at < from ? -1 : 1) * g.viewport * 0.9)))
            lastActivity = CACurrentMediaTime(); startTicking()
        } else { beginScrub(finger: element.vertical ? p.y : p.x) }
        return true
    }
    init(_ e: ScrollIndicatorElement) { element = e }
    /// UIKit's: the length is of the whole track, also where the other bar's corner is left free (iOS 26.5).
    private func length(_ g: ScrollIndicatorGeometry) -> CGFloat {
        max(ScrollIndicatorDefaults.minLength, (g.viewport - g.lead - g.trail - 2 * ScrollIndicatorDefaults.endInset) * g.viewport / g.content)
    }
    private func track(_ g: ScrollIndicatorGeometry) -> CGFloat {
        let bars = owner?.modifier.elements.reduce(0) { n, e in if case .scroll = e { return n + 1 }; return n } ?? 0
        return g.viewport - g.lead - g.trail - 2 * ScrollIndicatorDefaults.endInset - (bars > 1 ? ScrollIndicatorDefaults.corner : 0)
    }
    /// What the container's own numbers become with the bars and the title over it.
    private func geometry() -> ScrollIndicatorGeometry? {
        guard var g = element.geometry() else { return nil }
        guard element.vertical else { clearCorners(&g); return g }
        g.lead = element.insets.top; g.trail = element.insets.bottom
        if let t = element.title?(), t.height > 0 {
            // The container reaches below the page by what is left of the title.
            g.viewport -= t.height
            g.position += t.gone
            g.lead += t.gone - t.height
            g.trail -= t.gone
        }
        clearCorners(&g)
        return g
    }

    /// UIKit keeps the bar out of the screen's round corners (measured on iOS 26.5, built with Xcode 27.3): as much is free at an
    /// end as the corner's radius is more than the container's distance from the edges there. A bar over the container
    /// that takes more counts instead; the two don't add up.
    private func clearCorners(_ g: inout ScrollIndicatorGeometry) {
        #if os(iOS)
        guard !element.mac, let window = (owner?.rootOwner as? ComposeView)?.window, let shown = frame else { return }
        let radius = MainActor.assumeIsolated { ScreenCorner.radius(window) }
        guard radius > 0, let root = owner?.rootOwner?.rootOffsetInWindow else { return }
        let f = shown.offsetBy(dx: root.x, dy: root.y), size = window.bounds.size
        // Along the bar, and from the edge it lies at.
        let (from, to, length) = element.vertical ? (f.minY, f.maxY, size.height) : (f.minX, f.maxX, size.width)
        let beside = max(0, element.vertical ? (isAtLeft ? f.minX : size.width - f.maxX) : size.height - f.maxY)
        let start = max(0, from), end = min(length, to)
        g.lead = max(g.lead, start + max(0, radius - max(beside, start)) - from)
        g.trail = max(g.trail, g.viewport - (end - max(0, radius - max(beside, length - end)) - from))
        #endif
    }

    /// Where the bar's container is drawn: a list under a bar is moved up by its own modifiers, which its layout node doesn't say.
    private var frame: CGRect? {
        guard let o = owner else { return nil }
        guard let k = o.modifier.elements.indices.first(where: { $0 < o.slots.count && o.slots[$0]?.custom === self }) else { return o.shownRect(o.frame) }
        return o.shownRect(o.elementRect(k), upTo: k)      // where it shows: fingers are compared with it
    }
    var thumbInRoot: CGRect? { thumb.isNull ? nil : frame.map { thumb.offsetBy(dx: $0.minX, dy: $0.minY) } }

    /// Thumb rect in root coordinates, enlarged to UIKit's touch target, while the bar is showing.
    func scrubTarget() -> CGRect? {
        guard visible, let r = thumbInRoot else { return nil }
        return element.vertical ? r.insetBy(dx: -18, dy: -6) : r.insetBy(dx: -6, dy: -18)
    }

    func beginScrub(finger: CGFloat) {
        guard let g = geometry() else { return }
        scrubStart = (finger, g.position / max(1, g.content - g.viewport), max(1, track(g) - length(g)))
        lastActivity = CACurrentMediaTime(); startTicking(); invalidateDraw()
        #if os(iOS)
        MainActor.assumeIsolated { Haptics.selection() }
        #endif
    }
    func moveScrub(finger: CGFloat) {
        // Of the length known now: a list learns its rows' sizes on the way, and the thumb stays under the finger.
        guard let s = scrubStart, let g = element.geometry() else { return }
        element.scrub(g, max(0, g.content - g.viewport) * min(1, max(0, s.fraction + (finger - s.finger) / s.travel)))
        lastActivity = CACurrentMediaTime()
    }
    func endScrub() { scrubStart = nil; lastActivity = CACurrentMediaTime(); invalidateDraw() }

    override func onDetach() { link?.invalidate(); link = nil }
    func onObservedReadsChanged() { invalidateDraw() }

    func draw(_ scope: ContentDrawScope) {
        scope.drawContent()
        visible = false
        // Lazy layouts scroll by re-placing items, which doesn't re-run this draw: observe the geometry
        // reads so a scroll redraws the bar.
        var geometry: ScrollIndicatorGeometry?
        observeReads { geometry = self.geometry() }
        guard let g = geometry, g.viewport > 0, g.content > g.viewport + 0.5 else { return }
        let now = CACurrentMediaTime()
        let key = g.position + g.overscroll
        // A bar that shows stays through what follows a drag (the bounce back).
        if let last = lastPosition, abs(last - key) > 0.01, g.byHand || now - lastActivity < ScrollIndicatorDefaults.hideDelay { lastActivity = now; startTicking() }
        lastPosition = key
        let idle = now - lastActivity
        let D = ScrollIndicatorDefaults.self
        let alpha: CGFloat = idle <= D.hideDelay || isScrubbing || isHovered || element.mac && Self.alwaysShown ? 1 : max(0, 1 - CGFloat((idle - D.hideDelay) / D.fadeDuration))
        guard alpha > 0 else { return }
        visible = alpha > 0.5

        let track = track(g), lead = g.lead
        var length = length(g)
        // Rubber band: the bar shrinks by the stretch, as UIKit's does.
        length = max(D.minCompressedLength, length - abs(g.overscroll))
        let maxPos = max(0, g.content - g.viewport)
        let fraction = maxPos > 0 ? min(1, max(0, g.position / maxPos)) : 0
        var start = lead + D.endInset + (track - length) * fraction
        if g.overscroll < 0 { start = lead + D.endInset }
        if g.overscroll > 0 { start = lead + D.endInset + track - length }
        let size = scope.size
        // Scrubbing: UIKit widens the bar and darkens it.
        let wide = isScrubbing || isHovered
        let thick: CGFloat = element.mac ? (wide ? 11 : 6) : isScrubbing ? D.scrubbingThickness : D.thickness
        if element.mac, wide {
            scope.drawRect(element.dark ? Color(1, 1, 1, 0.07) : Color(0, 0, 0, 0.04), topLeft: element.vertical ? CGPoint(x: isAtLeft ? 0 : size.width - 16, y: 0) : CGPoint(x: 0, y: size.height - 16),
                           size: element.vertical ? CGSize(width: 16, height: size.height) : CGSize(width: size.width, height: 16))
        }
        let color = D.color(dark: element.dark).copy(alpha: Float(alpha) * (element.mac ? (wide ? 1.4 : 1.1) : isScrubbing ? 0.6 : 0.35))
        if element.vertical {
            thumb = CGRect(x: isAtLeft ? D.edgeInset : size.width - D.edgeInset - thick, y: start, width: thick, height: length)
        } else {
            thumb = CGRect(x: start, y: size.height - D.edgeInset - thick, width: length, height: thick)
        }
        scope.drawRoundRect(color, topLeft: thumb.origin, size: thumb.size, cornerRadius: thick / 2)
    }

    private func startTicking() {
        guard link == nil else { return }
        let l = CADisplayLink(target: Tick(self), selector: #selector(Tick.fire))
        l.add(to: .main, forMode: .common)
        link = l
    }
    fileprivate func tick() {
        invalidateDraw()
        let D = ScrollIndicatorDefaults.self
        if !isHovered, CACurrentMediaTime() - lastActivity > D.hideDelay + D.fadeDuration + 0.05 { link?.invalidate(); link = nil }
    }
    private final class Tick: NSObject {
        weak var node: ScrollIndicatorNode?
        init(_ n: ScrollIndicatorNode) { node = n }
        @objc func fire() { node?.tick() }
    }
}

extension Modifier {
    private static func byHand(_ state: AnyObject, _ moving: Bool) -> Bool {
        moving && MainActor.assumeIsolated { !codeScrolls.contains(ObjectIdentifier(state)) }
    }

    /// The iOS indicator for a ScrollState (attached by verticalScroll / horizontalScroll).
    __consuming func scrollIndicator(_ state: ScrollState, vertical: Bool) -> Modifier {
        guard Composer.current != nil, LocalScrollIndicatorsEnabled.current else { return self }
        let dark = LocalConfiguration.current.isNightMode
        var e = ScrollIndicatorElement(vertical: vertical, dark: dark, source: state, insets: LocalScrollIndicatorInsets.current) { [weak state] in
            guard let state else { return nil }
            _ = state.sizeChanges.value
            let max = state.maxValue.isFinite ? state.maxValue : 0
            let v = state.value
            return ScrollIndicatorGeometry(viewport: state.viewportSize, content: state.viewportSize + max,
                                           position: state.isMirrored ? max - v : v,
                                           overscroll: -state.overscroll.displacement, byHand: Self.byHand(state, state.isScrollInProgress))
        }
        e.mac = Mac.isOn
        if vertical {
            e.title = LocalScrollIndicatorTitle.current
            // Read without being observed: composing must not follow the collapse.
            e.titleHeight = Snapshot.withoutReadObservation { e.title?().height ?? 0 }
        }
        e.scrub = { [weak state] g, p in
            guard let state else { return }
            let max = g.content - g.viewport
            state.set(state.isMirrored ? max - p : p)
        }
        return then(e)
    }

    /// The iOS indicator for a lazy layout: the measured sizes of the rows it has shown, their mean for
    /// the others (as UITableView).
    __consuming func lazyScrollIndicator(_ state: LazyListState, vertical: Bool) -> Modifier {
        guard Composer.current != nil, LocalScrollIndicatorsEnabled.current else { return self }
        let dark = LocalConfiguration.current.isNightMode
        var e = ScrollIndicatorElement(vertical: vertical, dark: dark, source: state, insets: LocalScrollIndicatorInsets.current) { [weak state] in
            guard let state else { return nil }
            let info = state.layoutInfo
            guard info.totalItemsCount > 0, case (let content, var position)? = state.extent?() else { return nil }
            let viewport = vertical ? info.viewportSize.height : info.viewportSize.width
            if state.isMirrored { position = max(0, content - viewport) - position }
            return ScrollIndicatorGeometry(viewport: viewport, content: max(content, viewport), position: position,
                                           overscroll: -state.overscroll.displacement, byHand: Self.byHand(state, state.isScrollInProgress))
        }
        e.mac = Mac.isOn
        if vertical {
            e.title = LocalScrollIndicatorTitle.current
            // Read without being observed: composing must not follow the collapse.
            e.titleHeight = Snapshot.withoutReadObservation { e.title?().height ?? 0 }
        }
        e.scrub = { [weak state] g, p0 in
            guard let state else { return }
            let p = state.isMirrored ? max(0, g.content - g.viewport) - p0 : p0
            if let at = state.itemAt?(p) { state.jump(to: at.index, scrollOffset: at.offset) }
        }
        return then(e)
    }
}

/// Heights the scroll indicator's track leaves free at the start and end of a scroll container.
package let LocalScrollIndicatorInsets = compositionLocalOf { EdgeInsets() }

/// The corner radius of the screen, from UIKit's concentric corners.
@MainActor package enum ScreenCorner {
    private static var known: [ObjectIdentifier: (CGSize, CGFloat)] = [:]
    package static func radius(_ window: UIWindow?) -> CGFloat {
        guard #available(iOS 26.0, tvOS 26.0, *), let window else { return 0 }
        let id = ObjectIdentifier(window), size = window.bounds.size
        if let k = known[id], k.0 == size { return k.1 }
        let probe = UIView(frame: window.bounds)
        probe.isUserInteractionEnabled = false
        probe.cornerConfiguration = .corners(radius: .containerConcentric())
        window.insertSubview(probe, at: 0)
        probe.layoutIfNeeded()
        let r = probe.effectiveRadius(corner: .bottomLeft)
        probe.removeFromSuperview()
        known = [id: (size, r)]
        return r
    }
}
#endif
