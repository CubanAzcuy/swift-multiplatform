import XCTest
@testable import SwiftMultiplatformRuntime

private var shown: [String] = []
private struct Header {
    let title: String
    @Composable func Content() { shown.append(title) }
}
private struct Saved: Codable, Equatable { var n: Int }
@Composable
private func TwoSaved(_ first: MutableState<Bool>, _ found: @escaping (String, Int) -> Void) {
    if first.value { let a = rememberSaveableCodable { Saved(n: 1) }; found("a", a.n) }
    let b = rememberSaveableCodable { Saved(n: 2) }
    found("b", b.n)
}

/// Found by the audit of 2026-12-25; the numbers are its own.
final class AuditFindingsTests: CompositionTestCase {
    /// 001-14
    func testAMethodRunsAgainForAnotherReceiver() {
        shown = []
        let title = mutableStateOf("a"), other = mutableStateOf(0)
        compose { _ = other.value; Header(title: title.value).Content() }
        other.value = 1; advance()
        XCTAssertEqual(shown, ["a"], "the same receiver: skipped")
        title.value = "b"; advance()
        XCTAssertEqual(shown, ["a", "b"])
    }

    /// 001-39
    func testTwoSavedValuesOfOneFunctionAreToldApartAfterARestart() {
        var values: [String: Int] = [:]
        func run(_ registry: CodableSaveableStateRegistry, _ first: Bool) -> Composition {
            values = [:]
            let root = TNode("root"), c = Composition(rootNode: root, applier: TApplier(root), recomposer: Recomposer()), show = mutableStateOf(first)
            c.setContent {
                CompositionLocalProvider(LocalCodableSaveableStateRegistry.provides(registry)) { TwoSaved(show) { values[$0] = $1 } }
            }
            return c
        }
        let before = CodableSaveableStateRegistry(), c = run(before, true)
        XCTAssertEqual(values, ["a": 1, "b": 2])
        let blob = before.performSaveBlob()
        c.dispose()
        let after = CodableSaveableStateRegistry.restore(from: blob), d = run(after, false)
        XCTAssertEqual(values, ["b": 2], "not the value of the call that is gone")
        d.dispose()
    }

    /// 064-10
    func testAChangeWhileAScopeIsObservedReachesIt() {
        final class Scope {}
        var changes = 0
        let read = mutableStateOf(0), later = mutableStateOf(0), scope = Scope()
        let observer = SnapshotStateObserver { $0() }
        observer.start()
        defer { observer.stop() }
        Snapshot.notifyObjectsInitialized()
        observer.observeReads(scope, onValueChangedForScope: { (_: Scope) in changes += 1 }) {
            later.value = 1
            Snapshot.sendApplyNotifications()
            _ = read.value + later.value
        }
        XCTAssertEqual(changes, 0, "it changed before it was read")
        observer.observeReads(scope, onValueChangedForScope: { (_: Scope) in changes += 1 }) {
            _ = read.value
            read.value += 1
            Snapshot.sendApplyNotifications()
        }
        XCTAssertEqual(changes, 1)
    }

    /// 001-29
    @MainActor func testAStreamGoesOnAfterTheBackground() async {
        let (stream, input) = AsyncStream.makeStream(of: Int.self), lifecycle = Lifecycle()
        lifecycle.moveTo(.resumed)
        let collector = SequenceCollector(stream, initial: 0, lifecycle: lifecycle, minActive: .started)
        collector.onRemembered()
        func settle(_ n: Int) async { for _ in 0..<200 where collector.state.value != n { try? await Task.sleep(nanoseconds: 1_000_000) } }
        input.yield(1); await settle(1)
        XCTAssertEqual(collector.state.value, 1)
        lifecycle.moveTo(.created)
        input.yield(2)
        try? await Task.sleep(nanoseconds: 20_000_000)
        XCTAssertEqual(collector.state.value, 1, "nothing in the background")
        lifecycle.moveTo(.resumed); await settle(2)
        XCTAssertEqual(collector.state.value, 2)
        input.yield(3); await settle(3)
        XCTAssertEqual(collector.state.value, 3)
        collector.onForgotten()
    }
}
