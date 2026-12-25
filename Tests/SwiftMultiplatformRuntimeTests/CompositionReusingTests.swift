/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's CompositionReusingTests.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

private final class Counted: RememberObserver, CustomStringConvertible {
    var currentlyRemembered = false
    var rememberCount = 0
    var forgottenCount = 0
    var abandonCount = 0
    var description: String { "Some text" }
    func onRemembered() { rememberCount += 1; currentlyRemembered = true }
    func onForgotten() { forgottenCount += 1; currentlyRemembered = false }
    func onAbandoned() { abandonCount += 1; currentlyRemembered = false }
}

private func compositeKeyHash() -> Int { Composer.current!.currentCompositeKeyHash }

final class CompositionReusingTests: CompositionTestCase {
    private func findTextWith(_ contains: String) -> View? {
        root.find { $0.name == "text" && $0.text?.contains(contains) == true }
    }

    func testCanReuse() {
        var lastData: MutableState<Int>?
        let key = mutableStateOf(0)

        compose {
            ReusableContent(key.value) {
                Linear {
                    let data = remember { mutableStateOf(1) }
                    lastData = data
                    Text("Key = \(key.value)")
                }
            }
        }

        validate { v in v.Linear { $0.Text("Key = \(key.value)") } }

        let firstData = lastData
        let nodes = root.flatten()

        key.value += 1
        expectChanges()
        revalidate()

        let nodesAfterChange = root.flatten()

        // Ensure nodes are reused
        XCTAssertEqual(nodes.map(ObjectIdentifier.init), nodesAfterChange.map(ObjectIdentifier.init))

        // Ensure remembers are not reused
        XCTAssertFalse(firstData === lastData, "Should not remember values when recycling")
    }

    func testCanRecycleAroundNonReusable() {
        let key = mutableStateOf(0)

        compose {
            ReusableContent(key.value) {
                Linear {
                    Text("Key = \(key.value)")
                    NonReusableText("Non-recyclable key = \(key.value)")
                }
            }
        }

        validate { v in
            v.Linear { v in
                v.Text("Key = \(key.value)")
                v.Text("Non-recyclable key = \(key.value)")
            }
        }

        let recycleText = findTextWith("Key")
        let nonRecycledText = findTextWith("Non-recyclable key")
        key.value += 1
        expectChanges()
        revalidate()

        XCTAssertTrue(recycleText === findTextWith("Key"), "Expected text to be recycled")
        XCTAssertFalse(nonRecycledText === findTextWith("Non-recyclable key"), "Expected non-recyclable text to be replaced")
    }

    func testRecyclableNodesInNonReusableContainerNotRecycled() {
        let key = mutableStateOf(0)

        compose {
            ReusableContent(key.value) {
                Linear {
                    Linear { Text("Key = \(key.value)") }
                    NonReusableLinear { Text("Non-recyclable key = \(key.value)") }
                    NonReusableLinear {}
                }
            }
        }

        validate { v in
            v.Linear { v in
                v.Linear { $0.Text("Key = \(key.value)") }
                v.Linear { $0.Text("Non-recyclable key = \(key.value)") }
                v.Linear { _ in }
            }
        }

        let recycleText = findTextWith("Key")
        let nonRecycledText = findTextWith("Non-recyclable key")
        key.value += 1
        expectChanges()
        revalidate()

        XCTAssertTrue(recycleText === findTextWith("Key"), "Expected text to be recycled")
        XCTAssertFalse(nonRecycledText === findTextWith("Non-recyclable key"), "Expected non-recyclable text to be replaced")
    }

    func testCompositeHashCodeReflectsReusableChanges() {
        let key = mutableStateOf(0)
        var lastCompositeHash = 0

        compose {
            ReusableContent(key.value) {
                Linear {
                    Text("Key = \(key.value)")
                    lastCompositeHash = compositeKeyHash()
                }
            }
        }

        validate { v in v.Linear { $0.Text("Key = \(key.value)") } }

        let firstCompositeHash = lastCompositeHash
        key.value += 1
        expectChanges()
        revalidate()
        XCTAssertNotEqual(firstCompositeHash, lastCompositeHash)
    }

