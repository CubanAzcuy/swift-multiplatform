/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// Compose's Modifier.animateItem(fadeInSpec, placementSpec, fadeOutSpec) for every lazy layout.
// Only data changes animate (a new item provider); scrolling never does. Positions are compared after
// removing the anchor item's own movement, so an insert above the viewport doesn't slide everything.

struct AnimateItemElement: ModifierNodeElement {
    let fadeIn: AnimationSpec?
    let placement: AnimationSpec?
    let fadeOut: AnimationSpec?
    func create() -> LazyItemAnimationNode { LazyItemAnimationNode(self) }
    func update(_ node: LazyItemAnimationNode) { node.specs = self }
}

final class LazyItemAnimationNode: ModifierNode {
    var specs: AnimateItemElement
    init(_ s: AnimateItemElement) { specs = s }
}

public extension Modifier {
    /// Compose's `Modifier.animateItem`: apply to the root of a lazy item's content.
    func animateItem(fadeInSpec: AnimationSpec? = .spring(stiffness: Spring.StiffnessMediumLow),
                     placementSpec: AnimationSpec? = .spring(stiffness: Spring.StiffnessMediumLow),
                     fadeOutSpec: AnimationSpec? = .spring(stiffness: Spring.StiffnessMediumLow)) -> Modifier {
        then(AnimateItemElement(fadeIn: fadeInSpec, placement: placementSpec, fadeOut: fadeOutSpec))
    }
}

extension LayoutNode {
    /// A modifier node of type T on this node or a descendant (up to `depth` levels).
    func findModifierNode<T: ModifierNode>(_ t: T.Type, depth: Int) -> T? {
        for k in slots.indices { if let n = slots[k]?.custom?.firstNode(T.self) { return n } }
        guard depth > 0 else { return nil }
        for c in children { if let n = c.findModifierNode(t, depth: depth - 1) { return n } }
        return nil
    }
}

/// Running animation values for one item key.
final class LazyItemAnim {
    var tx: CGFloat = 0, ty: CGFloat = 0, alpha: CGFloat = 1
    var placementToken = 0, alphaToken = 0
    var isIdle: Bool { tx == 0 && ty == 0 && alpha == 1 && placementToken == 0 && alphaToken == 0 }
}

/// Bookkeeping kept by LazyListHost between layouts.
struct LazyAnimationTracker {
    var last: [AnyHashable: (main: CGFloat, cross: CGFloat)] = [:]
    var lastPlaced: [(AnyHashable, CGFloat, CGFloat)] = []
    var anchor: AnyHashable?
    var previousProvider: LazyItemProvider?   // strong: the host replaces its provider on every update
    var anims: [AnyHashable: LazyItemAnim] = [:]
    /// Removed items fading out: slot, last main/cross, size.
    var disappearing: [AnyHashable: (slot: LazyListHost.Slot, main: CGFloat, cross: CGFloat)] = [:]
    var active: Bool { !anims.isEmpty || !disappearing.isEmpty }
}
#endif
