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
// Modified for SwiftMultiplatform: translated to Swift (XCTest); seeded random numbers of our own; the tree has no Saver here.

#if canImport(UIKit) || os(Android) || os(Linux)
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

struct IntervalRange<T: Equatable>: Equatable {
    let item: T
    let start: Int, end: Int
    init(_ item: T, _ start: Int, _ end: Int) { self.item = item; self.start = start; self.end = end }
}

/// kotlin.random.Random's part in these tests, seeded.
struct TreeTestRandom: RandomNumberGenerator {
    var state: UInt64
    init(_ seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func nextInt(_ from: Int, _ until: Int) -> Int { Int.random(in: from..<until, using: &self) }
    mutating func nextInt(_ until: Int) -> Int { nextInt(0, until) }
    mutating func nextBoolean() -> Bool { Bool.random(using: &self) }
}

/// A simple implementation of the interval buffer that's inefficient but easy to ensure correctness.
final class ReferenceIntervalBuffer<T: Equatable> {
    var intervals: [(T, Int, Int)] = []

    func addInterval(_ item: T, _ start: Int, _ end: Int) {
        if start >= end { return }
        intervals.append((item, start, end))
    }

    func removeInterval(_ item: T, _ start: Int, _ end: Int) {
        if let i = intervals.firstIndex(where: { $0.0 == item && $0.1 == start && $0.2 == end }) { intervals.remove(at: i) }
    }

    func getStyles(_ start: Int, _ end: Int) -> [IntervalRange<T>] {
        intervals.filter { intersect(start, end, $0.1, $0.2) }.map { IntervalRange($0.0, $0.1, $0.2) }
    }

    func getAllStyles() -> [IntervalRange<T>] { intervals.map { IntervalRange($0.0, $0.1, $0.2) } }

    func mapIntervals(_ start: Int, _ end: Int, _ block: (Interval) -> Interval) {
        intervals = intervals.compactMap { item, intervalStart, intervalEnd in
            if start <= intervalEnd && end >= intervalStart {
                let new = block(Interval(intervalStart, intervalEnd))
                return new.start >= new.end ? nil : (item, new.start, new.end)
            }
            return (item, intervalStart, intervalEnd)
        }
    }

    func nextTransition(_ start: Int, _ limit: Int) -> Int {
        var minTransition = limit
        for (_, s, e) in intervals {
            if s > start && s < minTransition { minTransition = s }
            if e > start && e < minTransition { minTransition = e }
        }
        return minTransition
    }

    func previousTransition(_ start: Int, _ limit: Int) -> Int {
        var maxTransition = limit
        for (_, s, e) in intervals {
            if s < start && s > maxTransition { maxTransition = s }
            if e < start && e > maxTransition { maxTransition = e }
        }
        return maxTransition
    }
}

extension IntIntervalTree {
    @discardableResult
    func addIntervalAndVerifyIntegrity(_ t: T, _ start: Int, _ end: Int) -> Bool {
        let result = addInterval(t, Interval(start, end, false, true))
        verifyIntegrity(self)
        return result != IntervalHandle.Invalid
    }

    @discardableResult
    func removeIntervalAndVerifyIntegrity(_ t: T, _ start: Int, _ end: Int) -> Bool {
        for handle in handles(start, end) where getItem(handle) == t && getInterval(handle) == Interval(start, end, false, true) {
            let result = removeInterval(handle)
            verifyIntegrity(self)
            return result
        }
        return false
    }

    func handles(_ start: Int, _ end: Int) -> [IntervalHandle] {
        var handles: [IntervalHandle] = []
        findIntervalsInRange(start, end) { handles.append($0) }
        return handles
    }

    func getStyles(_ start: Int, _ end: Int) -> [IntervalRange<T>] {
        handles(start, end).map { IntervalRange(getItem($0)!, getInterval($0).start, getInterval($0).end) }
    }

