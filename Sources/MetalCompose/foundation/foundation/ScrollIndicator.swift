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
    /// Rubber-band displacement (positive = pulled past the end).
    var overscroll: CGFloat
    /// A finger, a fling or the wheel moves it: the bar doesn't show for scrolling by code.
    var byHand = false
    /// Lazy layouts: estimated line stride and lane count (for scrubbing).
    var lineStride: CGFloat = 0
    var lanes: Int = 1
}

struct ScrollIndicatorElement: ModifierNodeElement {
    let vertical: Bool
    let dark: Bool
    let source: AnyObject
    /// Free space before and after the track (bars over the container).
    var insets = EdgeInsets()
    /// A Mac's: 6 wide, 11 on a track under the pointer, there all the time where System Settings says so.
    var mac = false
    let geometry: () -> ScrollIndicatorGeometry?
    /// Jumps to a position (same units as `geometry().position`): indicator scrubbing.
    var scrub: (ScrollIndicatorGeometry, CGFloat) -> Void = { _, _ in }
    static func == (a: Self, b: Self) -> Bool { a.vertical == b.vertical && a.dark == b.dark && a.source === b.source && a.insets == b.insets }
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
    private var scrubStart: (finger: CGFloat, position: CGFloat, geometry: ScrollIndicatorGeometry, travel: CGFloat)?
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
    private var lane: CGRect {
        guard let o = owner else { return .null }
        let r = CGRect(origin: o.coordinates.positionInRoot, size: o.frame.size)
        return element.vertical ? CGRect(x: r.maxX - 16, y: r.minY, width: 16, height: r.height) : CGRect(x: r.minX, y: r.maxY - 16, width: r.width, height: 16)
    }
    /// A press on a Mac's bar: on the knob it drags, beside it the page goes on by a screenful.
    func press(at p: CGPoint) -> Bool {
        guard element.mac, visible, lane.contains(p), let o = owner, let g = element.geometry() else { return false }
        let at = element.vertical ? p.y - o.coordinates.positionInRoot.y : p.x - o.coordinates.positionInRoot.x, from = element.vertical ? thumb.minY : thumb.minX, to = element.vertical ? thumb.maxY : thumb.maxX
        if at < from || at > to {
            element.scrub(g, min(max(0, g.content - g.viewport), max(0, g.position + (at < from ? -1 : 1) * g.viewport * 0.9)))
            lastActivity = CACurrentMediaTime(); startTicking()
        } else { beginScrub(finger: element.vertical ? p.y : p.x) }
        return true
    }
    init(_ e: ScrollIndicatorElement) { element = e }
    private var lead: CGFloat { element.vertical ? element.insets.top : 0 }
    private var trail: CGFloat { element.vertical ? element.insets.bottom : 0 }

    /// Thumb rect in root coordinates, enlarged to UIKit's touch target, while the bar is showing.
    func scrubTarget() -> CGRect? {
        guard visible, !thumb.isNull, let o = owner else { return nil }
        let r = thumb.offsetBy(dx: o.coordinates.positionInRoot.x, dy: o.coordinates.positionInRoot.y)
        return element.vertical ? r.insetBy(dx: -18, dy: -6) : r.insetBy(dx: -6, dy: -18)
    }

