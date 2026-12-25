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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's SnapshotStateExtensionsTests.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

final class SnapshotStateExtensionsTests: XCTestCase {
    /// Google's `getSnapshotHistory`: every value `block` reads after a change of what it read, repeats too.
    private final class History<T> {
        var values: [T] = []
        private var read: Set<ObjectIdentifier> = []
        private var handle: ApplyObserverHandle?
        private let block: () -> T
        init(_ block: @escaping () -> T) {
            self.block = block
            emit()
            handle = Snapshot.registerApplyObserver { [unowned self] changed in
                if !changed.isDisjoint(with: read) { emit() }
            }
        }
        private func emit() {
            let snapshot = Snapshot.takeSnapshot(readObserver: { [unowned self] in read.insert(ObjectIdentifier($0)) })
            defer { snapshot.dispose() }
            values.append(snapshot.enter(block))
        }
        deinit { handle?.dispose() }
    }

    private func dispatches<T: Equatable>(_ history: History<T>, _ set: (T) -> Void, _ values: [T]) {
        Snapshot.sendApplyNotifications()
        XCTAssertEqual([values[0]], history.values, "initialized and not modified")
        for n in 1..<values.count {
            set(values[n])
            Snapshot.sendApplyNotifications()
            XCTAssertEqual(Array(values[...n]), history.values, "reassigned and changed")
        }
    }

    func testStateAsIntStateDispatchesSnapshotUpdates() {
        let state = mutableIntStateOf(512)
        let view = state.asIntState()
        dispatches(History { view.value }, { state.value = $0 }, [512, 1024, 2048])
    }
    func testStateAsLongStateDispatchesSnapshotUpdates() {
        let state = mutableLongStateOf(1000)
        let view = state.asLongState()
        dispatches(History { view.value }, { state.value = $0 }, [1000, 2000, 3000])
    }
    func testStateAsFloatStateDispatchesSnapshotUpdates() {
        let state = mutableFloatStateOf(0)
        let view = state.asFloatState()
        dispatches(History { view.value }, { state.value = $0 }, [0, 1, 2])
    }
    func testStateAsDoubleStateDispatchesSnapshotUpdates() {
        let state = mutableDoubleStateOf(1)
        let view = state.asDoubleState()
        dispatches(History { view.value }, { state.value = $0 }, [1, 2.5, 5])
    }
}
