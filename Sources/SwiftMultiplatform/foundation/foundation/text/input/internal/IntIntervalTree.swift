/*
 * Copyright 2026 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; a node is an index into an array of structs, and there is no Saver (TextStyleBuffer saves the styles).
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Below this many nodes the deleted ones are not packed away.
private let NODE_CLEANUP_SIZE_THRESHOLD = 64

private let Unvisited = 0
private let LeftVisited = 1
private let RightVisited = 2

/// A node of the tree: its place in the arrays. 0 is the terminator.
typealias Node = Int

/// A red-black tree of ranges ordered by their start, each node knowing the lowest start and the highest end below it. Nodes are kept in
/// the order they were added, which is the order ranges are answered in.
final class IntIntervalTree<T: Equatable>: Equatable {
    struct NodeInfo {
        var id: Int
        var parent = 0, left = 0, right = 0
        var red: Bool
        var deleted = false
        var startEnd: Interval
        var minMax: Interval
    }

    private(set) var nodeInfo: ContiguousArray<NodeInfo>
    private var items: ContiguousArray<T?>
    private(set) var root: Node
    private var nextNodeId: Int
    private var deletedNodeCount: Int
    private var tempArray: [Node] = []

    let terminator: Node = 0

    init() {
        let interval = Interval(Int.max, Int.min)
        nodeInfo = [NodeInfo(id: 0, red: false, startEnd: interval, minMax: interval)]
        items = [nil]
        root = 0
        nextNodeId = 1
        deletedNodeCount = 0
    }

    private init(_ source: IntIntervalTree<T>) {
        nodeInfo = source.nodeInfo
        items = source.items
        root = source.root
        nextNodeId = source.nextNodeId
        deletedNodeCount = source.deletedNodeCount
    }

    private var totalNodeCount: Int { nodeInfo.count }

    private func lowestNode(_ from: Node) -> Node {
        var node = from
        while nodeInfo[node].left != terminator { node = nodeInfo[node].left }
        return node
    }

    /// Calls `block` with every range that meets `start..<end`, in the order they were added.
    func forEachIntervalInRange(_ start: Int, _ end: Int, _ block: (T, Interval) -> Void) {
        findIntervalsInRange(start, end) { handle in
            let node = handle.originalNodeIndex
            if let item = items[node] { block(item, nodeInfo[node].startEnd) }
        }
    }

    /// Calls `block` with the handle of every range that meets `start..<end`, in the order they were added.
    func findIntervalsInRange(_ start: Int, _ end: Int, _ block: (IntervalHandle) -> Void) {
        var nodes = tempArray
        tempArray = []
        forEachNodeInRange(start, end) { nodes.append($0) }
        nodes.sort()
        for node in nodes { block(IntervalHandle(nodeInfo[node].id, node)) }
        nodes.removeAll(keepingCapacity: true)
        tempArray = nodes
    }

    func forAllIntervals(_ block: (T, Interval) -> Void) {
        forAllNodes { _, item, interval in block(item, interval) }
    }

    /// `forAllIntervals` with each range's handle.
    func forAllNodes(_ block: (IntervalHandle, T, Interval) -> Void) {
        if root == terminator { return }
        for node in 1..<nodeInfo.count where !nodeInfo[node].deleted {
            if let item = items[node] { block(IntervalHandle(nodeInfo[node].id, node), item, nodeInfo[node].startEnd) }
        }
    }

    /// The first place after `start`, before `limit`, where a range begins or ends; `limit` when there is none.
    func nextTransition(_ start: Int, _ limit: Int) -> Int {
        precondition(limit >= start, "limit (\(limit)) cannot be less than start (\(start))")
        if limit == start { return limit }
        return nextTransition(root, start, limit)
    }

    private func nextTransition(_ node: Node, _ start: Int, _ limit: Int) -> Int {
        let info = nodeInfo[node]
        if limit <= info.minMax.start || info.minMax.end <= start { return limit }
        if start < info.startEnd.start {
            let newLimit = min(limit, info.startEnd.start)
            return min(info.startEnd.start, nextTransition(info.left, start, newLimit))
        } else if start < info.startEnd.end {
            let newLimit = min(info.startEnd.end, limit)
            let leftLimit = nextTransition(info.left, start, newLimit)
            return min(leftLimit, nextTransition(info.right, start, leftLimit))
        } else {
            let leftLimit = nextTransition(info.left, start, limit)
            return min(leftLimit, nextTransition(info.right, start, leftLimit))
        }
    }

    /// The last place before `start`, after `limit`, where a range begins or ends; `limit` when there is none.
    func previousTransition(_ start: Int, _ limit: Int) -> Int {
        precondition(limit <= start, "limit (\(limit)) cannot be greater than start (\(start))")
        if limit == start { return limit }
        return previousTransition(root, start, limit)
    }

    private func previousTransition(_ node: Node, _ start: Int, _ limit: Int) -> Int {
        let info = nodeInfo[node]
        if start <= info.minMax.start || info.minMax.end <= limit { return limit }
        if start <= info.startEnd.start {
            return previousTransition(info.left, start, limit)
        } else if start <= info.startEnd.end {
            let newLimit = max(info.startEnd.start, limit)
            let leftLimit = previousTransition(info.left, start, newLimit)
            return max(leftLimit, previousTransition(info.right, start, leftLimit))
        } else {
            let newLimit = max(info.startEnd.end, limit)
            let leftLimit = previousTransition(info.left, start, newLimit)
            return max(leftLimit, previousTransition(info.right, start, leftLimit))
        }
    }

    func clear() {
        root = terminator
        nodeInfo.removeSubrange(1...)
        items.removeSubrange(1...)
        deletedNodeCount = 0
    }

    private func cleanDeletedNodes() {
        if deletedNodeCount == 0 { return }
        var deletedSoFar = 0
        var mapping = tempArray
        tempArray = []
        mapping.reserveCapacity(totalNodeCount)
        for node in 0..<totalNodeCount {
            if nodeInfo[node].deleted { deletedSoFar += 1 }
            mapping.append(node - deletedSoFar)
        }
        root = mapping[root]
        var target = 1
        for node in 1..<nodeInfo.count where !nodeInfo[node].deleted {
            var info = nodeInfo[node]
            info.parent = mapping[info.parent]
            info.left = mapping[info.left]
            info.right = mapping[info.right]
            nodeInfo[target] = info
            items[target] = items[node]
            target += 1
        }
        nodeInfo.removeSubrange(target...)
        items.removeSubrange(target...)
        deletedNodeCount = 0
        mapping.removeAll(keepingCapacity: true)
        tempArray = mapping
    }

    private func forEachNodeInRange(_ start: Int, _ end: Int, _ block: (Node) -> Void) {
        forEachNodeMinMaxInRange(start, end) { node in
            if nodeInfo[node].startEnd.overlaps(start, end) { block(node) }
        }
    }

    private func forEachNodeMinMaxInRange(_ start: Int, _ end: Int, _ block: (Node) -> Void) {
        if root == terminator || nodeInfo[root].minMax.end < start || nodeInfo[root].minMax.start > end { return }
        var visitedState = Unvisited
        var node = root
        while node != terminator {
            if visitedState == Unvisited {
                let left = nodeInfo[node].left
                if left != terminator && nodeInfo[left].minMax.end >= start {
                    node = left
                    visitedState = Unvisited
                } else {
                    visitedState = LeftVisited
                }
            } else if visitedState == LeftVisited {
                block(node)
                let right = nodeInfo[node].right
                if right != terminator && nodeInfo[right].minMax.end >= start && nodeInfo[right].minMax.start <= end {
                    node = right
                    visitedState = Unvisited
                } else {
                    visitedState = RightVisited
                }
            } else {
                let parent = nodeInfo[node].parent
                if parent != terminator { visitedState = node == nodeInfo[parent].left ? LeftVisited : RightVisited }
                node = parent
            }
        }
    }

    /// Gives every range that touches `start...end` what `mapper` makes of it; one that becomes empty goes.
    func mapIntervals(_ start: Int, _ end: Int, _ mapper: (Interval) -> Interval) {
        var nodes = tempArray
        tempArray = []
        forEachNodeMinMaxInRange(start, end) { node in
            if nodeInfo[node].startEnd.start <= end && nodeInfo[node].startEnd.end >= start { nodes.append(node) }
        }
        var maxStart = start
        var reattachCount = 0
        for index in 0..<nodes.count {
            let node = nodes[index]
            let newStartEnd = mapper(nodeInfo[node].startEnd)
            let oldStart = nodeInfo[node].startEnd.start
            nodeInfo[node].startEnd = newStartEnd
            updateNodeMinMax(node)
            let newStart = newStartEnd.start
            let newEnd = newStartEnd.end
            if newStart >= newEnd {
                detachNode(node)
                disposeNode(node, false)
            } else if newStart < maxStart || newStart > end || (newStart != oldStart && oldStart < start) {
                detachNode(node)
                nodes[reattachCount] = node
                reattachCount += 1
            } else {
                maxStart = newStart
            }
        }
        for index in 0..<reattachCount {
            let node = nodes[index]
            nodeInfo[node].red = true
            nodeInfo[node].minMax = nodeInfo[node].startEnd
            nodeInfo[node].left = terminator
            nodeInfo[node].right = terminator
            attachNode(node)
        }
        nodes.removeAll(keepingCapacity: true)
        tempArray = nodes
        cleanDeletedNodesIfNeeded()
    }

    /// Adds a range that is not empty.
    func addInterval(_ item: T, _ interval: Interval) -> IntervalHandle {
        if interval.start >= interval.end { return IntervalHandle.Invalid }
        let node = nodeInfo.count
        nodeInfo.append(NodeInfo(id: nextNodeId, red: true, startEnd: interval, minMax: interval))
        items.append(item)
        nextNodeId += 1
        attachNode(node)
        return IntervalHandle(nodeInfo[node].id, node)
    }

    private func attachNode(_ node: Node) {
        var current = root
        var parent = terminator
        let start = nodeInfo[node].startEnd.start
        while current != terminator {
            parent = current
            current = start <= nodeInfo[current].startEnd.start ? nodeInfo[current].left : nodeInfo[current].right
        }
        nodeInfo[node].parent = parent
        if parent == terminator {
            root = node
        } else if start <= nodeInfo[parent].startEnd.start {
            nodeInfo[parent].left = node
        } else {
            nodeInfo[parent].right = node
        }
        updateNodeMinMax(parent)
        rebalancePostAttach(node)
    }

    func refreshIntervalHandle(_ intervalHandle: IntervalHandle) -> IntervalHandle {
        let node = findNode(intervalHandle)
        if node == terminator { return IntervalHandle.Invalid }
        return IntervalHandle(nodeInfo[node].id, node)
    }

    @discardableResult
    func removeInterval(_ intervalHandle: IntervalHandle) -> Bool {
        let node = findNode(intervalHandle)
        if node == terminator { return false }
        detachNode(node)
        disposeNode(node, true)
        return true
    }

    func getInterval(_ intervalHandle: IntervalHandle) -> Interval {
        let node = findNode(intervalHandle)
        if node == terminator { return Interval.Invalid }
        return nodeInfo[node].startEnd
    }

    @discardableResult
    func updateInterval(_ intervalHandle: IntervalHandle, _ interval: Interval) -> Bool {
        let node = findNode(intervalHandle)
        if node == terminator { return false }
        updateInterval(node: node, interval)
        return true
    }

    private func updateInterval(node: Node, _ interval: Interval) {
        if nodeInfo[node].startEnd.start == interval.start {
            nodeInfo[node].startEnd = interval
            updateNodeMinMax(node)
        } else {
            detachNode(node)
            nodeInfo[node].startEnd = interval
            nodeInfo[node].minMax = interval
            nodeInfo[node].left = terminator
            nodeInfo[node].right = terminator
            nodeInfo[node].red = true
            attachNode(node)
        }
    }

    func getItem(_ intervalHandle: IntervalHandle) -> T? {
        if intervalHandle == IntervalHandle.Invalid { return nil }
        return items[findNode(intervalHandle)]
    }

    @discardableResult
    func updateItem(_ intervalHandle: IntervalHandle, _ item: T) -> Bool {
        let node = findNode(intervalHandle)
        if node == terminator { return false }
        items[node] = item
        return true
    }

    /// A handle remembers where its node was; packing away deleted nodes only moves one down, where the ids are still in order.
    private func findNode(_ intervalHandle: IntervalHandle) -> Node {
        if intervalHandle == IntervalHandle.Invalid { return terminator }
        let id = intervalHandle.id
        let original = min(intervalHandle.originalNodeIndex, nodeInfo.count - 1)
        if original > 0 && nodeInfo[original].id == id { return nodeInfo[original].deleted ? terminator : original }
        var low = 1
        var high = original - 1
        while low <= high {
            let mid = (low + high) >> 1
            let midId = nodeInfo[mid].id
            if midId < id {
                low = mid + 1
            } else if midId > id {
                high = mid - 1
            } else {
                return nodeInfo[mid].deleted ? terminator : mid
            }
        }
        return terminator
    }

    private func detachNode(_ target: Node) {
        var spliced = target
        var splicedOriginalRed = nodeInfo[spliced].red
        let replacement: Node
        let replacementParent: Node
        if nodeInfo[target].left == terminator {
            replacement = nodeInfo[target].right
            replacementParent = nodeInfo[target].parent
            transplant(target, nodeInfo[target].right)
            updateNodeMinMaxPostDetach(replacementParent, terminator)
        } else if nodeInfo[target].right == terminator {
            replacement = nodeInfo[target].left
            replacementParent = nodeInfo[target].parent
            transplant(target, nodeInfo[target].left)
            updateNodeMinMaxPostDetach(replacementParent, terminator)
        } else {
            spliced = lowestNode(nodeInfo[target].right)
            splicedOriginalRed = nodeInfo[spliced].red
            replacement = nodeInfo[spliced].right
            if nodeInfo[spliced].parent == target {
                replacementParent = spliced
            } else {
                replacementParent = nodeInfo[spliced].parent
                transplant(spliced, nodeInfo[spliced].right)
                nodeInfo[spliced].right = nodeInfo[target].right
                nodeInfo[nodeInfo[spliced].right].parent = spliced
            }
            nodeInfo[spliced].left = nodeInfo[target].left
            nodeInfo[nodeInfo[spliced].left].parent = spliced
            nodeInfo[spliced].red = nodeInfo[target].red
            nodeInfo[spliced].minMax = nodeInfo[target].minMax
            transplant(target, spliced)
            updateNodeMinMaxPostDetach(replacementParent, spliced)
        }
        if !splicedOriginalRed { rebalancePostDetach(replacement, replacementParent) }
    }

    private func transplant(_ target: Node, _ replacement: Node) {
        if target == replacement { return }
        let parent = nodeInfo[target].parent
        if parent == terminator {
            root = replacement
        } else if target == nodeInfo[parent].left {
            nodeInfo[parent].left = replacement
        } else {
            nodeInfo[parent].right = replacement
        }
        if replacement != terminator { nodeInfo[replacement].parent = parent }
    }

    private func disposeNode(_ target: Node, _ cleanUp: Bool) {
        nodeInfo[target].deleted = true
        deletedNodeCount += 1
        if cleanUp { cleanDeletedNodesIfNeeded() }
    }

    private func cleanDeletedNodesIfNeeded() {
        if totalNodeCount > NODE_CLEANUP_SIZE_THRESHOLD && deletedNodeCount >= totalNodeCount / 2 { cleanDeletedNodes() }
    }

    private func left(_ node: Node) -> Node { nodeInfo[node].left }
    private func right(_ node: Node) -> Node { nodeInfo[node].right }
    private func parent(_ node: Node) -> Node { nodeInfo[node].parent }
    private func isRed(_ node: Node) -> Bool { nodeInfo[node].red }
    private func paint(_ node: Node, red: Bool) { nodeInfo[node].red = red }

    private func rebalancePostDetach(_ target: Node, _ targetParent: Node) {
        var node = target
        var above = targetParent
        while node != root && !isRed(node) {
            if node == left(above) {
                var sibling = right(above)
                if isRed(sibling) {
                    paint(sibling, red: false)
                    paint(above, red: true)
                    rotateLeft(above)
                    sibling = right(above)
                }
                if !isRed(left(sibling)) && !isRed(right(sibling)) {
                    paint(sibling, red: true)
                    node = above
                    above = parent(node)
                } else {
                    if !isRed(right(sibling)) {
                        paint(left(sibling), red: false)
                        paint(sibling, red: true)
                        rotateRight(sibling)
                        sibling = right(above)
                    }
                    paint(sibling, red: isRed(above))
                    paint(above, red: false)
                    paint(right(sibling), red: false)
                    rotateLeft(above)
                    node = root
                }
            } else {
                var sibling = left(above)
                if isRed(sibling) {
                    paint(sibling, red: false)
                    paint(above, red: true)
                    rotateRight(above)
                    sibling = left(above)
                }
                if !isRed(right(sibling)) && !isRed(left(sibling)) {
                    paint(sibling, red: true)
                    node = above
                    above = parent(node)
                } else {
                    if !isRed(left(sibling)) {
                        paint(right(sibling), red: false)
                        paint(sibling, red: true)
                        rotateLeft(sibling)
                        sibling = left(above)
                    }
                    paint(sibling, red: isRed(above))
                    paint(above, red: false)
                    paint(left(sibling), red: false)
                    rotateRight(above)
                    node = root
                }
            }
        }
        paint(node, red: false)
    }

    private func rebalancePostAttach(_ target: Node) {
        var node = target
        while node != root && isRed(parent(node)) {
            let ancestor = parent(parent(node))
            if parent(node) == left(ancestor) {
                let uncle = right(ancestor)
                if isRed(uncle) {
                    paint(uncle, red: false)
                    paint(parent(node), red: false)
                    paint(ancestor, red: true)
                    node = ancestor
                } else {
                    if node == right(parent(node)) {
                        node = parent(node)
                        rotateLeft(node)
                    }
                    paint(parent(node), red: false)
                    paint(ancestor, red: true)
                    rotateRight(ancestor)
                }
            } else {
                let uncle = left(ancestor)
                if isRed(uncle) {
                    paint(uncle, red: false)
                    paint(parent(node), red: false)
                    paint(ancestor, red: true)
                    node = ancestor
                } else {
                    if node == left(parent(node)) {
                        node = parent(node)
                        rotateRight(node)
                    }
                    paint(parent(node), red: false)
                    paint(ancestor, red: true)
                    rotateLeft(ancestor)
                }
            }
        }
        paint(root, red: false)
    }

    private func rotateLeft(_ node: Node) {
        let pivot = right(node)
        nodeInfo[node].right = left(pivot)
        if left(pivot) != terminator { nodeInfo[left(pivot)].parent = node }
        let above = parent(node)
        nodeInfo[pivot].parent = above
        if above == terminator {
            root = pivot
        } else if left(above) == node {
            nodeInfo[above].left = pivot
        } else {
            nodeInfo[above].right = pivot
        }
        nodeInfo[pivot].left = node
        nodeInfo[node].parent = pivot
        updateNodeMinMaxPostRotate(node)
    }

    private func rotateRight(_ node: Node) {
        let pivot = left(node)
        nodeInfo[node].left = right(pivot)
        if right(pivot) != terminator { nodeInfo[right(pivot)].parent = node }
        let above = parent(node)
        nodeInfo[pivot].parent = above
        if above == terminator {
            root = pivot
        } else if right(above) == node {
            nodeInfo[above].right = pivot
        } else {
            nodeInfo[above].left = pivot
        }
        nodeInfo[pivot].right = node
        nodeInfo[node].parent = pivot
        updateNodeMinMaxPostRotate(node)
    }

    private func updateNodeMinMaxPostRotate(_ node: Node) {
        updateNodeMinMax(node)
        updateNodeMinMax(parent(node))
    }

    private func updateNodeMinMaxPostDetach(_ replacementParent: Node, _ transplantedNode: Node) {
        updateNodeMinMax(replacementParent)
        updateNodeMinMax(transplantedNode)
    }

    private func updateNodeMinMax(_ node: Node) {
        var current = node
        while current != terminator {
            let info = nodeInfo[current]
            let low = min(info.startEnd.start, nodeInfo[info.left].minMax.start, nodeInfo[info.right].minMax.start)
            let high = max(info.startEnd.end, nodeInfo[info.left].minMax.end, nodeInfo[info.right].minMax.end)
            if info.minMax.start == low && info.minMax.end == high { break }
            nodeInfo[current].minMax = Interval(low, high)
            current = info.parent
        }
    }

    /// The same ranges with the same items, added in the same order.
    static func == (a: IntIntervalTree<T>, b: IntIntervalTree<T>) -> Bool {
        if a === b { return true }
        if a.nodeInfo[a.root].minMax != b.nodeInfo[b.root].minMax { return false }
        if a.totalNodeCount - a.deletedNodeCount != b.totalNodeCount - b.deletedNodeCount { return false }
        var i = 1, j = 1
        while i < a.nodeInfo.count && j < b.nodeInfo.count {
            if a.nodeInfo[i].deleted { i += 1; continue }
            if b.nodeInfo[j].deleted { j += 1; continue }
            if a.nodeInfo[i].startEnd != b.nodeInfo[j].startEnd || a.items[i] != b.items[j] { return false }
            i += 1
            j += 1
        }
        return true
    }

    func syncTo(_ other: IntIntervalTree<T>) {
        if other.isEmpty() {
            clear()
            return
        }
        nodeInfo = other.nodeInfo
        items = other.items
        root = other.root
        deletedNodeCount = other.deletedNodeCount
        nextNodeId = other.nextNodeId
    }

    func copy() -> IntIntervalTree<T> {
        cleanDeletedNodes()
        return IntIntervalTree(self)
    }

    func isEmpty() -> Bool { root == terminator }
}

func intersect(_ lStart: Int, _ lEnd: Int, _ rStart: Int, _ rEnd: Int) -> Bool {
    (lStart == lEnd || rStart == rEnd) && lStart == rStart || lStart < rEnd && rStart < lEnd
}

/// Names a range in the tree for as long as it is there.
struct IntervalHandle: Equatable {
    let id: Int, originalNodeIndex: Int
    init(_ id: Int, _ originalNodeIndex: Int) { self.id = id; self.originalNodeIndex = originalNodeIndex }
    static let Invalid = IntervalHandle(0, 0)
}
#endif
