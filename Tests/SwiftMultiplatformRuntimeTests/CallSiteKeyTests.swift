import XCTest
import SwiftMultiplatformRuntime

private var recorded: [Int] = []
private func probe(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    recorded.append(siteKey(file, line, column))
}

@Composable
private func Probes() {
    probe()
    probe()
    probe(); probe()
}

/// Inside a @Composable body the compiler resolves every #line/#column default to the macro's
/// attachment point. The macro's call-site salt must still give each call its own group key.
final class CallSiteKeyTests: XCTestCase {
    func testCallsInsideComposableBodyKeepDistinctLocations() {
        recorded = []
        let root = TNode("root")
        let comp = Composition(rootNode: root, applier: TApplier(root), recomposer: nil)
        comp.setContent { Probes() }
        defer { comp.dispose() }
        XCTAssertEqual(recorded.count, 4)
        XCTAssertEqual(Set(recorded).count, 4, "keys: \(recorded)")
        // Deterministic: another composition of the same code yields the same keys.
        let first = recorded
        recorded = []
        let root2 = TNode("root")
        let comp2 = Composition(rootNode: root2, applier: TApplier(root2), recomposer: nil)
        comp2.setContent { Probes() }
        comp2.dispose()
        XCTAssertEqual(recorded, first)
    }
}