    // regression test for b/188567661
    func testCompositeHashCodeIsConsistent() {
        let key = mutableStateOf(0)
        let localValue = mutableStateOf(0)
        var lastCompositeHash = 0

        compose {
            ReusableContent(key.value) {
                Linear {
                    Text("Key = \(key.value): \(localValue.value)")
                    lastCompositeHash = compositeKeyHash()
                }
            }
        }

        validate { v in v.Linear { $0.Text("Key = \(key.value): \(localValue.value)") } }

        let compositeHashForKey0 = lastCompositeHash

        localValue.value += 1
        expectChanges()
        revalidate()
        XCTAssertEqual(compositeHashForKey0, lastCompositeHash)

        key.value += 1
        expectChanges()
        revalidate()
        let compositeHashForKey1 = lastCompositeHash
        XCTAssertNotEqual(compositeHashForKey0, compositeHashForKey1)

        localValue.value += 1
        expectChanges()
        revalidate()
        XCTAssertEqual(compositeHashForKey1, lastCompositeHash)
    }

    func testReusableContentHostCanDeactivate() {
        let reuseKey = mutableStateOf(0)
        let active = mutableStateOf(true)

        let rememberedState = Counted()

        compose {
            ReusableContentHost(active.value) {
                Linear {
                    ReusableContent(reuseKey.value) {
                        Linear {
                            let state = remember { rememberedState }
                            Text(state.description)
                        }
                    }
                }
            }
        }

        validate { v in v.Linear { v in v.Linear { $0.Text(rememberedState.description) } } }

        XCTAssertTrue(rememberedState.currentlyRemembered)

        active.value = false
        expectChanges()
        revalidate()
        XCTAssertFalse(rememberedState.currentlyRemembered)

        active.value = true
        expectChanges()
        revalidate()
        XCTAssertTrue(rememberedState.currentlyRemembered)

        reuseKey.value += 1
        expectChanges()
        revalidate()
        XCTAssertTrue(rememberedState.currentlyRemembered)
    }

    func testReusableContentHost_deactivates_whenRecomposedWithOtherContent() {
        let reuseKey = mutableStateOf(0)
        let active = mutableStateOf(true)

        let rememberedState = Counted()

        compose {
            if !active.value {
                Text("Not active")
            }

            ReusableContentHost(active.value) {
                ReusableContent(reuseKey.value) {
                    Linear {
                        let state = remember { rememberedState }
                        Text(state.description)
                    }
                }
            }
        }

        validate { v in
            if !active.value {
                v.Text("Not active")
            }

            v.Linear { $0.Text(rememberedState.description) }
        }

        XCTAssertTrue(rememberedState.currentlyRemembered)

        active.value = false
        expectChanges()
        revalidate()
        XCTAssertFalse(rememberedState.currentlyRemembered)

        active.value = true
        expectChanges()
        revalidate()
        XCTAssertTrue(rememberedState.currentlyRemembered)

        reuseKey.value += 1
        expectChanges()
        revalidate()
        XCTAssertTrue(rememberedState.currentlyRemembered)
    }

    func testReusableContentHostCanDisableRecompose() {
        let active = mutableStateOf(true)
        let outer = mutableStateOf("Outer")
        let name = mutableStateOf("Value")

        let rememberedState = Counted()

        compose {
            Text(outer.value)
            ReusableContentHost(active.value) {
                Linear {
                    let state = remember { rememberedState }
                    Text("\(state) \(name.value)")
                }
            }
        }

        validate { v in
            v.Text(outer.value)
            v.Linear { $0.Text("\(rememberedState) \(name.value)") }
        }

        active.value = false
        expectChanges()

        name.value = "New value"

        // Name should not be observed.
        expectNoChanges()

        // Intentionally not calling revalidate() here as the tree that needs updating is disabled
        // and out of sync with the state of name

        outer.value = "New outer"
        expectChanges()

        // Still not valid yet but should have recomposed

        active.value = true
        expectChanges()
        revalidate()

        name.value = "New new value"
        expectChanges()
        revalidate()
    }

    func testOnReuseIsCalledWhenReusableContentKeyChanges() {
        let reuseKey = mutableStateOf(0)
        var onReuseCalls = 0
        let onReuse = { onReuseCalls += 1 }

        compose { ReusableContent(reuseKey.value) { Linear(onReuse: onReuse) {} } }

        validate { v in v.Linear { _ in } }

        XCTAssertEqual(0, onReuseCalls)

        reuseKey.value += 1
        expectChanges()
        revalidate()

        XCTAssertEqual(1, onReuseCalls)

        reuseKey.value += 1
        expectChanges()
        revalidate()

        XCTAssertEqual(2, onReuseCalls)
    }

