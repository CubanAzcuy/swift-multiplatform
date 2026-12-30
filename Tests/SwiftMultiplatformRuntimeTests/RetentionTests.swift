/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android) || os(Linux) || os(WASI)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif
import XCTest

@testable import SwiftMultiplatformRuntime
#if os(Android) || os(Linux) || os(WASI)
// XCTest brings Foundation in too; the library's types are the stand-ins.
#endif

/// A frame, as a recomposer that is told of every change runs it.
private func showChange(_ recomposer: Recomposer) {
    Snapshot.sendApplyNotifications()
    recomposer.performRecompose()
}

// MARK: - RetainedEffect

final class RetainedEffectTests: XCTestCase {
    /// Hiding content behind a RetainedContentHost keeps the effect alive: no cleanup.
    func testCleanupDoesNotRunWhileHidden() {
        let recomposer = Recomposer()
        let composition = Composition(rootNode: NSObject(), applier: NoOpApplier(), recomposer: recomposer)
        let active = mutableStateOf(true)
        var effectRuns = 0
        var cleanups = 0, hidden = 0
        composition.setContent {
            RetainedContentHost(active.value) {
                DisposableEffect(0) { { hidden += 1 } }       // shows that the content left
                RetainedEffect("k") { scope in
                    effectRuns += 1
                    return scope.onRetire { cleanups += 1 }
                }
            }
        }
        XCTAssertEqual(effectRuns, 1)
        XCTAssertEqual(cleanups, 0)

        // Hidden: the effect leaves the composition but the host keeps it. No cleanup.
        active.value = false
        showChange(recomposer)
        XCTAssertEqual(hidden, 1)
        XCTAssertEqual(effectRuns, 1)
        XCTAssertEqual(cleanups, 0)

        // Back: the same effect value returns, still without running cleanup.
        active.value = true
        showChange(recomposer)
        XCTAssertEqual(effectRuns, 1)
        XCTAssertEqual(cleanups, 0)

        // Retired for good: cleanup runs.
        composition.dispose()
        XCTAssertEqual(cleanups, 1)
    }

    /// Disposing while the content is hidden still retires (and cleans up) the kept effect.
    func testCleanupRunsWhenDisposedWhileHidden() {
        let recomposer = Recomposer()
        let composition = Composition(rootNode: NSObject(), applier: NoOpApplier(), recomposer: recomposer)
        let active = mutableStateOf(true)
        var cleanups = 0, hidden = 0
        composition.setContent {
            RetainedContentHost(active.value) {
                DisposableEffect(0) { { hidden += 1 } }       // shows that the content left
                RetainedEffect("k") { scope in
                    scope.onRetire { cleanups += 1 }
                }
            }
        }
        active.value = false
        showChange(recomposer)
        XCTAssertEqual(hidden, 1)
        XCTAssertEqual(cleanups, 0)
        composition.dispose()
        XCTAssertEqual(cleanups, 1)
    }
}

// MARK: - RetainedTaskScope

@MainActor
final class RetainedTaskScopeTests: XCTestCase {
    private func makeHost(_ active: MutableState<Bool>, _ scopeOut: ScopedBox, _ recomposer: Recomposer) -> Composition {
        let composition = Composition(rootNode: NSObject(), applier: NoOpApplier(), recomposer: recomposer)
        composition.setContent {
            RetainedContentHost(active.value) {
                scopeOut.scope = rememberRetainedTaskScope()
                DisposableEffect(0) { { scopeOut.hidden += 1 } }
            }
        }
        return composition
    }

    #if !os(WASI)   // wasm: under WasmKit the executor sits out a long sleep before it runs what would cancel it
    /// A child task keeps running while its host content is hidden, the same scope comes back,
    /// and the task is cancelled when the composition is disposed.
    func testTaskSurvivesHidingAndIsCancelledOnDispose() async {
        let active = mutableStateOf(true)
        let box = ScopedBox()
        let recomposer = Recomposer(), composition = makeHost(active, box, recomposer)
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
        showChange(recomposer)
        XCTAssertEqual(box.hidden, 1)
        XCTAssertFalse(task.isCancelled)

        // Back: the same scope instance returns, task still running.
        active.value = true
        showChange(recomposer)
        XCTAssertTrue(box.scope === scope)
        XCTAssertFalse(task.isCancelled)

        composition.dispose()
        await fulfillment(of: [cancelled], timeout: 2)
        XCTAssertTrue(task.isCancelled)
    }
    #endif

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
    /// How often the content left.
    var hidden = 0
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
