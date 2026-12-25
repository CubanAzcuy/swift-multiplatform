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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's RetainTests.kt. One composer: the LinkComposer and GapComposer forms of a test run the same body.
import XCTest
@testable import SwiftMultiplatformRuntime

final class RetainTests: CompositionTestCase {
    private var recomposeScope: RecomposeScope!
    private var factoryResults: [CountingRetainObject] = []
    private var lastSeen: CountingRetainObject?

    /// Kotlin's `retain`: `NSObject` has a `retain` of its own that hides ours in a test class.
    private func retain<T>(_ keys: AnyHashable..., file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                           _ calculation: () -> T) -> T {
        retainImpl(keys, file, line, column, calculation)
    }

    private func make() -> CountingRetainObject {
        let made = CountingRetainObject()
        factoryResults.append(made)
        return made
    }

    private func makeOnce() -> CountingRetainObject {
        XCTAssertEqual(factoryResults.count, 0, "Factory should only be called once")
        return make()
    }

    private func invalidate() { recomposeScope.invalidate() }

    func testRetain_notRetaining_remember() {
        let store = ManagedRetainedValuesStore()

        compose { [self] in
            LocalRetainedValuesStoreProvider(store) {
                lastSeen = retain { makeOnce() }
            }
        }

        let retained = factoryResults[0]
        XCTAssertTrue(retained === lastSeen)
        retained.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)
    }

    func testRetain_notRetaining_recompose() {
        let store = ManagedRetainedValuesStore()

        compose { [self] in
            LocalRetainedValuesStoreProvider(store) {
                recomposeScope = currentRecomposeScope
                lastSeen = retain { makeOnce() }
            }
        }

        let retained = factoryResults[0]
        XCTAssertTrue(retained === lastSeen)
        retained.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)
        invalidate()
        expectNoChanges()
        XCTAssertTrue(retained === lastSeen)
        retained.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)
    }

    func testRetain_notRetaining_reconstruct() {
        let store = ManagedRetainedValuesStore()
        var showContent = true

        store.disableRetainingExitedValues()

        compose { [self] in
            recomposeScope = currentRecomposeScope
            if showContent {
                LocalRetainedValuesStoreProvider(store) {
                    lastSeen = retain { make() }
                }
            }
        }

        XCTAssertEqual(factoryResults.count, 1)
        XCTAssertTrue(factoryResults.last === lastSeen)
        let firstResult = factoryResults.last!
        firstResult.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)

        showContent = false
        lastSeen = nil
        invalidate()
        expectChanges()
        XCTAssertNil(lastSeen)
        firstResult.assertCounts(retained: 1, entered: 1, exited: 1, retired: 1)

        showContent = true
        invalidate()
        expectChanges()
        XCTAssertEqual(factoryResults.count, 2)
        XCTAssertTrue(factoryResults.last === lastSeen)
        let secondResult = factoryResults.last!
        firstResult.assertCounts(retained: 1, entered: 1, exited: 1, retired: 1)
        secondResult.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)
    }

    func testRetain_inForgetfulStore_synonymousToRemember() {
        var includeContent = true

        compose { [self] in
            XCTAssertTrue(ForgetfulRetainedValuesStore.shared === LocalRetainedValuesStore.current,
                          "Composition should use the ForgetfulRetainedValuesStore by default")

            recomposeScope = currentRecomposeScope
            if includeContent {
                lastSeen = retain { makeOnce() }
            }
        }

        let retained1 = factoryResults[0]
        XCTAssertTrue(retained1 === lastSeen)
        retained1.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)

        includeContent = false
        invalidate()
        advance()
        retained1.assertCounts(retained: 1, entered: 1, exited: 1, retired: 1)

        includeContent = true
        factoryResults = []
        invalidate()
        advance()
        let retained2 = factoryResults[0]
        XCTAssertTrue(retained2 === lastSeen)
        XCTAssertFalse(retained1 === retained2)
        retained1.assertCounts(retained: 1, entered: 1, exited: 1, retired: 1)
        retained2.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)
    }

    func testRetain_retaining_remember() {
        let store = ManagedRetainedValuesStore()
        store.enableRetainingExitedValues()

        compose { [self] in
            LocalRetainedValuesStoreProvider(store) {
                lastSeen = retain { makeOnce() }
            }
        }

        let retained = factoryResults[0]
        XCTAssertTrue(retained === lastSeen)
        retained.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)
    }

    func testRetain_retaining_recompose() {
        let store = ManagedRetainedValuesStore()
        store.enableRetainingExitedValues()

        compose { [self] in
            LocalRetainedValuesStoreProvider(store) {
                recomposeScope = currentRecomposeScope
                lastSeen = retain { makeOnce() }
            }
        }

        let retained = factoryResults[0]
        XCTAssertTrue(retained === lastSeen)
        retained.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)
        invalidate()
        expectNoChanges()
        XCTAssertTrue(retained === lastSeen)
        retained.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)
    }

    func testRetain_retaining_reconstruct() {
        let store = ManagedRetainedValuesStore()
        store.enableRetainingExitedValues()
        var showContent = true

        compose { [self] in
            recomposeScope = currentRecomposeScope
            if showContent {
                LocalRetainedValuesStoreProvider(store) {
                    lastSeen = retain { makeOnce() }
                }
            }
        }

        let retained = factoryResults[0]
        XCTAssertTrue(retained === lastSeen)
        retained.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)

        showContent = false
        lastSeen = nil
        invalidate()
        expectChanges()
        XCTAssertNil(lastSeen)
        retained.assertCounts(retained: 1, entered: 1, exited: 1, retired: 0)

        showContent = true
        invalidate()
        expectChanges()
        XCTAssertTrue(retained === lastSeen)
        retained.assertCounts(retained: 1, entered: 2, exited: 1, retired: 0)
    }

    /// `retain(key)` under `store`; the scope to invalidate is inside the provider or outside it.
    private func keyed(_ store: ManagedRetainedValuesStore, scopeOutside: Bool = false, _ key: @escaping () -> String) {
        compose { [self] in
            if scopeOutside { recomposeScope = currentRecomposeScope }
            LocalRetainedValuesStoreProvider(store) {
                if !scopeOutside { recomposeScope = currentRecomposeScope }
                lastSeen = retain(key()) { make() }
            }
        }
    }

    func testRetain_recomputesForNewKeys_whenNotRetaining() {
        let store = ManagedRetainedValuesStore()
        var key = "123"

        keyed(store) { key }

        XCTAssertEqual(factoryResults.count, 1)
        XCTAssertTrue(factoryResults.last === lastSeen)
        let firstResult = factoryResults.last!
        firstResult.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)

        key = "456"
        lastSeen = nil
        invalidate()
        expectChanges()
        XCTAssertEqual(factoryResults.count, 2)
        XCTAssertTrue(factoryResults.last === lastSeen)
        let secondResult = factoryResults.last!
        firstResult.assertCounts(retained: 1, entered: 1, exited: 1, retired: 1)
        secondResult.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)

        key = "123"
        lastSeen = nil
        invalidate()
        expectChanges()
        XCTAssertEqual(factoryResults.count, 3)
        XCTAssertTrue(factoryResults.last === lastSeen)
        let thirdResult = factoryResults.last!
        firstResult.assertCounts(retained: 1, entered: 1, exited: 1, retired: 1)
        secondResult.assertCounts(retained: 1, entered: 1, exited: 1, retired: 1)
        thirdResult.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)
    }

    func testRetain_reusesForPreviousKeys_whenNotRetaining() {
        let store = ManagedRetainedValuesStore()
        var key = "123"

        keyed(store) { key }

        XCTAssertEqual(factoryResults.count, 1)
        XCTAssertTrue(factoryResults.last === lastSeen)
        let firstResult = factoryResults.last!
        firstResult.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)

        key = "123"
        lastSeen = nil
        invalidate()
        expectNoChanges()
        XCTAssertEqual(factoryResults.count, 1)
        XCTAssertTrue(factoryResults.last === lastSeen)
        firstResult.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)
    }

    func testRetain_forgetsValuesWhenKeysChange_whenNotRetaining() {
        let store = ManagedRetainedValuesStore()
        var key = "123"

        keyed(store, scopeOutside: true) { key }

        XCTAssertEqual(factoryResults.count, 1)
        XCTAssertTrue(factoryResults.last === lastSeen)
        let firstResult = factoryResults.last!
        firstResult.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)

        store.enableRetainingExitedValues()
        key = "456"
        lastSeen = nil
        invalidate()
        expectChanges()
        XCTAssertEqual(factoryResults.count, 2)
        XCTAssertTrue(factoryResults.last === lastSeen)
        let secondResult = factoryResults.last!
        firstResult.assertCounts(retained: 1, entered: 1, exited: 1, retired: 1)
        secondResult.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)

        key = "123"
        lastSeen = nil
        invalidate()
        expectChanges()
        XCTAssertEqual(factoryResults.count, 3)
        XCTAssertTrue(factoryResults.last === lastSeen)
        XCTAssertFalse(firstResult === factoryResults.last)
        let thirdResult = factoryResults.last!
        firstResult.assertCounts(retained: 1, entered: 1, exited: 1, retired: 1)
        secondResult.assertCounts(retained: 1, entered: 1, exited: 1, retired: 1)
        thirdResult.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)
    }

    func testRetain_remembersValuesWithSameKeys_whenRetaining() {
        let store = ManagedRetainedValuesStore()
        var key = "123"

        keyed(store) { key }

        XCTAssertEqual(factoryResults.count, 1)
        XCTAssertTrue(factoryResults.last === lastSeen)
        let firstResult = factoryResults.last!
        firstResult.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)

        store.enableRetainingExitedValues()
        key = "123"
        lastSeen = nil
        invalidate()
        expectNoChanges()
        XCTAssertEqual(factoryResults.count, 1)
        XCTAssertTrue(factoryResults.last === lastSeen)
        firstResult.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)
    }

    private var callbackLog: [String] = []

    private func logging(_ name: String) -> LoggingRetainObject { LoggingRetainObject(name) { [self] in callbackLog.append($0) } }

    func testRetainObserver_callbackOrdering() {
        let store = ManagedRetainedValuesStore()
        var includeContent = true
        var retainedValues: [LoggingRetainObject] = []

        let retainSequence = [logging("Foo"), logging("Bar"), logging("Baz"), logging("Buzz")]

        compose { [self] in
            recomposeScope = currentRecomposeScope
            if includeContent {
                LocalRetainedValuesStoreProvider(store) {
                    var values: [LoggingRetainObject] = []
                    values.append(retain { retainSequence[0] })
                    values.append(retain { retainSequence[1] })
                    values.append(retain { retainSequence[2] })
                    values.append(retain { retainSequence[3] })
                    retainedValues = values
                }
            }
        }

        func check(_ expected: [String], file: StaticString = #filePath, line: UInt = #line) {
            XCTAssertTrue(retainSequence.elementsEqual(retainedValues, by: ===), "Retained unexpected objects", file: file, line: line)
            XCTAssertEqual(callbackLog, expected, file: file, line: line)
            callbackLog = []
        }
        func recompose(_ include: Bool) {
            includeContent = include
            invalidate()
            advance()
        }
        let retainedAll = ["Retain(Foo)", "EnterComposition(Foo)", "Retain(Bar)", "EnterComposition(Bar)",
                           "Retain(Baz)", "EnterComposition(Baz)", "Retain(Buzz)", "EnterComposition(Buzz)"]
        let exitedAll = ["ExitComposition(Buzz)", "ExitComposition(Baz)", "ExitComposition(Bar)", "ExitComposition(Foo)"]
        check(retainedAll)

        store.enableRetainingExitedValues()
        recompose(false)
        check(exitedAll)

        recompose(true)
        store.disableRetainingExitedValues()
        check(["EnterComposition(Foo)", "EnterComposition(Bar)", "EnterComposition(Baz)", "EnterComposition(Buzz)"])

        recompose(false)
        check(["ExitComposition(Buzz)", "Retire(Buzz)", "ExitComposition(Baz)", "Retire(Baz)",
               "ExitComposition(Bar)", "Retire(Bar)", "ExitComposition(Foo)", "Retire(Foo)"])

        recompose(true)
        check(retainedAll)

        store.enableRetainingExitedValues()
        recompose(false)
        check(exitedAll)

        store.disableRetainingExitedValues()
        XCTAssertEqual(callbackLog, ["Retire(Buzz)", "Retire(Baz)", "Retire(Bar)", "Retire(Foo)"])
    }

    func testRetain_callbackOrdering_relativeToRememberObserver() {
        let store = ManagedRetainedValuesStore()
        var includeContent = true
        var retainedValues: [AnyObject] = []

        func remembering(_ name: String) -> LoggingRememberObject { LoggingRememberObject(name) { [self] in callbackLog.append($0) } }
        let foo = logging("RetainedFoo"), rememberedFoo = remembering("RememberedFoo"), bar = logging("RetainedBar")
        let rememberedBar = remembering("RememberedBar"), baz = logging("RetainedBaz")
        let retainSequence: [AnyObject] = [foo, rememberedFoo, bar, rememberedBar, baz]

        compose { [self] in
            recomposeScope = currentRecomposeScope
            if includeContent {
                LocalRetainedValuesStoreProvider(store) {
                    var values: [AnyObject] = []
                    values.append(retain { foo })
                    values.append(remember { rememberedFoo })
                    values.append(retain { bar })
                    values.append(remember { rememberedBar })
                    values.append(retain { baz })
                    retainedValues = values
                }
            }
        }

        func check(_ expected: [String], file: StaticString = #filePath, line: UInt = #line) {
            XCTAssertTrue(retainSequence.elementsEqual(retainedValues, by: ===), "Retained unexpected objects", file: file, line: line)
            XCTAssertEqual(callbackLog, expected, file: file, line: line)
            callbackLog = []
        }
        func recompose(_ include: Bool) {
            includeContent = include
            invalidate()
            advance()
        }
        let retainedAll = ["Retain(RetainedFoo)", "EnterComposition(RetainedFoo)", "Remember(RememberedFoo)",
                           "Retain(RetainedBar)", "EnterComposition(RetainedBar)", "Remember(RememberedBar)",
                           "Retain(RetainedBaz)", "EnterComposition(RetainedBaz)"]
        let exitedAll = ["ExitComposition(RetainedBaz)", "Forget(RememberedBar)", "ExitComposition(RetainedBar)",
                         "Forget(RememberedFoo)", "ExitComposition(RetainedFoo)"]
        check(retainedAll)

        store.enableRetainingExitedValues()
        recompose(false)
        check(exitedAll)

        recompose(true)
        store.disableRetainingExitedValues()
        check(["EnterComposition(RetainedFoo)", "Remember(RememberedFoo)", "EnterComposition(RetainedBar)",
               "Remember(RememberedBar)", "EnterComposition(RetainedBaz)"])

        recompose(false)
        check(["ExitComposition(RetainedBaz)", "Retire(RetainedBaz)", "Forget(RememberedBar)", "ExitComposition(RetainedBar)",
               "Retire(RetainedBar)", "Forget(RememberedFoo)", "ExitComposition(RetainedFoo)", "Retire(RetainedFoo)"])

        recompose(true)
        check(retainedAll)

        store.enableRetainingExitedValues()
        recompose(false)
        check(exitedAll)

        store.disableRetainingExitedValues()
        XCTAssertEqual(callbackLog, ["Retire(RetainedBaz)", "Retire(RetainedBar)", "Retire(RetainedFoo)"])
    }

    func testChangingRetainedValuesStore_adoptsObjectsToNewScope() {
        var store: RetainedValuesStore = enabledStore()
        var includeContent = true

        compose { [self] in
            recomposeScope = currentRecomposeScope
            if includeContent {
                LocalRetainedValuesStoreProvider(store) {
                    _ = retain { make() }
                }
            }
        }

        store = enabledStore()
        invalidate()
        advance()
        XCTAssertEqual(factoryResults.count, 1, "Only one object should be retained")
        let retained = factoryResults[0]
        retained.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)

        store = ForgetfulRetainedValuesStore.shared
        invalidate()
        advance()
        XCTAssertEqual(factoryResults.count, 1, "Only one object should be retained")
        retained.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)

        let last = ManagedRetainedValuesStore()
        store = last
        invalidate()
        advance()
        XCTAssertEqual(factoryResults.count, 1, "Only one object should be retained")
        retained.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)

        last.enableRetainingExitedValues()
        includeContent = false
        invalidate()
        advance()
        XCTAssertEqual(factoryResults.count, 1, "Only one object should be retained")
        retained.assertCounts(retained: 1, entered: 1, exited: 1, retired: 0)

        last.disableRetainingExitedValues()
        retained.assertCounts(retained: 1, entered: 1, exited: 1, retired: 1)
    }

    private func enabledStore() -> ManagedRetainedValuesStore {
        let store = ManagedRetainedValuesStore()
        store.enableRetainingExitedValues()
        return store
    }

    /// A value kept while the content was away, that the content does not ask for when it returns, is retired then.
    func testRetain_unclaimedValueIsRetiredWhenContentReturns() {
        let store = enabledStore()
        let show = mutableStateOf(true)
        var key = "1"
        compose { [self] in
            if show.value { LocalRetainedValuesStoreProvider(store) { lastSeen = retain(key) { make() } } }
        }
        show.value = false
        advance()
        factoryResults[0].assertCounts(retained: 1, entered: 1, exited: 1, retired: 0)
        key = "2"
        show.value = true
        advance()
        factoryResults[0].assertCounts(retained: 1, entered: 1, exited: 1, retired: 1)
    }

    func testRetain_inMovableContent_experiencesOriginRetentionPolicy() {
        let store = ManagedRetainedValuesStore()
        var showContent = true

        compose { [self] in
            recomposeScope = currentRecomposeScope
            let content = remember {
                movableContentOf { [self] in
                    _ = retain { make() }
                }
            }
            if showContent {
                LocalRetainedValuesStoreProvider(store) { Linear { content() } }
            }
        }

        XCTAssertEqual(factoryResults.count, 1, "Only one object should be retained")
        let retained = factoryResults[0]
        retained.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)

        func recompose(_ show: Bool) {
            showContent = show
            invalidate()
            advance()
            XCTAssertEqual(factoryResults.count, 1, "Only one object should be retained")
        }
        store.enableRetainingExitedValues()
        recompose(false)
        retained.assertCounts(retained: 1, entered: 1, exited: 1, retired: 0)

        recompose(true)
        retained.assertCounts(retained: 1, entered: 2, exited: 1, retired: 0)

        store.disableRetainingExitedValues()
        store.enableRetainingExitedValues()
        recompose(false)
        retained.assertCounts(retained: 1, entered: 2, exited: 2, retired: 0)
        store.disableRetainingExitedValues()
        retained.assertCounts(retained: 1, entered: 2, exited: 2, retired: 1)
    }

    func testRetain_inMovableContent_adoptsToDestinationScope() {
        let storeA = ManagedRetainedValuesStore(), storeB = enabledStore()
        var moveContent = false
        var showContent = true

        compose { [self] in
            recomposeScope = currentRecomposeScope
            let content = remember {
                movableContentOf { [self] in
                    _ = retain { make() }
                }
            }
            if showContent {
                LocalRetainedValuesStoreProvider(storeA) { Linear { if !moveContent { content() } } }
                LocalRetainedValuesStoreProvider(storeB) { Linear { if moveContent { content() } } }
            }
        }

        XCTAssertEqual(factoryResults.count, 1, "Only one object should be retained")
        let retained = factoryResults[0]
        retained.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)

        moveContent = true
        invalidate()
        advance()
        XCTAssertEqual(factoryResults.count, 1, "Only one object should be retained")
        retained.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0)

        showContent = false
        invalidate()
        advance()
        XCTAssertEqual(factoryResults.count, 1, "Only one object should be retained")
        retained.assertCounts(retained: 1, entered: 1, exited: 1, retired: 0)

        storeB.disableRetainingExitedValues()
        retained.assertCounts(retained: 1, entered: 1, exited: 1, retired: 1)
    }

    func testRetain_duplicateRetainKeys() {
        let store = enabledStore()
        var showContent = true

        compose { [self] in
            recomposeScope = currentRecomposeScope
            if showContent {
                LocalRetainedValuesStoreProvider(store) {
                    factoryResults.append(retain { CountingRetainObject() })
                    factoryResults.append(retain { CountingRetainObject() })
                    factoryResults.append(retain { CountingRetainObject() })
                    factoryResults.append(retain { CountingRetainObject() })
                    factoryResults.append(retain { CountingRetainObject() })
                }
            }
        }

        let initialRetainedValues = factoryResults
        factoryResults = []
        XCTAssertEqual(initialRetainedValues.count, 5)
        initialRetainedValues.forEach { $0.assertCounts(retained: 1, entered: 1, exited: 0, retired: 0) }

        showContent = false
        invalidate()
        expectChanges()
        XCTAssertEqual(factoryResults.count, 0)
        initialRetainedValues.forEach { $0.assertCounts(retained: 1, entered: 1, exited: 1, retired: 0) }

        showContent = true
        invalidate()
        expectChanges()
        XCTAssertTrue(initialRetainedValues.elementsEqual(factoryResults, by: ===))
        initialRetainedValues.forEach { $0.assertCounts(retained: 1, entered: 2, exited: 1, retired: 0) }
    }

    func testRetain_explicitKey_groupCollision() {
        let store = enabledStore()
        var showContent = true
        var banFactoryObjectCreation = false

        compose { [self] in
            recomposeScope = currentRecomposeScope
            if showContent {
                LocalRetainedValuesStoreProvider(store) {
                    var hashes = Set<Int>()
                    // A loop, so the two "A" groups are at one place in the source and share their hash.
                    for (index, value) in ["X1", "X2"].enumerated() {
                        key("A") {
                            XCTAssertEqual(hashes.insert(Composer.current!.currentCompositeKeyHash).inserted, index == 0)
                            key("X") {
                                XCTAssertEqual(hashes.insert(Composer.current!.currentCompositeKeyHash).inserted, index == 0)
                                let text: String = retain {
                                    XCTAssertFalse(banFactoryObjectCreation, "Attempted to execute factory")
                                    return value
                                }
                                Text(text)
                            }
                        }
                    }
                }
            }
        }

        validate {
            $0.Text("X1")
            $0.Text("X2")
        }

        showContent = false
        banFactoryObjectCreation = true
        invalidate()
        expectChanges()
        validate { _ in }

        showContent = true
        invalidate()
        expectChanges()
        validate {
            $0.Text("X1")
            $0.Text("X2")
        }
    }

    private func abandonComposition() {
        let failComposition = mutableStateOf(false)
        let store1 = ManagedRetainedValuesStore(), store2 = ManagedRetainedValuesStore()
        composition.onError = { _ in }

        compose { [self] in
            LocalRetainedValuesStoreProvider(store1) {
                _ = retain { logging("A") }
                if failComposition.value {
                    _ = retain { logging("B") }
                }
            }

            LocalRetainedValuesStoreProvider(store2) {
                _ = retain { logging("C") }
                if failComposition.value {
                    _ = retain { logging("D") }
                }
            }

            if failComposition.value {
                callbackLog.append("throw")
                reportCompositionError(TestError(message: "Abandoning composition"))
            }
        }

        XCTAssertEqual(callbackLog, ["Retain(A)", "EnterComposition(A)", "Retain(C)", "EnterComposition(C)"])
        failComposition.value = true
        callbackLog.append("recompose")
        advance()
        // Kotlin's composition test disposes what failed; here it is done by hand.
        composition.dispose()

        let start = ["Retain(A)", "EnterComposition(A)", "Retain(C)", "EnterComposition(C)", "recompose", "throw"]
        func check(_ retired: [String], file: StaticString = #filePath, line: UInt = #line) {
            var expected = Array(start)
            expected += ["Unused(B)", "Unused(D)", "ExitComposition(C)", "ExitComposition(A)"] + retired
            var actual = callbackLog
            if actual.count > 7, actual[6] == "Unused(D)" { actual.swapAt(6, 7) } // in any order
            XCTAssertEqual(actual, expected, file: file, line: line)
        }
        check([])

        store2.disableRetainingExitedValues()
        store1.disableRetainingExitedValues()

        check(["Retire(C)", "Retire(A)"])
    }

    func testAbandonCompositionTest_linkComposer() { abandonComposition() }

    func testAbandonCompositionTest_gapComposer() { abandonComposition() }

    func testRetainedContentHostInitializationTest() {
        let parentStore = ManagedRetainedValuesStore()
        let childStore = ManagedRetainedValuesStore()
        var retainedContentHostScope: RetainedValuesStore?
        let showContent = mutableStateOf(true)
        var retainedCounter = 0
        func counted() -> String {
            defer { retainedCounter += 1 }
            return String(retainedCounter)
        }

        compose { [self] in
            LocalRetainedValuesStoreProvider(parentStore) {
                if showContent.value {
                    LocalRetainedValuesStoreProvider(childStore) {
                        if let retainedContentHostScope {
                            XCTAssertTrue(retainedContentHostScope === LocalRetainedValuesStore.current)
                        } else {
                            retainedContentHostScope = LocalRetainedValuesStore.current
                        }

                        Text(retain { counted() })
                        Text(retain { counted() })
                        Text(retain { counted() })
                    }
                }
            }
        }

        validate {
            $0.Text("0")
            $0.Text("1")
            $0.Text("2")
        }
        expectNoChanges()
        XCTAssertNotNil(retainedContentHostScope, "retainedContentHostScope not initialized")
        XCTAssertTrue(retainedContentHostScope === childStore, "the child store is what is provided")
        XCTAssertFalse(isRetaining(retainedContentHostScope!))
    }

    private func isRetaining(_ store: RetainedValuesStore) -> Bool { (store as? ManagedRetainedValuesStore)?.isRetainingExitedValues ?? false }

    func testRetainLocalRetainedValuesStoreTest() {
        let parentStore = ManagedRetainedValuesStore()
        var childStore: ManagedRetainedValuesStore?
        let showContent = mutableStateOf(true)
        let showParent = mutableStateOf(true)
        var retainedCounter = 0
        func counted() -> String {
            defer { retainedCounter += 1 }
            return String(retainedCounter)
        }

        compose { [self] in
            if showParent.value {
                LocalRetainedValuesStoreProvider(parentStore) {
                    let retainedStore = retainManagedRetainedValuesStore()
                    if let childStore {
                        XCTAssertTrue(childStore === retainedStore)
                    }
                    childStore = retainedStore
                    if showContent.value {
                        LocalRetainedValuesStoreProvider(retainedStore) {
                            Text(retain { counted() })
                            Text(retain { counted() })
                            Text(retain { counted() })
                        }
                    }
                }
            }
        }

        let numbers: (MockViewValidator) -> Void = {
            $0.Text("0")
            $0.Text("1")
            $0.Text("2")
        }
        expectNoChanges()
        guard let child = childStore else { return XCTFail("Child retainedValuesStore was not initialized") }
        XCTAssertFalse(parentStore === child, "ProvideLocalRetainedValuesStore did not update the LocalRetainedValuesStore.")
        XCTAssertFalse(child.isRetainingExitedValues, "Child RetainedValuesStore should be initialized as not retaining")

        validate(numbers)

        showContent.value = false
        expectChanges()
        validate { _ in }
        XCTAssertTrue(child.isRetainingExitedValues, "Child RetainedValuesStore should be retaining values when inactive")

        showContent.value = true
        expectChanges()
        validate(numbers)

        XCTAssertFalse(child.isRetainingExitedValues, "Child RetainedValuesStore should stop retaining after being restored")
        showParent.value = false
        expectChanges()
        validate { _ in }
        XCTAssertTrue(parentStore.isRetainingExitedValues, "Parent RetainedValuesStore should stop retaining after being restored")
        XCTAssertTrue(child.isRetainingExitedValues, "Child RetainedValuesStore should match parent state")

        parentStore.disableRetainingExitedValues()
        XCTAssertFalse(parentStore.isRetainingExitedValues, "Parent RetainedValuesStore should forget all retained values when disabled")
        XCTAssertFalse(child.isRetainingExitedValues, "Child RetainedValuesStore be retired with parent")
    }

    func testRetainedValuesStoreRegistry_retainsScopes() {
        let knownKeys = ["A", "B", "C", "D", "E", "F"]
        let visibleKeys = mutableStateOf(Array(knownKeys.prefix(3)))
        var retainedValues: [String: [CountingRetainObject]] = [:]

        compose { [self] in
            let registry = retainRetainedValuesStoreRegistry()
            for visibleKey in visibleKeys.value {
                key(visibleKey) {
                    registry.LocalRetainedValuesStoreProvider(visibleKey) {
                        for _ in 0..<5 {
                            _ = retain { () -> CountingRetainObject in
                                let made = CountingRetainObject()
                                retainedValues[visibleKey, default: []].append(made)
                                return made
                            }
                        }
                    }
                }
            }
        }

        /// Five values for each of `keys` (none for the others), with these counts.
        func check(_ keys: [String], _ entered: Int, _ exited: Int, file: StaticString = #filePath, line: UInt = #line) {
            for key in keys {
                let values = retainedValues[key] ?? []
                XCTAssertEqual(values.count, 5, "Retained an unexpected number of values for \"\(key)\"", file: file, line: line)
                values.forEach { $0.assertCounts(retained: 1, entered: entered, exited: exited, retired: 0, file: file, line: line) }
            }
        }
        let first = Array(knownKeys.prefix(3)), last = Array(knownKeys.suffix(3))

        check(first, 1, 0)
        for key in last { XCTAssertNil(retainedValues[key], "No values should be retained for key \"\(key)\"") }

        visibleKeys.value = knownKeys
        advance()
        check(knownKeys, 1, 0)

        visibleKeys.value = last
        advance()
        check(first, 1, 1)
        check(last, 1, 0)

        visibleKeys.value = knownKeys
        advance()
        check(first, 2, 1)
        check(last, 1, 0)
    }

    func testRetainedValuesStoreRegistry_clearChild_removesScope() {
        let provider = RetainedValuesStoreRegistry()
        var globalCounter = 0
        let includeA = mutableStateOf(true)
        let includeB = mutableStateOf(true)
        var storeA: ManagedRetainedValuesStore!
        var storeB: ManagedRetainedValuesStore!
        func counted() -> Int {
            defer { globalCounter += 1 }
            return globalCounter
        }
        compose { [self] in
            if includeA.value {
                provider.LocalRetainedValuesStoreProvider("A") {
                    storeA = LocalRetainedValuesStore.current as? ManagedRetainedValuesStore
                    Text("A:\(retain { counted() })")
                }
            }
            if includeB.value {
                provider.LocalRetainedValuesStoreProvider("B") {
                    storeB = LocalRetainedValuesStore.current as? ManagedRetainedValuesStore
                    Text("B:\(retain { counted() })")
                }
            }
        }

        var expectedAText = "A:0"
        let expectedBText = "B:1"
        validate {
            if includeA.value { $0.Text(expectedAText) }
            if includeB.value { $0.Text(expectedBText) }
        }

        includeA.value = false
        expectChanges()
        revalidate()
        let originalScopeA: ManagedRetainedValuesStore = storeA
        XCTAssertTrue(storeA.isRetainingExitedValues, "Removed scope should be retaining")
        XCTAssertFalse(storeB.isRetainingExitedValues, "Unremoved scope should be retaining")
        provider.clearChild("A")
        XCTAssertFalse(storeA.isRetainingExitedValues, "Cleared scope should stop retaining")

        expectedAText = "A:2"
        includeA.value = true
        expectChanges()
        revalidate()

        XCTAssertFalse(originalScopeA === storeA, "Cleared scope should be recreated when requested")
    }

    func testRetainRetainedValuesStoreRegistry_retireDispose() {
        let parentStore = ManagedRetainedValuesStore()
        var childStore: ManagedRetainedValuesStore!
        let includeParentStore = mutableStateOf(true)
        let includeChildStore = mutableStateOf(true)

        compose { [self] in
            if includeParentStore.value {
                LocalRetainedValuesStoreProvider(parentStore) {
                    _ = retain { logging("A") }
                    let registry = retainRetainedValuesStoreRegistry()
                    if includeChildStore.value {
                        registry.LocalRetainedValuesStoreProvider("B") {
                            childStore = LocalRetainedValuesStore.current as? ManagedRetainedValuesStore
                            _ = retain { logging("B") }
                        }
                    }
                }
            }
        }

        expectNoChanges()

        var expected = ["Retain(A)", "EnterComposition(A)", "Retain(B)", "EnterComposition(B)"]
        XCTAssertEqual(callbackLog, expected)

        XCTAssertFalse(childStore.isRetainingExitedValues)

        includeChildStore.value = false
        advance()

        expected.append("ExitComposition(B)")
        XCTAssertEqual(callbackLog, expected)

        XCTAssertTrue(childStore.isRetainingExitedValues)
        includeParentStore.value = false
        advance()
        expected.append("ExitComposition(A)")
        XCTAssertEqual(callbackLog, expected)

        XCTAssertTrue(parentStore.isRetainingExitedValues)
        XCTAssertTrue(childStore.isRetainingExitedValues)
        parentStore.disableRetainingExitedValues()
        XCTAssertFalse(childStore.isRetainingExitedValues)
        XCTAssertEqual(Array(callbackLog.prefix(expected.count)), expected)
        XCTAssertEqual(callbackLog.dropFirst(expected.count).sorted(), ["Retire(A)", "Retire(B)"])
    }

    /// Google runs the workflow from a `LaunchedEffect`; here the test runs it itself, after the composition that makes the content.
    func testProvideRetainedValuesStore_inPausableComposition() {
        let store = ManagedRetainedValuesStore()
        let enableProvider = mutableStateOf(true)
        let retainKey = mutableStateOf("A")
        var pausable: Composition!
        var applier: ViewApplier!

        let content: () -> Void = { [self] in
            if enableProvider.value {
                LocalRetainedValuesStoreProvider(store) {
                    let name = retainKey.value
                    _ = retain(name) { logging(name) }
                }
            }
        }
        compose {
            let parent = rememberCompositionContext()
            pausable = remember {
                let contentView = View("PausableContent")
                applier = ViewApplier(contentView)
                return Composition(rootNode: contentView, applier: applier, parent: parent)
            }
            DisposableEffect(0) { { pausable.dispose() } }
        }

        let paused = pausable.setPausableContentWithReuse(content)
        func resumeTillComplete() {
            while !paused.isComplete { paused.resume(shouldPause: { true }) }
        }
        func step(_ change: () -> Void = {}) {
            change()
            advance(ignorePendingWork: true)
            resumeTillComplete()
        }
        step()
        step { enableProvider.value = false }
        step { enableProvider.value = true }
        step { retainKey.value = "B" }
        step { enableProvider.value = false }
        step { enableProvider.value = true }
        paused.apply()

        XCTAssertEqual(Array(callbackLog.prefix(2)), ["Retain(B)", "EnterComposition(B)"], "\(callbackLog)")
        XCTAssertEqual(callbackLog.dropFirst(2).sorted(), ["Unused(A)", "Unused(A)", "Unused(B)"], "\(callbackLog)")
    }

    func testProvideRetainedValuesStore_inMovableContent() {
        let store = ManagedRetainedValuesStore()
        let movableContent = movableContentOf { [self] in
            LocalRetainedValuesStoreProvider(store) {
                _ = retain { logging("Movable") }
            }
        }

        let includeMovableContent = mutableStateOf(true)
        let moveContent = mutableStateOf(false)
        compose { [self] in
            if !includeMovableContent.value {
                LocalRetainedValuesStoreProvider(store) {
                    _ = retain { logging("NotMovable") }
                }
            } else {
                Linear { if !moveContent.value { movableContent() } }

                Linear { if moveContent.value { movableContent() } }
            }
        }

        func check(_ expected: [String], file: StaticString = #filePath, line: UInt = #line) {
            advance()
            XCTAssertEqual(callbackLog, expected, file: file, line: line)
            XCTAssertFalse(store.isRetainingExitedValues, file: file, line: line)
        }
        var expected = ["Retain(Movable)", "EnterComposition(Movable)"]
        check(expected)

        moveContent.value = true
        check(expected)

        includeMovableContent.value = false
        expected += ["Retain(NotMovable)", "EnterComposition(NotMovable)", "ExitComposition(Movable)", "Retire(Movable)"]
        check(expected)

        includeMovableContent.value = true
        expected += ["ExitComposition(NotMovable)", "Retain(Movable)", "EnterComposition(Movable)", "Retire(NotMovable)"]
        check(expected)
    }

    func testProvideRetainedValuesStore_withReturnPassthrough() {
        let store = ManagedRetainedValuesStore()
        var retainCount = 0
        var rememberCount = 0
        let capturedValue = mutableStateOf(0)
        let showContent = mutableStateOf(true)
        var invocations = 0
        compose { [self] in
            if showContent.value {
                let result = withLocalRetainedValuesStore(store) { () -> String in
                    let retained = retain { () -> Int in
                        defer { retainCount += 1 }
                        return retainCount
                    }
                    let remembered = remember { () -> Int in
                        defer { rememberCount += 1 }
                        return rememberCount
                    }
                    let captured = capturedValue.value
                    defer { invocations += 1 }
                    return "Retain: \(retained), Remembered: \(remembered), Captured: \(captured), Invocations: \(invocations)"
                }

                Text(result)
            }
        }

        validate { $0.Text("Retain: 0, Remembered: 0, Captured: 0, Invocations: 0") }

        capturedValue.value += 1
        advance()
        validate { $0.Text("Retain: 0, Remembered: 0, Captured: 1, Invocations: 1") }

        showContent.value = false
        advance()
        validate { _ in }

        showContent.value = true
        advance()
        validate { $0.Text("Retain: 0, Remembered: 1, Captured: 1, Invocations: 2") }

        store.disableRetainingExitedValues()
        showContent.value = false
        advance()
        validate { _ in }

        showContent.value = true
        advance()
        validate { $0.Text("Retain: 1, Remembered: 2, Captured: 1, Invocations: 3") }
    }
}