    func testOnReuseIsCalledBeforeSetter() {
        let reuseKey = mutableStateOf(0)
        var onReuseCalls = 0
        var onReuseCallsWhenSetCalled: [Int] = []
        let onReuse = { onReuseCalls += 1 }
        let onSet = { onReuseCallsWhenSetCalled.append(onReuseCalls) }

        compose { ReusableContent(reuseKey.value) { Linear(onReuse: onReuse, onSet: onSet) {} } }

        validate { v in v.Linear { _ in } }

        XCTAssertEqual([0], onReuseCallsWhenSetCalled)
        onReuseCallsWhenSetCalled.removeAll()

        reuseKey.value += 1
        expectChanges()
        revalidate()

        XCTAssertEqual([1], onReuseCallsWhenSetCalled)
    }

    func testOnReuseIsCalledInApplyStage() {
        let reuseKey = mutableStateOf(0)
        var compositionFinished = false
        var onReuseCalls: [Bool] = []
        let onReuse = { onReuseCalls.append(compositionFinished) }

        compose {
            ReusableContent(reuseKey.value) { Linear(onReuse: onReuse) {} }
            compositionFinished = true
        }

        validate { v in v.Linear { _ in } }

        XCTAssertEqual([], onReuseCalls)
        compositionFinished = false

        reuseKey.value += 1
        expectChanges()
        revalidate()

        XCTAssertEqual([true], onReuseCalls)
    }

    func testOnDeactivateIsCalledWhenReusableContentDeactivated() {
        let active = mutableStateOf(true)
        var onDeactivateCalls = 0
        let onDeactivate = { onDeactivateCalls += 1 }

        compose {
            ReusableContentHost(active.value) {
                ReusableContent(0) { Linear(onDeactivate: onDeactivate) {} }
            }
        }

        validate { v in v.Linear { _ in } }

        XCTAssertEqual(0, onDeactivateCalls)

        active.value = false
        expectChanges()
        revalidate()

        XCTAssertEqual(1, onDeactivateCalls)

        active.value = true
        expectChanges()
        revalidate()

        XCTAssertEqual(1, onDeactivateCalls)
    }

    func testOnReuseIsCalledBeforeSetterAfterDeactivation() {
        let active = mutableStateOf(true)
        var onReuseCalls = 0
        var onReuseCallsWhenSetCalled: [Int] = []
        let onReuse = { onReuseCalls += 1 }
        let onSet = { onReuseCallsWhenSetCalled.append(onReuseCalls) }

        compose {
            ReusableContentHost(active.value) {
                ReusableContent(0) { Linear(onReuse: onReuse, onSet: onSet) {} }
            }
        }

        validate { v in v.Linear { _ in } }

        active.value = false

        expectChanges()
        revalidate()

        active.value = true

        expectChanges()
        revalidate()

        XCTAssertEqual([0, 1], onReuseCallsWhenSetCalled)
    }

    func testOnReuseIsNotCalledWhenDisposed() {
        let emit = mutableStateOf(true)
        var onReuseCalls = 0
        let onReuse = { onReuseCalls += 1 }

        compose {
            if emit.value {
                ReusableContent(0) { Linear(onReuse: onReuse) {} }
            }
        }

        emit.value = false
        expectChanges()

        XCTAssertEqual(0, onReuseCalls)
    }

    func testOnDeactivateIsCalledInApplyStage() {
        let active = mutableStateOf(true)
        var compositionFinished = false
        var onDeactivateCalls: [Bool] = []
        let onDeactivate = { onDeactivateCalls.append(compositionFinished) }

        compose {
            ReusableContentHost(active.value) {
                ReusableContent(0) { Linear(onDeactivate: onDeactivate) {} }
            }
            if !active.value {
                compositionFinished = true
            }
        }

        active.value = false
        expectChanges()

        XCTAssertEqual([true], onDeactivateCalls)
    }

    func testOnReleaseIsCalledWhenNodeIsRemoved() {
        let emit = mutableStateOf(true)
        var onReleaseCalls = 0
        let onRelease = { onReleaseCalls += 1 }

        compose {
            if emit.value {
                ReusableContent(0) { Linear(onRelease: onRelease) {} }
            }
        }

        emit.value = false
        expectChanges()

        XCTAssertEqual(1, onReleaseCalls)
    }

