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
// Modified for SwiftMultiplatform: translated to Swift (XCTest); seeded random numbers of our own.

#if canImport(UIKit) || os(Android) || os(Linux)
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

final class IntIntervalTreeMapTests: XCTestCase {
    private typealias R = IntervalRange

    private func tree(_ ranges: (String, Int, Int)...) -> IntIntervalTree<String> {
        let tree = IntIntervalTree<String>()
        for (item, start, end) in ranges { tree.addIntervalAndVerifyIntegrity(item, start, end) }
        return tree
    }

    private func moved(_ interval: Interval, _ start: Int, _ end: Int) -> Interval {
        Interval(start, end, interval.flag1, interval.flag2)
    }

    private func check(_ tree: IntIntervalTree<String>, _ expected: [R<String>], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(tree.getAllStyles(), expected, file: file, line: line)
        verifyIntegrity(tree, file: file, line: line)
    }

    func testMapIntervals_basic() {
        let tree = tree(("a", 0, 5), ("b", 10, 15), ("c", 20, 30), ("d", 30, 35))
        tree.mapIntervals(10, 25) { i in
            moved(i, i.start >= 10 && i.start < 25 ? i.start + 5 : i.start, i.end >= 10 && i.end < 25 ? i.end + 5 : i.end)
        }
        check(tree, [R("a", 0, 5), R("b", 15, 20), R("c", 25, 30), R("d", 30, 35)])
    }

    func testMapIntervals_removeCollapsed() {
        let tree = tree(("a", 0, 10), ("b", 10, 20), ("c", 20, 30))
        tree.mapIntervals(10, 20) { i in moved(i, i.start, i.end == 20 ? 10 : i.end) }
        check(tree, [R("a", 0, 10), R("c", 20, 30)])
    }

    func testMapIntervals_reorderNodes() {
        let tree = tree(("a", 0, 10), ("b", 10, 20), ("c", 20, 30), ("d", 30, 40))
        tree.mapIntervals(10, 40) { i in moved(i, i.start == 20 ? 5 : i.start, i.end == 30 ? 15 : i.end) }
        check(tree, [R("a", 0, 10), R("b", 10, 20), R("c", 5, 15), R("d", 30, 40)])
    }

    func testMapIntervals_reverseNodeOrder() {
        let tree = tree(("a", 0, 5), ("b", 10, 15), ("c", 20, 25), ("d", 30, 35), ("e", 40, 45))
        tree.mapIntervals(0, 40) { i in moved(i, 40 - i.start, 40 - i.start + 5) }
        check(tree, [R("a", 40, 45), R("b", 30, 35), R("c", 20, 25), R("d", 10, 15), R("e", 0, 5)])
    }

    func testMapIntervals_multipleNodesReorderAndCollapse() {
        let tree = tree(("a", 10, 20), ("b", 20, 30), ("c", 30, 40), ("d", 40, 50), ("e", 50, 60))
        tree.mapIntervals(20, 50) { i in
            switch i.start {
            case 20: return moved(i, 20, 20)   // Collapse "b"
            case 30: return moved(i, 60, 70)   // Move "c" after "e"
            case 40: return moved(i, 0, 5)     // Move "d" before "a"
            default: return i
            }
        }
        check(tree, [R("a", 10, 20), R("c", 60, 70), R("d", 0, 5), R("e", 50, 60)])
    }

    func testMapIntervals_protectsUnmappedNodesOutsideBounds() {
        let tree = tree(("unmapped_left", 0, 5), ("mapped_jump_left", 10, 20), ("unmapped_middle", 25, 30),
                        ("mapped_jump_right", 35, 45), ("unmapped_right", 50, 55))
        tree.mapIntervals(10, 20) { i in moved(i, 2, 8) }
        tree.mapIntervals(35, 45) { i in moved(i, 60, 70) }
        check(tree, [R("unmapped_left", 0, 5), R("mapped_jump_left", 2, 8), R("unmapped_middle", 25, 30),
                     R("mapped_jump_right", 60, 70), R("unmapped_right", 50, 55)])
    }

