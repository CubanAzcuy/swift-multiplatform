#if DEBUG   // @testable needs a testable (Debug) build
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// A finger on a page that is still moving stops it at once, as UIScrollView.
@MainActor
final class ScrollHoldTests: XCTestCase {
#if canImport(UIKit)
    private func page(start: CGFloat = 0, _ body: (ComposeView, ScrollState) throws -> Void) throws {
        let state = ScrollState()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 200, height: 400))
        let view = try XCTUnwrap(ComposeView(frame: window.bounds) {
            Column(Modifier.fillMaxSize().verticalScroll(state)) { for i in 0..<300 { Text("\(i)", modifier: Modifier.height(40)) } }
        })
        window.addSubview(view)
        window.isHidden = false
        defer { window.isHidden = true }
        run(0.1)
        state.scrollTo(start)
        run(0.05)
        try body(view, state)
    }
#endif
    private func run(_ s: TimeInterval) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
    /// Frames arrive when the simulator has time for them: until `done`, at most 3 s.
    private func run(until done: () -> Bool) { let end = Date().addingTimeInterval(3); while !done(), Date() < end { run(0.01) } }
    private let p = CGPoint(x: 100, y: 200)

#if canImport(UIKit)
    func testTouchStopsAFling() throws {
        try page { view, state in
            view.performScrollDrag(at: p, delta: -100, releaseVelocity: -3000)
            run(until: { state.value > 150 })
            let moving = state.value
            XCTAssertGreaterThan(moving, 150)
            view.holdMovingScroll(at: p)
            let held = try XCTUnwrap(view.heldScroll)
            let at = state.value
            run(0.2)
            XCTAssertEqual(state.value, at)
            XCTAssertTrue(state.isScrollInProgress)
            view.heldScroll = nil
            held.letGo()
            run(0.2)
            XCTAssertEqual(state.value, at)
            XCTAssertFalse(state.isScrollInProgress)
        }
    }
    func testTouchHoldsABounceUntilItLifts() throws {
        try page { view, state in
            view.performScrollDrag(at: p, delta: 200, releaseVelocity: 0)
            run(0.04)
            view.holdMovingScroll(at: p)
            let held = try XCTUnwrap(view.heldScroll), at = state.overscrollDisplacement
            XCTAssertGreaterThan(at, 5)
            run(0.2)
            XCTAssertEqual(state.overscrollDisplacement, at)
            view.heldScroll = nil
            held.letGo()
            run(until: { state.overscrollDisplacement == 0 && !state.isScrollInProgress })
            XCTAssertEqual(state.overscrollDisplacement, 0)
            XCTAssertFalse(state.isScrollInProgress)
        }
    }
    /// Thrown into an edge, caught while it springs back, and thrown the other way: it has to fly (it stopped where the finger let go).
    func testAThrowOutOfABounceFlies() throws {
        for wait in [0.05, 0.12, 0.25, 0.4, 0.6, 0.8] {
            for late in [0.0, 0.05] {                       // pan recognized at once, or a few frames after the touch
                try page(start: 100) { view, state in
                    view.performScrollDrag(at: p, delta: 60, releaseVelocity: 3000)     // into the top
                    run(wait)
                    view.holdMovingScroll(at: p)
                    run(late)
                    view.performScrollDrag(at: p, delta: -90, releaseVelocity: -3000)
                    view.heldScroll?.handOver(); view.heldScroll = nil
                    run(0.8)
                    // Out of the stretch it loses speed first, as on UIScrollView: at least it goes on past the edge.
                    XCTAssertGreaterThan(state.value, 120, "caught \(wait) s after the throw, dragged \(late) s later")
                }
            }
        }
    }
#endif
    /// UIScrollView, iOS 26 (testThrownOutOfAPullNative): milliseconds after letting go → points past the edge.
    func testPastTheEdgeFollowsUIScrollView() {
        let out: [(CGFloat, CGFloat)] = [(17, -86), (34, -99), (51, -105), (67, -106.5), (101, -100.5), (150, -81), (201, -60), (251, -42.5), (301, -29), (401, -13)]
        for (ms, y) in out { XCTAssertEqual(IOSOverscrollEffect.pastEdge(-64, -2340, ms / 1000).x, y, accuracy: 1.2) }
        let pull: [(CGFloat, CGFloat)] = [(17, -72.5), (50, -79), (100, -71), (150, -55.5), (200, -40.5), (300, -19.5), (400, -8.5)]
        for (ms, y) in pull { XCTAssertEqual(IOSOverscrollEffect.pastEdge(-62, -1484, ms / 1000).x, y, accuracy: 1.2) }
        // Thrown back in at 590 pt/s from 42.5 pt out: over the edge 80 ms later, then on at a normal throw's slowdown.
        let back: [(CGFloat, CGFloat)] = [(17, -28), (34, -17), (50, -9), (67, -3)]
        for (ms, y) in back { XCTAssertEqual(IOSOverscrollEffect.pastEdge(-42.5, 560, ms / 1000).x, y, accuracy: 1.2) }
    }
#if canImport(UIKit)
    func testATouchOnAPageAtRestHoldsNothing() throws {
        try page(start: 400) { view, _ in
            view.holdMovingScroll(at: p)
            XCTAssertNil(view.heldScroll)
        }
    }
#endif
}
#endif
