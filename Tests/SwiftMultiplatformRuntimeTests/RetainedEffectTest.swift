/*
 * Copyright 2025 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's RetainedEffectTest.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

final class RetainedEffectTest: CompositionTestCase {
    private var logHistory: [String] = []

    private func log(_ x: String) { logHistory.append(x) }

    private func RetainLogger(_ name: String, key: AnyHashable = 0) {
        Composable([name]) { [self] in
            RetainedEffect(key) { scope in
                log("Retain:\(name)")
                return scope.onRetire { self.log("Retire:\(name)") }
            }
        }
    }

    func testRetainedEffect_retained() {
        let mount = mutableStateOf(false)

        compose { [self] in
            RetainLogger("1")
            if mount.value {
                RetainLogger("2")
            }
        }

        XCTAssertEqual(logHistory, ["Retain:1"], "Initial RetainedEffect sequence didn't match")
        mount.value = true
        log("recompose")
        expectChanges()
        XCTAssertEqual(logHistory, ["Retain:1", "recompose", "Retain:2"], "RetainedEffect sequence didn't match after recomposing")
    }

    func testRetainedEffect_keysChanged() {
        let keyDelta = mutableIntStateOf(0)

        func logger(_ name: String) { RetainLogger(name, key: name) }

        compose {
            logger(String(keyDelta.intValue * 2))
            logger(String(keyDelta.intValue * 2 + 1))
        }

        XCTAssertEqual(logHistory, ["Retain:0", "Retain:1"], "Initial RetainedEffect sequence didn't match")
        keyDelta.intValue += 1
        log("recompose")
        expectChanges()
        XCTAssertEqual(logHistory, ["Retain:0", "Retain:1", "recompose", "Retire:1", "Retire:0", "Retain:2", "Retain:3"],
                       "RetainedEffect sequence didn't match after recomposing")
    }

    func testRetainedEffect_retireWhenRemovedNotRetainingExitedValues() {
        let mount = mutableStateOf(true)

        compose { [self] in
            if mount.value {
                RetainLogger("1")
                RetainLogger("2")
            }
        }

        XCTAssertEqual(logHistory, ["Retain:1", "Retain:2"], "Initial RetainedEffect sequence didn't match")
        mount.value = false
        log("recompose")
        expectChanges()
        XCTAssertEqual(logHistory, ["Retain:1", "Retain:2", "recompose", "Retire:2", "Retire:1"],
                       "RetainedEffect sequence didn't match after recomposing")
    }

    func testRetainedEffect_retireWhenRetainExitedValuesEnds() {
        let mount = mutableStateOf(true)

        let retainedValuesStore = ManagedRetainedValuesStore()
        compose { [self] in
            if mount.value {
                LocalRetainedValuesStoreProvider(retainedValuesStore) {
                    RetainLogger("1")
                    RetainLogger("2")
                }
            }
        }

        XCTAssertEqual(logHistory, ["Retain:1", "Retain:2"], "Initial RetainedEffect sequence didn't match")
        mount.value = false
        log("recompose")
        expectChanges()
        XCTAssertEqual(logHistory, ["Retain:1", "Retain:2", "recompose"], "RetainedEffect sequence didn't match after recomposing")

        retainedValuesStore.disableRetainingExitedValues()
        XCTAssertEqual(logHistory, ["Retain:1", "Retain:2", "recompose", "Retire:2", "Retire:1"],
                       "RetainedEffect sequence didn't match after ending retention")
    }
}