    func beginScrub(finger: CGFloat) {
        guard let g = element.geometry() else { return }
        let D = ScrollIndicatorDefaults.self
        let track = g.viewport - lead - trail - 2 * D.endInset - D.thickness - D.edgeInset
        let length = max(D.minLength, track * g.viewport / g.content)
        scrubStart = (finger, g.position, g, max(1, track - length))
        lastActivity = CACurrentMediaTime(); startTicking(); invalidateDraw()
        #if os(iOS)
        MainActor.assumeIsolated { Haptics.selection() }
        #endif
    }
    func moveScrub(finger: CGFloat) {
        guard let s = scrubStart else { return }
        let maxPos = max(0, s.geometry.content - s.geometry.viewport)
        let target = min(maxPos, max(0, s.position + (finger - s.finger) * maxPos / s.travel))
        element.scrub(s.geometry, target)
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
        observeReads { geometry = element.geometry() }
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

        let track = g.viewport - lead - trail - 2 * D.endInset - D.thickness - D.edgeInset   // leave the corner for the other bar
        var length = max(D.minLength, track * g.viewport / g.content)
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
            scope.drawRect(element.dark ? Color(1, 1, 1, 0.07) : Color(0, 0, 0, 0.04), topLeft: element.vertical ? CGPoint(x: size.width - 16, y: 0) : CGPoint(x: 0, y: size.height - 16),
                           size: element.vertical ? CGSize(width: 16, height: size.height) : CGSize(width: size.width, height: 16))
        }
        let color = D.color(dark: element.dark).copy(alpha: Float(alpha) * (element.mac ? (wide ? 1.4 : 1.1) : isScrubbing ? 0.6 : 0.35))
        if element.vertical {
            thumb = CGRect(x: size.width - D.edgeInset - thick, y: start, width: thick, height: length)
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
    func scrollIndicator(_ state: ScrollState, vertical: Bool) -> Modifier {
        guard Composer.current != nil, LocalScrollIndicatorsEnabled.current else { return self }
        let dark = LocalConfiguration.current.isNightMode
        var e = ScrollIndicatorElement(vertical: vertical, dark: dark, source: state, insets: LocalScrollIndicatorInsets.current) { [weak state] in
            guard let state else { return nil }
            let max = state.maxValue.isFinite ? state.maxValue : 0
            let v = state.value
            return ScrollIndicatorGeometry(viewport: state.viewportSize, content: state.viewportSize + max,
                                           position: state.reverseScrolling ? max - v : v,
                                           overscroll: state.overscroll.displacement, byHand: Self.byHand(state, state.isScrollInProgress))
        }
        e.mac = Mac.isOn
        e.scrub = { [weak state] g, p in
            guard let state else { return }
            let max = g.content - g.viewport
            state.scrollTo(state.reverseScrolling ? max - p : p)
        }
        return then(e)
    }

    /// The iOS indicator for a lazy layout: content length estimated from the visible items (Compose's
    /// lazy scrollbar estimate: average line stride × line count).
    func lazyScrollIndicator(_ state: LazyListState, vertical: Bool) -> Modifier {
        guard Composer.current != nil, LocalScrollIndicatorsEnabled.current else { return self }
        let dark = LocalConfiguration.current.isNightMode
        var e = ScrollIndicatorElement(vertical: vertical, dark: dark, source: state, insets: LocalScrollIndicatorInsets.current) { [weak state] in
            guard let state else { return nil }
            let info = state.layoutInfo
            let items = info.visibleItemsInfo
            guard let first = items.first, info.totalItemsCount > 0 else { return nil }
            let lanes = max(1, (items.map(\.lane).max() ?? 0) + 1)
            let lineStarts = Set(items.map { $0.offset })
            let lines = max(1, lineStarts.count)
            let visibleMain = (items.map { $0.offset + $0.size }.max() ?? 0) - (items.map(\.offset).min() ?? 0)
            let stride = (visibleMain + info.mainAxisItemSpacing) / CGFloat(lines)
            let totalLines = CGFloat((info.totalItemsCount + lanes - 1) / lanes)
            let viewport = vertical ? info.viewportSize.height : info.viewportSize.width
            let content = totalLines * stride - info.mainAxisItemSpacing + info.beforeContentPadding + info.afterContentPadding
            _ = first
            // The state's scroll position, not the first visible item: a pinned sticky header is "visible" at 0.
            let firstLine = CGFloat(state.firstVisibleItemIndex / lanes)
            var position = firstLine * stride + state.firstVisibleItemScrollOffset
            if info.reverseLayout { position = max(0, content - viewport) - position }
            return ScrollIndicatorGeometry(viewport: viewport, content: max(content, viewport), position: position,
                                           overscroll: state.overscroll.displacement, byHand: Self.byHand(state, state.isScrollInProgress),
                                           lineStride: stride, lanes: lanes)
        }
        e.mac = Mac.isOn
        e.scrub = { [weak state] g, p0 in
            guard let state, g.lineStride > 0 else { return }
            let p = state.layoutInfo.reverseLayout ? max(0, g.content - g.viewport) - p0 : p0
            let line = Int(p / g.lineStride)
            state.scrollToItem(line * g.lanes, scrollOffset: p - CGFloat(line) * g.lineStride)
        }
        return then(e)
    }
}
#endif
