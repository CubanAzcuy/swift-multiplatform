import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime
import XCTest
@testable import SharedApp

/// What a frame costs while the window is resized and while panes come and go. Prints; the limits are for the counts, which
/// don't depend on the machine.
@MainActor
final class FrameCostTests: XCTestCase {
    private func report(_ name: String, _ frames: [SkiaFrame]) {
        let drawn = frames.filter(\.drawn)
        func line(_ value: (SkiaFrame) -> Double) -> String {
            let v = drawn.map(value).sorted()
            guard !v.isEmpty else { return "-" }
            return String(format: "median %.2f  worst %.2f", v[v.count / 2], v[v.count - 1])
        }
        print("COST \(name): \(drawn.count) frames drawn of \(frames.count)")
        print("COST   recompose ms  \(line { $0.recomposeMs })")
        print("COST   layout ms     \(line { $0.layoutMs })")
        print("COST   record ms     \(line { $0.recordMs })")
        print("COST   total ms      \(line { $0.recomposeMs + $0.layoutMs + $0.recordMs })")
        print("COST   scopes run    \(line { Double($0.recomposed) })")
        print("COST   layers drawn  \(line { Double($0.layersRecorded) })")
    }

    func testResizing() {
        let h = host(.adaptive, light: false, width: 1280, height: 800)
        defer { h.close() }
        h.advance(1000)
        // Within one size class, as a window dragged by its edge mostly is.
        var frames: [SkiaFrame] = []
        let ran = RecompositionCounter()
        Composer.tracer = ran
        for i in 1...60 { h.resize(width: 1280 - Double(i) * 4, height: 800); frames.append(h.frame()) }
        Composer.tracer = nil
        for (name, times) in ran.recomposed.sorted(by: { ($1.value, $0.key) < ($0.value, $1.key) }).prefix(30) { print("COST   ran \(times)x \(name)") }
        report("resize 1280 to 1040, same size class", frames)
        XCTAssertTrue(frames.contains { $0.recomposed > 0 }, "the resize was taken")
        // The page reads the window's size; the scaffold under it has the same inputs and is not to run again.
        XCTAssertLessThanOrEqual(frames.map(\.recomposed).sorted()[frames.count / 2], 10, "scopes run by a frame of a resize")       // 14 before the scaffold could skip, 9 with it
        h.resize(width: 1280, height: 800); h.advance(600)
        frames = []
        for i in 1...60 { h.resize(width: 1280 - Double(i) * 14, height: 800); frames.append(h.frame()) }
        report("resize 1280 to 440, across classes", frames)
    }

    func testPanes() {
        let h = host(.adaptive, light: false, width: 400, height: 800)
        defer { h.close() }
        h.advance(1000)
        h.tap(text: "Message 1")
        var frames: [SkiaFrame] = []
        for _ in 0..<45 { frames.append(h.frame()) }
        report("list to detail, one pane", frames)
        XCTAssertTrue(frames.contains { $0.recomposed > 0 }, "list to detail, one pane: nothing ran")
        h.advance(600)
        h.resize(width: 1280, height: 800); frames = []
        for _ in 0..<45 { frames.append(h.frame()) }
        report("the second pane comes", frames)
        XCTAssertTrue(frames.contains { $0.recomposed > 0 }, "the second pane comes: nothing ran")
        h.advance(600)
        h.resize(width: 400, height: 800); frames = []
        for _ in 0..<45 { frames.append(h.frame()) }
        report("the second pane goes", frames)
        XCTAssertTrue(frames.contains { $0.recomposed > 0 }, "the second pane goes: nothing ran")
    }
}