    func testMapIntervals_boundaryNode_movesToExtremeLeft() {
        let tree = tree(("a", 10, 15), ("b", 15, 25), ("c", 22, 28), ("d", 25, 35), ("e", 40, 45))
        tree.mapIntervals(20, 30) { i in moved(i, i.start == 15 ? 0 : i.start, i.start == 15 ? 5 : i.end) }
        check(tree, [R("a", 10, 15), R("b", 0, 5), R("c", 22, 28), R("d", 25, 35), R("e", 40, 45)])
    }

    func testMapIntervals_boundaryNode_movesToExtremeRight() {
        let tree = tree(("a", 10, 15), ("b", 15, 25), ("c", 22, 28), ("d", 25, 35), ("e", 40, 45))
        tree.mapIntervals(20, 30) { i in moved(i, i.start == 15 ? 50 : i.start, i.start == 15 ? 60 : i.end) }
        check(tree, [R("a", 10, 15), R("b", 50, 60), R("c", 22, 28), R("d", 25, 35), R("e", 40, 45)])
    }

    func testMapIntervals_updatesFlags() {
        let tree = IntIntervalTree<String>()
        _ = tree.addInterval("a", Interval(0, 10, false, false))
        _ = tree.addInterval("b", Interval(10, 20, true, false))
        _ = tree.addInterval("c", Interval(20, 30, false, true))
        _ = tree.addInterval("d", Interval(30, 40, true, true))
        verifyIntegrity(tree)
        tree.mapIntervals(0, 40) { i in Interval(i.start, i.end, !i.flag1, !i.flag2) }
        var result: [Interval] = []
        tree.forAllIntervals { _, interval in result.append(interval) }
        XCTAssertEqual(result, [Interval(0, 10, true, true), Interval(10, 20, false, true),
                                Interval(20, 30, true, false), Interval(30, 40, false, false)])
        verifyIntegrity(tree)
    }

    func testMapIntervals_inPlaceUpdate() {
        let tree = tree(("a", 10, 20), ("b", 20, 30), ("c", 30, 40))
        tree.mapIntervals(0, 50) { i in moved(i, i.start + 1, i.end + 1) }
        check(tree, [R("a", 11, 21), R("b", 21, 31), R("c", 31, 41)])
    }

    func testStressTest_mapIntervals() {
        var random = TreeTestRandom(42)
        let tree = IntIntervalTree<String>()
        let reference = ReferenceIntervalBuffer<String>()

        // 1. Initial Insertions
        for i in 0..<1000 {
            let start = random.nextInt(0, 1000)
            let end = start + random.nextInt(1, 100)
            tree.addIntervalAndVerifyIntegrity("item_\(i)", start, end)
            reference.addInterval("item_\(i)", start, end)
        }

        // 2. Perform a series of randomized mapIntervals operations
        for _ in 0..<5000 {
            let mapStart = random.nextInt(0, 1000)
            let mapEnd = mapStart + random.nextInt(10, 200)

            // Pre-generate a random mapping for all intervals overlapping the map region, so that both trees get the same.
            var mappingDict: [[Int]: (Int, Int)] = [:]
            for (_, intervalStart, intervalEnd) in reference.intervals where mapStart <= intervalEnd && mapEnd >= intervalStart {
                if mappingDict[[intervalStart, intervalEnd]] != nil { continue }
                var newStart = intervalStart, newEnd = intervalEnd
                switch random.nextInt(4) {
                case 0: let shift = random.nextInt(1, 50); newStart -= shift; newEnd -= shift    // Shift left
                case 1: let shift = random.nextInt(1, 50); newStart += shift; newEnd += shift    // Shift right
                case 2: newStart -= random.nextInt(1, 20); newEnd += random.nextInt(1, 20)       // Expand
                default: newEnd = newStart                                                       // Collapse
                }
                mappingDict[[intervalStart, intervalEnd]] = (newStart, newEnd)
            }

            let mapper: (Interval) -> Interval = { interval in
                guard let (s, e) = mappingDict[[interval.start, interval.end]] else { return interval }
                return Interval(s, e)
            }
            tree.mapIntervals(mapStart, mapEnd, mapper)
            reference.mapIntervals(mapStart, mapEnd, mapper)
            verifyIntegrity(tree)
            XCTAssertEqual(tree.getAllStyles(), reference.getAllStyles())
        }
    }
}
#endif
