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

/// Emits a LayoutNode group (Compose's ComposeNode / ReusableComposeNode).
/// `update` is recorded and run during apply; setters compare and only invalidate on change.
package func emitNode(_ key: Int, _ kind: NodeKind, update: @escaping (LayoutNode) -> Void, content: () -> Void) {
    guard let c = Composer.current else { preconditionFailure("UI emitted outside composition") }
    let node = c.startNode(key) { LayoutNode(kind: kind) } as! LayoutNode
    let locals = c.currentLocals
    let hash = c.currentCompositeKeyHash
    let direction = LocalLayoutDirection.value(in: locals)
    c.recordUpdate {
        node.setKind(kind)
        node.compositeKeyHash = hash
        node.setLocals(locals)
        node.setLayoutDirection(direction)
        update(node)
    }
    content()
    c.endNode()
}
#endif