    func getAllStyles() -> [IntervalRange<T>] {
        var result: [IntervalRange<T>] = []
        forAllIntervals { item, interval in result.append(IntervalRange(item, interval.start, interval.end)) }
        return result
    }
}

func verifyIntegrity<T>(_ tree: IntIntervalTree<T>, file: StaticString = #filePath, line: UInt = #line) {
    var failure: String?
    @discardableResult
    func blackHeight(_ node: Node) -> Int {
        if node == tree.terminator { return 1 }
        let info = tree.nodeInfo[node]
        let left = tree.nodeInfo[info.left], right = tree.nodeInfo[info.right]
        if info.deleted { failure = "Deleted node at \(node) shouldn't be reachable in traverse" }
        if info.red && (left.red || right.red) { failure = "Red violation at node \(info.startEnd.start)" }
        if info.left != tree.terminator && left.startEnd.start > info.startEnd.start { failure = "BST violation on the left of \(info.startEnd.start)" }
        if info.right != tree.terminator && right.startEnd.start < info.startEnd.start { failure = "BST violation on the right of \(info.startEnd.start)" }
        let low = min(info.startEnd.start, left.minMax.start, right.minMax.start)
        let high = max(info.startEnd.end, left.minMax.end, right.minMax.end)
        if info.minMax.start != low || info.minMax.end != high { failure = "Interval violation at \(info.startEnd.start)" }
        let leftHeight = blackHeight(info.left), rightHeight = blackHeight(info.right)
        if leftHeight != rightHeight { failure = "Black height violation at node \(info.startEnd.start)" }
        return info.red ? leftHeight : leftHeight + 1
    }
    blackHeight(tree.root)
    if let failure { XCTFail(failure, file: file, line: line) }
}

final class IntIntervalTreeTests: XCTestCase {
    private typealias R = IntervalRange

    func testBasicAddAndGet() {
        let buffer = IntIntervalTree<String>()
        buffer.addIntervalAndVerifyIntegrity("style1", 0, 10)
        buffer.addIntervalAndVerifyIntegrity("style2", 5, 15)
        XCTAssertEqual(buffer.getStyles(0, 20), [R("style1", 0, 10), R("style2", 5, 15)])
    }

    func testGetStyles_exclusiveEnd_and_collapsedRanges() {
        let buffer = IntIntervalTree<String>()
        buffer.addIntervalAndVerifyIntegrity("style", 10, 20)
        XCTAssertEqual(buffer.getStyles(10, 20).count, 1)
        XCTAssertEqual(buffer.getStyles(15, 15), [R("style", 10, 20)])
        XCTAssertEqual(buffer.getStyles(10, 10), [R("style", 10, 20)])
        XCTAssertEqual(buffer.getStyles(20, 20), [])
        XCTAssertEqual(buffer.getStyles(0, 10), [])
        XCTAssertEqual(buffer.getStyles(20, 30), [])
    }

    func testAddStyle_collapsedStyleRange() {
        let buffer = IntIntervalTree<String>()
        XCTAssertFalse(buffer.addIntervalAndVerifyIntegrity("collapsed", 10, 10))
        XCTAssertEqual(buffer.getAllStyles(), [])
    }

    func testRemoveStyle_withSuccessorNotImmediateChild() {
        let buffer = IntIntervalTree<Int>()
        for i in [20, 10, 40, 25, 50, 30] { buffer.addIntervalAndVerifyIntegrity(i, i, i + 1) }
        // Delete 20. Its successor is 25, 40's left child, not 20's immediate right child.
        buffer.removeIntervalAndVerifyIntegrity(20, 20, 21)
        XCTAssertEqual(buffer.getAllStyles().map(\.item), [10, 40, 25, 50, 30])
    }

    func testGetStyles_witSameRanges() {
        let buffer = IntIntervalTree<Int>()
        for i in 1...6 { buffer.addIntervalAndVerifyIntegrity(i, 10, 20) }
        XCTAssertEqual(buffer.getStyles(10, 10).map(\.item), [1, 2, 3, 4, 5, 6])
    }

    func testEquals_sameStylesSameOrder() {
        let buffer1 = IntIntervalTree<String>(), buffer2 = IntIntervalTree<String>()
        for buffer in [buffer1, buffer2] {
            buffer.addIntervalAndVerifyIntegrity("a", 0, 10)
            buffer.addIntervalAndVerifyIntegrity("b", 10, 20)
        }
        XCTAssertTrue(buffer1 == buffer2)
    }

    func testEquals_sameStylesDifferentOrder() {
        let buffer1 = IntIntervalTree<String>()
        buffer1.addIntervalAndVerifyIntegrity("a", 0, 10)
        buffer1.addIntervalAndVerifyIntegrity("b", 10, 20)
        let buffer2 = IntIntervalTree<String>()
        buffer2.addIntervalAndVerifyIntegrity("b", 10, 20)
        buffer2.addIntervalAndVerifyIntegrity("a", 0, 10)
        // Implementation compares styles in addition order, so they should NOT be equal
        XCTAssertFalse(buffer1 == buffer2)
    }

