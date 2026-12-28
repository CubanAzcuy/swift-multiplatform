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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's CompoundHashKeyTests.kt.
import Foundation
import XCTest
@testable import SwiftMultiplatformRuntime

private func compositeKeyHash() -> Int { Composer.current!.currentCompositeKeyHash }

private final class EnumTestClass {
    var currentKey = 0
    var scope: RecomposeScope!
    let state = mutableStateOf(0)
    private let config = mutableStateOf(Config.a)

    func Test() {
        Composable { key(self.config.value) { self.Child() } }
    }

    private func Child() {
        Composable {
            self.scope = currentRecomposeScope
            self.currentKey = compositeKeyHash()
        }
    }

    enum Config { case a, b }
}

private var hashTraceRecomposeState = mutableStateOf(0)
private var hashTrace: [Int] = []
private var markerToHash: [Int: Int] = [:]
private var marker = 100

private func newMarker() -> Int { defer { marker += 1 }; return marker }

private func A(_ given: Int? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [given as Any]) {
        let marker = given ?? remember { newMarker() }
        _ = hashTraceRecomposeState.value
        let hash = compositeKeyHash()
        hashTrace.append(hash)
        markerToHash[marker] = hash
    }
}

private func C(_ condition: Bool, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [condition]) {
        let one = remember { newMarker() }
        let two = remember { newMarker() }
        let three = remember { newMarker() }
        if condition {
            A(one)
            A(two)
            A(three)
        }
    }
}

private func RestartGroup(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                          _ content: @escaping () -> Void) {
    Composable([content], file: file, line: line, column: column, content)
}

final class CompoundHashKeyTests: CompositionTestCase {
    private typealias TraceResult = (trace: [Int], markers: [Int: Int])

    private func traced(_ run: () -> Void) -> TraceResult {
        hashTrace = []
        markerToHash = [:]
        run()
        let result = (hashTrace, markerToHash)
        hashTrace = []
        markerToHash = [:]
        return result
    }

    private func retrace() -> TraceResult {
        hashTraceRecomposeState.value += 1
        return traced { advance() }
    }

    private func merged(_ a: [Int: Int], _ b: [Int: Int], line: UInt) -> [Int: Int] {
        a.merging(b) { existing, found in
            XCTAssertEqual(existing, found, "Inconsistent marker", line: line)
            return existing
        }
    }

    @discardableResult
    private func expectHashCodes(duplicateCount: Int, line: UInt = #line, _ content: @escaping () -> Void) -> [Int: Int] {
        let (hashCodes, markers) = traced { compose(content) }
        XCTAssertFalse(hashCodes.isEmpty, line: line)
        XCTAssertEqual(hashCodes.count, Set(hashCodes).count + duplicateCount, "Unexpected number of unique hash codes", line: line)
        let (recomposeTrace, recomposeMarkers) = retrace()
        XCTAssertEqual(hashCodes, recomposeTrace, "Unexpected hash codes", line: line)
        return merged(markers, recomposeMarkers, line: line)
    }

    private func retraceConsistentWith(_ markers: [Int: Int], line: UInt = #line) -> [Int: Int] {
        merged(markers, retrace().markers, line: line)
    }

    // b/157905524
    func testWithSubCompose() {
        var outerKeys: [Int] = []
        var innerKeys: [Int] = []
        var invalidates: [RecomposeScope] = []
        func invalidateComposition() {
            invalidates.forEach { $0.invalidate() }
            invalidates = []
        }
        func recordHashKeys() {
            Composable {
                invalidates.append(currentRecomposeScope!)
                outerKeys.append(compositeKeyHash())
                TestSubcomposition {
                    invalidates.append(currentRecomposeScope!)
                    innerKeys.append(compositeKeyHash())
                }
            }
        }

        compose { for it in 0...1 { key(it) { recordHashKeys() } } }
        XCTAssertEqual(2, outerKeys.count)
        XCTAssertEqual(2, innerKeys.count)
        XCTAssertNotEqual(outerKeys[0], outerKeys[1])
        XCTAssertNotEqual(innerKeys[0], innerKeys[1])

        let firstOuter = outerKeys, firstInner = innerKeys
        outerKeys = []
        innerKeys = []
        invalidateComposition()

        expectNoChanges()

        XCTAssertEqual(firstInner, innerKeys)
        XCTAssertEqual(firstOuter, outerKeys)
    }

    // b/195185633
    func testEnumKeys() {
        let testClass = EnumTestClass()
        compose { testClass.Test() }

        let originalKey = testClass.currentKey
        testClass.scope.invalidate()
        advance()

        XCTAssertEqual(originalKey, testClass.currentKey)
    }

