#if DEBUG   // @testable needs a testable (Debug) build
import XCTest
@testable import SwiftMultiplatform
import SwiftMultiplatformCupertino

/// The wheel and the touchpad of a Mac: the step, the rubber band, and the system's momentum.
@MainActor
final class MacScrollTests: XCTestCase {
#if targetEnvironment(macCatalyst)
    private let p = CGPoint(x: 100, y: 200)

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
    /// Frames arrive when the machine has time for them: until `done`, at most 3 s.
    private func run(until done: () -> Bool) { let end = Date().addingTimeInterval(3); while !done(), Date() < end { run(0.01) } }

    /// A touchpad's event that moves `down` points toward the end.
    private func pad(_ view: ComposeView, _ down: CGFloat, phase: MacScrollPhase = [], momentum: MacScrollPhase = [], time: Double = 0) {
        _ = view.macScroll.handle(MacScrollEvent(scrolling: CGPoint(x: 0, y: -down), precise: true, phase: phase, momentum: momentum, time: time), at: p)
    }
    /// A wheel turned by `down` lines toward the end.
    private func wheel(_ view: ComposeView, _ down: CGFloat) {
        _ = view.macScroll.handle(MacScrollEvent(lines: CGPoint(x: 0, y: -down), time: CACurrentMediaTime() * 1000), at: p)
    }

    func testStepSizes() {
        XCTAssertEqual(MacOSCocoaConfig.calculateMouseWheelScroll(1), 10)
        XCTAssertEqual(MacScrollEvent(lines: CGPoint(x: 0, y: -1)).points.y, 10)
        // The system's acceleration: more lines for a fast wheel, taken as they are.
        XCTAssertEqual(MacScrollEvent(lines: CGPoint(x: 0, y: -7)).points.y, 70)
        XCTAssertEqual(MacScrollEvent(scrolling: CGPoint(x: 0, y: -5), precise: true, scale: 1.3).points.y, 6.5, accuracy: 0.001)
        XCTAssertFalse(MacScrollEvent(lines: CGPoint(x: 0, y: -3)).immediate)
        XCTAssertTrue(MacScrollEvent(lines: CGPoint(x: 0, y: -0.4)).immediate)
        XCTAssertTrue(MacScrollEvent(precise: true).immediate)
    }

    func testWheelStepsAndStops() throws {
        try page { view, state in
            wheel(view, 3)
            run(until: { state.value >= 30 && !state.isScrollInProgress })
            XCTAssertEqual(state.value, 30, accuracy: 0.5)
            run(0.2)
            XCTAssertEqual(state.value, 30, accuracy: 0.5)          // no glide
        }
    }

    func testWheelDoesNotStretchTheEnd() throws {
        try page { view, state in
            wheel(view, -5)
            run(0.05)
            XCTAssertEqual(state.overscrollDisplacement, 0)
            XCTAssertEqual(state.value, 0)
        }
    }

    /// The glide is the system's: exactly its deltas, nothing added.
    func testMomentumMovesByTheSystemsDeltas() throws {
        try page { view, state in
            pad(view, 0, phase: .began)
            pad(view, 20, phase: .changed)
            pad(view, 30, phase: .changed)
            pad(view, 0, phase: .ended)
            pad(view, 40, momentum: .began, time: 16)
            for (i, d) in [CGFloat(30), 20, 10, 4, 1].enumerated() { pad(view, d, momentum: .changed, time: Double(32 + 16 * i)) }
            pad(view, 0, momentum: .ended, time: 120)
            XCTAssertEqual(state.value, 155, accuracy: 0.5)
            run(0.2)
            XCTAssertEqual(state.value, 155, accuracy: 0.5)
            XCTAssertFalse(state.isScrollInProgress)
        }
    }

    func testRubberBandSpringsBackAndIgnoresMomentum() throws {
        try page { view, state in
            pad(view, 0, phase: .began)
            pad(view, -100, phase: .changed)
            // (1 − 1 / (100 × 0.55 / 400 + 1)) × 400
            XCTAssertEqual(abs(state.overscrollDisplacement), 48.35, accuracy: 1)
            pad(view, 0, phase: .ended)
            pad(view, -50, momentum: .began)
            run(until: { state.overscrollDisplacement == 0 && !state.isScrollInProgress })
            XCTAssertEqual(state.overscrollDisplacement, 0)
            XCTAssertEqual(state.value, 0)
        }
    }

    func testMomentumBouncesOffTheEnd() throws {
        try page(start: 60) { view, state in
            pad(view, 0, phase: .began)
            pad(view, -10, phase: .changed)
            pad(view, 0, phase: .ended)
            pad(view, -40, momentum: .began, time: 16)
            pad(view, -40, momentum: .changed, time: 32)
            XCTAssertEqual(state.value, 0)
            XCTAssertGreaterThan(abs(state.overscrollDisplacement), 0)
            let first = abs(state.overscrollDisplacement)
            run(0.04)
            XCTAssertGreaterThan(abs(state.overscrollDisplacement), first)      // carried further by its speed
            run(until: { state.overscrollDisplacement == 0 && !state.isScrollInProgress })
            XCTAssertEqual(state.overscrollDisplacement, 0)
        }
    }
#endif
}
#endif
