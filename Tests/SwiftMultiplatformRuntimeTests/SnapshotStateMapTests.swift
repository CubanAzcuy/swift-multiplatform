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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's SnapshotStateMapTests.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

final class SnapshotStateMapTests: XCTestCase {
    private typealias Normal = [Int: Float]
    private func defaultMap() -> SnapshotStateMap<Int, Float> {
        mutableStateMapOf((1, 1), (2, 2), (3, 3), (4, 4), (5, 1), (6, 2), (7, 3), (8, 4))
    }

    private func validateRead(_ map: SnapshotStateMap<Int, Float>? = nil, _ block: (SnapshotStateMap<Int, Float>, Normal) -> Void) {
        // What the default map holds is written out: asked of the map itself, a lost or wrong pair would be lost on both sides.
        if let map { return block(map, map.entries) }
        block(defaultMap(), [1: 1, 2: 2, 3: 3, 4: 4, 5: 1, 6: 2, 7: 3, 8: 4])
    }

    private func validateWrite(_ array: (inout Normal) -> Void, _ state: (SnapshotStateMap<Int, Float>) -> Void, line: UInt = #line) {
        let map = defaultMap()
        var normal = map.entries
        array(&normal)
        state(map)
        XCTAssertEqual(normal.count, map.count, line: line)
        for (key, value) in normal { XCTAssertEqual(map[key], value, line: line) }
    }

    func testCanCreateAnMapEmpty() {
        _ = SnapshotStateMap<Int, Float>()
    }

    func testCanCreateAnInitializedMap() {
        _ = mutableStateMapOf((1, Float(1)), (2, 2), (3, 3))
    }

    func testValidateSize() {
        validateRead { XCTAssertEqual($1.count, $0.count) }
    }

    func testValidateContainsKey() {
        validateRead { map, normal in
            for key in [1, 2, 3, 100, 200] { XCTAssertEqual(normal[key] != nil, map.containsKey(key)) }
        }
    }

    func testValidate_containsValue() {
        validateRead { map, normal in
            for value: Float in [1, 2, 3, 100, 200] { XCTAssertEqual(normal.values.contains(value), map.containsValue(value)) }
        }
    }

    func testValidateGet() {
        validateRead { map, normal in
            for (key, value) in normal { XCTAssertEqual(value, map[key]) }
            XCTAssertEqual(normal[100], map[100])
        }
    }

    func testValidateIsEmpty() {
        validateRead { XCTAssertEqual($1.isEmpty, $0.isEmpty) }
        validateRead(SnapshotStateMap()) { XCTAssertEqual($1.isEmpty, $0.isEmpty) }
    }

    func testValidateEntriesSize() {
        validateRead { XCTAssertEqual($1.count, $0.entries.count) }
    }

    func testValidateEntriesIterator() {
        validateRead { map, normal in
            var seen = 0
            for (key, value) in map {
                XCTAssertEqual(normal[key], value)
                seen += 1
            }
            XCTAssertEqual(normal.count, seen)
        }
    }

    func testValidateEntriesContains() {
        validateRead { map, normal in
            let one = map.entries.first!
            XCTAssertEqual(normal.contains { $0 == one }, map.entries.contains { $0 == one })
            XCTAssertEqual(normal.contains { $0 == (1, 1) }, map.entries.contains { $0 == (1, 1) })
        }
    }

    func testValidateEntriesContainsAll() {
        validateRead { map, normal in
            let two = Array(map.entries.prefix(2))
            XCTAssertTrue(two.allSatisfy { normal[$0.key] == $0.value })
            XCTAssertTrue(two.allSatisfy { map.entries[$0.key] == $0.value })
        }
    }

    func testValidateKeysSize() {
        validateRead { XCTAssertEqual($1.keys.count, $0.keys.count) }
    }

    func testValidateKeysIsEmpty() {
        validateRead { XCTAssertEqual($1.keys.isEmpty, $0.keys.isEmpty) }
        validateRead(SnapshotStateMap()) { XCTAssertEqual($1.keys.isEmpty, $0.keys.isEmpty) }
    }

