#if DEBUG
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// When a frame is left out so that the line for the screen gets shorter.
final class WaitingFrameTests: XCTestCase {
    private let frame = 1.0 / 60

    func testOneFrameIsLeftOutWhenAllAreLate() {
        let line = WaitingFrame()
        XCTAssertFalse(tick(line, 0, starts: true))
        show(line, 3, frames: 2.7)
        XCTAssertFalse(tick(line, 1), "three may be chance")
        show(line, 1, frames: 2.7)
        XCTAssertTrue(tick(line, 2))
        XCTAssertFalse(tick(line, 2.02), "one is enough")
    }

    func testFramesOnTimeStay() {
        let line = WaitingFrame()
        _ = tick(line, 0, starts: true)
        show(line, 20, frames: 1.7)
        XCTAssertFalse(tick(line, 1))
        for _ in 0..<10 { show(line, 3, frames: 2.7); show(line, 1, frames: 1.7) }
        XCTAssertFalse(tick(line, 2), "late now and then")
        show(line, 10, frames: 0, at: 0)
        XCTAssertFalse(tick(line, 3), "never shown")
    }

    func testTriesLessOftenWhenItDoesNotHelp() {
        let line = WaitingFrame()
        _ = tick(line, 0, starts: true)
        var tries: [Int] = []
        for second in 1...100 {
            show(line, 7, frames: 3)
            if tick(line, Double(second)) { tries.append(second) }
        }
        XCTAssertEqual(tries, [1, 4, 9, 18, 35, 68])
        show(line, 1, frames: 1.7)
        show(line, 4, frames: 3)
        XCTAssertTrue(tick(line, 101), "it was short again")
    }

    /// Scrolls of 0.8 and of 2 s, one every three seconds.
    func testASlowPageIsLeftAloneWhenItMovesAgain() {
        for samples in [1.6, 4] {
            let line = WaitingFrame()
            var tries = 0
            for start in stride(from: 0.0, to: 300, by: 3) {
                _ = tick(line, start, starts: true)
                for k in 1...4 where Double(k) <= samples {
                    show(line, 4, frames: 3)
                    if tick(line, start + Double(k) / 2) { tries += 1 }
                }
            }
            XCTAssertLessThan(tries, 10, "\(samples / 2) s")
        }
    }

    /// The change that comes with a frame left out is drawn at the next vsync, also when nothing else moves.
    @MainActor
    func testTheLastFrameIsDrawnWhenItWasLeftOut() throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene), red = mutableStateOf(false)
        window.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        let view = try XCTUnwrap(ComposeView(frame: window.bounds) {
            Box(Modifier.fillMaxSize().drawBehind { s in s.drawRect(red.value ? Color(1, 0, 0) : Color(0, 0, 1)) })
        })
        window.addSubview(view)
        window.isHidden = false
        defer { window.isHidden = true; view.removeFromSuperview() }
        // Until it rests, for a loaded machine; a page that never does fails here.
        let end = Date().addingTimeInterval(5)
        repeat { RunLoop.main.run(until: Date().addingTimeInterval(0.4)) } while !view.isIdle && Date() < end
        XCTAssertTrue(view.isIdle)
        let before = view.renderedFrameCount, tries = view.renderer.waitingFrame.count
        view.renderer.waitingFrame.leavesOutNext = true
        red.value = true
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        XCTAssertEqual(view.renderer.waitingFrame.count, tries + 1)
        XCTAssertGreaterThan(view.renderedFrameCount, before)
        XCTAssertTrue(view.isIdle)
    }

    func testNotMoreThanOnceInFiveSeconds() {
        let line = WaitingFrame()
        _ = tick(line, 0, starts: true)
        show(line, 4, frames: 2.7)
        XCTAssertTrue(tick(line, 1))
        show(line, 1, frames: 1.7)
        show(line, 4, frames: 2.7)
        XCTAssertFalse(tick(line, 4))
        XCTAssertTrue(tick(line, 6.1))
    }

    func testOnlyAtSixtyHertz() {
        for rate in [30.0, 80, 120] {
            let line = WaitingFrame()
            _ = line.leavesOutFrame(now: 0, interval: 1 / rate)
            for _ in 0..<8 { line.wasShown(submitted: 1, at: 1 + 3 / rate) }
            XCTAssertFalse(line.leavesOutFrame(now: 1, interval: 1 / rate), "\(rate)")
        }
    }

    private func tick(_ line: WaitingFrame, _ now: Double, starts: Bool = false) -> Bool {
        if starts { line.startsMoving() }
        return line.leavesOutFrame(now: now, interval: frame)
    }

    private func show(_ line: WaitingFrame, _ count: Int, frames: Double, at: Double? = nil) {
        for _ in 0..<count { line.wasShown(submitted: 1, at: at ?? 1 + frames * frame) }
    }
}
#endif
