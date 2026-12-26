#if canImport(UIKit)
import UIKit

// Apple Pencil double-tap and squeeze (Pencil Pro, iOS 17.5) for Compose content. Compose has no stylus-button
// API, so this follows UIPencilInteraction: `Modifier.onPencilInteraction` receives the events; with a hover pose
// (the pencil is above the screen) only the handlers under it do, otherwise every handler in the view.

/// Phase of a squeeze (UIPencilInteraction.Phase).
public enum PencilInteractionPhase: Equatable { case began, changed, ended, cancelled }

/// The pencil above the screen when the action happened (UIPencilHoverPose), in the receiving node's coordinates.
public struct PencilHoverPose: Equatable {
    public var location: CGPoint
    public var zOffset: CGFloat
    public var azimuthAngle: CGFloat
    public var altitudeAngle: CGFloat
    public var rollAngle: CGFloat
    public init(location: CGPoint, zOffset: CGFloat = 0, azimuthAngle: CGFloat = 0, altitudeAngle: CGFloat = .pi / 2, rollAngle: CGFloat = 0) {
        self.location = location; self.zOffset = zOffset; self.azimuthAngle = azimuthAngle
        self.altitudeAngle = altitudeAngle; self.rollAngle = rollAngle
    }
}

/// The action the user picked in Settings for double-tap / squeeze (UIPencilPreferredAction).
public enum PencilPreferredAction: Equatable {
    case ignore, switchEraser, switchPrevious, showColorPalette, showInkAttributes, showContextualPalette, runSystemShortcut

#if !os(tvOS)
    @available(iOS 12.1, *)
    init(_ a: UIPencilPreferredAction) {
        switch a {
        case .switchEraser: self = .switchEraser
        case .switchPrevious: self = .switchPrevious
        case .showColorPalette: self = .showColorPalette
        default:
            if #available(iOS 16.0, *), a == .showInkAttributes { self = .showInkAttributes; return }
            if #available(iOS 17.5, *) {
                if a == .showContextualPalette { self = .showContextualPalette; return }
                if a == .runSystemShortcut { self = .runSystemShortcut; return }
            }
            self = .ignore
        }
    }
#endif
}

public struct PencilTap: Equatable {
    public var hoverPose: PencilHoverPose?
    public var preferredAction: PencilPreferredAction
}

public struct PencilSqueeze: Equatable {
    public var phase: PencilInteractionPhase
    public var hoverPose: PencilHoverPose?
    public var preferredAction: PencilPreferredAction
}

final class PencilInteractionNode: ModifierNode {
    var onTap: ((PencilTap) -> Void)?
    var onSqueeze: ((PencilSqueeze) -> Void)?
    init(onTap: ((PencilTap) -> Void)?, onSqueeze: ((PencilSqueeze) -> Void)?) { self.onTap = onTap; self.onSqueeze = onSqueeze }
}

struct PencilInteractionElement: ModifierNodeElement {
    let onTap: Lambda<(PencilTap) -> Void>?
    let onSqueeze: Lambda<(PencilSqueeze) -> Void>?
    func create() -> PencilInteractionNode {
        PencilInteractionNode(onTap: onTap.map { l in { l.fn($0) } }, onSqueeze: onSqueeze.map { l in { l.fn($0) } })
    }
    func update(_ node: PencilInteractionNode) {
        node.onTap = onTap.map { l in { l.fn($0) } }
        node.onSqueeze = onSqueeze.map { l in { l.fn($0) } }
    }
}

public extension Modifier {
    /// Apple Pencil double-tap (`onTap`) and Pencil Pro squeeze (`onSqueeze`), as UIPencilInteraction reports
    /// them. Honour `preferredAction` (the user's Settings choice) where it applies.
    __consuming func onPencilInteraction(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                             onTap: ((PencilTap) -> Void)? = nil, onSqueeze: ((PencilSqueeze) -> Void)? = nil) -> Modifier {
        then(PencilInteractionElement(onTap: onTap.map { memoLambda(file, line, column, $0) },
                                      onSqueeze: onSqueeze.map { memoLambda(file, line, column &+ 1, $0) }))
    }
}

