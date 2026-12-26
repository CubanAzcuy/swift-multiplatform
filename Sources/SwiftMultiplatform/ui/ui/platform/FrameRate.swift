/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit

/// Compose's FrameRateCategory (androidx.compose.ui): a coarse frame-rate request.
public enum FrameRateCategory: Equatable {
    /// No preference: the view's default (up to 120 Hz on ProMotion while busy).
    case `default`
    /// Normal-speed animation: 60 Hz.
    case normal
    /// Fast motion that benefits from ProMotion: 120 Hz.
    case high
    var fps: Float? {
        switch self { case .default: return nil; case .normal: return 60; case .high: return 120 }
    }
}

/// Compose's `Modifier.preferredFrameRate`: while this element is in the composition and the view is
/// animating, the display link asks for this rate (`CADisplayLink.preferredFrameRateRange`). A slow
/// pulse at 30 fps saves ProMotion power; touch-driven scrolling always runs at the full rate. The
/// highest vote among attached elements wins.
public extension Modifier {
    __consuming func preferredFrameRate(_ frameRate: Float) -> Modifier { frameRate > 0 ? then(FrameRateElement(fps: frameRate)) : self }
    __consuming func preferredFrameRate(_ category: FrameRateCategory) -> Modifier {
        guard let fps = category.fps else { return self }
        return then(FrameRateElement(fps: fps))
    }
}

struct FrameRateElement: ModifierNodeElement {
    let fps: Float
    func create() -> FrameRateNode { FrameRateNode(fps: fps) }
    func update(_ node: FrameRateNode) { node.fps = fps }
}

final class FrameRateNode: ModifierNode {
    var fps: Float
    init(fps: Float) { self.fps = fps }
    override func onAttach() { FrameRateVotes.nodes.append(Weak(self)) }
    override func onDetach() { FrameRateVotes.nodes.removeAll { $0.value === self || $0.value == nil } }
}

enum FrameRateVotes {
    static var nodes: [Weak<FrameRateNode>] = []
    /// The highest rate requested by elements attached under `root`, or nil.
    static func vote(under root: LayoutNode, _ windows: @autoclosure () -> [LayoutNode]) -> Float? {
        guard !nodes.isEmpty else { return nil }
        var best: Float?
        let over = windows()      // a popup's or dialog's votes count too
        for w in nodes {
            guard let n = w.value, n.isAttached, let ln = n.owner, ln.isAttached(to: root) || over.contains(where: { ln.isAttached(to: $0) }) else { continue }
            best = max(best ?? 0, n.fps)
        }
        return best
    }
}
#endif
