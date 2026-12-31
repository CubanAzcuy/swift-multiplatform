import XCTest
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

// T17: pressed pointers survive across `performTouchInput` blocks (Compose's MultiModalInjectionScope
// semantics), and LatencyHarness records samples cleanly.

private final class DragModel {
    var started = false
    var ended = false
    var cancelled = false
    var drags = 0
}

@Composable
private func DragUnderTest(_ model: DragModel) {
    // State read back through semantics so assertions can run between performTouchInput blocks.
    let started = remember { mutableStateOf(false) }
    Column {
        Text(started.value ? "dragging" : "idle", modifier: Modifier.testTag("label"))
        Box(Modifier.size(120, 44).background(Color(0, 0, 1)).testTag("box")
            .pointerInput("drag") { s in
                try await s.detectDragGestures(
                    onDragStart: { _ in model.started = true; started.value = true },
                    onDragEnd: { model.ended = true; started.value = false },
                    onDragCancel: { model.cancelled = true; started.value = false },
                    onDrag: { _, _ in model.drags += 1 })
            })
    }
}

@MainActor
final class TouchPersistenceTests: XCTestCase {

    func testPointerStaysDownAcrossPerformTouchInputBlocks() throws {
        let model = DragModel()
        try runComposeUiTest { t in
            try t.setContent { DragUnderTest(model) }
            // Block 1: down + move past touch slop, WITHOUT lifting. Pointer stays pressed after block returns.
            try t.onNodeWithTag("box").performTouchInput { s in
                s.down(s.center)
                s.moveBy(CGPoint(x: 20, y: 0))
            }
            try t.waitForIdle()
            XCTAssertTrue(model.started, "drag started in block 1 and pointer is still held down")
            XCTAssertFalse(model.ended, "pointer has not lifted yet between performTouchInput blocks")
            try t.onNodeWithText("dragging").assertExists()
            // Block 2: continue dragging the still-pressed pointer, then lift.
            try t.onNodeWithTag("box").performTouchInput { s in
                s.moveBy(CGPoint(x: 20, y: 0))
                s.moveBy(CGPoint(x: 20, y: 0))
                s.up()
            }
            try t.waitForIdle()
            XCTAssertGreaterThanOrEqual(model.drags, 3, "drag events should cross the block boundary")
            XCTAssertTrue(model.ended, "onDragEnd should run when the pointer lifts in the second block")
            XCTAssertFalse(model.cancelled)
        }
    }

#if canImport(UIKit)
    func testLatencyHarnessRecordsAndResetsSamples() {
        let h = LatencyHarness.shared
        h.reset()
        XCTAssertTrue(h.samples.isEmpty)
        let t0 = CACurrentMediaTime()
        h.touchBegan(timestamp: t0)
        h.markInteraction("test", now: t0 + 0.008)
        XCTAssertEqual(h.pendingLabel, "test")
        XCTAssertNotNil(h.touchBeganTime, "an interval in flight keeps its touch timestamp")
        h.recordPresented(t0 + 0.016)
        XCTAssertEqual(h.samples.map(\.label), ["test"])
        h.reset()
        XCTAssertTrue(h.samples.isEmpty)
        XCTAssertNil(h.touchBeganTime)
        // markInteraction outside an interval is retained for the next one.
        h.touchBegan(timestamp: t0)
        h.markInteraction("second", now: t0)
        XCTAssertEqual(h.pendingLabel, "second")
        h.reset()
    }
#endif
}