    func testOnReleaseIsNotCalledOnReuse() {
        let key = mutableStateOf(0)
        var onReleaseCalls = 0
        let onRelease = { onReleaseCalls += 1 }

        compose { ReusableContent(key.value) { Linear(onRelease: onRelease) {} } }

        key.value += 1
        expectChanges()

        XCTAssertEqual(0, onReleaseCalls)
    }

    func testOnReleaseIsNotCalledWithReusableContentHost() {
        let active = mutableStateOf(true)
        let emit = mutableStateOf(true)
        var onReleaseCalls = 0
        let onRelease = { onReleaseCalls += 1 }

        compose {
            if emit.value {
                ReusableContentHost(active.value) { Linear(onRelease: onRelease) {} }
            }
        }

        active.value = false
        expectChanges()

        XCTAssertEqual(0, onReleaseCalls)

        emit.value = false
        expectChanges()

        XCTAssertEqual(1, onReleaseCalls)
    }

    func testOnReleaseIsNotCalledWithMovableContentMovement() {
        let wrap = mutableStateOf(true)
        var onReleaseCalls = 0
        let onRelease = { onReleaseCalls += 1 }

        let movableContent = movableContentOf { Linear(onRelease: onRelease) {} }

        compose {
            if wrap.value {
                ReusableContent(0) { movableContent() }
            } else {
                movableContent()
            }
        }

        wrap.value = false
        expectChanges()

        XCTAssertEqual(0, onReleaseCalls)
    }

    func testOnReleaseIsCalledInApplyStage() {
        let emit = mutableStateOf(true)
        var compositionFinished = false
        var onReleaseCalls: [Bool] = []
        let onRelease = { onReleaseCalls.append(compositionFinished) }

        compose {
            if emit.value {
                ReusableContent(0) { Linear(onRelease: onRelease) {} }
            } else {
                compositionFinished = true
            }
        }

        emit.value = false
        expectChanges()

        XCTAssertEqual([true], onReleaseCalls)
    }

    func testCompositionParentContextIsUpdatedAfterReuse() {
        let local = compositionLocalOf { 0 }
        let key = mutableStateOf(0)
        let active = mutableStateOf(true)
        var subcomposition: Composition?

        compose {
            ReusableContentHost(active.value) {
                ReusableContent(key.value) {
                    CompositionLocalProvider(local.provides(key.value)) {
                        let context = rememberCompositionContext()
                        if subcomposition == nil {
                            let sub = Composition(rootNode: self.root, applier: ViewApplier(self.root), parent: context)
                            sub.setContent { Text("\(local.current)") }
                            subcomposition = sub
                        }
                    }
                }
            }
        }

        validate { $0.Text("\(key.value)") }

        active.value = false
        expectChanges()

        active.value = true
        key.value += 1
        expectChanges()
        subcomposition!.setContent { Text("\(local.current)") }

        revalidate()
        subcomposition!.dispose()
    }

    func testForceReuseForgetsWhenContentDidntChange() {
        let active = mutableStateOf(true)
        let rememberedState = Counted()

        let content = {
            ReusableContentHost(active.value) {
                Linear {
                    let state = remember { rememberedState }
                    Text(state.description)
                }
            }
        }

        compose(content)

        validate { v in v.Linear { $0.Text(rememberedState.description) } }

        XCTAssertEqual(1, rememberedState.rememberCount)
        XCTAssertEqual(0, rememberedState.forgottenCount)

        active.value = false
        active.value = true
        expectNoChanges()
        revalidate()

        XCTAssertEqual(1, rememberedState.rememberCount)
        XCTAssertEqual(0, rememberedState.forgottenCount)

        composition.setContentWithReuse { Composable([], content) }

        revalidate()

        XCTAssertEqual(2, rememberedState.rememberCount)
        XCTAssertEqual(1, rememberedState.forgottenCount)
        XCTAssertEqual(0, rememberedState.abandonCount)
    }

    /// Kotlin's content throws; a Swift composable reports the error instead (`reportCompositionError`).
    func testSetContentWithReuse_throwInInitialComposition_preservesOriginalException() {
        final class TestError: Error {}
        let expected = TestError()

        composition.setContentWithReuse { reportCompositionError(expected) }

        XCTAssertTrue(composition.lastError as AnyObject? === expected)
    }

