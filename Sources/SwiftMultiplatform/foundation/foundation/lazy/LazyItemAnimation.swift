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
// Data changes and changes of earlier items' sizes animate; scrolling never does. Positions are compared after
// removing the anchor item's own movement, so an insert above the viewport doesn't slide everything.

struct AnimateItemElement: ModifierNodeElement {
    let fadeIn: AnimationSpec?
    let placement: AnimationSpec?
    let fadeOut: AnimationSpec?
    func create() -> LazyItemAnimationNode { LazyItemAnimationNode(self) }
    func update(_ node: LazyItemAnimationNode) { node.specs = self }
}

/// The item's parent data, as Compose's LazyLayoutAnimationSpecsNode: only a root of the item's content is heard.
final class LazyItemAnimationNode: ModifierNode, ParentDataModifierNode {
    var specs: AnimateItemElement
    init(_ s: AnimateItemElement) { specs = s }
    func modifyParentData(_ parentData: Any?) -> Any? { self }
}

public extension Modifier {
    /// Compose's `Modifier.animateItem`: apply to the root of a lazy item's content.
    __consuming func animateItem(fadeInSpec: AnimationSpec? = .spring(stiffness: Spring.StiffnessMediumLow),
                     placementSpec: AnimationSpec? = .spring(stiffness: Spring.StiffnessMediumLow),
                     fadeOutSpec: AnimationSpec? = .spring(stiffness: Spring.StiffnessMediumLow)) -> Modifier {
        then(AnimateItemElement(fadeIn: fadeInSpec, placement: placementSpec, fadeOut: fadeOutSpec))
    }
}

extension LayoutNode {
    /// `animateItem` of an item whose content's roots are this node's children: of each kind, the first root's that has one.
    var itemAnimationSpecs: AnimateItemElement? {
        var found: AnimateItemElement?
        for c in layoutChildren {
            guard let n = c.parentDataValue as? LazyItemAnimationNode else { continue }
            guard let f = found else { found = n.specs; continue }
            found = AnimateItemElement(fadeIn: f.fadeIn ?? n.specs.fadeIn, placement: f.placement ?? n.specs.placement,
                                       fadeOut: f.fadeOut ?? n.specs.fadeOut)
        }
        return found
    }

    /// What of an item animates by itself (Compose's animation per placeable): the whole item while it has one root, so that the
    /// item's own layer moves, else each root with its own specs.
    var itemAnimationUnits: [(node: LayoutNode, root: Int?, specs: AnimateItemElement?)] {
        let roots = layoutChildren
        if roots.count <= 1 { return [(self, nil, itemAnimationSpecs)] }
        return roots.enumerated().map { ($1, $0, ($1.parentDataValue as? LazyItemAnimationNode)?.specs) }
    }
}

/// One root of an item with several.
struct LazyItemRootKey: Hashable {
    let item: AnyHashable
    let root: Int
}

/// Running animation values for one item key.
final class LazyItemAnim {
    var tx: CGFloat = 0, ty: CGFloat = 0, alpha: CGFloat = 1
    /// Of a running placement, along the list and across it: an interrupted one goes on with them.
    var velocity: [Float] = [0, 0]
    var placementToken = 0, alphaToken = 0
    var isIdle: Bool { tx == 0 && ty == 0 && alpha == 1 && placementToken == 0 && alphaToken == 0 }
}

/// Bookkeeping kept by LazyListHost between layouts.
struct LazyAnimationTracker {
    var last: [AnyHashable: (main: CGFloat, cross: CGFloat)] = [:]
    var lastPlaced: [(AnyHashable, CGFloat, CGFloat)] = []
    /// The lane and span of each of `lastPlaced`.
    var lastLanes: [(AnyHashable, Int, Int)] = []
    var anchor: AnyHashable?
    /// The first visible index then.
    var firstIndex = 0
    /// The padding before the first item then.
    var startPadding: CGFloat = 0
    /// An item of the pass before had animation specs.
    var hadSpecs = false
    var previousProvider: LazyItemProvider?   // strong: the host replaces its provider on every update
    var anims: [AnyHashable: LazyItemAnim] = [:]
    /// Removed items fading out: slot, last main/cross, size.
    var disappearing: [AnyHashable: (slot: LazyListHost.Slot, main: CGFloat, cross: CGFloat)] = [:]
    /// Items a data change sent out of the viewport, on their way: slot, where they go to.
    var movingAway: [AnyHashable: (slot: LazyListHost.Slot, main: CGFloat, cross: CGFloat)] = [:]
    var active: Bool { !anims.isEmpty || !disappearing.isEmpty || !movingAway.isEmpty }
}
#endif