    func testEquals_withDeletedNodes() {
        let buffer1 = IntIntervalTree<String>()
        buffer1.addIntervalAndVerifyIntegrity("a", 0, 10)
        buffer1.addIntervalAndVerifyIntegrity("b", 10, 20)
        buffer1.addIntervalAndVerifyIntegrity("c", 20, 30)
        buffer1.removeIntervalAndVerifyIntegrity("b", 10, 20)
        let buffer2 = IntIntervalTree<String>()
        buffer2.addIntervalAndVerifyIntegrity("a", 0, 10)
        buffer2.addIntervalAndVerifyIntegrity("c", 20, 30)
        XCTAssertTrue(buffer1 == buffer2)
    }

    func testCopy_isEqualAndIndependent() {
        let original = IntIntervalTree<String>()
        original.addIntervalAndVerifyIntegrity("a", 0, 10)
        original.addIntervalAndVerifyIntegrity("b", 10, 20)
        let copy = original.copy()
        XCTAssertTrue(copy == original)

        copy.addIntervalAndVerifyIntegrity("c", 20, 30)
        XCTAssertFalse(copy == original)
        XCTAssertEqual(original.getAllStyles().count, 2)
        XCTAssertEqual(copy.getAllStyles().count, 3)

        original.addIntervalAndVerifyIntegrity("d", 30, 40)
        XCTAssertEqual(original.getAllStyles().count, 3)
        XCTAssertEqual(copy.getAllStyles().count, 3)
        XCTAssertEqual(original.getAllStyles().last?.item, "d")
        XCTAssertEqual(copy.getAllStyles().last?.item, "c")
    }

    func testCopy_copiesNextNodeId() {
        let original = IntIntervalTree<String>()
        _ = original.addInterval("a", Interval(0, 10))
        let handle2 = original.addInterval("b", Interval(10, 20))
        let handle3 = original.copy().addInterval("c", Interval(20, 30))
        XCTAssertEqual(handle3.id, handle2.id + 1)
    }

    func testSyncTo_isEqualAndIndependent() {
        let target = IntIntervalTree<String>()
        target.addIntervalAndVerifyIntegrity("a", 0, 10)
        let source = IntIntervalTree<String>()
        source.addIntervalAndVerifyIntegrity("b", 10, 20)
        source.addIntervalAndVerifyIntegrity("c", 20, 30)

        target.syncTo(source)
        XCTAssertTrue(target == source)

        target.addIntervalAndVerifyIntegrity("d", 30, 40)
        XCTAssertFalse(target == source)
        XCTAssertEqual(source.getAllStyles().count, 2)
        XCTAssertEqual(target.getAllStyles().count, 3)

        source.addIntervalAndVerifyIntegrity("e", 40, 50)
        XCTAssertEqual(source.getAllStyles().count, 3)
        XCTAssertEqual(target.getAllStyles().count, 3)
        XCTAssertEqual(source.getAllStyles().last?.item, "e")
        XCTAssertEqual(target.getAllStyles().last?.item, "d")
    }

    func testSyncTo_syncsNextNodeId() {
        let target = IntIntervalTree<String>(), source = IntIntervalTree<String>()
        _ = source.addInterval("a", Interval(0, 10))
        let handle1 = source.addInterval("b", Interval(10, 20))
        target.syncTo(source)
        let handle2 = target.addInterval("c", Interval(20, 30))
        XCTAssertEqual(handle2.id, handle1.id + 1)
    }

    func testRebalancing_sequentialInsertions() {
        // Increasing starts -> left rotations
        let buffer = IntIntervalTree<Int>()
        for i in 0..<100 { buffer.addIntervalAndVerifyIntegrity(i, i * 10, i * 10 + 5) }
        XCTAssertEqual(buffer.getAllStyles().count, 100)
        // Decreasing starts -> right rotations
        let buffer2 = IntIntervalTree<Int>()
        for i in stride(from: 99, through: 0, by: -1) { buffer2.addIntervalAndVerifyIntegrity(i, i * 10, i * 10 + 5) }
        XCTAssertEqual(buffer2.getAllStyles().count, 100)
    }

