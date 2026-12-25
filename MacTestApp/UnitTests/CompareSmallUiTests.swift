import XCTest
@testable import SwiftMultiplatform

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
}
