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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's SnapshotObserverTests.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

final class SnapshotObserverTests: XCTestCase {
    private var count = 0
    private func openSnapshotCount() -> Int { SnapshotEngine.withLock { var n = 0; SnapshotEngine.open.forEach { _ in n += 1 }; return n } }
    override func setUp() {
        _ = Snapshot.current
        count = openSnapshotCount()
    }
    override func tearDown() { XCTAssertEqual(count, openSnapshotCount(), "Snapshot not disposed?") }

    /// Every callback as a closure.
    private final class Observer: SnapshotObserver {
        var preCreate: (Snapshot?, Bool) -> SnapshotInstanceObservers? = { _, _ in nil }
        var created: (Snapshot, Snapshot?, SnapshotInstanceObservers?) -> Void = { _, _, _ in }
        var preDispose: (Snapshot) -> Void = { _ in }
        var applied: (Snapshot, [StateObject]) -> Void = { _, _ in }
        func onPreCreate(_ parent: Snapshot?, readonly: Bool) -> SnapshotInstanceObservers? { preCreate(parent, readonly) }
        func onCreated(_ snapshot: Snapshot, _ parent: Snapshot?, _ observers: SnapshotInstanceObservers?) { created(snapshot, parent, observers) }
        func onPreDispose(_ snapshot: Snapshot) { preDispose(snapshot) }
        func onApplied(_ snapshot: Snapshot, _ changed: [StateObject]) { applied(snapshot, changed) }
    }

    private func observing(_ observer: SnapshotObserver, _ block: () throws -> Void) rethrows {
        let handle = Snapshot.observeSnapshots(observer)
        defer { handle.dispose() }
        try block()
    }

    func testCanAddAndRemoveObserver() {
        final class Nothing: SnapshotObserver {}
        observing(Nothing()) {}
    }

    private func observeCreation(_ take: () -> Snapshot) {
        var seen: [Snapshot] = []
        let observer = Observer()
        observer.created = { s, _, _ in seen.append(s) }
        observing(observer) {
            let created = take()
            XCTAssertTrue(seen.contains { $0 === created })
            created.dispose()
        }
    }
    func testCanObserverReadonlySnapshotCreation() { observeCreation { Snapshot.takeSnapshot() } }
    func testCanObserverMutableSnapshotCreation() { observeCreation { Snapshot.takeMutableSnapshot() } }

    func testCanObserveApply() throws {
        var applied: [(Snapshot, [StateObject])] = []
        let observer = Observer()
        observer.applied = { applied.append(($0, $1)) }
        try observing(observer) {
            let state = mutableIntStateOf(10)
            let snapshot = Snapshot.takeMutableSnapshot()
            snapshot.enter { state.value = 12 }
            try snapshot.apply().check()
            let apply = try XCTUnwrap(applied.first)
            XCTAssertTrue(apply.0 === snapshot)
            XCTAssertTrue(apply.1.contains { $0 === state })
            snapshot.dispose()
        }
    }

    private func observeDispose(_ take: () -> Snapshot, _ before: (Snapshot) throws -> Void = { _ in }) rethrows {
        var disposed: [Snapshot] = []
        let observer = Observer()
        observer.preDispose = { disposed.append($0) }
        try observing(observer) {
            let snapshot = take()
            try before(snapshot)
            snapshot.dispose()
            XCTAssertTrue(disposed.contains { $0 === snapshot })
        }
    }
    func testCanObserverDisposeOfReadonlySnapshot() { try! observeDispose { Snapshot.takeSnapshot() } }
    func testCanObserverDisposeOfMutableSnapshot_NotApplied() { try! observeDispose { Snapshot.takeMutableSnapshot() } }
    func testCanObserverDisposeOfMutableSnapshot_Applied() throws {
        try observeDispose({ Snapshot.takeMutableSnapshot() }) { try ($0 as! MutableSnapshot).apply().check() }
    }