    func testEmptyAndReFill() {
        let buffer = IntIntervalTree<String>()
        buffer.addIntervalAndVerifyIntegrity("a", 0, 10)
        buffer.removeIntervalAndVerifyIntegrity("a", 0, 10)
        XCTAssertEqual(buffer.getAllStyles(), [])
        buffer.addIntervalAndVerifyIntegrity("b", 0, 10)
        XCTAssertEqual(buffer.getStyles(0, 10), [R("b", 0, 10)])
    }

    func testClear() {
        let buffer = IntIntervalTree<String>()
        buffer.addIntervalAndVerifyIntegrity("a", 0, 10)
        buffer.addIntervalAndVerifyIntegrity("b", 10, 20)
        XCTAssertEqual(buffer.getAllStyles().count, 2)
        buffer.clear()
        XCTAssertEqual(buffer.getAllStyles(), [])
        XCTAssertEqual(buffer.getStyles(0, 20), [])
        buffer.addIntervalAndVerifyIntegrity("c", 5, 15)
        XCTAssertEqual(buffer.getAllStyles(), [R("c", 5, 15)])
    }

    func testGetStyles_afterMultipleInsertionsAndDeletions() {
        let buffer = IntIntervalTree<Int>()
        for i in 0..<100 { buffer.addIntervalAndVerifyIntegrity(i, i, i + 1) }
        XCTAssertEqual(buffer.getAllStyles(), (0..<100).map { R($0, $0, $0 + 1) })

        for i in 0..<100 where i % 5 == 0 || i % 7 == 0 { buffer.removeIntervalAndVerifyIntegrity(i, i, i + 1) }
        XCTAssertEqual(buffer.getAllStyles(), (0..<100).filter { $0 % 5 != 0 && $0 % 7 != 0 }.map { R($0, $0, $0 + 1) })

        for start in 0..<100 {
            for end in (start + 1)..<max(start + 1, 100) {
                let expected = (start..<end).filter { $0 % 5 != 0 && $0 % 7 != 0 }.map { R($0, $0, $0 + 1) }
                XCTAssertEqual(buffer.getStyles(start, end), expected)
            }
        }
    }

    func testStressTest() {
        let tree = IntIntervalTree<Int>()
        let reference = ReferenceIntervalBuffer<Int>()
        var random = TreeTestRandom(42)

        for _ in 0..<1000 {
            switch random.nextInt(6) {
            case 0: // Add
                let start = random.nextInt(0, 100), end = random.nextInt(start, 101)
                let item = Int(truncatingIfNeeded: random.next())
                tree.addIntervalAndVerifyIntegrity(item, start, end)
                reference.addInterval(item, start, end)
            case 1: // Remove
                let start = random.nextInt(0, 100), end = random.nextInt(start, 101)
                let handles = tree.handles(start, end)
                if !handles.isEmpty {
                    let handle = handles[random.nextInt(handles.count)]
                    let item = tree.getItem(handle)!, interval = tree.getInterval(handle)
                    tree.removeInterval(handle)
                    verifyIntegrity(tree)
                    reference.removeInterval(item, interval.start, interval.end)
                }
            case 2: // Query
                let start = random.nextInt(0, 100), end = random.nextInt(start, 101)
                XCTAssertEqual(tree.getStyles(start, end), reference.getStyles(start, end))
            case 3: // Map
                let start = random.nextInt(0, 100), end = random.nextInt(start, 101)
                let offset = random.nextInt(-100, 100)
                let mapper: (Interval) -> Interval = { interval in
                    let newStart = max(0, interval.start + offset)
                    let newEnd = max(newStart, interval.end + offset)
                    return Interval(newStart, newEnd, interval.flag1, interval.flag2)
                }
                tree.mapIntervals(start, end, mapper)
                reference.mapIntervals(start, end, mapper)
                verifyIntegrity(tree)
            case 4: // nextTransition
                let start = random.nextInt(0, 100), limit = random.nextInt(start, 120)
                XCTAssertEqual(tree.nextTransition(start, limit), reference.nextTransition(start, limit))
            default: // previousTransition
                let start = random.nextInt(0, 120), limit = random.nextInt(0, start + 1)
                XCTAssertEqual(tree.previousTransition(start, limit), reference.previousTransition(start, limit))
            }
        }
        XCTAssertEqual(tree.getAllStyles(), reference.getAllStyles())
    }

