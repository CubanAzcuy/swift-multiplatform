/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif
import XCTest

@testable import SwiftMultiplatformRuntime
#if os(Android) || os(Linux)
// XCTest brings Foundation in too; the library's types are the stand-ins.
private typealias NSObject = SwiftMultiplatformFoundation.NSObject
private typealias Data = SwiftMultiplatformFoundation.Data
#endif

// MARK: - RetainedEffect

final class RetainedEffectTests: XCTestCase {
    /// Hiding content behind a RetainedContentHost keeps the effect alive: no cleanup.
    func testCleanupDoesNotRunWhileHidden() {
        let composition = Composition(rootNode: NSObject(), applier: NoOpApplier(), recomposer: nil)
        let active = mutableStateOf(true)
        var effectRuns = 0
        var cleanups = 0
        composition.setContent {
            RetainedContentHost(active.value) {
                RetainedEffect("k") { scope in
                    effectRuns += 1
                    return scope.onRetired { cleanups += 1 }
                }
            }
        }
        XCTAssertEqual(effectRuns, 1)
        XCTAssertEqual(cleanups, 0)

        // Hidden: the effect leaves the composition but the host keeps it. No cleanup.
        active.value = false
        composition.recompose()
        XCTAssertEqual(effectRuns, 1)
        XCTAssertEqual(cleanups, 0)

        // Back: the same effect value returns, still without running cleanup.
        active.value = true
        composition.recompose()
        XCTAssertEqual(effectRuns, 1)
        XCTAssertEqual(cleanups, 0)

        // Retired for good: cleanup runs.
        composition.dispose()
        XCTAssertEqual(cleanups, 1)
    }

    /// Disposing while the content is hidden still retires (and cleans up) the kept effect.
    func testCleanupRunsWhenDisposedWhileHidden() {
        let composition = Composition(rootNode: NSObject(), applier: NoOpApplier(), recomposer: nil)
        let active = mutableStateOf(true)
        var cleanups = 0
        composition.setContent {
            RetainedContentHost(active.value) {
                RetainedEffect { scope in
                    scope.onRetired { cleanups += 1 }
                }
            }
        }
        active.value = false
        composition.recompose()
        XCTAssertEqual(cleanups, 0)
        composition.dispose()
        XCTAssertEqual(cleanups, 1)
    }
}

// MARK: - RetainedTaskScope

@MainActor
final class RetainedTaskScopeTests: XCTestCase {
    private func makeHost(_ active: MutableState<Bool>, _ scopeOut: ScopedBox) -> Composition {
        let composition = Composition(rootNode: NSObject(), applier: NoOpApplier(), recomposer: nil)
        composition.setContent {
            RetainedContentHost(active.value) {
                scopeOut.scope = rememberRetainedTaskScope()
            }
        }
        return composition
    }

    /// A child task keeps running while its host content is hidden, the same scope comes back,
    /// and the task is cancelled when the composition is disposed.
    func testTaskSurvivesHidingAndIsCancelledOnDispose() async {
        let active = mutableStateOf(true)
        let box = ScopedBox()
        let composition = makeHost(active, box)
        guard let scope = box.scope else { return XCTFail("no scope") }

        let cancelled = expectation(description: "task cancelled")
        let task = scope.launch {
            await withTaskCancellationHandler {
                try? await Task.sleep(nanoseconds: 60_000_000_000)
            } onCancel: {
                cancelled.fulfill()
            }
        }
        XCTAssertFalse(task.isCancelled)

        // Hidden: the scope (and its task) is kept, not retired.
        active.value = false
        composition.recompose()
        XCTAssertFalse(task.isCancelled)

        // Back: the same scope instance returns, task still running.
        active.value = true
        composition.recompose()
        XCTAssertTrue(box.scope === scope)
        XCTAssertFalse(task.isCancelled)

        composition.dispose()
        await fulfillment(of: [cancelled], timeout: 2)
        XCTAssertTrue(task.isCancelled)
    }

