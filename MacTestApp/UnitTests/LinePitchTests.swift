import XCTest
import SwiftUI
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// Two lines of each text style are as high as SwiftUI's.
final class LinePitchTests: XCTestCase {
    @MainActor func testTwoLines() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("the Mac look has text styles of its own (Mac.text)")
        #endif
        let native: [(String, SwiftUI.Font)] = [("body", .body), ("title1", .title), ("headline", .headline), ("subheadline", .subheadline), ("footnote", .footnote), ("caption1", .caption), ("largeTitle", .largeTitle)]
        for (name, font) in native {
            func theirs(_ s: String) -> CGFloat { UIHostingController(rootView: SwiftUI.Text(s).font(font)).sizeThatFits(in: CGSize(width: 300, height: 900)).height }
            var heights: [CGFloat] = [0, 0, 0]
            try runComposeUiTest(size: CGSize(width: 300, height: 900)) { t in
                try t.setContent {
                    let y = LocalTypography.current
                    let style = ["body": y.body, "title1": y.title1, "headline": y.headline, "subheadline": y.subheadline, "footnote": y.footnote, "caption1": y.caption1, "largeTitle": y.largeTitle][name]!
                    Column {
                        SwiftMultiplatformCupertino.Text("Ag", modifier: Modifier.onSizeChanged { heights[0] = $0.height }, style: style)
                        SwiftMultiplatformCupertino.Text("Ag\nAg", modifier: Modifier.onSizeChanged { heights[1] = $0.height }, style: style)
                        SwiftMultiplatformCupertino.Text("Ag\nAg\nAg", modifier: Modifier.onSizeChanged { heights[2] = $0.height }, style: style)
                    }
                }
                try t.waitForIdle()
            }
            let n = [theirs("Ag"), theirs("Ag\nAg"), theirs("Ag\nAg\nAg")]
            print("PITCH \(name) ours \(heights) theirs \(n)")
            for i in 0..<3 { XCTAssertEqual(heights[i], n[i], accuracy: 0.51, "\(name), \(i + 1) lines") }
        }
    }

    /// Every style at every text size: the step from line to line.
    @MainActor func testPitch() {
        let styles: [(SwiftUI.Font, KeyPath<Typography, TextStyle>)] = [(.largeTitle, \.largeTitle), (.title, \.title1), (.title2, \.title2), (.title3, \.title3), (.headline, \.headline), (.body, \.body), (.callout, \.callout), (.subheadline, \.subheadline), (.footnote, \.footnote), (.caption, \.caption1), (.caption2, \.caption2)]
        for size in DynamicTypeSize.allCases {
            let y = Typography.resolve(UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(size)))
            for (font, path) in styles {
                func text(_ n: Int) -> String { Array(repeating: "Ag", count: n).joined(separator: "\n") }
                func theirs(_ n: Int) -> CGFloat { UIHostingController(rootView: SwiftUI.Text(text(n)).font(font).dynamicTypeSize(size)).sizeThatFits(in: CGSize(width: 900, height: 9000)).height }
                func ours(_ n: Int) -> CGFloat { TextMeasurer().measure(text(n), style: y[keyPath: path]).paragraphSize.height }
                XCTAssertEqual((ours(21) - ours(1)) / 20, (theirs(21) - theirs(1)) / 20, accuracy: 0.05, "\(size) \(path)")
            }
        }
    }
}
