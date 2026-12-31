import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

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
#if canImport(UIKit)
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
#endif

    // RelativeLayoutBounds: the window and the screen, and what is drawn over the element
    func testLayoutRectKnowsTheScreenAndWhatCoversIt() throws {
        var bounds: RelativeLayoutBounds?
        try run({
            Box(Modifier.empty.size(100, 100)) {
                Box(Modifier.empty.onLayoutRectChanged(debounceMillis: 0) { bounds = $0 }.size(50, 50)) {}
                Box(Modifier.empty.padding(start: 25, top: 25).size(50, 50)) {}
                Box(Modifier.empty.padding(start: 60, top: 60).size(10, 10)) {}
            }
        }) { t in
            try t.waitForIdle()
            let b = try XCTUnwrap(bounds)
            XCTAssertEqual(b.boundsInScreen.size, CGSize(width: 50, height: 50))
            // The padded boxes start where their padding does: at the root's corner, the whole of their size with it.
            XCTAssertEqual(b.calculateOcclusions().count, 2)
            XCTAssertEqual(b.fractionVisibleInWindowWithInsets(topLeftInset: .zero, bottomRightInset: .zero), 1, accuracy: 0.001)
        }
    }

    // AnnotatedString: VerbatimTtsAnnotation goes with its characters
    func testASpeechAnnotationStaysWithItsText() {
        let builder = AnnotatedString.Builder("Code ")
        builder.pushTtsAnnotation(VerbatimTtsAnnotation("AB12")); builder.append("AB12"); builder.pop()
        let text = builder.toAnnotatedString()
        XCTAssertEqual(text.ttsAnnotations, [AnnotatedString.Range(VerbatimTtsAnnotation("AB12"), start: 5, end: 9)])
        XCTAssertEqual(text.subSequence(5, 9).ttsAnnotations.first?.end, 4)
        XCTAssertNotEqual(text, AnnotatedString("Code AB12"))
        XCTAssertEqual((AnnotatedString("x") + text).ttsAnnotations.first?.start, 6)
    }

    // InputTransformation.applySemantics: maxLength tells services, also from inside a chain
    func testMaxLengthIsSaidToServices() {
        let c = SemanticsConfiguration()
        InputTransformations.allCaps().maxLength(7).applySemantics(c)
        XCTAssertEqual(c.maxTextLength, 7)
    }

    // AccessibilityManager: an app's own answers
    func testAnAppsOwnAccessibilityManagerAnswers() throws {
        final class Never: AccessibilityManager {
            func calculateRecommendedTimeoutMillis(_ original: Int64, containsIcons: Bool, containsText: Bool, containsControls: Bool) -> Int64 { original * 10 }
        }
        var seen: Int64 = 0
        try run({
            CompositionLocalProvider(LocalAccessibilityManager.provides(LocalAccessibilityManager.current.providing(Never()))) {
                seen = LocalAccessibilityManager.current.calculateRecommendedTimeoutMillis(100)
            }
        }) { try $0.waitForIdle() }
        XCTAssertEqual(seen, 1000)
    }

    // SemanticsModifier, SemanticsNode.root / layoutInfo / positionOnScreen
    func testAModifierTellsItsSemanticsAndANodeItsViewAndPlace() throws {
        let modifier = Modifier.empty.semantics(mergeDescendants: true) { $0.testTag = "m" }
        let found = modifier.foldIn([SemanticsConfiguration]()) { list, e in list + (e.semanticsModifier.map { [$0.semanticsConfiguration] } ?? []) }
        XCTAssertEqual(found.first?.testTag, "m"); XCTAssertEqual(found.first?.isMergingSemanticsOfDescendants, true)
        try run({ Text("here", modifier: Modifier.empty.testTag("t")) }) { t in
            let node = try t.onNodeWithTag("t").fetchSemanticsNode().node
            XCTAssertNotNil(node.root); XCTAssertEqual(node.layoutInfo?.isPlaced, true)
            XCTAssertNotNil(node.getAlignmentLinePosition(FirstBaseline))
            XCTAssertEqual(node.positionOnScreen.x - node.positionInWindow.x, node.root?.windowOffsetOnScreen.x ?? -1, accuracy: 0.01)
        }
    }
}
