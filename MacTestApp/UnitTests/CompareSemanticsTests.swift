import XCTest
@testable import SwiftMultiplatform

/// What the file by file comparison with Compose 1.13.1 found in ui: each of these failed before.
@MainActor
final class CompareSemanticsTests: XCTestCase {
    private func run(_ content: @escaping () -> Void, _ check: (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent { Box(Modifier.empty.fillMaxSize()) { content() } }
            try check(t)
        }
    }

    // SemanticsConfiguration.set, mergeChild
    func testAnActionSetAgainKeepsItsLabelAndOwnKeysMergeByTheirPolicy() {
        let sum = SemanticsPropertyKey<Int>(name: "Sum") { p, c in (p ?? 0) + c }
        let parent = SemanticsConfiguration()
        parent.onClick(label: "Open") { false }
        parent.onClick { true }
        XCTAssertEqual(parent.onClick?.label, "Open"); XCTAssertEqual(parent.onClick?.action?(), true)
        parent[sum] = 1
        let child = SemanticsConfiguration()
        child[sum] = 2; child.testTag = "child"; child.role = .image; child.heading(); child.text = ["a"]
        parent.mergeChild(child)
        XCTAssertEqual(parent[sum], 3); XCTAssertNil(parent.testTag); XCTAssertNil(parent.role)
        XCTAssertTrue(parent.isHeading); XCTAssertEqual(parent.text, ["a"])
        XCTAssertTrue(parent.copy() == parent)
    }

    // SemanticsNode: the merged and the unmerged tree
    func testAMergingNodeKeepsOnlyMergingChildren() throws {
        try run({
            Column(Modifier.empty.testTag("b").semantics(mergeDescendants: true) { _ in }) {
                Text("One")
                Box(Modifier.empty.testTag("own").clickable {}.size(20, 20)) {}
            }
        }) { t in
            let merged = try t.onNodeWithTag("b").fetchSemanticsNode()
            XCTAssertEqual(merged.config.text, ["One"]); XCTAssertEqual(merged.children.count, 1)
            XCTAssertEqual(try t.onNodeWithTag("b", useUnmergedTree: true).fetchSemanticsNode().children.count, 2)
        }
    }

    // SemanticsSort: two columns are read by rows, not in the order declared
    func testReadingOrderGoesByRows() throws {
        try run({
            Row {
                Column { Text("a", modifier: Modifier.empty.size(40, 20)); Text("c", modifier: Modifier.empty.size(40, 20)) }
                Column { Text("b", modifier: Modifier.empty.size(40, 20)); Text("d", modifier: Modifier.empty.size(40, 20)) }
            }
        }) { t in
            let view = try XCTUnwrap(t.view)
            let sorted = SemanticsSort.subtreeSortedByGeometryGrouping(view.semanticsRoots,
                isVisible: { _ in true }, isFocusableContainer: { !$0.config.text.isEmpty }, isRtl: { _ in false })
            XCTAssertEqual(sorted.flatMap(\.config.text), ["a", "b", "c", "d"])
        }
    }
}
