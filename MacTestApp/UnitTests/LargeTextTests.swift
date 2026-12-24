#if DEBUG && !targetEnvironment(macCatalyst)
import XCTest
@testable import SwiftMultiplatform

/// Rows and labels at large text sizes, and what Button Shapes changes, as SwiftUI on iOS 26.5.
@MainActor
final class LargeTextTests: XCTestCase {
    private func height(_ category: UIContentSizeCategory) throws -> (menu: MenuSizes, gap: CGFloat) {
        var sizes: MenuSizes?
        var gap: CGFloat = 0
        try runComposeUiTest(size: CGSize(width: 402, height: 800)) { t in
            try t.setContent {
                var c = LocalConfiguration.current
                c.contentSizeCategory = category
                CompositionLocalProvider(LocalConfiguration.provides(c)) {
                    CompositionLocalProvider(LocalTypography.provides(Typography.resolve(UITraitCollection(preferredContentSizeCategory: category)))) {
                        sizes = MenuSizes.current()
                        List { Section { Text("One"); Text("Two") } }
                    }
                }
            }
            try t.waitForIdle()
            gap = try t.onNodeWithText("Two").getBoundsInRoot().minY - t.onNodeWithText("One").getBoundsInRoot().minY
        }
        return (try XCTUnwrap(sizes), gap)
    }

    func testMenuAndRowSizes() throws {
        let large = try height(.large), huge = try height(.accessibilityExtraLarge)
        XCTAssertEqual(large.menu.width, 250)
        XCTAssertEqual(large.menu.row, 42, accuracy: 0.5)
        XCTAssertTrue(large.menu.icons)
        XCTAssertEqual(large.gap, 52, accuracy: 1)
        XCTAssertFalse(huge.menu.icons, "no symbols at accessibility sizes")
    }

    /// A word too long for its line is hyphenated inside itself.
    func testLongWordHyphenates() throws {
        var lines = 0
        try runComposeUiTest(size: CGSize(width: 402, height: 800)) { t in
            try t.setContent {
                var style = TextStyle(size: 53)
                style.paragraph.hyphens = .auto
                style.paragraph.textIndent = TextIndent(firstLine: .sp(80))
                Text("Favorites", modifier: Modifier.width(276), style: style, onTextLayout: { lines = $0.lineCount })
            }
            try t.waitForIdle()
        }
        XCTAssertEqual(lines, 2)
    }
}
#endif
