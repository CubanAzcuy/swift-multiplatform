/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import ComposeFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Geometry of a laid-out element (Compose's LayoutCoordinates), captured after layout.
/// Positions don't include graphicsLayer transforms (translation/scale/rotation), as in Compose's
/// `positionInRoot` before layer transforms are applied by the inspector.
public struct LayoutCoordinates: Equatable {
    /// Size of the element.
    public let size: CGSize
    /// Bounds in the ComposeView's coordinate space.
    public let boundsInRoot: CGRect
    /// Bounds relative to the parent node's origin.
    public let boundsInParent: CGRect
    /// Offset of the ComposeView in its window.
    public let rootOffsetInWindow: CGPoint
    #if os(Android) || os(Linux)
    var parentSize = CGSize.zero
    #endif

    public var positionInRoot: CGPoint { boundsInRoot.origin }
    public var positionInParent: CGPoint { boundsInParent.origin }
    public var positionInWindow: CGPoint {
        CGPoint(x: boundsInRoot.minX + rootOffsetInWindow.x, y: boundsInRoot.minY + rootOffsetInWindow.y)
    }
    public var boundsInWindow: CGRect { CGRect(origin: positionInWindow, size: size) }
    public var isAttached: Bool { true }

    /// Converts a point local to this element into root coordinates.
    public func localToRoot(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + boundsInRoot.minX, y: p.y + boundsInRoot.minY) }
    /// Converts a root-coordinate point into this element's local coordinates.
    public func rootToLocal(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x - boundsInRoot.minX, y: p.y - boundsInRoot.minY) }
    public func windowToLocal(_ p: CGPoint) -> CGPoint {
        CGPoint(x: p.x - positionInWindow.x, y: p.y - positionInWindow.y)
    }
}

/// Layout callbacks are collected during placement and run after the layout pass, so they can write
/// state (which schedules the next frame) without re-entering layout.
final class PostLayoutQueue {
    private var pending: [(CGPoint) -> Void] = []
    func add(_ f: @escaping (CGPoint) -> Void) { pending.append(f) }
    var isEmpty: Bool { pending.isEmpty }
    func flush(rootOffsetInWindow: CGPoint) {
        let work = pending
        pending.removeAll()
        for f in work { f(rootOffsetInWindow) }
    }
}

/// Accessibility role of an interactive element (Compose's Role). Stored now; read by the
/// semantics tree when it lands.
public enum Role: Equatable {
    case button, checkbox, `switch`, radioButton, tab, image, dropdownList, valuePicker, carousel
}
#endif
