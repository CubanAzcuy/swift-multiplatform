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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's SnapshotStateListTests.kt.
import Foundation
import XCTest
@testable import SwiftMultiplatformRuntime

final class SnapshotStateListTests: XCTestCase {
    private func numbers(_ n: Int) -> SnapshotStateList<Int> { SnapshotStateList(Array(0..<n)) }

    /// Kotlin runs the same changes on an ordinary list. A Swift array has no list iterator, so what it gave there is written out.
    private func validate(_ list: SnapshotStateList<Int>, gives result: [Int], line: UInt = #line, _ block: (SnapshotStateList<Int>) -> Void) {
        block(list)
        expected(result, list, line: line)
    }

    private func expected<A: Collection, B: Collection>(_ expected: A, _ actual: B, line: UInt = #line)
        where A.Element == Int, B.Element == Int {
        XCTAssertEqual(Array(expected), Array(actual), line: line)
    }

    /// The same change on an array's slice and on a list's view, then both whole and views are compared.
    private func onSubList(_ from: Int, _ to: Int, count: Int = 7, _ list: (SnapshotStateSubList<Int>) -> Void,
                           _ array: (inout [Int]) -> Void, line: UInt = #line) {
        let state = numbers(count)
        var normal = Array(0..<count)
        let view = state.subList(from, to)
        list(view)
        var part = Array(normal[from..<to])
        array(&part)
        normal.replaceSubrange(from..<to, with: part)
        expected(part, view, line: line)
        expected(normal, state, line: line)
    }

    func testCanCreateAStateList() {
        _ = SnapshotStateList<Any>()
    }

    func testCanCreateAStateListOfInts() {
        let list = mutableStateListOf(0, 1, 2, 3, 4)
        for (index, item) in list.enumerated() { XCTAssertEqual(index, item) }
    }

    func testValidateSize() {
        XCTAssertEqual(4, mutableStateListOf(0, 1, 2, 3).count)
    }

    func testValidateContains() {
        let list = mutableStateListOf(0, 1, 2, 3, 4)
        for i in 0...4 { XCTAssertTrue(list.contains(i)) }
        XCTAssertFalse(list.contains(5))
    }

    func testValidateContainsAll() {
        let list = mutableStateListOf(0, 1, 2, 3, 4)
        XCTAssertTrue(list.containsAll([1, 2, 3]))
        XCTAssertFalse(list.containsAll([0, 2, 3, 5]))
    }

    func testValidateGet() {
        let list = mutableStateListOf(0, 1, 2, 3)
        for i in 0...3 { XCTAssertEqual(i, list[i]) }
    }

    func testValidateIsEmpty() {
        XCTAssertFalse(mutableStateListOf(0, 1, 2).isEmpty)
        XCTAssertTrue(SnapshotStateList<Any>().isEmpty)
    }

    func testValidateIterator() {
        let list = mutableStateListOf(0, 1, 2, 3, 4)
        var next = 0
        for item in list {
            XCTAssertEqual(next, item)
            next += 1
        }
        XCTAssertEqual(5, next)
    }

    func testValidateIterator_previous_remove() {
        validate(mutableStateListOf(100), gives: []) { list in
            let iterator = list.listIterator(1)
            XCTAssertEqual(100, iterator.previous())
            iterator.remove()
        }
    }

    func testValidateLastIndexOf() {
        let list = mutableStateListOf(0, 1, 2, 3, 4, 0, 1, 2, 3, 4)
        for i in 0...4 { XCTAssertEqual(i + 5, list.lastIndex(of: i)) }
    }

    func testValidateListIterator() {
        let list = mutableStateListOf(0, 1, 2, 3, 4)
        let iterator = list.listIterator()
        for i in 0..<list.count {
            XCTAssertTrue(iterator.hasNext())
            XCTAssertEqual(i, list[iterator.nextIndex()])
            XCTAssertEqual(i, iterator.next())
        }
        XCTAssertFalse(iterator.hasNext())
        for i in 0..<list.count {
            XCTAssertTrue(iterator.hasPrevious())
            XCTAssertEqual(list.count - i - 1, list[iterator.previousIndex()])
            XCTAssertEqual(list.count - i - 1, iterator.previous())
        }
        XCTAssertFalse(iterator.hasPrevious())
    }

    func testValidateListIterator_add() {
        validate(mutableStateListOf(0, 1, 2, 3, 4, 5, 6), gives: [0, 1, 100, 101, 103, 2, 102, 3, 4, 5, 6]) { list in
            let iterator = list.listIterator()
            _ = iterator.next()
            _ = iterator.next()
            iterator.add(100)
            iterator.add(101)
            _ = iterator.next()
            iterator.add(102)
            _ = iterator.previous()
            _ = iterator.previous()
            iterator.add(103)
        }
    }

    func testValidateListIterator_mutationError_set() {
        validate(mutableStateListOf(0, 1, 2, 3, 4), gives: [100, 1, 101, 3, 4]) { list in
            let iterator = list.listIterator()
            _ = iterator.next()
            iterator.set(100)
            _ = iterator.next()
            _ = iterator.next()
            iterator.set(101)
        }
    }

    func testValidateListIterator_index() {
        let list = mutableStateListOf(0, 1, 2, 3, 4, 5)
        let iterator = list.listIterator(3)
        for i in 0..<3 {
            XCTAssertTrue(iterator.hasNext())
            XCTAssertEqual(i + 3, iterator.next())
        }
        XCTAssertFalse(iterator.hasNext())
    }

    func testValidate_subList() {
        expected([2, 3, 4], numbers(7).subList(2, 5))
    }

    func testValidate_subList_size() {
        let list = numbers(7)
        XCTAssertEqual(list.count, list.subList(0, list.count).count)
    }

    func testValidate_subList_contains() {
        let subList = numbers(7).subList(2, 5)
        for i in 0...6 { XCTAssertEqual((2...4).contains(i), subList.contains(i)) }
    }

    func testValidate_subList_containsAll() {
        let subList = numbers(7).subList(2, 5)
        XCTAssertTrue(subList.containsAll([2, 3, 4]))
        XCTAssertFalse(subList.containsAll([2, 3, 4, 5]))
    }

    func testValidate_subList_get() {
        let subList = numbers(7).subList(2, 5)
        for i in 0..<3 { XCTAssertEqual(i + 2, subList[i]) }
    }

    func testValidate_subList_indexOf() {
        let subList = numbers(7).subList(2, 5)
        for i in 0..<subList.count { XCTAssertEqual(i, subList.firstIndex(of: i + 2)) }
        XCTAssertNil(subList.firstIndex(of: 0))
        XCTAssertNil(subList.firstIndex(of: 5))
    }

    func testValidate_subList_add() {
        onSubList(2, 5, { $0.add(100) }, { $0.append(100) })
    }

    func testValidate_subList_add_index() {
        onSubList(2, 5, { $0.add(1, 100) }, { $0.insert(100, at: 1) })
    }

    func testValidate_subList_addAll() {
        onSubList(2, 5, { $0.addAll([100, 101, 102]) }, { $0.append(contentsOf: [100, 101, 102]) })
    }

    func testValidate_subList_addAll_index() {
        onSubList(2, 5, { $0.addAll(at: 1, [100, 101, 102]) }, { $0.insert(contentsOf: [100, 101, 102], at: 1) })
    }

    func testValidate_subList_clear() {
        onSubList(2, 5, { $0.clear() }, { $0.removeAll() })
    }

    func testValidate_subList_listIterator() {
        let subList = numbers(5).subList(1, 4)
        let iterator = subList.listIterator()
        for i in 0..<subList.count {
            XCTAssertTrue(iterator.hasNext())
            XCTAssertEqual(i + 1, subList[iterator.nextIndex()])
            XCTAssertEqual(i + 1, iterator.next())
        }
        XCTAssertFalse(iterator.hasNext())
        for i in 0..<subList.count {
            XCTAssertTrue(iterator.hasPrevious())
            let expectedIndex = subList.count - i - 1
            XCTAssertEqual(expectedIndex + 1, subList[iterator.previousIndex()])
            XCTAssertEqual(expectedIndex + 1, iterator.previous())
        }
        XCTAssertFalse(iterator.hasPrevious())
    }

    func testValidate_subList_remove() {
        onSubList(2, 5, { $0.remove(3) }, { $0.removeAll { $0 == 3 } })
    }

    func testValidate_subList_removeAll() {
        onSubList(2, 5, { $0.removeAll([2, 3]) }, { $0.removeAll { [2, 3].contains($0) } })
    }

    func testValidate_subList_removeAt() {
        onSubList(2, 5, { $0.remove(at: 1) }, { $0.remove(at: 1) })
    }

    func testValidate_subList_retainAll() {
        onSubList(1, 6, { $0.retainAll([2, 4, 6, 8]) }, { $0.removeAll { ![2, 4, 6, 8].contains($0) } })
    }

    func testValidate_subList_set() {
        onSubList(1, 6, { $0[1] = 100 }, { $0[1] = 100 })
    }

    func testValidate_subList_subList() {
        let list = numbers(7)
        let subList = list.subList(1, 6)
        let subListSubList = subList.subList(1, 3)
        expected([2, 3], subListSubList)
        expected([1, 2, 3, 4, 5], subList)
        expected(0..<7, list)
    }

    func testValidate_indexOf() {
        let list = mutableStateListOf(0, 1, 2, 3, 4, 5, 6, 7)
        for i in 0...7 { XCTAssertEqual(i, list.firstIndex(of: i)) }
        XCTAssertNil(list.firstIndex(of: 10))
    }

    func testCanModifyAStateList_add() {
        let list = mutableStateListOf(0, 1, 2)
        list.add(3)
        XCTAssertEqual(4, list.count)
        for (index, item) in list.enumerated() { XCTAssertEqual(index, item) }
    }

    func testCanModifyAStateList_addIndex() {
        let list = mutableStateListOf(0, 1, 2)
        list.add(0, 3)
        XCTAssertEqual(4, list.count)
        XCTAssertEqual(3, list[0])
    }

    func testCanRemoveFromAStateList() {
        let list = mutableStateListOf(0, 1, 2)
        list.remove(1)
        XCTAssertEqual(2, list.count)
        XCTAssertEqual(0, list[0])
        XCTAssertEqual(2, list[1])
    }

    func testTwoSnapshotsThatChangeAListConflict() {
        let list = mutableStateListOf(1)
        let a = takeMutableSnapshot(), b = takeMutableSnapshot()
        defer { a.dispose(); b.dispose() }
        a.enter { list.add(2) }
        b.enter { list.add(3) }
        XCTAssertTrue(a.apply().succeeded)
        XCTAssertFalse(b.apply().succeeded)
        XCTAssertEqual([1, 2], list.toList())
    }

    func testCanRemoveAllFromAStateList() {
        let list = mutableStateListOf(0, 1, 2, 3, 4, 5)
        list.removeAll([2, 4])
        expected([0, 1, 3, 5], list)
    }

    func testCanRemoveAtFromAStateList() {
        let list = mutableStateListOf(0, 1, 2, 3, 4, 5)
        list.remove(at: 2)
        expected([0, 1, 3, 4, 5], list)
    }

    func testCanRetainAllOfAStateList() {
        let list = numbers(7)
        list.retainAll([2, 4, 6, 8])
        expected([2, 4, 6], list)
    }

    func testCanSetAnElementOfAStateList() {
        let list = numbers(7)
        list[2] = 100
        expected([0, 1, 100, 3, 4, 5, 6], list)
    }

    func testCanCreateViaLambdaExtension() {
        let expectedList = mutableStateListOf(0, 1, 2, 3, 4)
        let actual = SnapshotStateList((0..<expectedList.count).map { $0 })
        expected(expectedList, actual)
    }

    func testStateListsCanBeSnapshot() {
        let original = [0, 1, 2, 3, 4, 5, 6]
        var mutableList = original
        let list = numbers(7)
        let snapshot = Snapshot.takeSnapshot()
        defer { expected(mutableList, list); snapshot.dispose() }
        list[1] = 100
        mutableList[1] = 100
        expected(mutableList, list)
        snapshot.enter { expected(original, list) }
    }

    func testConcurrentGlobalModification_add() {
        for _ in 0..<100 {
            let list = SnapshotStateList<Int>()
            DispatchQueue.concurrentPerform(iterations: 100) { list.add($0) }
            let values = Set(list.toList())
            for i in 0..<100 { XCTAssertTrue(values.contains(i)) }
        }
    }

    func testConcurrentGlobalModifications_addAll() {
        for _ in 0..<50 {
            let list = SnapshotStateList<Int>()
            DispatchQueue.concurrentPerform(iterations: 100) { index in
                list.addAll(at: 0, (0..<10).map { index * 100 + $0 })
            }
            let values = Set(list.toList())
            for index in 0..<100 { for i in 0..<10 { XCTAssertTrue(values.contains(index * 100 + i), "Missing \(index * 100 + i)") } }
        }
    }

    /// One thread writes, another goes on advancing the global snapshot.
    private func writingWhileApplying(_ times: Int, _ rounds: Int, _ change: @escaping ([SnapshotStateList<Int>], Int) -> Void,
                                      _ check: ([Int]) -> Void) {
        for _ in 0..<times {
            let lists = (0..<100).map { _ in SnapshotStateList<Int>() }
            let done = UnfairLock()
            var finished = false
            DispatchQueue.concurrentPerform(iterations: 2) { side in
                if side == 0 {
                    for round in 0..<rounds { change(lists, round) }
                    done.withLock { finished = true }
                } else {
                    while !done.withLock({ finished }) {
                        let snapshot = Snapshot.takeSnapshot()
                        snapshot.dispose()
                    }
                }
            }
            for list in lists { check(list.toList()) }
        }
    }

    func testConcurrentMixingWriteApply_add() {
        writingWhileApplying(10, 100, { lists, index in lists.forEach { $0.add(index) } }, { XCTAssertEqual(Array(0..<100), $0) })
    }

    func testConcurrentMixingWriteApply_addAll_clear() {
        let data = Array(0..<100)
        writingWhileApplying(10, 100, { lists, _ in lists.forEach { $0.addAll(data); $0.clear() } }, { XCTAssertTrue($0.isEmpty) })
    }

    func testConcurrentMixingWriteApply_addAll_removeRange() {
        let data = Array(0..<100)
        writingWhileApplying(4, 100, { lists, _ in lists.forEach { $0.addAll(data); $0.removeRange(0, data.count) } }, { XCTAssertTrue($0.isEmpty) })
    }

    func testModificationAcrossSnapshots() throws {
        let list = SnapshotStateList<Int>()
        for i in 0..<100 { try Snapshot.withMutableSnapshot { list.add(i) } }
        for i in 0..<100 { XCTAssertEqual(i, list[i]) }
    }

    func testCurrentValueOfTheList() throws {
        let list = SnapshotStateList<Int>()
        var lists: [[Int]] = []
        for i in 0..<100 {
            try Snapshot.withMutableSnapshot {
                list.add(i)
                lists.append(list.toList())
            }
        }
        for index in 0..<100 { XCTAssertEqual(Array(0...index), lists[index]) }
    }

    func testCanReverseTheList() {
        validate(numbers(100), gives: (0..<100).reversed()) { var list = $0; list.reverse() }
    }

    func testCanReverseUsingIterators() {
        let swapEnds: (SnapshotStateList<Int>) -> Void = { list in
            let forward = list.listIterator()
            let backward = list.listIterator(list.count)
            for _ in 0..<(list.count >> 1) {
                let forwardValue = forward.next()!
                let backwardValue = backward.previous()!
                backward.set(forwardValue)
                forward.set(backwardValue)
            }
        }
        validate(numbers(100), gives: (0..<100).reversed(), swapEnds)
        validate((0..<101).map { $0 }.toMutableStateList(), gives: (0..<101).reversed(), swapEnds)
    }

    func testCanIterateForwards() {
        validate(numbers(100), gives: Array(0..<100)) { list in
            let forward = list.listIterator()
            var next = 0, count = 0
            while forward.hasNext() {
                count += 1
                XCTAssertEqual(next, forward.next())
                next += 1
            }
            XCTAssertEqual(100, count)
        }
    }

    func testCanIterateBackwards() {
        validate(numbers(100), gives: Array(0..<100)) { list in
            let backward = list.listIterator(list.count)
            var next = 99, count = 0
            while backward.hasPrevious() {
                count += 1
                XCTAssertEqual(next, backward.previous())
                next -= 1
            }
            XCTAssertEqual(100, count)
        }
    }

    func testCanShuffleTheList() {
        var list = numbers(100)
        list.shuffle()
        XCTAssertEqual(100, Set(list.toList()).count)
    }

    func testCanSortTheList() {
        validate(numbers(100), gives: Array(0..<100)) { list in
            var shuffled = list                 // the same list
            shuffled.shuffle()
            XCTAssertNotEqual(list.toList(), Array(0..<100))
            list.sort()
        }
    }

    func testToStringOfSnapshotStateListDoesNotTriggerReadObserver() {
        let state = mutableStateListOf(0)
        let normalReads = readsOf { _ = state.values }
        XCTAssertEqual(1, normalReads)
        let toStringReads = readsOf { _ = state.description }
        XCTAssertEqual(0, toStringReads)
    }

    func testTestValueOfStateListToString() {
        let state = mutableStateListOf(0, 1, 2)
        XCTAssertEqual("SnapshotStateList(value=[0, 1, 2])@\(ObjectIdentifier(state).hashValue)", state.description)
    }

    func testTestWritingTheSameValueDoesNotChangeTheList() {
        let state = mutableStateListOf(0, 1, 2, 3)
        Snapshot.sendApplyNotifications()
        var modified = Set<ObjectIdentifier>()
        let handle = Snapshot.registerApplyObserver { set, _ in modified.formUnion(set) }
        for i in 0..<4 { state[i] = i }
        Snapshot.sendApplyNotifications()
        handle.dispose()
        XCTAssertTrue(modified.isEmpty)
    }

    func testStateList_forEach_singleRead() {
        let list = mutableStateListOf(0, 1, 2, 3)
        var count = 0, readCount = 0
        let snapshot = Snapshot.takeSnapshot { _ in readCount += 1 }
        snapshot.enter { list.forEach { _ in count += 1 } }
        snapshot.dispose()
        XCTAssertEqual(list.count, count)
        XCTAssertEqual(1, readCount)
    }
}

// Left out: validateGet_IndexOutOfBound, validate_subList_get_outOfRange, validateIterator_remove,
// validate_subList_listIterator_add/remove/set and validate_subList_concurrentChanges expect an exception. Here an index out of
// bounds and a changed list are preconditions that stop the process, and a view's iterator has no add, remove or set at all.
