/*
 * Copyright 2019 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's composer/gapbuffer/SlotTableTests.kt, against our
// table, which has no reader or writer: the composer only reads it, and `SlotWriter` applies a pass's edits to it. Here are the tests of
// what the table itself promises (inserts, removes, moves and the anchors through them). Not translated: the rest, which test Google's
// SlotReader and SlotWriter operations; that behaviour is covered only through compositions.
import XCTest
@testable import SwiftMultiplatformRuntime

private let treeRoot = 0

/// A root group (key `treeRoot`) with the groups `keys` in it.
private func testSlots(_ keys: [Int]) -> SlotTable {
    let t = SlotTable()
    t.insertGroup(at: 0, key: treeRoot, objectKey: nil, flags: [])
    for (i, key) in keys.enumerated() { t.insertGroup(at: 1 + i, key: key, objectKey: nil, flags: []) }
    t.resize([0], groups: keys.count, data: 0, nodes: 0)
    return t
}

private func testSlotsNumbered() -> SlotTable { testSlots(Array(0..<100)) }

private extension SlotTable {
    /// The keys of the root's children.
    var childKeys: [Int] {
        var result: [Int] = [], g = 1
        while g < groupsCount { result.append(keys[g]); g += sizes[g] }
        return result
    }

    /// Inserts an empty group into the root, in front of the group at `g`.
    func insertChild(at g: Int, key: Int) {
        shiftAnchors(from: g, by: 1)
        insertGroup(at: g, key: key, objectKey: nil, flags: [])
        resize([0], groups: 1, data: 0, nodes: 0)
    }

    /// Removes `n` childless groups of the root from `g` on.
    func removeChildren(at g: Int, count n: Int) {
        removeGroups(at: g, count: n, dataAt: 0, dataCount: 0)
        resize([0], groups: -n, data: 0, nodes: 0)
    }
}

final class SlotTableTests: XCTestCase {
    func testExtractAndInsertKeepSlotsAndAnchors() {
        let t = testSlots([1, 2, 3])
        for (g, v) in [(1, "a"), (2, "b"), (3, "c")] {
            t.slots.insert(v, at: g - 1)
            t.dataCounts[g] = 1
            t.dataSizes[g] = 1
            t.resize([0], groups: 0, data: 1, nodes: 0)
        }
        let anchor = t.anchor(at: 2)
        let sub = t.extract(2, 1, dataAt: 1, dataCount: 1)
        t.resize([0], groups: -1, data: -1, nodes: 0)
        t.insertSubtree(at: 3, dataAt: 2, sub)
        t.resize([0], groups: 1, data: 1, nodes: 0)
        t.validate()
        XCTAssertEqual([1, 3, 2], t.childKeys)
        XCTAssertEqual(["a", "c", "b"], t.slots.map { $0 as? String })
        XCTAssertEqual(3, anchor.location)
    }

    func testCanCreate() {
        _ = SlotTable()
    }

    func testIsEmpty() {
        let slots = SlotTable()
        XCTAssertEqual(0, slots.groupsCount)
        slots.insertGroup(at: 0, key: treeRoot, objectKey: nil, flags: [])
        XCTAssertEqual(1, slots.groupsCount)
    }

    func testValidateSlots() {
        let slots = testSlotsNumbered()
        slots.validate()
        XCTAssertEqual(Array(0..<100), slots.childKeys)
    }

    func testInsertAtTheStart() {
        let slots = testSlotsNumbered()
        slots.insertChild(at: 1, key: -100)
        slots.validate()
        XCTAssertEqual([-100] + Array(0..<100), slots.childKeys)
    }

    func testInsertAtTheEnd() {
        let slots = testSlotsNumbered()
        slots.insertChild(at: 101, key: -100)
        slots.validate()
        XCTAssertEqual(Array(0..<100) + [-100], slots.childKeys)
    }

    func testInsertInTheMiddle() {
        let slots = testSlotsNumbered()
        slots.insertChild(at: 51, key: -100)
        slots.validate()
        XCTAssertEqual(Array(0..<50) + [-100] + Array(50..<100), slots.childKeys)
    }

    func testRemoveAtTheStart() {
        let slots = testSlotsNumbered()
        slots.removeChildren(at: 1, count: 50)
        slots.validate()
        XCTAssertEqual(Array(50..<100), slots.childKeys)
    }

    func testRemoveAtTheEnd() {
        let slots = testSlotsNumbered()
        slots.removeChildren(at: 51, count: 50)
        slots.validate()
        XCTAssertEqual(Array(0..<50), slots.childKeys)
    }

    func testRemoveInTheMiddle() {
        let slots = testSlotsNumbered()
        slots.removeChildren(at: 26, count: 50)
        slots.validate()
        XCTAssertEqual(Array(0..<25) + Array(75..<100), slots.childKeys)
    }

    func testRemoveTwoSlices() {
        let slots = testSlotsNumbered()
        slots.removeChildren(at: 41, count: 10)
        slots.removeChildren(at: 61, count: 10)
        slots.validate()
        XCTAssertEqual(Array(0..<40) + Array(50..<70) + Array(80..<100), slots.childKeys)
    }

    func testAllocateAnchors() {
        let slots = testSlotsNumbered()
        let anchors = (1...7).map { slots.anchor(at: 1 + $0 * 10) }
        for (index, anchor) in anchors.enumerated() { XCTAssertEqual((index + 1) * 10, slots.keys[anchor.location]) }
    }

    func testAnchorsTrackInserts() {
        let slots = testSlotsNumbered()
        let anchors = (1...7).map { slots.anchor(at: 1 + $0 * 10) }
        for it in 0..<30 { slots.insertChild(at: 42 + it, key: -100 - it) }
        slots.validate()
        for index in 1...7 { XCTAssertEqual(index * 10, slots.keys[anchors[index - 1].location]) }
    }

    func testAnchorTracksExactRemovesUpwards() {
        let slots = testSlotsNumbered()
        let anchors = (1...7).map { slots.anchor(at: $0 * 10 + 1) }
        var at = 2
        for index in 1...7 {
            at += 9
            slots.removeChildren(at: at, count: 1)
            XCTAssertFalse(anchors[index - 1].isValid)
        }
        slots.validate()
    }

    func testAnchorTrackRemoves() {
        let slots = testSlotsNumbered()
        let anchors = (1...7).map { slots.anchor(at: $0 * 10 + 1) }
        slots.removeChildren(at: 41, count: 20)
        slots.validate()
        for index in 1...7 {
            let anchor = anchors[index - 1]
            if (40..<60).contains(index * 10) { XCTAssertFalse(anchor.isValid) }
            else { XCTAssertEqual(index * 10, slots.keys[anchor.location]) }
        }
    }

    func testAnchorMoves() {
        // Seven groups in the root, each with one group (key: its own times 100) in it, which the anchors are on.
        let slots = testSlots([])
        for i in 0..<7 {
            slots.insertGroup(at: 1 + i * 2, key: i + 1, objectKey: nil, flags: [])
            slots.insertGroup(at: 2 + i * 2, key: (i + 1) * 100, objectKey: nil, flags: [])
            slots.resize([1 + i * 2], groups: 1, data: 0, nodes: 0)
            slots.resize([0], groups: 2, data: 0, nodes: 0)
        }
        let anchors = (0..<7).map { (slots.anchor(at: 2 + $0 * 2), ($0 + 1) * 100) }

        func validate() {
            slots.validate()
            slots.settleAnchors()
            for (anchor, key) in anchors { XCTAssertEqual(key, slots.keys[anchor.location]) }
        }
        func move(child from: Int, before to: Int) { slots.moveGroup(from: 1 + from * 2, to: 1 + to * 2, dataFrom: 0, dataTo: 0) }

        validate()
        move(child: 5, before: 1)
        move(child: 4, before: 3)
        move(child: 5, before: 4)
        XCTAssertEqual([1, 6, 2, 4, 5, 3, 7], slots.childKeys)
        validate()
    }

    private func assertRemovingDuplicateAnchors(at: Int, count: Int, line: UInt = #line) {
        let slots = testSlotsNumbered()
        let anchors = (0..<10).map { _ in slots.anchor(at: 30) }
        slots.removeChildren(at: at, count: count)
        for anchor in anchors { XCTAssertFalse(anchor.isValid, line: line) }
    }

    func testRemovingDuplicateAnchorsMidRange() { assertRemovingDuplicateAnchors(at: 21, count: 20) }
    func testRemovingDuplicateAnchorsStartRange() { assertRemovingDuplicateAnchors(at: 30, count: 30) }
    func testRemovingDuplicateAnchorsEndRange() { assertRemovingDuplicateAnchors(at: 20, count: 11) }

    func testDuplicateAnchorIdentity() {
        let slots = testSlotsNumbered()
        let anchors = (0..<10).map { slots.anchor(at: $0 * 5) }
        for (index, anchor) in anchors.enumerated() { XCTAssertTrue(anchor === slots.anchor(at: index * 5)) }
    }
}