// Left out:
// - retain_throwsForRememberObserver_noScope, retain_throwsForRememberObserver_forgetfulStore,
//   retain_throwsForRememberObserver_controlledScope, retainedValuesStoreRegistry_manualDispose_linkComposer,
//   retainedValuesStoreRegistry_manualDispose_gapComposer: the error is a Swift precondition, which ends the process; no test can
//   catch it.

private final class CountingRetainObject: RetainObserver {
    private(set) var retained = 0, entered = 0, exited = 0, retired = 0, unused = 0

    func onRetained() { retained += 1 }
    func onEnteredComposition() { entered += 1; assertValidCounts() }
    func onExitedComposition() { exited += 1; assertValidCounts() }
    func onRetired() { retired += 1; assertValidCounts() }
    func onUnused() { unused += 1; assertValidCounts() }

    func assertCounts(retained: Int, entered: Int, exited: Int, retired: Int, unused: Int = 0, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual("[Retained: \(self.retained), Entered: \(self.entered), Exited: \(self.exited), Retired: \(self.retired), Unused: \(self.unused)]",
                       "[Retained: \(retained), Entered: \(entered), Exited: \(exited), Retired: \(retired), Unused: \(unused)]",
                       "Received an unexpected number of callback invocations", file: file, line: line)
    }

    private func assertValidCounts() {
        if retained == 0, entered + exited + retired > 0 { XCTFail("RetainObject received events without being retained") }
        if retained < retired { XCTFail("RetainObject was retired more times than it was retained") }
        if exited > entered { XCTFail("RetainObject exited the composition more times than it entered") }
        if entered > retained + exited { XCTFail("RetainObject re-entered the composition without first exiting") }
    }
}

private final class LoggingRetainObject: RetainObserver {
    let name: String
    let output: (String) -> Void
    init(_ name: String, _ output: @escaping (String) -> Void) { self.name = name; self.output = output }

    func onRetained() { output("Retain(\(name))") }
    func onEnteredComposition() { output("EnterComposition(\(name))") }
    func onExitedComposition() { output("ExitComposition(\(name))") }
    func onRetired() { output("Retire(\(name))") }
    func onUnused() { output("Unused(\(name))") }
}

private final class LoggingRememberObject: RememberObserver {
    let name: String
    let output: (String) -> Void
    init(_ name: String, _ output: @escaping (String) -> Void) { self.name = name; self.output = output }

    func onRemembered() { output("Remember(\(name))") }
    func onForgotten() { output("Forget(\(name))") }
    func onAbandoned() { output("Abandon(\(name))") }
}
