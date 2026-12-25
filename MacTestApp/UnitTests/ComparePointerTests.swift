import XCTest
@testable import SwiftMultiplatform

/// Pointer input's hit paths, clicks and indirect pointers, as the comparison with Compose 1.13.1 has them.
@MainActor
final class ComparePointerTests: XCTestCase {
    private func run(_ content: @escaping () -> Void, _ check: (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent { Box(Modifier.empty.fillMaxSize()) { content() } }
            try check(t)
        }
    }

    private final class Log { var lines: [String] = [] }
    private final class Recorder: ModifierNode, PointerInputModifierNode {
        var name = "", log: Log!
        func onPointerEvent(_ event: PointerEvent, pass: PointerEventPass, bounds: CGSize) {
            if pass != .final { log.lines.append("\(name) \(pass) \(event.changes.count)") }
        }
        func onCancelPointerInput() { log.lines.append("\(name) cancel") }
    }
    private struct RecorderElement: ModifierNodeElement {
        let name: String, log: Log
        static func == (a: Self, b: Self) -> Bool { a.name == b.name }
        func hash(into h: inout Hasher) { h.combine(name) }
        func create() -> Recorder { let n = Recorder(); update(n); return n }
        func update(_ n: Recorder) { n.name = name; n.log = log }
    }

    // HitPathTracker.removePointerInputModifierNode
    func testANodeThatLeavesWhileAFingerIsDownIsCancelledAndHearsNoMore() throws {
        let shown = mutableStateOf(true), log = Log()
        try run({
            Box(Modifier.size(100, 100).testTag("box").then(RecorderElement(name: "outer", log: log))) {
                if shown.value { Box(Modifier.size(100, 100).then(RecorderElement(name: "inner", log: log))) {} }
            }
        }) { t in
            try t.onNodeWithTag("box").performTouchInput { $0.down(CGPoint(x: 50, y: 50)) }
            log.lines = []
            shown.value = false; try t.waitForIdle()
            XCTAssertEqual(log.lines, ["inner cancel"])
            log.lines = []
            try t.onNodeWithTag("box").performTouchInput { $0.moveTo(CGPoint(x: 60, y: 50)); $0.up() }
            XCTAssertFalse(log.lines.isEmpty)
            XCTAssertFalse(log.lines.contains { $0.hasPrefix("inner") })
        }
    }

    // NodeParent.dispatchMainEventPass: one branch after the other.
    func testTwoPointersHavePathsOfTheirOwn() throws {
        let log = Log()
        try run({
            Row(Modifier.testTag("row").then(RecorderElement(name: "row", log: log))) {
                Box(Modifier.size(100, 100).then(RecorderElement(name: "a", log: log))) {}
                Box(Modifier.size(100, 100).then(RecorderElement(name: "b", log: log))) {}
            }
        }) { t in
            try t.onNodeWithTag("row").performTouchInput { $0.down(0, CGPoint(x: 50, y: 50)) }
            log.lines = []
            try t.onNodeWithTag("row").performTouchInput { $0.down(1, CGPoint(x: 150, y: 50)) }
            XCTAssertEqual(log.lines, ["row initial 2", "b initial 1", "b main 1", "a initial 1", "a main 1", "row main 2"])
        }
    }

    // Node.buildCache: a mouse that is held makes Enter and Exit as it is dragged out and back.
    func testAHeldMouseExitsAndEnters() throws {
        var types: [PointerEventType] = []
        try run({
            Box(Modifier.size(100, 100).pointerInput(0) { s in
                try await s.awaitPointerEventScope { a in while true { types.append(try await a.awaitPointerEvent().type) } }
            }) {}
        }) { t in
            let d = t.view!.pointerDispatcher
            func mouse(_ x: CGFloat, _ pressed: Bool, _ time: Int64) {
                d.process([.init(id: PointerId(value: 1), position: CGPoint(x: x, y: 50), pressed: pressed, pressure: 1, type: .mouse, altitude: nil, azimuth: nil)],
                          uptime: time, platform: nil, buttons: PointerButtons(packedValue: pressed ? 1 : 0))
            }
            d.hover(at: CGPoint(x: 50, y: 50), uptime: 0)
            mouse(50, true, 1); mouse(150, true, 2); mouse(160, true, 3); mouse(50, true, 4); mouse(50, false, 5)
            try t.waitForIdle()
            XCTAssertEqual(types, [.enter, .press, .exit, .move, .enter, .release])
        }
    }
}