    func testDeactivatesForgetsWhenContentDidntChange() {
        let rememberedState = Counted()

        let content = {
            Linear {
                let state = remember { rememberedState }
                Text(state.description)
            }
        }

        compose(content)

        validate { v in v.Linear { $0.Text(rememberedState.description) } }

        XCTAssertEqual(1, rememberedState.rememberCount)
        XCTAssertEqual(0, rememberedState.forgottenCount)

        composition.deactivate()
        XCTAssertEqual(1, rememberedState.rememberCount)
        XCTAssertEqual(1, rememberedState.forgottenCount)

        composition.setContentWithReuse { Composable([], content) }

        revalidate()

        XCTAssertEqual(2, rememberedState.rememberCount)
        XCTAssertEqual(1, rememberedState.forgottenCount)
        XCTAssertEqual(0, rememberedState.abandonCount)
    }

    func testReusableContentTriggersRememberObserver() {
        let reuseKey = mutableStateOf(0)
        let rememberedState = Counted()

        compose {
            ReusableContent(reuseKey.value) {
                let state = remember { rememberedState }
                Text("\(state)")
            }
        }

        validate { $0.Text("\(rememberedState)") }

        XCTAssertEqual(1, rememberedState.rememberCount)
        XCTAssertEqual(0, rememberedState.forgottenCount)
        XCTAssertEqual(0, rememberedState.abandonCount)

        reuseKey.value += 1
        expectChanges()
        revalidate()

        XCTAssertEqual(2, rememberedState.rememberCount)
        XCTAssertEqual(1, rememberedState.forgottenCount)
        XCTAssertEqual(0, rememberedState.abandonCount)
    }

    func testReuseForgetsAndRemembersInOrder() {
        var events: [String] = []
        let log = { (s: String) in events.append(s) }
        let key = mutableStateOf(0), active = mutableStateOf(true)
        compose {
            ReusableContentHost(active.value) {
                ReusableContent(key.value) {
                    _ = remember { LoggedObserver("a", log) }
                    _ = remember { LoggedObserver("b", log) }
                }
            }
        }
        events = []
        key.value = 1; advance()
        XCTAssertEqual(["forget b", "forget a", "remember a", "remember b"], events)
        events = []
        active.value = false; advance()
        XCTAssertEqual(["forget b", "forget a"], events)
    }

    @MainActor
    func testLaunchedEffectIsCancelledOnDeactivateAndLaunchedAgain() async {
        final class Log: @unchecked Sendable { var events: [String] = [] }
        let log = Log(), active = mutableStateOf(true)
        compose {
            ReusableContentHost(active.value) {
                LaunchedEffect("k") { _ in
                    log.events.append("launch")
                    do { try await delay(1_000_000) } catch { log.events.append("cancel") }
                }
            }
        }
        await advanceTime(by: 1)
        XCTAssertEqual(["launch"], log.events)
        active.value = false; advance()
        await advanceTime(by: 1)
        XCTAssertEqual(["launch", "cancel"], log.events)
        active.value = true; advance()
        await advanceTime(by: 1)
        XCTAssertEqual(["launch", "cancel", "launch"], log.events)
    }

    func testReusableContentHost_movableContent() {
        let active = mutableStateOf(true)
        let state = mutableIntStateOf(0)
        var subcomposition: Composition?
        let movableContent = movableContentOf { Text("State: \(state.intValue)") }

        compose {
            if active.value {
                let context = rememberCompositionContext()
                if subcomposition == nil {
                    let sub = Composition(rootNode: self.root, applier: ViewApplier(self.root), parent: context)
                    sub.setContent { movableContent() }
                    subcomposition = sub
                }
            }
        }

        state.intValue += 1
        active.value = false
        advance()

        // Validate that detaching the composition will not leave the composition in an invalid
        // state.
        XCTAssertNotNil(subcomposition)
        subcomposition?.setContent { Text("This is a test") }
        XCTAssertNil(subcomposition?.lastError)
        validate { $0.Text("This is a test") }
        subcomposition?.dispose()
    }
}

private final class LoggedObserver: RememberObserver {
    let name: String, log: (String) -> Void
    init(_ name: String, _ log: @escaping (String) -> Void) { self.name = name; self.log = log }
    func onRemembered() { log("remember \(name)") }
    func onForgotten() { log("forget \(name)") }
    func onAbandoned() { log("abandon \(name)") }
}
