/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's AbstractApplierTest.kt. Left out:
// - upFromRootThrows: `up()` from the root stops the program (`precondition`), which Swift cannot catch.
import XCTest
@testable import SwiftMultiplatformRuntime

private final class ApplierNode {
    let name: String
    var children: [ApplierNode] = []
    init(_ name: String) { self.name = name }
}

private final class NodeApplier: AbstractApplier<ApplierNode> {
    override func insertTopDown(index: Int, instance: ApplierNode) { current.children.insert(instance, at: index) }
    override func insertBottomUp(index: Int, instance: ApplierNode) {}
    override func remove(index: Int, count: Int) { remove(&current.children, index: index, count: count) }
    override func move(from: Int, to: Int, count: Int) { move(&current.children, from: from, to: to, count: count) }
    override func onClear() { current.children.removeAll() }
}

final class AbstractApplierTest: XCTestCase {
    private let root = ApplierNode("Root")
    private lazy var applier = NodeApplier(root: root)

    private func assertChildren(_ expected: [ApplierNode], line: UInt = #line) {
        XCTAssertEqual(expected.map(\.name), root.children.map(\.name), line: line)
    }

    private func inserted(_ names: String...) -> [ApplierNode] {
        let nodes = names.map(ApplierNode.init)
        for (index, node) in nodes.enumerated() { applier.insertTopDown(index: index, instance: node) }
        return nodes
    }

    func testDownGoesDown() {
        let one = ApplierNode("one")
        applier.insertTopDown(index: 0, instance: one)
        applier.down(one)
        XCTAssertTrue(one === applier.current)

        let two = ApplierNode("two")
        applier.insertTopDown(index: 0, instance: two)
        applier.down(two)
        XCTAssertTrue(two === applier.current)
    }

    func testUpGoesUp() {
        let one = ApplierNode("one")
        applier.insertTopDown(index: 0, instance: one)
        applier.down(one)
        let two = ApplierNode("two")
        applier.insertTopDown(index: 0, instance: two)
        applier.down(two)

        applier.up()
        XCTAssertTrue(one === applier.current)
        applier.up()
        XCTAssertTrue(root === applier.current)
    }

    func testClearClearsAndPointsToRoot() {
        let child = ApplierNode("child")
        applier.insertTopDown(index: 0, instance: child)
        applier.down(child)

        applier.clear()
        XCTAssertTrue(root === applier.current)
        assertChildren([])
    }

    func testRemoveSingle() {
        let n = inserted("one", "two", "three", "four")
        applier.remove(index: 1, count: 1) // Middle
        assertChildren([n[0], n[2], n[3]])
        applier.remove(index: 2, count: 1) // End
        assertChildren([n[0], n[2]])
        applier.remove(index: 0, count: 1) // Start
        assertChildren([n[2]])
    }

    func testRemoveMultiple() {
        let n = inserted("one", "two", "three", "four", "five", "six", "seven")
        applier.remove(index: 2, count: 2) // Middle
        assertChildren([n[0], n[1], n[4], n[5], n[6]])
        applier.remove(index: 3, count: 2) // End
        assertChildren([n[0], n[1], n[4]])
        applier.remove(index: 0, count: 2) // Start
        assertChildren([n[4]])
    }

    func testMoveSingleHigher() {
        let n = inserted("one", "two", "three")
        applier.move(from: 0, to: 3, count: 1)
        assertChildren([n[1], n[2], n[0]])

        applier.move(from: 0, to: 1, count: 1)
        assertChildren([n[2], n[1], n[0]])
        applier.move(from: 1, to: 2, count: 1)
        assertChildren([n[2], n[0], n[1]])
    }

    func testMoveSingleLower() {
        let n = inserted("one", "two", "three")
        applier.move(from: 2, to: 0, count: 1)
        assertChildren([n[2], n[0], n[1]])

        applier.move(from: 1, to: 2, count: 1)
        assertChildren([n[2], n[1], n[0]])
        applier.move(from: 0, to: 1, count: 1)
        assertChildren([n[1], n[2], n[0]])
    }

    func testMoveMultipleHigher() {
        let n = inserted("one", "two", "three", "four")
        applier.move(from: 0, to: 4, count: 2)
        assertChildren([n[2], n[3], n[0], n[1]])
    }

    func testMoveMultipleLower() {
        let n = inserted("one", "two", "three", "four")
        applier.move(from: 2, to: 0, count: 2)
        assertChildren([n[2], n[3], n[0], n[1]])
    }
}
