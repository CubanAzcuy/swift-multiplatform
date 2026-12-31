#if canImport(UIKit)
import UIKit

// UIScrollView's `scrollsToTop`: tapping the status bar scrolls the main vertical scroll container to the
// top. UIKit delivers the tap only to a real UIScrollView in the window, so the ComposeView keeps a 1×1
// proxy whose delegate declines the system scroll and animates the largest vertical Compose scroll
// container (LazyColumn / verticalScroll) instead. Set `ComposeView.scrollsToTop = false` to opt out
// (UIKit only handles the tap when exactly one scroll view in the window has scrollsToTop).
#if !os(tvOS)
final class ScrollsToTopProxy: UIScrollView, UIScrollViewDelegate {
    weak var host: ComposeView?

    init(host: ComposeView) {
        self.host = host
        super.init(frame: CGRect(x: 0, y: 0, width: 1, height: 1))
        backgroundColor = .clear
        contentSize = CGSize(width: 1, height: 2)
        contentOffset = CGPoint(x: 0, y: 1)          // "not at top", so UIKit asks
        scrollsToTop = true
        showsVerticalScrollIndicator = false
        showsHorizontalScrollIndicator = false
        isAccessibilityElement = false
        delegate = self
    }
    required init?(coder: NSCoder) { fatalError() }
    static let debug = ProcessInfo.processInfo.environment["MC_STT_DEBUG"] != nil

    /// UIKit sends the status-bar tap to the scroll view whose horizontal span contains the tap, so the proxy
    /// spans the host's full width (1 pt tall, transparent). It never takes part in hit-testing.
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool { false }
    func fit(to bounds: CGRect) {
        let f = CGRect(x: bounds.minX, y: bounds.minY, width: max(1, bounds.width), height: 1)
        if frame != f { frame = f }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard Self.debug, let w = window else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            func walk(_ v: UIView) {
                if let s = v as? UIScrollView, s.scrollsToTop { NSLog("MCSTT: candidate \(type(of: s)) frame \(s.convert(s.bounds, to: nil)) hidden \(s.isHidden) inWindow \(s.window != nil)") }
                v.subviews.forEach(walk)
            }
            walk(w)
        }
    }

    func scrollViewShouldScrollToTop(_ scrollView: UIScrollView) -> Bool {
        if Self.debug { NSLog("MCSTT: scrollViewShouldScrollToTop") }
        host?.scrollMainContainerToTop()
        return false
    }
}
#else
/// A TV has no status bar to tap.
final class ScrollsToTopProxy: UIView {
    init(host: ComposeView) { super.init(frame: .zero) }
    required init?(coder: NSCoder) { fatalError() }
    func fit(to bounds: CGRect) {}
}
#endif

extension LayoutNode {
    /// The largest vertical scroll container in the tree (by on-screen area).
    package func primaryVerticalScrollable() -> Scrollable? {
        var best: (Scrollable, CGFloat)?
        func visit(_ n: LayoutNode) {
            let shows = n.shownRect(n.frame, clipBounds: true).intersection(frame)      // a page beside the screen is none
            let area = shows.isNull ? 0 : shows.width * shows.height
            if case .lazyColumn = n.kind, let h = n.lazyHost, h.vertical, h.userScrollEnabled, let st = h.state {
                if area > (best?.1 ?? 0) { best = (st, area) }
            }
            for e in n.modifier.elements {
                if case let .scroll(state, v) = e, v, state.scrollEnabled, area > (best?.1 ?? 0) { best = (state, area) }
            }
            for c in n.drawOrder { visit(c) }
        }
        visit(self)
        return best?.0
    }
}

extension ComposeView {
    /// Test hook: what UIKit does on a status-bar tap (asks the scrollsToTop scroll view's delegate).
    public func performStatusBarTap() {
        #if !os(tvOS)
        guard let p = scrollsToTopProxy, p.scrollsToTop else { return }
        _ = p.delegate?.scrollViewShouldScrollToTop?(p)
        #endif
    }

    @objc func scrollMainContainerToTop() {
        for o in overlayNodes.reversed() {
            if let s = o.primaryVerticalScrollable() { s.animateToTop(); return }
            if o.overlay?.focusable == true { return }       // a sheet or dialog: the page behind it stays
        }
        rootNode.primaryVerticalScrollable()?.animateToTop()
    }
}

extension Scrollable {
    package func animateToTop() {
        if let lazy = self as? LazyListState {
            // A reversed list has item 0 at the bottom.
            let top = lazy.layoutInfo.reverseLayout ? max(lazy.layoutInfo.totalItemsCount - 1, 0) : 0
            Task { @MainActor in await lazy.animateScrollToItem(top) }
        } else if let s = self as? ScrollState {
            Task { @MainActor in await s.animateScrollTo(s.reverseScrolling ? s.maxValue : 0) }
        }
    }
}
#endif