    func testValidateKeysIterator() {
        validateRead { map, normal in XCTAssertEqual(map.keys.sorted(), normal.keys.sorted()) }
    }

    func testValidateKeysContains() {
        validateRead { map, normal in
            for key in [1, 100] { XCTAssertEqual(normal.keys.contains(key), map.keys.contains(key)) }
        }
    }

    func testValidateKeysContainsAll() {
        validateRead { map, normal in
            for keys in [[1, 2, 3], [1, 2, 3, 100]] {
                XCTAssertEqual(keys.allSatisfy { normal.keys.contains($0) }, keys.allSatisfy { map.keys.contains($0) })
            }
        }
    }

    func testValidateValuesSize() {
        validateRead { XCTAssertEqual($1.values.count, $0.values.count) }
    }

    func testValidateValuesIsEmpty() {
        validateRead { XCTAssertEqual($1.values.isEmpty, $0.values.isEmpty) }
        validateRead(SnapshotStateMap()) { XCTAssertEqual($1.values.isEmpty, $0.values.isEmpty) }
    }

    func testValidateValuesIterator() {
        validateRead { map, normal in XCTAssertEqual(map.values.sorted(), normal.values.sorted()) }
    }

    func testValidateValuesContains() {
        validateRead { map, normal in
            for value: Float in [1, 100] { XCTAssertEqual(normal.values.contains(value), map.values.contains(value)) }
        }
    }

    func testValidateValuesContainsAll() {
        validateRead { map, normal in
            for values: [Float] in [[1, 2, 3], [1, 2, 3, 100]] {
                XCTAssertEqual(values.allSatisfy { normal.values.contains($0) }, values.allSatisfy { map.values.contains($0) })
            }
        }
    }

    func testValidateClear() {
        validateWrite({ $0.removeAll() }, { $0.removeAll() })
    }

    func testValidatePut() {
        validateWrite({ $0[10] = 10; $0[1] = 100 }, { map in
            XCTAssertNil(map.put(10, 10))
            XCTAssertEqual(1, map.put(1, 100))
        })
    }

    func testValidatePutAll() {
        validateWrite({ $0[1] = 20; $0[100] = 100 }, { $0.putAll([1: 20, 100: 100]) })
    }

    func testValidateRemove() {
        validateWrite({ $0[1] = nil }, { map in
            XCTAssertEqual(1, map.removeValue(forKey: 1))
            XCTAssertNil(map.removeValue(forKey: 100))
        })
    }

    func testValidateMapsCanBeSnapshot() {
        let map = defaultMap()
        let snapshot = Snapshot.takeSnapshot()
        defer { snapshot.dispose() }
        map[100] = 100
        XCTAssertTrue(map.containsKey(100))
        snapshot.enter { XCTAssertFalse(map.containsKey(100)) }
    }

    func testCurrentValueOfTheMap() throws {
        let map = SnapshotStateMap<Int, String>()
        var maps: [[Int: String]] = []
        for i in 0..<100 {
            try Snapshot.withMutableSnapshot {
                map[i] = String(i)
                maps.append(map.entries)
            }
        }
        for index in 0..<100 {
            let current = maps[index]
            XCTAssertEqual(index + 1, current.count)
            for i in 0..<index { XCTAssertEqual(current[i], String(i)) }
        }
    }

    func testConcurrentModificationInGlobal_put_new() {
        for _ in 0..<100 {
            let map = SnapshotStateMap<Int, String>()
            DispatchQueue.concurrentPerform(iterations: 100) { map[$0] = String($0) }
            for i in 0..<100 { XCTAssertEqual(map[i], String(i)) }
        }
    }

    func testConcurrentModificationInGlobal_put_replace() {
        for _ in 0..<100 {
            let map = SnapshotStateMap(Dictionary(uniqueKeysWithValues: (0..<100).map { ($0, "default") }))
            DispatchQueue.concurrentPerform(iterations: 100) { map[$0] = String($0) }
            for i in 0..<100 { XCTAssertEqual(map[i], String(i)) }
        }
    }