    func testCanObserveApplyOfNestedSnapshot() throws {
        var applied: [(Snapshot, [StateObject])] = []
        let observer = Observer()
        observer.applied = { applied.append(($0, $1)) }
        try observing(observer) {
            let state = mutableIntStateOf(10)
            let snapshot = Snapshot.takeMutableSnapshot()
            let nested = snapshot.takeNestedMutableSnapshot()
            nested.enter { state.value = 12 }
            try nested.apply().check()
            try snapshot.apply().check()
            let first = try XCTUnwrap(applied.first)
            XCTAssertTrue(first.0 === nested)
            XCTAssertTrue(first.1.contains { $0 === state })
            nested.dispose()
            let last = try XCTUnwrap(applied.last)
            XCTAssertTrue(last.0 === snapshot)
            XCTAssertTrue(last.1.contains { $0 === state })
            snapshot.dispose()
        }
    }

    private func observeReads(_ take: (@escaping (StateObject) -> Void) -> Snapshot) {
        let state = mutableIntStateOf(10)
        var read: [(StateObject, Bool)] = []
        let observer = Observer()
        observer.preCreate = { _, _ in SnapshotInstanceObservers(readObserver: { read.append(($0, true)) }) }
        observing(observer) {
            let snapshot = take { read.append(($0, false)) }
            defer { snapshot.dispose() }
            XCTAssertEqual(10, snapshot.enter { state.value })
            XCTAssertTrue(read.allSatisfy { $0.0 === state })
            XCTAssertEqual([true, false], read.map(\.1))
        }
    }
    func testCanObserveReadsInReadonlySnapshot() { observeReads { Snapshot.takeSnapshot(readObserver: $0) } }
    func testCanObserveReadsInMutableSnapshot() { observeReads { Snapshot.takeMutableSnapshot(readObserver: $0) } }

    func testCanObserveWrites() {
        let state = mutableIntStateOf(10)
        var writes: [(StateObject, Bool)] = []
        let observer = Observer()
        observer.preCreate = { _, _ in SnapshotInstanceObservers(writeObserver: { writes.append(($0, true)) }) }
        observing(observer) {
            let snapshot = Snapshot.takeMutableSnapshot(writeObserver: { writes.append(($0, false)) })
            defer { snapshot.dispose() }
            XCTAssertEqual(20, snapshot.enter { () -> Int in state.value = 20; return state.value })
            XCTAssertTrue(writes.allSatisfy { $0.0 === state })
            XCTAssertEqual([true, false], writes.map(\.1))
        }
    }

    /// The events as text: each object by the name it is given here.
    private final class Names {
        private var names: [ObjectIdentifier: String] = [:]
        var events: [String] = []
        func name(_ o: AnyObject?, _ n: String) { if let o { names[ObjectIdentifier(o)] = n } }
        func of(_ o: AnyObject?) -> String { o.map { names[ObjectIdentifier($0)] ?? "?" } ?? "null" }
        /// Read observers hear of a state before the test can name the snapshot; snapshots are named as they are made.
        var made = 0
    }

    private func recording(_ prefix: String, _ log: Names) -> Observer {
        let observer = Observer()
        observer.preCreate = { parent, readonly in
            log.events.append("\(log.of(parent)) \(prefix)creating, readonly = \(readonly)")
            return SnapshotInstanceObservers(readObserver: { log.events.append("\(log.of($0)) \(prefix)reading") },
                                             writeObserver: { log.events.append("\(log.of($0)) \(prefix)writing") })
        }
        observer.created = { [weak log] snapshot, parent, _ in
            guard let log else { return }
            if log.of(snapshot) == "?" {
                log.made += 1
                log.name(snapshot, "s\(log.made)")
            }
            log.events.append("\(log.of(snapshot))<\(log.of(parent)) \(prefix)created")
        }
        observer.preDispose = { log.events.append("\(log.of($0)) \(prefix)disposing") }
        observer.applied = { snapshot, changed in
            log.events.append("\(log.of(snapshot))\(changed.map { log.of($0) }) \(prefix)applied")
        }
        return observer
    }

