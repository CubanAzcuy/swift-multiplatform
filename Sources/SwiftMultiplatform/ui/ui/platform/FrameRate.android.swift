/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Compose's FrameRateCategory (androidx.compose.ui): a coarse frame-rate request.
public enum FrameRateCategory: Equatable {
    /// No preference: the view's default (up to 120 Hz on ProMotion while busy).
    case `default`
    /// Normal-speed animation.
    case normal
    /// Fast motion.
    case high
    /// Android's codes for them, as Compose passes: REQUESTED_FRAME_RATE_CATEGORY_NORMAL and _HIGH.
    var fps: Float? {
        switch self { case .default: return nil; case .normal: return -3; case .high: return -4 }
    }
}

/// Compose's `Modifier.preferredFrameRate`: in a frame that draws this element, or moves or fades something in it, the view asks
/// Android for this rate (`View.requestedFrameRate`, Android 15 on). The highest vote of the frame wins; a view casts one. An element
/// that stands still asks for nothing, so it doesn't slow down an animation beside it.
public extension Modifier {
    __consuming func preferredFrameRate(_ frameRate: Float) -> Modifier { then(FrameRateElement(fps: frameRate)) }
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
    /// The highest rate requested by the elements of a frame that recorded or changed the layers `changed`, or nil.
    static func vote(_ changed: [RenderNode]) -> Float? {
        guard !nodes.isEmpty, !changed.isEmpty else { return nil }
        var best: Float?
        for w in nodes {
            guard let n = w.value, n.isAttached, let ln = n.owner else { continue }
            let holder = ln.containingLayer
            guard changed.contains(where: { l in l === holder || l.node.map { $0.isAttached(to: ln) } ?? false }) else { continue }
            // The high category (-4) before any rate, a rate before the normal category (-3).
            if let b = best, b == -4 || n.fps != -4 && n.fps <= b { continue }
            best = n.fps
        }
        return best
    }
}
#endif
