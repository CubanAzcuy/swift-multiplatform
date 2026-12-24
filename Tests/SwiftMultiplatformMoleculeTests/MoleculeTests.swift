import SwiftMultiplatformMolecule
import SwiftMultiplatformRuntime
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
        let presenter = launchMolecule(mode: .immediate, retainedStore: store,
                                       saveableRegistry: registry) { HeadlessCounterModel(n: 3) }
        XCTAssertEqual(presenter.currentValue, HeadlessCounterModel(n: 3))
        presenter.dispose()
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
}
