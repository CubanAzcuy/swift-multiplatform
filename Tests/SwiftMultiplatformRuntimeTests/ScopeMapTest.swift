/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift (XCTest); keys are ObjectIdentifiers.

import XCTest
@testable import SwiftMultiplatformRuntime

final class ScopeMapTest: XCTestCase {
    private final class Scope { let item: Int; init(_ item: Int) { self.item = item } }
    private final class Value { let s: String; init(_ s: String) { self.s = s } }

    private let map = ScopeMap<Scope>()

    private let scopeList = [Scope(10), Scope(12), Scope(1), Scope(30), Scope(10)]
    private let valueList = [Value("A"), Value("B")]

    private func id(_ value: Value) -> ObjectIdentifier { ObjectIdentifier(value) }

    private func scopes(of value: Value) -> [Scope] {
        var scopes: [Scope] = []
        map.forEachScopeOf(id(value)) { scopes.append($0) }
        return scopes
    }

    func testEmptyConstruction() {
        let m = ScopeMap<Scope>()
        XCTAssertEqual(0, m.size)
    }

    func testAdd() {
        for scope in scopeList { for value in valueList { map.add(id(value), scope) } }
        XCTAssertEqual(valueList.count, map.size)
        for value in valueList { XCTAssertEqual(scopeList.count, scopes(of: value).count) }
    }

    func testForEachScopeOf() {
        map.add(id(valueList[0]), scopeList[0])
        map.add(id(valueList[0]), scopeList[1])
        map.add(id(valueList[1]), scopeList[2])

        var count = 0
        map.forEachScopeOf(id(valueList[1])) { scope in
            XCTAssertTrue(scopeList[2] === scope)
            count += 1
        }
        XCTAssertEqual(1, count)

        let verifierSet = scopes(of: valueList[0])
        XCTAssertEqual(2, verifierSet.count)
        XCTAssertTrue(verifierSet.contains { $0 === scopeList[0] })
        XCTAssertTrue(verifierSet.contains { $0 === scopeList[1] })
    }

    func testClear() {
        map.add(id(valueList[0]), scopeList[0])
        map.add(id(valueList[1]), scopeList[1])
        map.clear()
        XCTAssertEqual(0, map.size)
        XCTAssertEqual(0, map.map.count)
    }

    func testRemoveScope() {
        let valueC = Value("C")
        map.add(id(valueList[0]), scopeList[0])
        map.add(id(valueList[0]), scopeList[1])
        map.add(id(valueList[1]), scopeList[2])
        map.add(id(valueC), scopeList[3])

        // remove a non existent value, should leave the map unmodified
        let removed1 = map.remove(id(valueC), scopeList[0])
        XCTAssertFalse(removed1)
        XCTAssertEqual(3, map.size)

        // Remove a reference which should remove the value
        let removed2 = map.remove(id(valueList[1]), scopeList[2])
        XCTAssertTrue(removed2)
        XCTAssertEqual(2, map.size)
    }

    /// Far past the first table, so that it grows and writes over removed slots.
    func testManyAddsAndRemovesMatchASet() {
        let key = id(valueList[0]), many = (0..<200).map { Scope($0) }
        var expected = Set<Int>()
        for step in 0..<5_000 {
            let i = (step &* 7919) % many.count
            if step % 3 == 0 { map.remove(key, many[i]); expected.remove(i) } else { map.add(key, many[i]); expected.insert(i) }
            if step % 97 == 0 { XCTAssertEqual(Set(scopes(of: valueList[0]).map(\.item)), expected) }
        }
        XCTAssertEqual(scopes(of: valueList[0]).count, expected.count)
    }

    func testRemoveValueIf() {
        let valueC = Value("C")
        map.add(id(valueList[0]), scopeList[0])
        map.add(id(valueList[0]), scopeList[1])
        map.add(id(valueList[1]), scopeList[2])
        map.add(id(valueC), scopeList[3])

        // remove a scope that won't cause any values to be removed:
        map.removeScopeIf { scope in scope === scopeList[1] }
        XCTAssertEqual(3, map.size)

        // remove the last scope in a set:
        map.removeScopeIf { scope in scope === scopeList[2] }
        XCTAssertEqual(2, map.size)

        map.forEachScopeOf(id(valueList[1])) { _ in XCTFail("There shouldn't be any scopes for this value") }
    }

    func testCanUseIn() {
        let valueC = Value("C")
        map.add(id(valueList[0]), scopeList[0])
        map.add(id(valueList[0]), scopeList[1])
        map.add(id(valueList[1]), scopeList[2])
        map.add(id(valueC), scopeList[3])

        let valueD = Value("D")
        XCTAssertTrue(map.contains(id(valueList[0])))
        XCTAssertTrue(map.contains(id(valueList[1])))
        XCTAssertTrue(map.contains(id(valueC)))
        XCTAssertFalse(map.contains(id(valueD)))
    }
}
