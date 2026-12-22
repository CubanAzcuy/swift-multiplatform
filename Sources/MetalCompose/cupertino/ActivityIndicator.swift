#if canImport(UIKit)
import UIKit

/// UIActivityIndicatorView.Style.
public enum ActivityIndicatorStyle: Equatable { case medium, large }

/// UIActivityIndicatorView (iOS 13+): 8 spokes with a comet fade, rotating in 8 discrete steps per second.
/// `progress` (0…1, not animating) reveals spokes clockwise like UIRefreshControl while pulling.
///
/// Indeterminate spinning (`progress == nil`) renders 1:1 with the platform in two ways:
/// - On a real host (app, simulator) the spokes are a native `UIActivityIndicatorView` hosted through
///   `UIKitView`: the animation runs entirely on Core Animation's render server, costing the app
///   0 CPU frames and 0 Metal command buffers per second, even while idle. The interop layer already
///   hides it in unselected `TabView` tabs (`LocalInteropVisible`) and moves/fades it with layers.
/// - Headless (`ComposeView.manualFrames`, ui-test) or determinate (`progress != nil`) renders the
///   spokes synchronously in Metal via `SpinnerNode` — no `CADisplayLink`, no idle redraws. In
///   `manualFrames` the comet head is derived from `frameClock.lastFrameNanos`, so virtual-clock
///   snapshots are deterministic.
public func ActivityIndicator(_ modifier: Modifier = .empty, isAnimating: Bool = true, style: ActivityIndicatorStyle = .medium,
                              color: Color? = nil, progress: CGFloat? = nil,
                              file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let side: CGFloat = style == .medium ? 20 : 37
    let dark = LocalConfiguration.current.isNightMode
    let tint = color ?? (dark ? Color(0.92, 0.92, 0.96, 0.6) : Color(0.24, 0.24, 0.26, 0.6))   // secondaryLabel
    let manualFrames = (LocalView.current as? ComposeView)?.manualFrames == true
    if progress != nil || manualFrames {
        Spacer(modifier.size(side).then(SpinnerElement(isAnimating: isAnimating, style: style, color: tint, progress: progress)),
               file: file, line: line, column: column)
        return
    }
    UIKitView(factory: { UIActivityIndicatorView(style: style == .medium ? .medium : .large) },
              modifier: modifier.size(side), update: { v in
        v.isUserInteractionEnabled = false
        v.hidesWhenStopped = true                                  // not animating = not visible, like the old guard
        v.color = tint.uiColor
        if isAnimating { v.startAnimating() } else { v.stopAnimating() }
    }, file: file, line: line, column: column)
}

struct SpinnerElement: ModifierNodeElement {
    let isAnimating: Bool
    let style: ActivityIndicatorStyle
    let color: Color
    let progress: CGFloat?
    func create() -> SpinnerNode { SpinnerNode(self) }
    func update(_ node: SpinnerNode) { node.element = self; node.invalidateDraw() }
}

/// Pure-Metal spinner for `progress != nil` (pull-to-refresh reveal) and headless `manualFrames`
/// snapshots. Never owns a `CADisplayLink`: in `manualFrames` the comet head comes from the virtual
/// frame clock, so idle tests see 0 redraws.
final class SpinnerNode: ModifierNode, DrawModifierNode {
    var element: SpinnerElement
    static let spokes = 8
    static let stepsPerSecond: Double = 8

    init(_ e: SpinnerElement) { element = e }

    func draw(_ scope: ContentDrawScope) {
        scope.drawContent()
        let medium = element.style == .medium
        let size = scope.size
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        let outer = min(size.width, size.height) / 2
        // Native UIActivityIndicatorView proportions (T06: the old 2.4/4.2 pt strokes were too heavy).
        let inner: CGFloat = medium ? 4.8 : 8.9
        let width: CGFloat = medium ? 2.0 : 3.7
        let head: Int
        if element.progress == nil && element.isAnimating {
            let now: Double
            if let clock = (owner?.rootOwner as? ComposeView)?.recomposer.frameClock, clock.lastFrameNanos > 0 {
                now = Double(clock.lastFrameNanos) / 1e9
            } else { now = 0 }
            head = Int(now * Self.stepsPerSecond) % Self.spokes
        } else { head = 0 }
        let shown: Int = element.progress.map { Int(($0 * CGFloat(Self.spokes)).rounded(.down)) } ?? Self.spokes
        guard shown > 0 || element.isAnimating else { return }
        for i in 0..<Self.spokes {
            // Spoke i is drawn clockwise from 12 o'clock.
            if element.progress != nil && i >= shown { continue }
            let age = (head - i + Self.spokes) % Self.spokes         // 0 = head (darkest)
            let alpha: CGFloat = element.progress != nil ? 1 : max(0.3, 1 - CGFloat(age) * 0.1)
            let angle = CGFloat(i) / CGFloat(Self.spokes) * 2 * .pi - .pi / 2
            let a = CGPoint(x: c.x + cos(angle) * (inner + width / 2), y: c.y + sin(angle) * (inner + width / 2))
            let b = CGPoint(x: c.x + cos(angle) * (outer - width / 2), y: c.y + sin(angle) * (outer - width / 2))
            scope.drawLine(element.color, start: a, end: b, strokeWidth: width, cap: .round, alpha: alpha)
        }
    }
}
#endif
