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
    if first.value { let a = rememberSaveableCodable { Saved(n: 1) }; found("a", a.value.n) }
    let b = rememberSaveableCodable { Saved(n: 2) }
    found("b", b.value.n)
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
}