    func testTwoSnapshotsThatChangeAMapConflict() {
        let map = mutableStateMapOf((1, 1))
        let a = takeMutableSnapshot(), b = takeMutableSnapshot()
        defer { a.dispose(); b.dispose() }
        a.enter { map[2] = 2 }
        b.enter { map[3] = 3 }
        XCTAssertTrue(a.apply().succeeded)
        XCTAssertFalse(b.apply().succeeded)
        XCTAssertNil(map[3])
    }

    func testALoopSeesTheMapAsItWas() {
        let map = mutableStateMapOf((1, 1), (2, 2))
        var seen = 0
        for (key, _) in map { map[key + 10] = 0; seen += 1 }
        XCTAssertEqual(2, seen)
        XCTAssertEqual(4, map.count)
    }

    func testModificationAcrossSnapshots() throws {
        let map = SnapshotStateMap<Int, Int>()
        for i in 0..<100 { try Snapshot.withMutableSnapshot { map[i] = i } }
        for i in 0..<100 { XCTAssertEqual(i, map[i]) }
    }

    #if !os(WASI)   // wasm: two threads that signal each other
    /// One thread writes, another goes on advancing the global snapshot.
    private func writingWhileApplying(_ change: @escaping ([SnapshotStateMap<Int, Int>], Int) -> Void, _ check: (SnapshotStateMap<Int, Int>) -> Void) {
        for _ in 0..<10 {
            let maps = (0..<100).map { _ in SnapshotStateMap<Int, Int>() }
            // Google's conflated channel: one signal a round, and one advance for the signals waiting.
            let lock = UnfairLock()
            var pending = false, finished = false
            let signal = DispatchSemaphore(value: 0)
            DispatchQueue.concurrentPerform(iterations: 2) { side in
                if side == 0 {
                    for round in 0..<100 {
                        change(maps, round)
                        if lock.withLock({ () -> Bool in defer { pending = true }; return !pending }) { signal.signal() }
                    }
                    lock.withLock { finished = true }
                    signal.signal()
                } else {
                    var more = true
                    while more {
                        signal.wait()
                        more = !lock.withLock { () -> Bool in pending = false; return finished }
                        Snapshot.takeSnapshot().dispose()
                    }
                }
            }
            maps.forEach(check)
        }
    }

    func testConcurrentMixingWriteApply_set() {
        writingWhileApplying({ maps, index in maps.forEach { $0[index] = index } }, { XCTAssertEqual(100, $0.count) })
    }

    func testConcurrentMixingWriteApply_clear() {
        writingWhileApplying({ maps, _ in
            for map in maps {
                for index in 0..<10 { map[index] = index }
                map.removeAll()
            }
        }, { XCTAssertTrue($0.isEmpty) })
    }
    #endif

    func testToStringOfSnapshotStateMapDoesNotTriggerReadObserver() {
        let state = mutableStateMapOf((0, 0))
        let normalReads = readsOf { _ = state.entries }
        XCTAssertEqual(1, normalReads)
        let toStringReads = readsOf { _ = state.description }
        XCTAssertEqual(0, toStringReads)
    }

    func testTestValueOfStateMapToString() {
        let state = mutableStateMapOf((0, 0), (1, 1))
        let hash = ObjectIdentifier(state).hashValue
        // A Swift dictionary writes itself its own way, in no promised order.
        XCTAssertTrue(["SnapshotStateMap(value=[0: 0, 1: 1])@\(hash)", "SnapshotStateMap(value=[1: 1, 0: 0])@\(hash)"]
            .contains(state.description), state.description)
    }

    private typealias Entries = SnapshotStateMapEntries<Int, Float>
    private typealias Keys = SnapshotStateMapKeys<Int, Float>
    private typealias Values = SnapshotStateMapValues<Int, Float>

    /// Google writes these against `map.entries`, `keys` and `values` of both its map and a normal one; a Swift dictionary's have no
    /// mutation, so the normal one is changed by the same rule.
    func testValidateEntriesClear() {
        validateWrite({ $0.removeAll() }) { map in map.entries.clear() }
    }

