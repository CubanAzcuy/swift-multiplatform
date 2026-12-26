#if DEBUG
import XCTest
@testable import SwiftMultiplatform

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
            _ = line.leavesOutFrame(now: 0, interval: 1 / rate, startsMoving: true)
            for _ in 0..<8 { line.wasShown(submitted: 1, at: 1 + 3 / rate) }
            XCTAssertFalse(line.leavesOutFrame(now: 1, interval: 1 / rate, startsMoving: false), "\(rate)")
        }
    }

    private func tick(_ line: WaitingFrame, _ now: Double, starts: Bool = false) -> Bool {
        line.leavesOutFrame(now: now, interval: frame, startsMoving: starts)
    }

    private func show(_ line: WaitingFrame, _ count: Int, frames: Double, at: Double? = nil) {
        for _ in 0..<count { line.wasShown(submitted: 1, at: at ?? 1 + frames * frame) }
    }
}
#endif
