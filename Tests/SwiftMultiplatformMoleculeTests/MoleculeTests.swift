import SwiftMultiplatformMolecule
import SwiftMultiplatformRuntime
import Foundation
import XCTest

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

        presenter.dispose()
    }

    /// A recomposition that gives an equal model does not count as an emission.
    func testAnEqualModelIsNotEmittedAgain() {
        let state = mutableStateOf(0)
        var runs = 0
        let presenter = presentHeadless(mode: .immediate) { () -> HeadlessCounterModel in
            runs += 1
            return HeadlessCounterModel(n: state.value / 10)
        }
        state.value = 50
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(presenter.recompositionCount, 1)
        state.value = 51
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(runs, 3, "it did recompose")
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
            RetainedEffect("k") { scope in
                return scope.onRetire { cleanups += 1 }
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
        var seenStore: AnyObject?, seenRegistry: AnyObject?
        let presenter = launchMolecule(mode: .immediate, retainedStore: store,
                                       saveableRegistry: registry) { () -> HeadlessCounterModel in
            seenStore = LocalRetainedValuesStore.current
            seenRegistry = LocalCodableSaveableStateRegistry.current
            return HeadlessCounterModel(n: 3)
        }
        XCTAssertEqual(presenter.currentValue, HeadlessCounterModel(n: 3))
        XCTAssertTrue(seenStore === store)
        XCTAssertTrue(seenRegistry === registry)
        presenter.dispose()
    }

    func testADroppedMoleculeIsFreedAndEndsItsStream() async {
        weak var gone: Molecule<Int>?
        var values: AsyncStream<Int>.AsyncIterator?
        var forgotten = 0
        do {
            let molecule = launchMolecule { () -> Int in
                DisposableEffect("k") { return { forgotten += 1 } }
                return 1
            }
            gone = molecule
            values = molecule.values.makeAsyncIterator()
        }
        XCTAssertNil(gone)
        XCTAssertEqual(forgotten, 1)
        let first = await values?.next()
        XCTAssertEqual(first, 1)
        let tail = await values?.next()
        XCTAssertNil(tail)
    }

    func testFrameClockMoleculeWaitsForItsFrame() {
        let state = mutableStateOf(0)
        let molecule = launchMolecule(mode: .frameClock) { state.value }
        state.value = 5
        Snapshot.sendApplyNotifications()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        XCTAssertEqual(molecule.value, 0)
        molecule.sendFrame(16_000_000)
        XCTAssertEqual(molecule.value, 5)
        molecule.dispose()
    }

    func testMoleculeEmitsModels() {
        let clicks = mutableStateOf(0)
        let molecule = launchMolecule { () -> String in
            let doubled = clicks.value * 2
            return "clicks=\(clicks.value) doubled=\(doubled)"
        }
        XCTAssertEqual(molecule.value, "clicks=0 doubled=0")
        clicks.value = 2
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        XCTAssertEqual(molecule.value, "clicks=2 doubled=4")
        molecule.dispose()
    }

    /// 045-1: what a pass invalidates on itself still arrives (Android and Linux leave it for the next pass).
    func testASideEffectThatWritesReadStateSettles() {
        let n = mutableStateOf(0)
        let presenter = presentHeadless { () -> Int in
            let value = n.value
            SideEffect { if value > 0, value < 4 { n.value = value + 1 } }
            return value
        }
        n.value = 1
        Snapshot.sendApplyNotifications()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        XCTAssertEqual(presenter.currentValue, 4)
        presenter.dispose()
    }

    /// 045-2: a scope invalidated by the first composition goes on recomposing.
    func testAnInvalidationDuringTheFirstCompositionIsNotLost() {
        let state = mutableStateOf(0)
        var first = true
        let presenter = presentHeadless { () -> Int in
            let scope = currentRecomposeScope
            if first { first = false; scope?.invalidate() }
            return state.value
        }
        state.value = 7
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(presenter.currentValue, 7)
        presenter.dispose()
    }

    /// 045-3: two changes of one batch are one recomposition.
    func testTwoStatesOfOneBatchRecomposeOnce() {
        let a = mutableStateOf(0), b = mutableStateOf(0)
        var runs = 0
        let presenter = presentHeadless { () -> Int in
            runs += 1
            return a.value + b.value
        }
        a.value = 1
        b.value = 2
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(presenter.currentValue, 3)
        XCTAssertEqual(runs, 2)
        presenter.dispose()
    }

    /// 045-5 and 045-7.
    func testValuesKeepOnlyTheNewest() async {
        let state = mutableStateOf(0)
        let presenter = presentHeadless { state.value }
        var slow = presenter.values.makeAsyncIterator()
        for i in 1...3 { state.value = i; Snapshot.sendApplyNotifications() }
        let newest = await slow.next()
        XCTAssertEqual(newest, 3)
        presenter.dispose()
    }
}
