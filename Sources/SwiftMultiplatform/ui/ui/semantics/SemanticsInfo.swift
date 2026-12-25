/*
 * Copyright 2024 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: Compose's internal SemanticsInfo is the layout node itself.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

extension LayoutNode {
    var nearestParentThatHasSemantics: LayoutNode? {
        var p = parent
        while let x = p { if x.ownSemantics() != nil { return x }; p = x.parent }
        return nil
    }
    var mergingSemanticsParent: LayoutNode? {
        var p = parent
        while let x = p { if x.ownSemantics()?.isMergingSemanticsOfDescendants == true { return x }; p = x.parent }
        return nil
    }
    /// The configuration of this node alone, with its non-merging descendants' when it merges them.
    var mergedSemanticsConfiguration: SemanticsConfiguration? {
        guard let own = ownSemantics() else { return nil }
        if !own.isMergingSemanticsOfDescendants || own.isClearingSemantics { return own }
        let merged = own.copy()
        var pending = Array(drawOrder.reversed())
        while let child = pending.popLast() {
            guard let c = child.ownSemantics() else { pending += child.drawOrder.reversed(); continue }
            if c.isMergingSemanticsOfDescendants { continue }
            merged.mergeChild(c)
            if !c.isClearingSemantics { pending += child.drawOrder.reversed() }
        }
        return merged
    }
}
#endif
