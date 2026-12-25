/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's tooling/CompositionDataTests.kt. Google writes the
// tables with its SlotWriter; here they are composed. Left out:
// - writeDuringIterationCausesException, iterationDuringWriteCausesException: `compositionGroups` is an array taken from the table when
//   asked, so there is no iteration that a write could break.
// - canFindAGrouplessCallGroupInCompositionData, canFindANestedGrouplessCallGroup: our table records no calls without a group.
import XCTest
@testable import SwiftMultiplatformRuntime

/// A group of its own with the values `slots`, around `content`.
private func group(_ key: Int, _ slots: [Int] = [], _ content: () -> Void = {}) {
    let c = Composer.current!
    c.startGroup(key)
    for value in slots { _ = c.changed(value) }
    content()
    c.endGroup()
}

private func findAll(_ data: any CompositionData, _ predicate: (CompositionGroup) -> Bool) -> [CompositionGroup] {
    var result: [CompositionGroup] = []
    func findIn(_ data: CompositionGroup) {
        if predicate(data) { result.append(data) }
        for group in data.compositionGroups { findIn(group) }
    }
    for group in data.compositionGroups { findIn(group) }
    return result
}

final class CompositionDataTests: CompositionTestCase {
    private func composed(_ content: @escaping () -> Void) -> any CompositionData {
        composition.setContent(content)
        return composition
    }

    /// The group with `key`, wherever it is (a composition has groups of its own around the content's).
    private func find(_ data: any CompositionData, key: Int) -> CompositionGroup? {
        findAll(data) { $0.key == key }.first
    }

    func testCanGetCompositionDataFromSlotTable() {
        XCTAssertTrue(composition.compositionGroups.isEmpty)
    }

    func testCanIterateASlotTable() {
        let data = composed {
            group(9001) {
                for i in 1...5 {
                    group(i * 10, (1...i).map { i * 100 + $0 })
                }
            }
        }

        var list: [Int] = []
        func iterate(_ compositionData: any CompositionData) {
            for group in compositionData.compositionGroups {
                list.append(group.key)
                for data in group.data { list.append(data as! Int) }
                iterate(group)
            }
        }

        guard let top = find(data, key: 9001) else { return XCTFail() }
        list.append(1)
        iterate(top)

        XCTAssertEqual([1, 10, 101, 20, 201, 202, 30, 301, 302, 303, 40, 401, 402, 403, 404, 50, 501, 502, 503, 504, 505], list)
    }

    func testCanFindNodes() {
        let letters = (0..<26).map { String(UnicodeScalar(UInt8(65 + $0))) }
        func emit(_ a: [String]) {
            if !a.isEmpty {
                group(1) {
                    let mid = (a.count - 1) / 2 + 1
                    ComposeNode(factory: { View(a[0]) }, update: { _ in })
                    if mid > 1 { emit(Array(a[1..<mid])) }
                    if mid < a.count { emit(Array(a[mid...])) }
                }
            }
        }
        let data = composed { emit(letters) }

        var collected: [String] = []
        func collect(_ data: any CompositionData) {
            for group in data.compositionGroups {
                if let node = group.node as? View { collected.append(node.name) }
                collect(group)
            }
        }

        collect(data)

        XCTAssertEqual(letters, collected)
    }

    func testCanFindSourceInfo() {
        // Source information is by group key here, so each gets a key of its own.
        var next = 0
        func named(_ content: () -> Void) {
            let key = 7_700_000 + next
            registerSourceInformation(key, "\(next)")
            next += 1
            group(key, [], content)
        }
        func emit(_ depth: Int) {
            if depth == 0 {
                named {}
            } else {
                let content = { emit(depth - 1); emit(depth - 1) }
                if depth == 2 { named(content) } else { group(depth, [], content) }
            }
        }
        let data = composed { emit(5) }

        let collected = findAll(data) { ($0.key >= 7_700_000) && $0.sourceInfo != nil }.compactMap(\.sourceInfo)

        XCTAssertEqual((0..<40).map(String.init), collected)
    }

    private func composedChildren() -> any CompositionData {
        composed { group(9002) { for index in 0..<10 { group(100 + index) } } }
    }

    func testCanFindAGroupInCompositionData() {
        let data = composedChildren()

        guard let identity = find(data, key: 9002)?.compositionGroups.dropFirst(5).first?.identity else { return XCTFail() }
        XCTAssertTrue(identity === data.find(identity)?.identity)
    }

    func testGroupsCreatedCanCompareEqual() {
        let data = composedChildren()

        let firstIteration = findAll(data) { _ in true }
        let secondIteration = findAll(data) { _ in true }

        XCTAssertEqual(firstIteration.count, secondIteration.count)
        for (first, second) in zip(firstIteration, secondIteration) {
            XCTAssertTrue(first == second)
            XCTAssertTrue(first.hashValue == second.hashValue)
        }
    }
}
