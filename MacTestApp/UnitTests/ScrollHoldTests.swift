#if DEBUG   // @testable needs a testable (Debug) build
import XCTest
@testable import MetalCompose

/// A finger on a page that is still moving stops it at once, as UIScrollView.
@MainActor
final class ScrollHoldTests: XCTestCase {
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
    private func run(_ s: TimeInterval) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
    private let p = CGPoint(x: 100, y: 200)

    func testTouchStopsAFling() throws {
        try page { view, state in
            view.performScrollDrag(at: p, delta: -100, releaseVelocity: -3000)
            run(0.15)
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
            run(1)
            XCTAssertEqual(state.overscrollDisplacement, 0)
            XCTAssertFalse(state.isScrollInProgress)
        }
    }
    func testATouchOnAPageAtRestHoldsNothing() throws {
        try page(start: 400) { view, _ in
            view.holdMovingScroll(at: p)
            XCTAssertNil(view.heldScroll)
        }
    }
}
#endif
