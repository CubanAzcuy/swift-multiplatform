import XCTest
@testable import SwiftMultiplatform

#if os(Android) || os(Linux)
/// Material's number wheel: where its numbers rest, and that a slow finger leaves it on one of them.
final class ScrollFieldTests: XCTestCase {
    private var places: [Int: CGRect] = [:]

    @MainActor private func onWheel(_ body: (ComposeUiTest, ScrollFieldState) throws -> Void) throws {
        var state: ScrollFieldState?
        places = [:]
        try runComposeUiTest(size: CGSize(width: 300, height: 600)) { t in
            try t.setContent {
                let s = rememberScrollFieldState(itemCount: 100, index: 7)
                let _ = { state = s }()
                Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(20)) {
                    ScrollField(state: s, contentDescription: "wheel", modifier: Modifier.empty.size(100, 120)) { index, _, _ in
                        Box(Modifier.empty.size(30, 20).onGloballyPositioned { self.places[index] = $0.boundsInRoot() })
                    }
                    Box(Modifier.empty.size(100, 900))
                }
            }
            try body(t, try XCTUnwrap(state))
        }
    }

    @MainActor func testTheChosenNumberRestsInTheMiddle() throws {
        try onWheel { _, s in
            XCTAssertEqual(s.selectedOption, 7)
            let r = try XCTUnwrap(places[7])
            XCTAssertEqual(r.midX, 70, accuracy: 0.6); XCTAssertEqual(r.midY, 80, accuracy: 0.6)
        }
    }

    /// The finger goes on far below the wheel, rests, and lets go: the wheel follows it, the page doesn't, and a number is in the middle.
    @MainActor func testASlowDragLeavesANumberInTheMiddle() throws {
        for (distance, rest) in [(70.0, 0), (70, 500), (200, 500), (-100, 500)] as [(CGFloat, Int64)] {
            try onWheel { t, s in
                try t.onNodeWithContentDescription("wheel").performTouchInput { f in
                    let from = CGPoint(x: 50, y: 60)
                    f.down(from)
                    for i in 1...20 { f.moveTo(CGPoint(x: 50, y: 60 + distance * CGFloat(i) / 20), delayMillis: 50) }
                    f.advanceEventTime(rest)
                    f.up()
                }
                try t.waitForIdle()
                XCTAssertNotEqual(s.selectedOption, 7, "\(distance)")
                XCTAssertEqual(s.pagerState.currentPageOffsetFraction, 0, accuracy: 0.01, "\(distance), rest \(rest)")
                let r = try XCTUnwrap(places[s.selectedOption])
                XCTAssertEqual(r.midY, 80, accuracy: 0.6, "\(distance), rest \(rest)")
                XCTAssertEqual(try t.onNodeWithContentDescription("wheel").getBoundsInRoot().minY, 20, accuracy: 0.6, "the page stays")
            }
        }
    }
}
#endif
