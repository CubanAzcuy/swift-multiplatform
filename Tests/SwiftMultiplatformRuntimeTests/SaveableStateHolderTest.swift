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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's SaveableStateHolderTest.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

private enum Screens {
    case Screen1, Screen2
}

final class SaveableStateHolderTest: SaveableCompositionTestCase {
    private var increment = 0
    private let screen = mutableStateOf(Screens.Screen1)

    private func next() -> Int {
        defer { increment += 1 }
        return increment
    }

    private func show(_ key: Screens) {
        screen.value = key
        advance()
    }

    func testStateIsRestoredWhenGoBackToScreen1() {
        var numberOnScreen1 = -1
        var restorableNumberOnScreen1 = -1
        setRestorableContent { [self] in
            let holder = rememberSaveableStateHolder()
            holder.SaveableStateProvider(screen.value) {
                if screen.value == Screens.Screen1 {
                    numberOnScreen1 = remember { next() }
                    restorableNumberOnScreen1 = rememberSaveable { next() }
                } else {
                    // screen 2
                    _ = remember { 100 }
                }
            }
        }

        XCTAssertEqual(numberOnScreen1, 0)
        XCTAssertEqual(restorableNumberOnScreen1, 1)
        show(Screens.Screen2)

        numberOnScreen1 = -1
        restorableNumberOnScreen1 = -1
        // switch back to screen1
        show(Screens.Screen1)

        XCTAssertEqual(numberOnScreen1, 2)
        XCTAssertEqual(restorableNumberOnScreen1, 1)
    }

    func testSimpleRestoreOnlyOneScreen() {
        var number = -1
        var restorableNumber = -1
        setRestorableContent { [self] in
            let holder = rememberSaveableStateHolder()
            holder.SaveableStateProvider(Screens.Screen1) {
                number = remember { next() }
                restorableNumber = rememberSaveable { next() }
            }
        }

        XCTAssertEqual(number, 0)
        XCTAssertEqual(restorableNumber, 1)
        number = -1
        restorableNumber = -1

        emulateSavedInstanceStateRestore()

        XCTAssertEqual(number, 2)
        XCTAssertEqual(restorableNumber, 1)
    }

    func testSwitchToScreen2AndRestore() {
        var numberOnScreen2 = -1
        var restorableNumberOnScreen2 = -1
        setRestorableContent { [self] in
            let holder = rememberSaveableStateHolder()
            holder.SaveableStateProvider(screen.value) {
                if screen.value == Screens.Screen2 {
                    numberOnScreen2 = remember { next() }
                    restorableNumberOnScreen2 = rememberSaveable { next() }
                }
            }
        }

        show(Screens.Screen2)

        XCTAssertEqual(numberOnScreen2, 0)
        XCTAssertEqual(restorableNumberOnScreen2, 1)
        numberOnScreen2 = -1
        restorableNumberOnScreen2 = -1

        emulateSavedInstanceStateRestore()

        XCTAssertEqual(numberOnScreen2, 2)
        XCTAssertEqual(restorableNumberOnScreen2, 1)
    }

    func testStateOfScreen1IsSavedAndRestoredWhileWeAreOnScreen2() {
        var numberOnScreen1 = -1
        var restorableNumberOnScreen1 = -1
        setRestorableContent { [self] in
            let holder = rememberSaveableStateHolder()
            holder.SaveableStateProvider(screen.value) {
                if screen.value == Screens.Screen1 {
                    numberOnScreen1 = remember { next() }
                    restorableNumberOnScreen1 = rememberSaveable { next() }
                } else {
                    // screen 2
                }
            }
        }

        XCTAssertEqual(numberOnScreen1, 0)
        XCTAssertEqual(restorableNumberOnScreen1, 1)
        show(Screens.Screen2)

        numberOnScreen1 = -1
        restorableNumberOnScreen1 = -1

        emulateSavedInstanceStateRestore()

        // switch back to screen1
        show(Screens.Screen1)

        XCTAssertEqual(numberOnScreen1, 2)
        XCTAssertEqual(restorableNumberOnScreen1, 1)
    }

