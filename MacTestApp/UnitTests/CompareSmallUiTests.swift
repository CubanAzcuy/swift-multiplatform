import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// Small differences from Compose: matchers over a SemanticsNode, device overrides, spans, subcomposition and the like.
@MainActor
final class CompareSmallUiTests: XCTestCase {
    func testAMatcherReadsASemanticsNode() throws {
        try runComposeUiTest { t in
            try t.setContent {
                Column(Modifier.testTag("column")) { Text("a"); Text("b", modifier: Modifier.testTag("b")) }
            }
            for unmerged in [false, true] {
                let b = try t.onNodeWithTag("b", useUnmergedTree: unmerged).fetchSemanticsNode().node
                XCTAssertTrue(SemanticsMatcher.hasText("b").matches(b))
                XCTAssertTrue(SemanticsMatcher.hasParent(hasTestTag("column")).matches(b))
                XCTAssertTrue(SemanticsMatcher.hasAnySibling(hasText("a")).matches(b))
                XCTAssertFalse(SemanticsMatcher.isRoot().matches(b))
                XCTAssertTrue(SemanticsMatcher.hasText("a").matchesAny([b] + (b.parent?.children ?? [])))
            }
        }
    }

    func testAFontWeightAdjustmentOverrideMakesTheTextBold() throws {
        let bold = mutableStateOf(0)
        try runComposeUiTest { t in
            try t.setContent {
                DeviceConfigurationOverride.FontWeightAdjustment(bold.value).Override {
                    Text("Wider when it is bold, this line", modifier: Modifier.testTag("text"))
                }
            }
            let plain = try t.onNodeWithTag("text").getBoundsInRoot().width
            bold.value = 300
            try t.waitForIdle()
            XCTAssertGreaterThan(try t.onNodeWithTag("text").getBoundsInRoot().width, plain)
        }
    }

    #if canImport(UIKit)     // Android stops the app, as Compose's require (AnimationSpec.kt, SpringSimulation.kt)
    func testAnInfiniteRepeatOfNoDurationIsReported() {
        var said: [String] = []
        let before = (ComposeDiagnostics.isEnabled, ComposeDiagnostics.handler)
        ComposeDiagnostics.isEnabled = true
        ComposeDiagnostics.reset()
        ComposeDiagnostics.handler = { said.append($0) }
        defer { (ComposeDiagnostics.isEnabled, ComposeDiagnostics.handler) = before }
        _ = AnimationSpec.infiniteRepeatable(tween(durationMillis: 100))
        _ = spring(dampingRatio: 0, stiffness: 200)
        XCTAssertEqual(said, [])
        _ = AnimationSpec.infiniteRepeatable(snap())
        _ = spring(dampingRatio: -1)
        XCTAssertEqual(said.count, 2)
    }
    #endif

    func testAChildTransitionSeesWhatItsParentPrepares() throws {
        let state = DeferredTransitionState(0)
        try runComposeUiTest { t in
            try t.setContent {
                let root = rememberDeferredTransition(state)
                let child = root.createChildTransition { "c\($0)" }
                let grandchild = child.createChildTransition { $0 + "g" }
                Column {
                    Text(grandchild.pendingTargetState ?? "none", modifier: Modifier.testTag("pending"))
                }
            }
            try t.onNodeWithTag("pending").assertTextEquals("none")
            state.defer(1)
            try t.onNodeWithTag("pending").assertTextEquals("c1g")
            state.defer(0)
            try t.onNodeWithTag("pending").assertTextEquals("none")
        }
    }

    /// LazyGridSpanLayoutProvider: such an item fits no line, and the grid ends before it.
    func testAGridEndsBeforeASpanAboveTheLine() throws {
        try runComposeUiTest { t in
            try t.setContent {
                LazyVerticalGrid(columns: .fixed(2), Modifier.fillMaxSize()) { l in
                    l.items(count: 3, span: { s, i in GridItemSpan(i == 1 ? s.maxLineSpan + 3 : 1) }) { i in
                        Box(Modifier.fillMaxWidth().height(20).testTag("cell\(i)")) {}
                    }
                }
            }
            try t.onNodeWithTag("cell0").assertIsDisplayed()
            try t.onNodeWithTag("cell1").assertDoesNotExist()
        }
    }
}
