#if canImport(UIKit) || os(Android) || os(Linux)
#if canImport(UIKit)
import UIKit
#endif
import XCTest
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// Tells the speed that a snap fling is given.
private struct Told: FlingBehavior {
    let inner: FlingBehavior, tell: (CGFloat) -> Void
    @MainActor func performFling(_ scope: ScrollScope, initialVelocity: CGFloat, clock: FrameClock?) async -> CGFloat {
        tell(initialVelocity)
        return await inner.performFling(scope, initialVelocity: initialVelocity, clock: clock)
    }
}

/// A flick that is faster than 400 points a second goes on to the next card, also when the finger moved less than half of one.
@MainActor
final class SnapRowTests: XCTestCase {
    private func flick(card: CGFloat, _ position: SnapPosition, by distance: CGFloat, _ milliseconds: Int64, from: Int = 0) throws -> (index: Int, offset: CGFloat, speed: CGFloat) {
        let state = LazyListState(firstVisibleItemIndex: from)
        var speed: CGFloat = .nan
        try runComposeUiTest(size: CGSize(width: 400, height: 200)) { t in
            try t.setContent {
                LazyRow(Modifier.empty.fillMaxSize().testTag("row"), state: state, contentPadding: EdgeInsets(left: 20, top: 0, right: 20, bottom: 0),
                        flingBehavior: Told(inner: rememberSnapFlingBehavior(lazyListState: state, snapPosition: position)) { speed = $0 }) { s in
                    s.items(count: 30) { i in Box(Modifier.empty.size(card, 100)) { Text("\(i)") } }
                }
            }
            try t.waitForIdle()
            try t.onNodeWithTag("row").performTouchInput {
                $0.swipe(start: CGPoint(x: 200 + distance / 2, y: 50), end: CGPoint(x: 200 - distance / 2, y: 50), durationMillis: milliseconds)
            }
            try t.waitForIdle()
        }
        return (state.firstVisibleItemIndex, state.firstVisibleItemScrollOffset, speed)
    }

    /// An iPhone's throw coasts as UIScrollView's, further than Android's: one card or more.
    private func expect(_ cards: Int, _ wanted: Int, _ text: String) {
        #if canImport(UIKit)
        XCTAssertGreaterThanOrEqual(cards, wanted, text)
        #else
        XCTAssertEqual(cards, wanted, text)
        #endif
    }

    func testWideCards() throws {
        for (distance, ms) in [(140, 150), (140, 300), (240, 300)] as [(CGFloat, Int64)] {
            let on = try flick(card: 360, .center, by: distance, ms)
            expect(on.index, 1, "\(distance) in \(ms) ms: \(on)")
            let back = try flick(card: 360, .center, by: -distance, ms, from: 5)
            expect(5 - back.index, 1, "\(-distance) in \(ms) ms: \(back)")
            for r in [on, back] { XCTAssertLessThan(r.offset, 0.01, "on a card: \(r)") }
        }
    }
    func testASlowDragGoesBack() throws {
        let r = try flick(card: 360, .center, by: 120, 1500)
        XCTAssertEqual(r.index, 0, "\(r)")
    }
    func testNarrowCardsGoFurtherThanTheFinger() throws {
        let r = try flick(card: 100, .start, by: 300, 120)
        XCTAssertGreaterThan(r.index, 4, "\(r)")
    }
}
#endif