    /// One saveable number on screen 1, nothing on screen 2.
    private func numberOnScreen1(_ holder: @escaping (SaveableStateHolder) -> Void, _ number: @escaping (Int) -> Void) {
        setRestorableContent { [self] in
            let stateHolder = rememberSaveableStateHolder()
            holder(stateHolder)
            stateHolder.SaveableStateProvider(screen.value) {
                if screen.value == Screens.Screen1 {
                    number(rememberSaveable { next() })
                } else {
                    // screen 2
                }
            }
        }
    }

    func testWeCanSkipSavingForCurrentScreen() {
        var restorableStateHolder: SaveableStateHolder?
        var restorableNumberOnScreen1 = -1
        numberOnScreen1({ restorableStateHolder = $0 }) { restorableNumberOnScreen1 = $0 }

        XCTAssertEqual(restorableNumberOnScreen1, 0)
        restorableNumberOnScreen1 = -1
        restorableStateHolder!.removeState(Screens.Screen1)
        show(Screens.Screen2)

        // switch back to screen1
        show(Screens.Screen1)

        XCTAssertEqual(restorableNumberOnScreen1, 1)
    }

    func testWeCanRemoveAlreadySavedState() {
        var restorableStateHolder: SaveableStateHolder?
        var restorableNumberOnScreen1 = -1
        numberOnScreen1({ restorableStateHolder = $0 }) { restorableNumberOnScreen1 = $0 }

        XCTAssertEqual(restorableNumberOnScreen1, 0)
        restorableNumberOnScreen1 = -1
        show(Screens.Screen2)

        // switch back to screen1
        restorableStateHolder!.removeState(Screens.Screen1)
        show(Screens.Screen1)

        XCTAssertEqual(restorableNumberOnScreen1, 1)
    }

    func testRestoringStateOfThePreviousPageAfterCreatingBundle() {
        let showFirstPage = mutableStateOf(true)
        var firstPageState: MutableState<Int>?

        let registry = SaveableStateRegistry()
        compose {
            CompositionLocalProvider(LocalSaveableStateRegistry.provides(registry)) {
                let holder = rememberSaveableStateHolder()
                holder.SaveableStateProvider(showFirstPage.value) {
                    if showFirstPage.value {
                        firstPageState = rememberSaveable { mutableStateOf(0) }
                    }
                }
            }
        }

        XCTAssertEqual(firstPageState!.value, 0)
        // change the value, so we can assert this change will be restored
        firstPageState!.value = 1
        firstPageState = nil
        showFirstPage.value = false
        advance()

        _ = registry.performSavePropertyList() // Google's doFakeSave
        showFirstPage.value = true
        advance()

        XCTAssertEqual(firstPageState!.value, 1)
    }

    func testSaveNothingWhenNoRememberSaveableIsUsedInternally() {
        let showFirstPage = mutableStateOf(true)
        let registry = SaveableStateRegistry(canBeSaved: { _ in true })

        compose {
            CompositionLocalProvider(LocalSaveableStateRegistry.provides(registry)) {
                let holder = rememberSaveableStateHolder()
                holder.SaveableStateProvider(showFirstPage.value) {}
            }
        }

        showFirstPage.value = false
        advance()

        XCTAssertTrue(registry.performSave().isEmpty, "\(registry.performSave())")
    }

    /// Google also checks each page's `SavedStateRegistryOwner`, which only Android's UI has.
    func testChildLocalCompositionsAreSet() {
        let key = mutableStateOf(1)
        let rootRegistry = SaveableStateRegistry(canBeSaved: { _ in true })

        var localRegistries: [SaveableStateRegistry] = []
        compose {
            CompositionLocalProvider(LocalSaveableStateRegistry.provides(rootRegistry)) {
                let holder = rememberSaveableStateHolder()
                holder.SaveableStateProvider(key.value) {
                    localRegistries.append(LocalSaveableStateRegistry.current!)
                }
            }
        }

        for next in 2...5 {
            key.value = next
            advance()
        }

        XCTAssertEqual(localRegistries.count, 5)
        XCTAssertFalse(localRegistries.contains { $0 === rootRegistry })
        XCTAssertEqual(Set(localRegistries.map(ObjectIdentifier.init)).count, 5)
    }