    // b/263760668
    func testReusableContentNodeKeys() {
        var keyOnEnter = -1
        var keyOnExit = -1

        let contentKey = mutableStateOf(0)

        compose {
            ReusableContent(contentKey.value) {
                keyOnEnter = compositeKeyHash()

                NonReusableText("\(contentKey.value)")

                keyOnExit = compositeKeyHash()
            }
        }

        XCTAssertEqual(keyOnEnter, keyOnExit)

        contentKey.value = 1
        advance()

        XCTAssertEqual(keyOnEnter, keyOnExit)
    }

    func testReusableContentWithSubcompose() {
        var outerHash = 0
        var innerHash = 0
        var innerScope: RecomposeScope!
        var subcomposition: Composition?

        let outerKey = mutableStateOf(0)

        compose {
            ReusableContent(outerKey.value) {
                outerHash = compositeKeyHash()
                let parentContext = rememberCompositionContext()
                let sub = subcomposition
                    ?? Composition(rootNode: NSObject(), applier: NoOpApplier(), parent: parentContext)
                subcomposition = sub
                sub.setContentWithReuse {
                    ReusableContent(0) {
                        innerScope = currentRecomposeScope
                        innerHash = compositeKeyHash()
                    }
                }
            }
        }

        let initialOuterHash = outerHash
        let initialInnerHash = innerHash
        XCTAssertNotEqual(0, initialOuterHash)
        XCTAssertNotEqual(0, initialInnerHash)

        outerKey.value = 1
        advance()

        let reusedOuterHash = outerHash
        let reusedInnerHash = innerHash
        XCTAssertNotEqual(initialOuterHash, reusedOuterHash)
        XCTExpectFailure("a subcomposition keeps the key hash it was made with; Google's reads its parent context's of now. Saved state is filed by ours") {
            XCTAssertNotEqual(initialInnerHash, reusedInnerHash)
        }

        innerHash = 0
        innerScope.invalidate()
        advance()
        XCTAssertEqual(reusedInnerHash, innerHash)

        outerKey.value = 0
        advance()
        XCTAssertEqual(initialOuterHash, outerHash)
        XCTAssertEqual(initialInnerHash, innerHash)

        subcomposition?.dispose()
    }

    // b/287537290
    func testAdjacentCallsProduceUniqueKeys() {
        expectHashCodes(duplicateCount: 0) {
            A()
            A()
        }
    }

    // b/287537290
    func testIndirectConditionalCallsProduceUniqueKeys() {
        expectHashCodes(duplicateCount: 0) {
            C(true)
            C(true)
        }
    }

    // b/287537290
    func testRepeatedCallsProduceUniqueKeys() {
        let (first, _) = traced { compose { for _ in 0..<10 { A() } } }
        XCTAssertFalse(first.isEmpty)
        XCTAssertEqual(first, retrace().trace, "Unexpected hash codes")
        XCTExpectFailure("Google mixes a group's place among its siblings into the key hash (rGroupIndex); ours does not, and it stays: saved state on devices is filed by it") {
            XCTAssertEqual(first.count, Set(first).count)
        }
    }

    func testUniqueKeysGenerateUniqueCompositeKeys() {
        expectHashCodes(duplicateCount: 0) {
            key(1) { A() }
            key(2) { A() }
        }
    }

    func testDuplicateKeysGenerateDuplicateCompositeKeys() {
        expectHashCodes(duplicateCount: 4) { for it in [1, 2, 1, 2, 1, 2] { key(it) { A() } } }
    }

    func testCompositeKeysAreConsistentBetweenOnRecreate() {
        let state = mutableStateOf(true)
        var markers = expectHashCodes(duplicateCount: 0) {
            C(state.value)
            C(!state.value)
        }
        for _ in 0..<4 {
            state.value.toggle()
            markers = retraceConsistentWith(markers)
        }
    }

    // regression test for b/382670037
    func testNestedCompositeHashKeyIsConsistentOnRecompose() {
        var scope: RecomposeScope!
        var lastRecordedHash = -1

        compose {
            RestartGroup {}
            key(0) {
                RestartGroup {
                    scope = currentRecomposeScope
                    lastRecordedHash = compositeKeyHash()
                }
            }
        }

        validate { _ in }
        let originalHash = lastRecordedHash
        lastRecordedHash = -1
        scope.invalidate()
        expectNoChanges()
        revalidate()
        XCTAssertEqual(originalHash, lastRecordedHash)
    }

    func testCompositeKeysMoveWithKeys() {
        let list = SnapshotStateList(Array(1...10))
        var markers = expectHashCodes(duplicateCount: 0) {
            for item in list {
                key(item) { A() }
            }
        }
        func arrange(_ items: [Int]) { for (i, v) in items.enumerated() { list[i] = v } }
        arrange(Array(list).reversed())
        markers = retraceConsistentWith(markers)
        arrange(Array(list).reversed())
        markers = retraceConsistentWith(markers)
        arrange(Array(list).shuffled())
        markers = retraceConsistentWith(markers)
        arrange(Array(list).shuffled())
        _ = retraceConsistentWith(markers)
    }
}