    private func tree(_ ranges: (String, Int, Int)...) -> IntIntervalTree<String> {
        let buffer = IntIntervalTree<String>()
        for (item, start, end) in ranges { buffer.addIntervalAndVerifyIntegrity(item, start, end) }
        return buffer
    }

    func testTransitions() {
        let buffer = tree(("a", 0, 5), ("b", 3, 7))
        XCTAssertEqual(buffer.nextTransition(0, 10), 3)
        XCTAssertEqual(buffer.nextTransition(3, 10), 5)
        XCTAssertEqual(buffer.nextTransition(5, 10), 7)
        XCTAssertEqual(buffer.nextTransition(7, 10), 10)
        XCTAssertEqual(buffer.previousTransition(10, 0), 7)
        XCTAssertEqual(buffer.previousTransition(7, 0), 5)
        XCTAssertEqual(buffer.previousTransition(5, 0), 3)
        XCTAssertEqual(buffer.previousTransition(3, 0), 0)
    }

    func testTransitions_noChange() {
        let buffer = tree(("a", 1, 5))
        XCTAssertEqual(buffer.nextTransition(1, 3), 3)
        XCTAssertEqual(buffer.previousTransition(5, 3), 3)
    }

    func testTransitions_limit() {
        let buffer = tree(("a", 10, 20))
        XCTAssertEqual(buffer.nextTransition(0, 5), 5)
        XCTAssertEqual(buffer.nextTransition(0, 15), 10)
        XCTAssertEqual(buffer.previousTransition(30, 25), 25)
        XCTAssertEqual(buffer.previousTransition(30, 15), 20)
    }

    func testTransitions_overlapping() {
        let buffer = tree(("a", 10, 20), ("b", 15, 25))
        XCTAssertEqual(buffer.nextTransition(0, 30), 10)
        XCTAssertEqual(buffer.nextTransition(10, 30), 15)
        XCTAssertEqual(buffer.nextTransition(15, 30), 20)
        XCTAssertEqual(buffer.nextTransition(20, 30), 25)
        XCTAssertEqual(buffer.previousTransition(30, 0), 25)
        XCTAssertEqual(buffer.previousTransition(25, 0), 20)
        XCTAssertEqual(buffer.previousTransition(20, 0), 15)
        XCTAssertEqual(buffer.previousTransition(15, 0), 10)
    }

    func testTransitions_nested() {
        let buffer = tree(("a", 10, 30), ("b", 15, 25))
        XCTAssertEqual(buffer.nextTransition(0, 40), 10)
        XCTAssertEqual(buffer.nextTransition(10, 40), 15)
        XCTAssertEqual(buffer.nextTransition(15, 40), 25)
        XCTAssertEqual(buffer.nextTransition(25, 40), 30)
        XCTAssertEqual(buffer.previousTransition(40, 0), 30)
        XCTAssertEqual(buffer.previousTransition(30, 0), 25)
        XCTAssertEqual(buffer.previousTransition(25, 0), 15)
        XCTAssertEqual(buffer.previousTransition(15, 0), 10)
    }

    func testTransitions_potentialTransitions_withIdenticalStyles() {
        let buffer = tree(("bold", 0, 5), ("bold", 3, 7))
        XCTAssertEqual(buffer.nextTransition(0, 10), 3)
        XCTAssertEqual(buffer.nextTransition(3, 10), 5)
        XCTAssertEqual(buffer.nextTransition(5, 10), 7)
        XCTAssertEqual(buffer.previousTransition(7, 0), 5)
        XCTAssertEqual(buffer.previousTransition(5, 0), 3)
        XCTAssertEqual(buffer.previousTransition(3, 0), 0)
    }

    func testGetInterval_returnsCorrectInterval() {
        let tree = IntIntervalTree<String>()
        let handle = tree.addInterval("a", Interval(10, 20))
        XCTAssertEqual(tree.getInterval(handle), Interval(10, 20))
    }

    func testGetInterval_withInvalidHandle_returnsInvalid() {
        XCTAssertEqual(IntIntervalTree<String>().getInterval(IntervalHandle.Invalid), Interval.Invalid)
    }

    func testGetItem_returnsCorrectItem() {
        let tree = IntIntervalTree<String>()
        let handle = tree.addInterval("a", Interval(10, 20))
        XCTAssertEqual(tree.getItem(handle), "a")
    }

