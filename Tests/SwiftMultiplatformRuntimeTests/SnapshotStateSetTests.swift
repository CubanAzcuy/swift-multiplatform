/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift (XCTest); no iterator that removes; concurrency with concurrentPerform; tests of our own at the end.

import Foundation
import XCTest
@testable import SwiftMultiplatformRuntime

final class SnapshotStateSetTests: XCTestCase {
    func testCanCreateAStateSet() {
        XCTAssertTrue(SnapshotStateSet<AnyHashable>().isEmpty)
    }

    func testCanCreateAStateSetOfInts() {
        let set = mutableStateSetOf(0, 1, 2, 3, 4)
        for (index, item) in set.enumerated() { XCTAssertEqual(index, item) }
    }

    func testValidateSize() {
        XCTAssertEqual(4, mutableStateSetOf(0, 1, 2, 3).count)
    }

    func testValidateContains() {
        let set = mutableStateSetOf(0, 1, 2, 3, 4)
        for i in 0...4 { XCTAssertTrue(set.contains(i)) }
        XCTAssertFalse(set.contains(5))
    }

    func testValidateContainsAll() {
        let set = mutableStateSetOf(0, 1, 2, 3, 4)
        XCTAssertTrue(set.containsAll([1, 2, 3]))
        XCTAssertFalse(set.containsAll([0, 2, 3, 5]))
    }

    func testValidateIsEmpty() {
        XCTAssertFalse(mutableStateSetOf(0, 1, 2).isEmpty)
        XCTAssertTrue((mutableStateSetOf() as SnapshotStateSet<AnyHashable>).isEmpty)
    }

    func testValidateIterator() {
        let set = mutableStateSetOf(0, 1, 2, 3, 4)
        var expected = 0
        for item in set {
            XCTAssertEqual(expected, item)
            expected += 1
        }
        XCTAssertEqual(5, expected)
    }

    func testValidateIterator_ordered() {
        XCTAssertEqual([0, 1, 2, 3, 4], Array(mutableStateSetOf(0, 1, 2, 3, 4)))
    }

    func testValidateIterator_orderedAfterRemove() {
        let set = mutableStateSetOf(0, 1, 2, 3, 4)
        set.remove(2)
        XCTAssertEqual([0, 1, 3, 4], Array(set))
    }

    func testCanRemoveFromAStateSet() {
        let set = mutableStateSetOf(0, 1, 2)
        set.remove(1)
        XCTAssertEqual(2, set.count)
        XCTAssertTrue(set.contains(0))
        XCTAssertTrue(set.contains(2))
    }

    /// The ordered set the state set is compared with.
    private func expected(_ expected: [Int], _ actual: SnapshotStateSet<Int>, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(expected.count, actual.count, file: file, line: line)
        XCTAssertEqual(expected, Array(actual), file: file, line: line)
    }

    func testCanRemoveAllFromAStateSet() {
        let set = mutableStateSetOf(0, 1, 2, 3, 4, 5)
        set.removeAll([2, 4])
        expected([0, 1, 3, 5], set)
    }

    func testCanRetainAllOfAStateSet() {
        let set = mutableStateSetOf(0, 1, 2, 3, 4, 5, 6)
        set.retainAll([2, 4, 6, 8])
        expected([2, 4, 6], set)
    }

    func testStateSetsCanBeSnapshot() {
        let original = [0, 1, 2, 3, 4, 5, 6]
        let set = mutableStateSetOf(0, 1, 2, 3, 4, 5, 6)
        let snapshot = Snapshot.takeSnapshot()
        defer { snapshot.dispose() }
        set.remove(0)
        expected(Array(original.dropFirst()), set)
        snapshot.enter { expected(original, set) }
        expected(Array(original.dropFirst()), set)
    }

    func testConcurrentGlobalModification_add() {
        for _ in 0..<100 {
            let set: SnapshotStateSet<Int> = mutableStateSetOf()
            DispatchQueue.concurrentPerform(iterations: 100) { set.insert($0) }
            for i in 0..<100 { XCTAssertTrue(set.contains(i)) }
        }
    }

    func testConcurrentGlobalModification_remove() {
        for _ in 0..<100 {
            let set: SnapshotStateSet<Int> = mutableStateSetOf()
            for i in 0..<100 { set.insert(i) }
            DispatchQueue.concurrentPerform(iterations: 100) { set.remove($0) }
            for i in 0..<100 { XCTAssertFalse(set.contains(i)) }
        }
    }

    func testConcurrentInsertOfOneMemberSucceedsOnce() {
        for _ in 0..<200 {
            let set: SnapshotStateSet<Int> = mutableStateSetOf()
            let lock = NSLock()
            var won = 0
            DispatchQueue.concurrentPerform(iterations: 16) { _ in
                if set.insert(1) { lock.lock(); won += 1; lock.unlock() }
            }
            XCTAssertEqual(1, won)
        }
    }