    func testValidateEntriesIteratorRemove() {
        let map = defaultMap()
        let size = map.count
        let view: Entries = map.entries
        let iterator = view.makeIterator()
        let first = iterator.next()!
        iterator.remove()
        _ = iterator.next()
        let third = iterator.next()!
        iterator.remove()
        XCTAssertEqual(size - 2, map.count)
        XCTAssertNil(map[first.key])
        XCTAssertNil(map[third.key])
    }

    func testValidateEntriesRemove() {
        let map = defaultMap()
        var normal = map.entries as [Int: Float]
        let first = (map.entries as Entries).first { _ in true }!
        normal[first.key] = nil
        XCTAssertTrue(map.entries.remove(first))
        XCTAssertEqual(normal, map.entries as [Int: Float])
    }

    func testValidateEntriesRemoveAll() {
        validateWrite({ $0 = $0.filter { $0.key % 2 != 0 } }) { map in
            let view: Entries = map.entries
            view.removeAll(view.filter { $0.key % 2 == 0 })
        }
    }

    func testValidateEntriesRetainAll() {
        validateWrite({ $0 = $0.filter { $0.key % 2 == 0 } }) { map in
            let view: Entries = map.entries
            view.retainAll(view.filter { $0.key % 2 == 0 })
        }
    }

    func testValidateKeysClear() {
        validateWrite({ $0.removeAll() }) { map in map.keys.clear() }
    }

    func testValidateKeysRemove() {
        validateWrite({ $0[1] = nil; $0[10] = nil }) { map in
            map.keys.remove(1)
            map.keys.remove(10)
        }
    }

    func testValidateKeysRemoveAll() {
        validateWrite({ $0 = $0.filter { $0.key % 2 != 0 } }) { map in
            let view: Keys = map.keys
            view.removeAll(view.filter { $0 % 2 == 0 })
        }
    }

    func testValidateKeysRetainAll() {
        validateWrite({ $0 = $0.filter { $0.key % 2 == 0 } }) { map in
            let view: Keys = map.keys
            view.retainAll(view.filter { $0 % 2 == 0 })
        }
    }

    func testValidateValuesClear() {
        validateWrite({ $0.removeAll() }) { map in map.values.clear() }
    }

    func testValidateValuesRemove() {
        validateWrite({ normal in
            for v: Float in [1, 10] { if let k = normal.first(where: { $0.value == v })?.key { normal[k] = nil } }
        }) { map in
            map.values.remove(1)
            map.values.remove(10)
        }
    }

    func testValidateValuesRemoveAll() {
        validateWrite({ $0 = $0.filter { !($0.value > 2) } }) { map in
            let view: Values = map.values
            view.removeAll(view.filter { $0 > 2 })
        }
    }

    func testValidateValuesRetainAll() {
        validateWrite({ $0 = $0.filter { $0.value > 2 } }) { map in
            let view: Values = map.values
            view.retainAll(view.filter { $0 > 2 })
        }
    }

    /// Ours: the array and dictionary forms apps use stay what an expression gives.
    func testTheCopiesAreStillWhatIsTakenByDefault() {
        let map = mutableStateMapOf((1, Float(1)), (2, 2))
        let keys = map.keys, values = map.values, entries = map.entries
        XCTAssertEqual([1, 2], keys.sorted())
        XCTAssertEqual(2, values.count)
        XCTAssertEqual(1, keys.firstIndex(of: keys[1]))
        XCTAssertEqual(entries[1], 1)
        XCTAssertEqual(3, map.values.reduce(0, +))
        XCTAssertEqual([1, 2], Array(map.keys).sorted())
        XCTAssertTrue(map.keys.contains(2))
    }
}

// Left out, the 12 tests that expect an exception from adding to `entries`, `keys` or `values` (verifyMutableMap*Add/AddAll,
// validate*Add/AddAll): the views have no add, so such a call does not compile.
