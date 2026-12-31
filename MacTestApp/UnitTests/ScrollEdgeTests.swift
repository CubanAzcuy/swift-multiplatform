import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// The soft scroll edge's levels, at the colours swept on SwiftUI (iOS 26.5), and `ScrollView` under the bar.
@MainActor
final class ScrollEdgeTests: XCTestCase {
    private func linear(_ r: Float, _ g: Float, _ b: Float) -> Float {
        func l(_ v: Float) -> Float { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * l(r) + 0.7152 * l(g) + 0.0722 * l(b)
    }
    private func gray(_ v: Float) -> Float { linear(v, v, v) }
    private let colors: [(Float, Float, Float)] = [(1, 0.22, 0.235), (0, 0.533, 1), (0.204, 0.78, 0.349), (1, 0.553, 0.157)]

    func testLevels() {
        func at(_ l: Float, _ dark: Bool) -> Int { ScrollEdgeTone.level(l, dark: dark, now: 0) }
        for v in [Float(0), 0.2, 0.4, 0.6] { XCTAssertEqual(at(gray(v), false), 1, "gray \(v)") }
        for v in [Float(0.7), 0.8, 0.9, 1] { XCTAssertEqual(at(gray(v), false), 0, "gray \(v)") }
        for v in [Float(0), 0.1, 0.2, 0.3] { XCTAssertEqual(at(gray(v), true), 0, "gray \(v)") }
        for v in [Float(0.4), 0.6, 0.8] { XCTAssertEqual(at(gray(v), true), 1, "gray \(v)") }
        for v in [Float(0.9), 1] { XCTAssertEqual(at(gray(v), true), 2, "gray \(v)") }
        for c in colors { XCTAssertEqual(at(linear(c.0, c.1, c.2), false), 1); XCTAssertEqual(at(linear(c.0, c.1, c.2), true), 1) }
        XCTAssertEqual(ScrollEdgeTone.level(0.44, dark: false, now: 1), 1, "holds")
        XCTAssertEqual(ScrollEdgeTone.level(0.44, dark: false, now: 0), 0)
    }

    func testScrollViewGoesUnderTheBar() throws {
        try runComposeUiTest(size: CGSize(width: 390, height: 844)) { t in
            var tapped: [Int] = []
            try t.setContent {
                NavigationStack {
                    NavigationTitle("Page", displayMode: .inline)
                    ScrollView { for i in 0..<40 { key(i) { Box(Modifier.fillMaxWidth().height(44).testTag("r\(i)").onTap { _ in tapped.append(i) }) {} } } }
                }
            }
            try t.waitForIdle()
            let first = try t.onNodeWithTag("r0").getBoundsInRoot()
            XCTAssertEqual(first.minY, CupertinoMetrics.navBarHeight, accuracy: 0.5, "at rest it starts below the bar")
            try t.onRoot().performTouchInput { s in s.swipe(start: CGPoint(x: 195, y: 600), end: CGPoint(x: 195, y: 400), durationMillis: 600) }
            for _ in 0..<4 { t.mainClock.advanceTimeBy(500); try t.waitForIdle() }
            XCTAssertLessThan(try t.onNodeWithTag("r0").getUnclippedBoundsInRoot().minY, first.minY - 100)
            // The first row wholly below the bar.
            var row = 0
            while try t.onNodeWithTag("r\(row)", useUnmergedTree: true).getUnclippedBoundsInRoot().minY <= CupertinoMetrics.navBarHeight { row += 1 }
            let r = try t.onNodeWithTag("r\(row)", useUnmergedTree: true).getBoundsInRoot()
            try t.onRoot().performTouchInput { s in s.click(CGPoint(x: r.midX, y: r.midY)) }; try t.waitForIdle()
            XCTAssertEqual(tapped, [row])
        }
    }
}
