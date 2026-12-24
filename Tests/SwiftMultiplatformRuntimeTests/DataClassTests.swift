@testable import SwiftMultiplatformRuntime
import XCTest

final class DataClassTests: XCTestCase {
    private struct Search: DataClass { var text = "", results: [String] = [], failed = false }

    func testACopyChangesOnlyWhatIsSetAndLeavesTheOriginal() {
        let before = Search(text: "batman", results: ["one"], failed: true)
        let after = before.copy { $0.results = [$0.text]; $0.text = "" }
        XCTAssertEqual(after, Search(text: "", results: ["batman"], failed: true))
        XCTAssertEqual(before, Search(text: "batman", results: ["one"], failed: true))
        XCTAssertEqual(before.copy { _ in }, before)
    }

    func testSeveralChangesRunTheReaderOnceAndAnEqualValueNotAtAll() {
        let state = mutableStateOf(Search()), root = TNode("root"), recomposer = Recomposer()
        let composition = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
        defer { composition.dispose() }
        var seen: [Search] = []
        composition.setContent { seen.append(state.value) }
        state.update { $0.text = "a"; $0.results = ["b"]; $0.failed = true }
        recomposer.performRecompose()
        XCTAssertEqual(seen, [Search(), Search(text: "a", results: ["b"], failed: true)])
        state.update { $0.text = "a" }
        state.value = state.value.copy { $0.failed = true }
        recomposer.performRecompose()
        XCTAssertEqual(seen.count, 2)
    }

    func testAComposableIsSkippedForAnEqualCopy() {
        let state = mutableStateOf(0), root = TNode("root"), recomposer = Recomposer()
        let composition = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
        defer { composition.dispose() }
        let search = Search(text: "a")
        var runs = 0
        composition.setContent {
            // A new copy each time; it differs once `state` is 2.
            let shown = search.copy { $0.failed = state.value == 2 }
            restartable(siteKey(#fileID, 1, 1), [shown]) { runs += 1 }
        }
        XCTAssertEqual(runs, 1)
        state.value = 1
        recomposer.performRecompose()
        XCTAssertEqual(runs, 1, "an equal copy")
        state.value = 2
        recomposer.performRecompose()
        XCTAssertEqual(runs, 2)
    }
}