    func testCanHaveMultipleObservers() throws {
        let log = Names()
        let state1 = mutableIntStateOf(1), state2 = mutableIntStateOf(2)
        log.name(state1, "state1")
        log.name(state2, "state2")
        let outer = recording("Outer: ", log), inner = recording("Inner: ", log)
        try observing(outer) {
            try observing(inner) {
                let ros = Snapshot.takeSnapshot()
                ros.enter {
                    _ = state1.value
                    _ = state2.value
                }
                ros.dispose()
                let ms = Snapshot.takeMutableSnapshot()
                ms.enter { state1.value = 11 }
                try ms.apply().check()
                ms.dispose()
                XCTAssertEqual([
                    "null Outer: creating, readonly = true",
                    "null Inner: creating, readonly = true",
                    "s1<null Outer: created",
                    "s1<null Inner: created",
                    "state1 Inner: reading",
                    "state1 Outer: reading",
                    "state2 Inner: reading",
                    "state2 Outer: reading",
                    "s1 Outer: disposing",
                    "s1 Inner: disposing",
                    "null Outer: creating, readonly = false",
                    "null Inner: creating, readonly = false",
                    "s2<null Outer: created",
                    "s2<null Inner: created",
                    "state1 Inner: writing",
                    "state1 Outer: writing",
                    "s2[\"state1\"] Outer: applied",
                    "s2[\"state1\"] Inner: applied",
                    "s2 Outer: disposing",
                    "s2 Inner: disposing",
                ], log.events)
            }
        }
    }

    func testReceivesTheCorrectParent() {
        let log = Names()
        observing(recording("", log)) {
            let ro1 = Snapshot.takeSnapshot()
            let ro2 = ro1.takeNestedSnapshot()
            ro2.dispose()
            ro1.dispose()
            let ms1 = Snapshot.takeMutableSnapshot()
            let ms2 = ms1.takeNestedMutableSnapshot()
            ms1.dispose()
            ms2.dispose()
            XCTAssertEqual([
                "null creating, readonly = true",
                "s1<null created",
                "s1 creating, readonly = true",
                "s2<s1 created",
                "s2 disposing",
                "s1 disposing",
                "null creating, readonly = false",
                "s3<null created",
                "s3 creating, readonly = false",
                "s4<s3 created",
                "s3 disposing",
                "s4 disposing",
            ], log.events)
        }
    }

    func testCanCorrelateCreatingAndCreating() {
        final class Marker {}
        var key: Marker?
        var heard: [Marker] = []
        var correlated = false
        let observer = Observer()
        observer.preCreate = { _, _ in
            let marker = Marker()
            key = marker
            return SnapshotInstanceObservers(readObserver: { _ in heard.append(marker) })
        }
        var given: SnapshotInstanceObservers?
        observer.created = { _, _, observers in given = observers }
        observing(observer) {
            let state = mutableIntStateOf(0)
            let snapshot = Snapshot.takeMutableSnapshot()
            // Swift cannot compare two closures: what was given back is called, and must be the one made for this creation.
            given?.readObserver?(state)
            correlated = heard.count == 1 && heard.first === key
            snapshot.dispose()
        }
        XCTAssertTrue(correlated)
    }

    func testADisposedObserverHearsNothing() throws {
        var calls = 0
        let observer = Observer()
        observer.created = { _, _, _ in calls += 1 }
        observer.preDispose = { _ in calls += 1 }
        Snapshot.observeSnapshots(observer).dispose()
        let snapshot = Snapshot.takeMutableSnapshot()
        try snapshot.apply().check()
        snapshot.dispose()
        XCTAssertEqual(0, calls)
    }
}
