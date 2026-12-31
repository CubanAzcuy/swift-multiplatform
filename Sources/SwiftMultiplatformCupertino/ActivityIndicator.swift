#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

/// UIActivityIndicatorView.Style.
public enum ActivityIndicatorStyle: Equatable { case medium, large }

/// UIActivityIndicatorView (iOS 13+): 8 spokes with a comet fade, one turn in 0.8 s in 16 discrete frames.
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
    // All measured from UIActivityIndicatorView on iOS 26.5: its keyframe images and their animation.
    static let spokes = 8
    /// One turn is 16 discrete frames, two per spoke: the head moves on every second one, the tail fades in between.
    static let frameNanos: Int64 = 50_000_000
    /// Spoke 6 (9 o'clock) leads when still.
    static let restingHead = 6
    /// Spoke opacity, as a share of the colour's alpha: `headAlpha` fading by `alphaStep` per frame down to `tailAlpha`.
    static let headAlpha: CGFloat = 0.85, tailAlpha: CGFloat = 0.275
    static let alphaStep: CGFloat = (headAlpha - tailAlpha) / 8

    init(_ e: SpinnerElement) { element = e }

    func draw(_ scope: ContentDrawScope) {
        scope.drawContent()
        let medium = element.style == .medium
        let size = scope.size
        let side: CGFloat = medium ? 20 : 37
        let scale = min(size.width, size.height) / side
        // The native large spinner is 35 pt in a 37 pt view, up and left of its centre by 1 pt.
        let shift: CGFloat = medium ? 0 : -scale
        let c = CGPoint(x: size.width / 2 + shift, y: size.height / 2 + shift)
        let outer = (medium ? 10 : 17.5) * scale
        let inner = (medium ? 10.0 / 3 : 5.5) * scale
        let width = (medium ? 2.5 : 5) * scale
        var frame = 0
        if element.progress == nil && element.isAnimating,
           let clock = (owner?.rootOwner as? ComposeView)?.recomposer.frameClock {
            frame = Int(clock.lastFrameNanos / Self.frameNanos) % (2 * Self.spokes)
        }
        let head = (Self.restingHead + frame / 2) % Self.spokes
        let shown: Int = element.progress.map { $0.isFinite ? Int((min(max($0, 0), 1) * CGFloat(Self.spokes)).rounded(.down)) : 0 } ?? Self.spokes
        guard element.progress == nil ? element.isAnimating : shown > 0 else { return }     // stopped: nothing, as on a device
        for i in 0..<Self.spokes {
            // Spoke i is drawn clockwise from 12 o'clock.
            if element.progress != nil && i >= shown { continue }
            let age = (head - i + Self.spokes) % Self.spokes * 2 + frame % 2      // frames since it led
            let alpha: CGFloat = element.progress != nil ? 1 : max(Self.tailAlpha, Self.headAlpha - CGFloat(age) * Self.alphaStep)
            let angle = CGFloat(i) / CGFloat(Self.spokes) * 2 * .pi - .pi / 2
            let a = CGPoint(x: c.x + cos(angle) * (inner + width / 2), y: c.y + sin(angle) * (inner + width / 2))
            let b = CGPoint(x: c.x + cos(angle) * (outer - width / 2), y: c.y + sin(angle) * (outer - width / 2))
            // In the colour, not `alpha:`, which would go through the path rasterizer.
            scope.drawLine(element.color.copy(alpha: element.color.alpha * Float(alpha)), start: a, end: b, strokeWidth: width, cap: .round)
        }
    }
}
#endif
