import XCTest

#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// T12: UIScrollView.delaysContentTouches parity for press highlights.
/// The gate is driven on the virtual pointer clock, like the ui-test harness.
final class ScrollPressGateTests: XCTestCase {
    private var events: [(pressed: Bool, cancelled: Bool)] = []
    private var gate = ScrollPressGate()

    override func setUp() {
        super.setUp()
        events = []
        gate = ScrollPressGate()
        PointerTimeoutClock.setVirtual(0)
    }

    override func tearDown() {
        PointerTimeoutClock.setVirtual(nil)
        super.tearDown()
    }

    private func forward(_ pressed: Bool, _ cancelled: Bool) {
        gate.forward(pressed, cancelled, CGPoint(x: 5, y: 5)) { [self] p, c, _ in events.append((p, c)) }
    }
    private func advance(_ seconds: Double) { PointerTimeoutClock.advance(to: seconds) }

    // Outside a scroll container the highlight shows on touch-down (0 ms) and clears on release.
    func testImmediateOutsideScrollContainer() {
        gate.inScrollContainer = { false }
        forward(true, false)
        XCTAssertEqual(events.count, 1)
        XCTAssertTrue(events[0].pressed)
        forward(false, false)
        XCTAssertEqual(events.count, 2)
        XCTAssertFalse(events[1].pressed)
        XCTAssertFalse(events[1].cancelled)
    }

    // Inside a scroll container the highlight waits ~120 ms (delaysContentTouches).
    func testDelayedInsideScrollContainer() {
        gate.inScrollContainer = { true }
        forward(true, false)
        XCTAssertTrue(events.isEmpty, "no highlight on touch-down inside a scroll container")
        advance(ScrollPressGate.delay - 0.01)
        XCTAssertTrue(events.isEmpty, "no highlight before the delay elapses")
        advance(ScrollPressGate.delay + 0.01)
        XCTAssertEqual(events.count, 1)
        XCTAssertTrue(events[0].pressed)
        // Held past the delay, release clears normally.
        forward(false, false)
        XCTAssertEqual(events.count, 2)
        XCTAssertFalse(events[1].pressed)
    }

    // A scroll that starts during the delay cancels the highlight entirely.
    func testScrollCancelsPendingHighlight() {
        gate.inScrollContainer = { true }
        forward(true, false)
        forward(false, true)                    // the press was consumed by the scroll / moved out
        advance(ScrollPressGate.delay + 0.5)
        XCTAssertTrue(events.isEmpty, "a scroll during the delay never shows the highlight")
    }

    // A node that leaves during the delay, or during the flash of a fast tap, is told nothing more.
    func testCancelPendingDropsWhatWasToCome() {
        gate.inScrollContainer = { true }
        forward(true, false)
        gate.cancelPending()
        advance(ScrollPressGate.delay + 0.5)
        XCTAssertTrue(events.isEmpty)
        forward(true, false)
        forward(false, false)
        gate.cancelPending()
        advance(ScrollPressGate.delay + 1)
        XCTAssertEqual(events.map(\.pressed), [true])
    }

    // A fast tap that lifts before the delay still flashes the highlight on release.
    func testFastTapPulsesHighlight() {
        gate.inScrollContainer = { true }
        forward(true, false)
        forward(false, false)                   // quick tap: the click fired
        XCTAssertEqual(events.count, 1, "the highlight appears at once on release")
        XCTAssertTrue(events[0].pressed)
        // Android and Linux have no flash of their own: the ripple shows itself long enough.
        if ScrollPressGate.pulseDuration > 0 {
            advance(ScrollPressGate.pulseDuration / 2)
            XCTAssertEqual(events.count, 1, "the flash holds ~80 ms")
        }
        advance(ScrollPressGate.pulseDuration + 0.01)
        XCTAssertEqual(events.count, 2)
        XCTAssertFalse(events[1].pressed, "the flash ends, fading out through the indication")
        XCTAssertFalse(events[1].cancelled)
    }

    // A second press during the pulse window completes the flash instead of leaving it pending.
    func testNewPressCompletesPendingPulse() {
        gate.inScrollContainer = { true }
        forward(true, false)
        forward(false, false)                   // fast tap: flash scheduled
        forward(true, false)                    // second tap right away
        XCTAssertEqual(events.count, 2)
        XCTAssertFalse(events[1].pressed, "the pending flash release is emitted first")
        advance(ScrollPressGate.delay + 0.5)
        XCTAssertEqual(events.count, 3, "the second press shows after its own delay")
        XCTAssertTrue(events[2].pressed)
        forward(false, false)
        XCTAssertEqual(events.count, 4, "the second press releases normally")
        advance(ScrollPressGate.delay + 0.5)
        XCTAssertEqual(events.count, 4, "the stale pulse timer must not fire into the new press")
    }

    // Without a new press the flash simply ends on time (the timer isn't dropped, it completes).
    func testPulseCompletesWithoutNewPress() {
        gate.inScrollContainer = { true }
        forward(true, false)
        forward(false, false)                   // flash scheduled, token 1
        advance(ScrollPressGate.pulseDuration - 0.01)
        XCTAssertEqual(events.count, 1)
        // No new press: the flash ends on time.
        advance(ScrollPressGate.pulseDuration + 0.01)
        XCTAssertEqual(events.count, 2)
    }

    // Holding through the delay and then scrolling cancels with the shown highlight.
    func testScrollAfterShowCancels() {
        gate.inScrollContainer = { true }
        forward(true, false)
        advance(ScrollPressGate.delay + 0.01)
        XCTAssertEqual(events.count, 1)
        forward(false, true)                    // scroll took over
        XCTAssertEqual(events.count, 2)
        XCTAssertFalse(events[1].pressed)
        XCTAssertTrue(events[1].cancelled)
    }
}
#endif
