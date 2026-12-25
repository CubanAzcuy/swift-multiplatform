/*
 * Copyright 2023 The Android Open Source Project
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

/// Compose's reading order: traversal groups on their own, rows by geometry, left to right (or right to left), then
/// `traversalIndex`.
enum SemanticsSort {
    static func subtreeSortedByGeometryGrouping(_ listToSort: [SemanticsNode], isVisible: (SemanticsNode) -> Bool,
                                                isFocusableContainer: (SemanticsNode) -> Bool, isRtl: (SemanticsNode) -> Bool) -> [SemanticsNode] {
        var containerChildren: [Int32: [SemanticsNode]] = [:]
        var geometry: [SemanticsNode] = []
        func search(_ node: SemanticsNode) {
            let isGroup = node.unmergedConfig.isTraversalGroup
            if (isGroup || isFocusableContainer(node)) && isVisible(node) { geometry.append(node) }
            if isGroup {
                containerChildren[node.id] = subtreeSortedByGeometryGrouping(node.children, isVisible: isVisible, isFocusableContainer: isFocusableContainer, isRtl: isRtl)
            } else {
                node.children.forEach(search)
            }
        }
        listToSort.forEach(search)
        return sortByGeometryGroupings(geometry, isFocusableContainer: isFocusableContainer, containerChildren: containerChildren, isRtl: isRtl)
    }

    private static func sortByGeometryGroupings(_ list: [SemanticsNode], isFocusableContainer: (SemanticsNode) -> Bool,
                                                containerChildren: [Int32: [SemanticsNode]], isRtl: (SemanticsNode) -> Bool) -> [SemanticsNode] {
        guard let first = list.first else { return [] }
        var rows: [(rect: CGRect, nodes: [(Int, SemanticsNode, CGRect)])] = []
        for (i, node) in list.enumerated() {
            let b = node.boundsInWindow
            var placed = false
            if i != 0, b.height > 0 {
                for r in rows.indices where rows[r].rect.height > 0 && max(b.minY, rows[r].rect.minY) < min(b.maxY, rows[r].rect.maxY) {
                    let top = max(rows[r].rect.minY, b.minY), bottom = min(rows[r].rect.maxY, b.maxY)
                    rows[r].rect = CGRect(x: rows[r].rect.minX, y: top, width: rows[r].rect.width, height: bottom - top)
                    rows[r].nodes.append((i, node, b))
                    placed = true
                    break
                }
            }
            if !placed { rows.append((b, [(i, node, b)])) }
        }
        let ordered = rows.enumerated().sorted { a, b in
            (a.element.rect.minY, a.element.rect.maxY, a.offset) < (b.element.rect.minY, b.element.rect.maxY, b.offset)
        }.map(\.element)
        let rtl = isRtl(first)
        var out: [SemanticsNode] = []
        for row in ordered {
            out += row.nodes.sorted { a, b in
                let x = a.2, y = b.2
                if rtl { return (-x.maxX, x.minY, x.maxY, -x.minX, a.0) < (-y.maxX, y.minY, y.maxY, -y.minX, b.0) }
                return (x.minX, x.minY, x.maxY, x.maxX, a.0) < (y.minX, y.minY, y.maxY, y.maxX, b.0)
            }.map(\.1)
        }
        out = out.enumerated().sorted { a, b in
            (a.element.unmergedConfig.traversalIndex, a.offset) < (b.element.unmergedConfig.traversalIndex, b.offset)
        }.map(\.element)
        var i = 0
        while i < out.count {
            guard let children = containerChildren[out[i].id] else { i += 1; continue }
            if isFocusableContainer(out[i]) { i += 1 } else { out.remove(at: i) }
            out.insert(contentsOf: children, at: i)
            i += children.count
        }
        return out
    }
}
#endif
