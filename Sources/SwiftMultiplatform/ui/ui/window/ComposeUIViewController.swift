#if canImport(UIKit)
import UIKit
#if canImport(SwiftUI)
import SwiftUI
#endif

// Compose's ComponentActivity.setContent / ComposeUIViewController (Compose Multiplatform iOS).

/// Status bar and home indicator control from composables (Compose's `enableEdgeToEdge` +
/// `SystemBarStyle`): `LocalSystemBars.current.statusBarStyle = .lightContent`.
public final class SystemBarsController {
    weak var controller: ComposeUIViewController?
    #if !os(tvOS)                   // a TV has no status bar and no home indicator
    public var statusBarStyle: UIStatusBarStyle = .default {
        didSet { if oldValue != statusBarStyle { controller?.setNeedsStatusBarAppearanceUpdate() } }
    }
    public var isStatusBarHidden = false {
        didSet { if oldValue != isStatusBarHidden { controller?.setNeedsStatusBarAppearanceUpdate() } }
    }
    public var prefersHomeIndicatorAutoHidden = false {
        didSet { if oldValue != prefersHomeIndicatorAutoHidden { controller?.setNeedsUpdateOfHomeIndicatorAutoHidden() } }
    }
    #endif
    public init() {}
}

public let LocalSystemBars = staticCompositionLocalOf { SystemBarsController() }

/// Hosts a composition full screen, edge to edge (use `WindowInsets` / `safeDrawingPadding()`).
/// Handles rotation, size classes, keyboard and the status bar.
public final class ComposeUIViewController: UIViewController {
    public let systemBars = SystemBarsController()
    private let content: () -> Void
    private let restoredState: [String: Any]?
    public private(set) var composeView: ComposeView?

    public init(restoredState: [String: Any]? = nil, content: @escaping () -> Void) {
        self.content = content
        self.restoredState = restoredState
        super.init(nibName: nil, bundle: nil)
        systemBars.controller = self
    }

    public required init?(coder: NSCoder) { fatalError("not supported") }

    public override func loadView() {
        let bars = systemBars, content = self.content
        guard let v = ComposeView(restoredState: restoredState, content: {
            CompositionLocalProvider(LocalSystemBars.provides(bars)) { content() }
        }) else {
            view = UIView()
            return
        }
        composeView = v
        view = v
    }

    #if !os(tvOS)
    public override var preferredStatusBarStyle: UIStatusBarStyle { systemBars.statusBarStyle }
    public override var prefersStatusBarHidden: Bool { systemBars.isStatusBarHidden }
    public override var prefersHomeIndicatorAutoHidden: Bool { systemBars.prefersHomeIndicatorAutoHidden }
    #endif
    public override var canBecomeFirstResponder: Bool { true }

    public override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        _ = composeView?.becomeFirstResponder()       // hardware keyboard and focus
    }
}

#if canImport(SwiftUI)
/// SwiftUI interop: `ComposeViewRepresentable { MyScreen() }` inside a SwiftUI hierarchy. Sizes itself
/// from the composition (`sizeThatFits` measures the content).
public struct ComposeViewRepresentable: UIViewRepresentable {
    let content: () -> Void
    public init(content: @escaping () -> Void) { self.content = content }

    public func makeUIView(context: Context) -> UIView {
        let view = ComposeView(content: content)
        view?.takesWhatIsProposed = true
        return view ?? UIView()
    }

    public func updateUIView(_ uiView: UIView, context: Context) {
        (uiView as? ComposeView)?.setContent(content)       // SwiftUI's state may be what changed
    }

    @available(iOS 16.0, *)
    public func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIView, context: Context) -> CGSize? {
        guard let v = uiView as? ComposeView else { return nil }
        return v.measureContent(width: proposal.width, height: proposal.height)
    }
}
#endif

extension ComposeView {
    /// Size the content wants within an optional proposal (SwiftUI / Auto Layout sizing).
    public func measureContent(width: CGFloat?, height: CGFloat?) -> CGSize {
        let c = Constraints(minW: 0, maxW: width ?? .infinity, minH: 0, maxH: height ?? .infinity)
        let ctx = measureContextForSizing()
        ownLayoutRequest = true
        defer { ownLayoutRequest = false }
        for b in relayoutBoundaries { b.markParentsDirty() }
        var size = CGSize.zero
        for ch in rootNode.layoutChildren {
            let s = ch.measure(c, ctx)
            size.width = max(size.width, s.width); size.height = max(size.height, s.height)
        }
        measuredForSize = true
        rootNode.requestLayout()          // the real pass measures at the final size
        return size
    }

    public override func sizeThatFits(_ size: CGSize) -> CGSize {
        measureContent(width: size.width > 0 ? size.width : nil, height: size.height > 0 ? size.height : nil)
    }

    /// The content's own size, for Auto Layout: the height it takes at the width the view has. Measured only when asked, and
    /// asked again only after the content or the width changed. A view placed by its frame has none, nor one whose edges are held
    /// all the way out to the window or a view controller's view, and no dimension has one in
    /// which a lazy list would have to make all its items.
    public override var intrinsicContentSize: CGSize {
        var result = CGSize(width: UIView.noIntrinsicMetric, height: UIView.noIntrinsicMetric)
        guard !translatesAutoresizingMaskIntoConstraints, !takesWhatIsProposed, composition != nil else { return result }
        fillsScreen = isPinnedToScreen
        if fillsScreen { intrinsicAskedWidth = nil; return result }
        intrinsicAskedWidth = bounds.width
        LazyListHost.unboundedWhileSizing = (false, false)
        let free = measureContent(width: nil, height: nil)
        var height = free.height, unknownHeight = LazyListHost.unboundedWhileSizing.height
        if !LazyListHost.unboundedWhileSizing.width { result.width = free.width }
        if bounds.width > 0, free.width != bounds.width || LazyListHost.unboundedWhileSizing.width {
            LazyListHost.unboundedWhileSizing = (false, false)
            height = measureContent(width: bounds.width, height: nil).height
            unknownHeight = LazyListHost.unboundedWhileSizing.height
        }
        if !unknownHeight { result.height = height }
        return result
    }

    /// Whether constraints hold every edge, view by view, out to the window or to a view controller's view that is placed by its
    /// frame (not one in a sheet or popover, which may be as big as its content): no content changes the size then.
    var isPinnedToScreen: Bool {
        var view: UIView = self
        while let outer = view.superview {
            if view.translatesAutoresizingMaskIntoConstraints {
                if outer is UIWindow { return true }
                guard let controller = view.next as? UIViewController else { return false }
                return view.window != nil && controller.presentingViewController == nil
            }
            var held: Set<Int> = []
            for c in outer.constraints where c.isActive && c.relation == .equal && c.priority == .required && c.multiplier == 1 {
                let inside: NSLayoutConstraint.Attribute, other: AnyObject?, side: NSLayoutConstraint.Attribute
                if c.firstItem === view { (inside, other, side) = (c.firstAttribute, c.secondItem, c.secondAttribute) }
                else if c.secondItem === view { (inside, other, side) = (c.secondAttribute, c.firstItem, c.firstAttribute) } else { continue }
                guard inside == side, other === outer || (other as? UILayoutGuide)?.owningView === outer else { continue }
                switch inside {
                case .top: held.insert(0)
                case .bottom: held.insert(1)
                case .leading, .left: held.insert(2)
                case .trailing, .right: held.insert(3)
                default: break
                }
            }
            guard held.count == 4 else { return false }
            view = outer
        }
        return view is UIWindow
    }
}
#endif