    /// The page's node: reused for another key where Compose reuses it, a new one on Apple, where the content is under `key`.
    func testNodesAfterAnotherKey() {
        setRestorableContent { [self] in
            rememberSaveableStateHolder().SaveableStateProvider(screen.value) { Linear {} }
        }
        let first = root.children.first
        XCTAssertNotNil(first)
        show(.Screen2)
        #if os(Android) || os(Linux) || os(WASI)
        XCTAssertTrue(first === root.children.first)
        #else
        XCTAssertFalse(first === root.children.first)
        #endif
    }

    func testKeysPropertyIsUpdated() {
        var holder: SaveableStateHolder?
        var keySetSize = 0
        let activeKey = mutableStateOf(nil as String?)
        setRestorableContent {
            let localHolder = rememberSaveableStateHolder()
            holder = localHolder
            // Reading the size here ensures our test recomposes when the set changes,
            // which validates the observability of the `keys` property.
            keySetSize = localHolder.keys.count
            if let active = activeKey.value {
                localHolder.SaveableStateProvider(active) {
                    // content
                }
            }
        }

        func expect(_ keys: Set<AnyHashable>, file: StaticString = #filePath, line: UInt = #line) {
            advance()
            XCTAssertEqual(keySetSize, keys.count, file: file, line: line)
            XCTAssertEqual(holder!.keys, keys, file: file, line: line)
        }
        // The set should be empty before any keys are provided.
        expect([])

        // Composing a key should add it to the set.
        activeKey.value = "A"
        expect(["A"])

        // Composing a new key should add it, and the previously composed key ("A")
        // should remain in the set because it is now saved.
        activeKey.value = "B"
        expect(["A", "B"])

        // Disposing the active key ("B") should save it, but not remove it from the set.
        // Keys should only be removed when explicitly calling `removeState`.
        activeKey.value = nil
        expect(["A", "B"])

        // `removeState` must work for keys that are currently saved (not composed).
        holder!.removeState("A")
        expect(["B"])

        // Re-composing "B" should just make it active again, not change the set.
        activeKey.value = "B"
        expect(["B"])

        // `removeState` must also work for keys that are currently active (composed).
        holder!.removeState("B")
        expect([])
    }

    func testKeysPropertyIsRestored() {
        var holder: SaveableStateHolder?
        let activeKey = mutableStateOf(nil as String?)
        setRestorableContent {
            let localHolder = rememberSaveableStateHolder()
            holder = localHolder
            if let active = activeKey.value {
                localHolder.SaveableStateProvider(active) {
                    // Force the state to be non-empty so it survives process death
                    // and bypasses the bundle size optimization that drops empty keys.
                    _ = rememberSaveable { "state_for_\(active)" }
                }
            }
        }

        // Set up a state where "A" is saved and "B" is active.
        activeKey.value = "A"
        advance()
        activeKey.value = "B"
        advance()

        // Verify the pre-condition before restoration.
        XCTAssertEqual(holder!.keys, ["A", "B"])

        emulateSavedInstanceStateRestore()

        // After restoration, the new holder instance must repopulate its `keys` set
        // from the `savedStates` map it received during its reconstruction.
        // "B" is composed again, while "A" remains in the saved state.
        XCTAssertEqual(holder!.keys, ["A", "B"])

        // Verify `removeState` still works correctly on restored, saved keys.
        holder!.removeState("A")
        advance()
        XCTAssertEqual(holder!.keys, ["B"])

        // Verify `removeState` still works correctly on restored, active keys.
        holder!.removeState("B")
        advance()
        XCTAssertEqual(holder!.keys, [])
    }
}

// Not reached:
// - childStateProviderWorksInAnotherThread, childSavedStateRegistryRestores: both are about the page's androidx
//   `SavedStateRegistryOwner`, which only Android's UI gives (`LocalSavedStateRegistryOwner`); a test would have to call it over JNI.
