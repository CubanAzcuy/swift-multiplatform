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
        ComposeView(content: content) ?? UIView()
    }

    public func updateUIView(_ uiView: UIView, context: Context) {}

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
        for b in relayoutBoundaries { b.value?.markParentsDirty() }
        var size = CGSize.zero
        for ch in rootNode.layoutChildren {
            let s = ch.measure(c, ctx)
            size.width = max(size.width, s.width); size.height = max(size.height, s.height)
        }
        rootNode.requestLayout()          // the real pass measures at the final size
        return size
    }

    public override func sizeThatFits(_ size: CGSize) -> CGSize {
        measureContent(width: size.width > 0 ? size.width : nil, height: size.height > 0 ? size.height : nil)
    }

    public override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: UIView.noIntrinsicMetric)
    }
}
#endif