    /// Launching after the scope was retired returns an already-cancelled task.
    func testLaunchAfterRetireReturnsCancelledTask() {
        let scope = RetainedTaskScope()
        scope.cancelAll()
        scope.onRetired()
        XCTAssertTrue(scope.isRetired)
        let task = scope.launch {}
        XCTAssertTrue(task.isCancelled)
    }
}

final class ScopedBox {
    var scope: RetainedTaskScope?
}

// MARK: - Codable saveable state

private struct SavedCounter: Codable, Equatable {
    var n: Int
}

final class CodableSaveableTests: XCTestCase {
    func testFIFOProvidersAndBlobRoundTrip() {
        let registry = CodableSaveableStateRegistry()
        let entry1 = registry.registerProvider(key: "a", valueProvider: { Data([1]) })
        let entry2 = registry.registerProvider(key: "a", valueProvider: { Data([2]) })
        _ = registry.registerProvider(key: "b", valueProvider: { nil })

        let blob = registry.performSaveBlob()
        let restored = CodableSaveableStateRegistry.restore(from: blob)
        // FIFO per key: oldest provider first; providers of nil data are dropped.
        XCTAssertEqual(restored.consumeRestored(key: "a"), Data([1]))
        XCTAssertEqual(restored.consumeRestored(key: "a"), Data([2]))
        XCTAssertNil(restored.consumeRestored(key: "a"))
        XCTAssertNil(restored.consumeRestored(key: "b"))

        // Unregistering a provider removes its value from saves.
        entry1.unregister()
        let saved = registry.performSave()
        XCTAssertEqual(saved["a"], [Data([2])])
        _ = entry2
    }

    func testRestoreFallbacks() {
        let registry = CodableSaveableStateRegistry()
        _ = registry.registerProvider(key: "a", valueProvider: { Data([1]) })
        let blob = registry.performSaveBlob()

        // Wrong schema version: empty registry.
        XCTAssertTrue(CodableSaveableStateRegistry.restore(from: blob, expectedSchemaVersion: 2)
            .performSave().isEmpty)
        // Truncated: empty registry.
        XCTAssertTrue(CodableSaveableStateRegistry.restore(from: Data([1, 0]))
            .performSave().isEmpty)
        // Corrupt payload with a valid version prefix: empty registry.
        var corrupt = Data([1, 0, 0, 0])
        corrupt.append(Data([0xFF, 0xFE]))
        XCTAssertTrue(CodableSaveableStateRegistry.restore(from: corrupt).performSave().isEmpty)
        // Nil: empty registry.
        XCTAssertTrue(CodableSaveableStateRegistry.restore(from: nil).performSave().isEmpty)
    }

    func testHolderPreservesAndRemovesState() {
        let holder = CodableSaveableStateHolder()
        var state: MutableState<SavedCounter>?

        func compose(_ holder: CodableSaveableStateHolder) -> Composition {
            let composition = Composition(rootNode: NSObject(), applier: NoOpApplier(), recomposer: nil)
            composition.setContent {
                holder.SaveableStateProvider(key: "page") {
                    let saved = rememberSaveableCodable(stateSaver: codableAutoSaver(), key: "counter") { SavedCounter(n: 1) }
                    state = saved
                }
            }
            return composition
        }

        let first = compose(holder)
        XCTAssertEqual(state?.value, SavedCounter(n: 1))
        state?.value = SavedCounter(n: 7)
        first.dispose()

        // Same key reappears: the saved value is restored.
        let second = compose(holder)
        XCTAssertEqual(state?.value, SavedCounter(n: 7))
        second.dispose()

        // removeState drops it: the next appearance starts from the initial value.
        holder.removeState(key: "page")
        let third = compose(holder)
        XCTAssertEqual(state?.value, SavedCounter(n: 1))
        third.dispose()
    }

