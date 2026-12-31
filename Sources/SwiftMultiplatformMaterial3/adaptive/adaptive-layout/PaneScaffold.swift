/*
 * Copyright 2023 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift. Compose's PaneScaffoldScope modifiers are plain Modifier extensions.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

/// What a pane tells its scaffold about itself.
struct PaneScaffoldParentData {
    var preferredWidth: Dp = .nan
    var preferredWidthInProportion: Float = .nan
    var preferredHeight: Dp = .nan
    var preferredHeightInProportion: Float = .nan
    var paneMargins: PaneMarginsImpl?
    var isAnimatedPane = false
    var boundsAnimationSpec = PaneMotionDefaults.AnimationSpec
    var minTouchTargetSize: Dp = .nan
}

public extension Modifier {
    /// The width a pane likes to have; the highest priority pane also gets what is left.
    __consuming func preferredWidth(_ width: Dp) -> Modifier {
        precondition(width.isNaN || width > 0, "invalid width")
        return then(PreferredWidthElement(dp: width, proportion: .nan))
    }
    /// The same as a share of the scaffold's width, 0 to 1.
    __consuming func preferredWidth(proportion: Float) -> Modifier {
        precondition(proportion >= 0 && proportion <= 1, "invalid width proportion")
        return then(PreferredWidthElement(dp: .nan, proportion: proportion))
    }
    __consuming func preferredHeight(_ height: Dp) -> Modifier {
        precondition(height.isNaN || height > 0, "invalid height")
        return then(PreferredHeightElement(dp: height, proportion: .nan))
    }
    __consuming func preferredHeight(proportion: Float) -> Modifier {
        precondition(proportion >= 0 && proportion <= 1, "invalid height proportion")
        return then(PreferredHeightElement(dp: .nan, proportion: proportion))
    }
    /// Keeps a pane at least this far from the scaffold's edges, and inside every one of `insets` (window insets' rulers).
    __consuming func paneMargins(_ fixedMargins: EdgeInsets, _ insets: RectRulers...) -> Modifier { then(PaneMarginsElement(margins: PaneMarginsImpl(fixed: fixedMargins, rulers: insets))) }
    __consuming func paneMargins(_ fixedMargins: EdgeInsets, _ insets: [RectRulers]) -> Modifier { then(PaneMarginsElement(margins: PaneMarginsImpl(fixed: fixedMargins, rulers: insets))) }
    __consuming func paneMargins(_ insets: RectRulers...) -> Modifier { paneMargins(EdgeInsets(), insets) }
    __consuming func paneMargins(_ insets: [RectRulers]) -> Modifier { paneMargins(EdgeInsets(), insets) }
}

/// Compose's PaneMarginsImpl: how far a pane's sides stay from the scaffold's.
struct PaneMarginsImpl: Equatable {
    let fixed: EdgeInsets, rulers: [RectRulers]
    static func == (a: Self, b: Self) -> Bool { a.fixed == b.fixed && a.rulers.count == b.rulers.count && zip(a.rulers, b.rulers).allSatisfy { $0 === $1 } }
    /// The pane's bounds in a scaffold of `parent`'s size. `scope` is the scaffold's placement, where the rulers are read.
    func apply(_ b: CGRect, parent: CGSize, _ layoutDirection: LayoutDirection, _ scope: PlacementScope?) -> CGRect {
        func read(_ ruler: Ruler, _ without: CGFloat) -> CGFloat { scope?.current(ruler, without) ?? without }
        var left = max(b.minX, fixed.calculateLeftPadding(layoutDirection)), top = max(b.minY, fixed.top)
        var right = min(b.maxX, parent.width - fixed.calculateRightPadding(layoutDirection)), bottom = min(b.maxY, parent.height - fixed.bottom)
        for r in rulers {
            left = max(left, read(r.left, 0)); top = max(top, read(r.top, 0))
            right = min(right, read(r.right, .greatestFiniteMagnitude)); bottom = min(bottom, read(r.bottom, .greatestFiniteMagnitude))
        }
        return CGRect(x: left, y: top, width: right - left, height: bottom - top)
    }
}

private final class PaneParentDataNode: ModifierNode, ParentDataModifierNode {
    var change: (inout PaneScaffoldParentData) -> Void
    init(_ change: @escaping (inout PaneScaffoldParentData) -> Void) { self.change = change }
    func modifyParentData(_ parentData: Any?) -> Any? {
        var data = parentData as? PaneScaffoldParentData ?? PaneScaffoldParentData()
        change(&data)
        return data
    }
}

private struct PreferredWidthElement: ModifierNodeElement {
    let dp: Dp, proportion: Float
    static func == (a: Self, b: Self) -> Bool { a.dp.bitPattern == b.dp.bitPattern && a.proportion.bitPattern == b.proportion.bitPattern }
    func apply(_ d: inout PaneScaffoldParentData) { d.preferredWidth = dp; d.preferredWidthInProportion = proportion }
    func create() -> PaneParentDataNode { PaneParentDataNode(apply) }
    func update(_ node: PaneParentDataNode) { node.change = apply; node.invalidateParentData() }
}
private struct PreferredHeightElement: ModifierNodeElement {
    let dp: Dp, proportion: Float
    static func == (a: Self, b: Self) -> Bool { a.dp.bitPattern == b.dp.bitPattern && a.proportion.bitPattern == b.proportion.bitPattern }
    func apply(_ d: inout PaneScaffoldParentData) { d.preferredHeight = dp; d.preferredHeightInProportion = proportion }
    func create() -> PaneParentDataNode { PaneParentDataNode(apply) }
    func update(_ node: PaneParentDataNode) { node.change = apply; node.invalidateParentData() }
}
private struct PaneMarginsElement: ModifierNodeElement {
    let margins: PaneMarginsImpl
    func apply(_ d: inout PaneScaffoldParentData) { d.paneMargins = margins }
    func create() -> PaneParentDataNode { PaneParentDataNode(apply) }
    func update(_ node: PaneParentDataNode) { node.change = apply; node.invalidateParentData() }
}
struct AnimatedPaneElement: ModifierNodeElement {
    let boundsAnimationSpec: AnimationSpec
    func apply(_ d: inout PaneScaffoldParentData) { d.isAnimatedPane = true; d.boundsAnimationSpec = boundsAnimationSpec }
    func create() -> ModifierNode { PaneParentDataNode(apply) }
    func update(_ node: ModifierNode) { if let n = node as? PaneParentDataNode { n.change = apply; n.invalidateParentData() } }
}
struct MinTouchTargetSizeElement: ModifierNodeElement {
    let size: Dp
    func apply(_ d: inout PaneScaffoldParentData) { d.minTouchTargetSize = size }
    func create() -> ModifierNode { PaneParentDataNode(apply) }
    func update(_ node: ModifierNode) { if let n = node as? PaneParentDataNode { n.change = apply; n.invalidateParentData() } }
}

extension Modifier {
    /// What has to sit on the pane itself (its size and margins, and layers so shadows fade with them), and the rest, for its content.
    func splitPaneAndContentModifiers() -> (pane: Modifier, content: Modifier) {
        var pane = Modifier.empty, content = Modifier.empty
        let paneTypes = [ObjectIdentifier(PreferredWidthElement.self), ObjectIdentifier(PreferredHeightElement.self), ObjectIdentifier(PaneMarginsElement.self)]
        for element in elements {
            switch element {
            case .node(let n) where paneTypes.contains(n.typeID): pane = pane.adding(element)
            case .graphicsLayer, .graphicsLayerBlock: pane = pane.adding(element)
            default: content = content.adding(element)
            }
        }
        return (pane, content)
    }
}
#endif