#if !os(tvOS)
/// Owns the view's UIPencilInteraction and routes its events to `onPencilInteraction` nodes.
final class PencilInteractionBridge: NSObject, UIPencilInteractionDelegate {
    unowned let view: ComposeView
    init(view: ComposeView) { self.view = view }

    func install(on view: UIView) {
        let i = UIPencilInteraction()
        i.delegate = self
        view.addInteraction(i)
    }

    /// Handlers in hit order (topmost last drawn first); with `at`, only those whose node contains it.
    func handlers(at point: CGPoint?) -> [(PencilInteractionNode, LayoutNode)] {
        var out: [(PencilInteractionNode, LayoutNode)] = []
        func visit(_ n: LayoutNode) {
            guard n.isPlaced else { return }      // kept or composed ahead: not on screen
            for c in n.drawOrder.reversed() { visit(c) }
            if let p = point, !n.frame.contains(p) { return }
            for m in n.allModifierNodes { if let h = m as? PencilInteractionNode { out.append((h, n)) } }
        }
        var roots = [view.rootNode]
        roots += view.overlayNodes
        for r in roots.reversed() { visit(r) }
        return out
    }

    private func local(_ pose: PencilHoverPose?, _ node: LayoutNode) -> PencilHoverPose? {
        guard var p = pose else { return nil }
        p.location = CGPoint(x: p.location.x - node.frame.minX, y: p.location.y - node.frame.minY)
        return p
    }

    /// Delivers a tap (view coordinates in `pose`). Returns the number of handlers reached.
    @discardableResult
    func deliverTap(pose: PencilHoverPose?, action: PencilPreferredAction) -> Int {
        let hs = handlers(at: pose?.location).filter { $0.0.onTap != nil }
        for (h, n) in hs { h.onTap?(PencilTap(hoverPose: local(pose, n), preferredAction: action)) }
        return hs.count
    }

    @discardableResult
    func deliverSqueeze(phase: PencilInteractionPhase, pose: PencilHoverPose?, action: PencilPreferredAction) -> Int {
        let hs = handlers(at: pose?.location).filter { $0.0.onSqueeze != nil }
        for (h, n) in hs { h.onSqueeze?(PencilSqueeze(phase: phase, hoverPose: local(pose, n), preferredAction: action)) }
        return hs.count
    }

    // MARK: UIPencilInteractionDelegate

    @available(iOS 17.5, *)
    private func pose(_ p: UIPencilHoverPose?) -> PencilHoverPose? {
        guard let p else { return nil }
        return PencilHoverPose(location: view.convert(p.location, from: view), zOffset: p.zOffset,
                               azimuthAngle: p.azimuthAngle, altitudeAngle: p.altitudeAngle, rollAngle: p.rollAngle)
    }

    @available(iOS 17.5, *)
    func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveTap tap: UIPencilInteraction.Tap) {
        deliverTap(pose: pose(tap.hoverPose), action: PencilPreferredAction(UIPencilInteraction.preferredTapAction))
    }

    @available(iOS 17.5, *)
    func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveSqueeze squeeze: UIPencilInteraction.Squeeze) {
        let phase: PencilInteractionPhase
        switch squeeze.phase {
        case .began: phase = .began
        case .changed: phase = .changed
        case .ended: phase = .ended
        default: phase = .cancelled
        }
        deliverSqueeze(phase: phase, pose: pose(squeeze.hoverPose),
                       action: PencilPreferredAction(UIPencilInteraction.preferredSqueezeAction))
    }

    /// Before iOS 17.5: double-tap only, no pose.
    func pencilInteractionDidTap(_ interaction: UIPencilInteraction) {
        if #available(iOS 17.5, *) { return }
        deliverTap(pose: nil, action: PencilPreferredAction(UIPencilInteraction.preferredTapAction))
    }
}
#endif
#endif