    func testHolderBlobRoundTrip() {
        let holder = CodableSaveableStateHolder()
        var state: MutableState<SavedCounter>?
        let first = Composition(rootNode: NSObject(), applier: NoOpApplier(), recomposer: nil)
        first.setContent {
            holder.SaveableStateProvider(key: "page") {
                state = rememberSaveableCodable(stateSaver: codableAutoSaver(), key: "counter") { SavedCounter(n: 1) }
            }
        }
        state?.value = SavedCounter(n: 9)
        first.dispose()

        let restoredHolder = CodableSaveableStateHolder.restore(from: holder.performSaveBlob())
        let second = Composition(rootNode: NSObject(), applier: NoOpApplier(), recomposer: nil)
        second.setContent {
            restoredHolder.SaveableStateProvider(key: "page") {
                state = rememberSaveableCodable(stateSaver: codableAutoSaver(), key: "counter") { SavedCounter(n: 1) }
            }
        }
        XCTAssertEqual(state?.value, SavedCounter(n: 9))
        second.dispose()
    }
}

// MARK: - MoleculePresenter

private struct HeadlessCounterModel: Equatable {
    var n: Int
}

@MainActor
final class MoleculePresenterTests: XCTestCase {
    func testImmediateModeReactsSynchronouslyToStateChanges() {
        let state = mutableStateOf(0)
        let presenter = presentHeadless(mode: .immediate) { HeadlessCounterModel(n: state.value) }
        XCTAssertEqual(presenter.currentValue, HeadlessCounterModel(n: 0))
        XCTAssertEqual(presenter.recompositionCount, 0)

        state.value = 5
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(presenter.currentValue, HeadlessCounterModel(n: 5))
        XCTAssertEqual(presenter.recompositionCount, 1)

        // An unchanged value does not count as a recomposition emission.
        state.value = 5
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(presenter.recompositionCount, 1)
        presenter.dispose()
    }

    func testContextClockModeDefersUntilAdvanceFrame() {
        let state = mutableStateOf(0)
        let presenter = presentHeadless(mode: .contextClock) { HeadlessCounterModel(n: state.value) }
        XCTAssertEqual(presenter.currentValue, HeadlessCounterModel(n: 0))

        state.value = 5
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(presenter.currentValue, HeadlessCounterModel(n: 0))

        presenter.advanceFrame(16_000_000)
        XCTAssertEqual(presenter.currentValue, HeadlessCounterModel(n: 5))
        XCTAssertEqual(presenter.recompositionCount, 1)
        presenter.dispose()
    }

    func testValuesStreamReceivesEmittedStates() async {
        let state = mutableStateOf("a")
        let presenter = presentHeadless { state.value }
        var iterator = presenter.values.makeAsyncIterator()
        let first = await iterator.next()
        XCTAssertEqual(first, "a")

        state.value = "b"
        Snapshot.sendApplyNotifications()
        let second = await iterator.next()
        XCTAssertEqual(second, "b")
        presenter.dispose()
    }

    func testDisposeRetiresEffectsAndStopsTheStream() async {
        var cleanups = 0
        let presenter = presentHeadless(mode: .immediate) { () -> Int in
            RetainedEffect { scope in
                return scope.onRetired { cleanups += 1 }
            }
            return 0
        }
        var iterator = presenter.values.makeAsyncIterator()
        _ = await iterator.next()
        presenter.dispose()
        XCTAssertEqual(cleanups, 1)
        // The stream is finished.
        let tail = await iterator.next()
        XCTAssertNil(tail)
    }

    func testLaunchMoleculeWithProvidedStores() {
        let store = ManagedRetainedValuesStore()
        let registry = CodableSaveableStateRegistry()
        let presenter = launchMolecule(mode: .immediate, retainedStore: store,
                                       saveableRegistry: registry) { HeadlessCounterModel(n: 3) }
        XCTAssertEqual(presenter.currentValue, HeadlessCounterModel(n: 3))
        presenter.dispose()
    }
}