    func testToggle() {
        let set: SnapshotStateSet<Int> = mutableStateSetOf(1)
        set.toggle(1)
        XCTAssertFalse(set.contains(1))
        set.toggle(1)
        XCTAssertTrue(set.contains(1))
        // An even number of toggles from many threads leaves it as it was: none may be lost.
        DispatchQueue.concurrentPerform(iterations: 200) { _ in set.toggle(2) }
        XCTAssertFalse(set.contains(2))
    }

    func testConcurrentMixingWriteApply_add() {
        for _ in 0..<10 {
            let sets = (0..<100).map { _ -> SnapshotStateSet<Int> in mutableStateSetOf() }
            DispatchQueue.concurrentPerform(iterations: 2) { task in
                for index in 0..<100 {
                    if task == 0 { for set in sets { set.insert(index) } } else { Snapshot.sendApplyNotifications() }
                }
            }
            for set in sets { XCTAssertEqual(Array(0..<100), set.sorted()) }
        }
        // Should only get here if the above doesn't deadlock.
    }

    private func observeGlobalChanges(_ block: () -> Void) -> Set<ObjectIdentifier> {
        Snapshot.sendApplyNotifications()
        var result = Set<ObjectIdentifier>()
        let handle = Snapshot.registerApplyObserver { result.formUnion($0) }
        block()
        Snapshot.sendApplyNotifications()
        handle.dispose()
        return result
    }

    func testWritingANewValueDoesObserveChange() {
        let state = mutableStateSetOf(0, 1, 2)
        let modified = observeGlobalChanges { for i in 0..<4 { state.insert(i) } }
        XCTAssertEqual(modified.count, 1)
        XCTAssertEqual(modified.first, ObjectIdentifier(state))
    }

    func testWritingTheSameValueDoesNotChangeTheSet() {
        let state = mutableStateSetOf(0, 1, 2, 3)
        let modified = observeGlobalChanges { for i in 0..<4 { state.insert(i) } }
        XCTAssertTrue(modified.isEmpty)
    }

    private func readsOf(_ block: () -> Void) -> Int {
        var reads = 0
        Snapshot.observeReads({ _ in reads += 1 }, block)
        return reads
    }

    func testToStringOfSnapshotStateSetDoesNotTriggerReadObserver() {
        let state = mutableStateSetOf(0)
        XCTAssertEqual(1, readsOf { _ = state.count })
        XCTAssertEqual(0, readsOf { _ = state.description })
    }

    func testValueOfStateSetToString() {
        let state = mutableStateSetOf(0, 1, 2)
        XCTAssertEqual("SnapshotStateSet(value=[0, 1, 2])@\(ObjectIdentifier(state).hashValue)", state.description)
    }

    // Our own: the order through holes, packing, addAll, a snapshot's copy and the saved value.

    func testOwn_orderAsAnOrderedArray() {
        var seed: UInt64 = 11
        func random(_ n: Int) -> Int { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Int(seed >> 33) % n }
        let set: SnapshotStateSet<Int> = mutableStateSetOf()
        var model: [Int] = []
        for _ in 0..<20_000 {
            let e = random(50)
            switch random(8) {
            case 0, 1: XCTAssertEqual(set.insert(e), !model.contains(e)); if !model.contains(e) { model.append(e) }
            case 2, 3: XCTAssertEqual(set.remove(e), model.contains(e) ? e : nil); model.removeAll { $0 == e }
            case 4:
                let some = [e, random(50), e, random(50)]
                set.addAll(some)
                for x in some where !model.contains(x) { model.append(x) }
            case 5: let gone = [e, random(50)]; set.removeAll(gone); model.removeAll { gone.contains($0) }
            case 6 where random(20) == 0: let kept = (0..<25).map { _ in random(50) }; set.retainAll(kept); model.removeAll { !kept.contains($0) }
            case 7 where random(50) == 0: set.removeAll(); model = []
            default:
                let snapshot = Snapshot.takeSnapshot()
                let before = model
                set.insert(e); if !model.contains(e) { model.append(e) }
                snapshot.enter { XCTAssertEqual(Array(set), before) }
                snapshot.dispose()
            }
            XCTAssertEqual(Array(set), model)
            XCTAssertEqual(set.toSet(), Set(model))
        }
    }

    func testOwn_savedInOrder() {
        let set = mutableStateSetOf("c", "a", "b")
        let restored: SnapshotStateSet<String> = mutableStateSetOf("x")
        restored.restore(from: set.savedValue)
        XCTAssertEqual(Array(restored), ["c", "a", "b"])
        XCTAssertEqual(Array(SnapshotStateSet([3, 1, 3, 2])), [3, 1, 2])
        XCTAssertTrue(SnapshotStateSet<Int>([]).isEmpty)
    }
}

// Left out of Google's: validateIterator_remove expects an exception from calling an iterator's remove twice. Here a set's
// iterator is Swift's, without remove, and misuse could not be caught.