    func testGetItem_withInvalidHandle_returnsNull() {
        XCTAssertNil(IntIntervalTree<String>().getItem(IntervalHandle.Invalid))
    }

    func testUpdate_changesItemAndInterval() {
        let tree = IntIntervalTree<String>()
        let handle = tree.addInterval("a", Interval(10, 20))
        XCTAssertTrue(tree.updateInterval(handle, Interval(15, 25)))
        XCTAssertEqual(tree.getInterval(handle), Interval(15, 25))
        XCTAssertTrue(tree.updateItem(handle, "b"))
        XCTAssertEqual(tree.getItem(handle), "b")
        verifyIntegrity(tree)
    }

    func testUpdate_withInvalidHandle_returnsFalse() {
        XCTAssertFalse(IntIntervalTree<String>().updateInterval(IntervalHandle(1, 4), Interval(15, 25)))
    }

    func testRemoveInterval_byHandle_removesSuccessfully() {
        let tree = IntIntervalTree<String>()
        let handle = tree.addInterval("a", Interval(10, 20))
        XCTAssertTrue(tree.removeInterval(handle))
        XCTAssertEqual(tree.getAllStyles(), [])
        verifyIntegrity(tree)
    }

    func testRemoveInterval_byHandle_withInvalidHandle_returnsFalse() {
        XCTAssertFalse(IntIntervalTree<String>().removeInterval(IntervalHandle(1, 4)))
    }

    func testRefreshIntervalHandle_returnsUpdatedHandle() {
        let tree = IntIntervalTree<String>()
        let handle = tree.addInterval("a", Interval(10, 20))
        let refreshed = tree.refreshIntervalHandle(handle)
        XCTAssertEqual(refreshed.id, handle.id)
        XCTAssertEqual(tree.getItem(refreshed), "a")
    }

    func testRefreshIntervalHandle_withDeletedNode_returnsNone() {
        let tree = IntIntervalTree<String>()
        let handle = tree.addInterval("a", Interval(10, 20))
        tree.removeInterval(handle)
        XCTAssertEqual(tree.refreshIntervalHandle(handle), IntervalHandle.Invalid)
    }

    func testRefreshIntervalHandle_afterCleanup_returnsUpdatedHandle() {
        let tree = IntIntervalTree<String>()
        let handles = (0..<70).map { tree.addInterval("temp\($0)", Interval($0, $0 + 10)) }
        let keepHandle = tree.addInterval("keep", Interval(100, 110))
        for handle in handles {
            tree.removeInterval(handle)
            XCTAssertNotNil(tree.getItem(keepHandle))
        }
        let trigger = tree.addInterval("trigger", Interval(0, 1))
        tree.removeInterval(trigger)
        let refreshed = tree.refreshIntervalHandle(keepHandle)
        XCTAssertEqual(refreshed.id, keepHandle.id)
        XCTAssertNotEqual(refreshed.originalNodeIndex, keepHandle.originalNodeIndex)
        XCTAssertEqual(tree.getItem(refreshed), "keep")
    }

    func testIntervalHandle_worksAfterSyncTo() {
        let target = IntIntervalTree<String>(), source = IntIntervalTree<String>()
        let handle = source.addInterval("a", Interval(10, 20))
        target.syncTo(source)
        XCTAssertEqual(target.getItem(handle), "a")
        XCTAssertEqual(target.getInterval(handle), Interval(10, 20))
        source.updateItem(handle, "b")
        XCTAssertEqual(target.getItem(handle), "a")
        target.updateItem(handle, "c")
        XCTAssertEqual(target.getItem(handle), "c")
    }

    /// The start of an interval moves among many: detached and attached again, the tree stays whole.
    func testUpdate_movesStartsAmongManyNodes() {
        let tree = IntIntervalTree<Int>()
        let handles = (0..<50).map { tree.addInterval($0, Interval($0 * 10, $0 * 10 + 5)) }
        for (i, handle) in handles.enumerated() where i % 3 == 0 {
            XCTAssertTrue(tree.updateInterval(handle, Interval(1000 - i, 1003 - i)))
            verifyIntegrity(tree)
            XCTAssertEqual(tree.getInterval(handle), Interval(1000 - i, 1003 - i))
        }
    }
}
#endif
