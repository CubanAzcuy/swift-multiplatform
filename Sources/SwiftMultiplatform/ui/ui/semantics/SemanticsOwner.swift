/*
 * Copyright 2019 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: translated from Kotlin.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// The semantics trees of one ComposeView (Compose's SemanticsOwner).
public final class SemanticsOwner {
    private let rootNode: LayoutNode
    private let overlayNodes: () -> [LayoutNode]
    init(rootNode: LayoutNode, overlayNodes: @escaping () -> [LayoutNode]) { self.rootNode = rootNode; self.overlayNodes = overlayNodes }

    public var rootSemanticsNode: SemanticsNode { root(mergingEnabled: true) }
    public var unmergedRootSemanticsNode: SemanticsNode { root(mergingEnabled: false) }

    private func root(mergingEnabled: Bool) -> SemanticsNode {
        let own = rootNode.ownSemantics()
        let config = own ?? SemanticsConfiguration()
        let node = SemanticsNode(config: config, bounds: rootNode.semanticsRect(config), layoutNode: rootNode, mergingEnabled: mergingEnabled)
        // Popups and dialogs hang from the root here (Compose gives each its own owner).
        node.children = (own != nil ? rootNode.semanticsNode(config, mergingEnabled: mergingEnabled).children
                         : rootNode.drawOrder.flatMap { $0.semanticsNodes(mergingEnabled: mergingEnabled) })
            + overlayNodes().flatMap { $0.semanticsNodes(mergingEnabled: mergingEnabled) }
        for child in node.children { child.parent = node }
        return node
    }

    /// With `skipDeactivatedNodes` false, also what lazy layouts and `SubcomposeLayout` keep for reuse.
    public func getAllSemanticsNodes(mergingEnabled: Bool, skipDeactivatedNodes: Bool = true) -> [SemanticsNode] {
        var out: [SemanticsNode] = []
        func visit(_ n: SemanticsNode) { out.append(n); n.children.forEach(visit) }
        visit(root(mergingEnabled: mergingEnabled))
        if !skipDeactivatedNodes {
            func kept(_ n: LayoutNode) -> [LayoutNode] {
                var own: [LayoutNode] = []
                if case let .subcompose(host) = n.kind { own = host.pooledRoots }
                if let host = n.lazyHost { own += host.pooledRoots }
                return own + (n.children + own).flatMap(kept)
            }
            for node in ([rootNode] + overlayNodes()).flatMap(kept) { node.semanticsNodes(mergingEnabled: mergingEnabled).forEach(visit) }
        }
        return out
    }
}
#endif
