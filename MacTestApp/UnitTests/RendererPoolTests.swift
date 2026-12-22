#if DEBUG   // @testable needs a testable (Debug) build
import XCTest
@testable import MetalCompose

/// §14: shared Metal context, instance-buffer and offscreen-texture pools.
final class RendererPoolTests: XCTestCase {
    func testViewsShareContextAndAtlas() throws {
        let a = try XCTUnwrap(MetalRenderer()), b = try XCTUnwrap(MetalRenderer())
        XCTAssertTrue(a.context === b.context)
        XCTAssertTrue(a.context.atlas === b.context.atlas)
    }

    func testInstanceBuffersAreReusedAfterTheGPUFinishes() throws {
        let r = try XCTUnwrap(MetalRenderer())
        let pool = r.context.buffers
        let before = (pool.allocated, pool.reused)
        try runComposeUiTest(size: CGSize(width: 300, height: 600)) { t in
            try t.setContent {
                LazyColumn(Modifier.fillMaxSize().testTag("list")) { scope in
                    scope.items(Array(0..<300), key: { $0 }) { i in
                        Text("Row \(i)", modifier: Modifier.fillMaxWidth().height(44).graphicsLayer { $0.alpha = 0.9 })
                    }
                }
            }
            for _ in 0..<6 {
                try t.onNodeWithTag("list").performTouchInput { $0.swipeUp(durationMillis: 150) }
                _ = try t.onRoot().captureToImage()       // draws frames: recordings commit and GPU completes
            }
        }
        let allocated = pool.allocated - before.0, reused = pool.reused - before.1
        XCTAssertGreaterThan(reused, 0, "re-recorded layers should reuse pooled buffers (allocated \(allocated))")
    }

    /// A frame the GPU gave up on is drawn again, but one that always fails doesn't loop for ever.
    func testFailedGPUFramesAreRedrawn() throws {
        let timing = GPUTiming(), calls = Counter()
        timing.onFailure = { calls.n += 1 }
        timing.finished(error: nil)
        XCTAssertEqual(calls.n, 0)
        for _ in 0..<8 { timing.finished(error: CocoaError(.featureUnsupported)) }
        XCTAssertEqual(calls.n, 5)
        XCTAssertEqual(timing.failedFrames, 8)
        timing.finished(error: nil)
        timing.finished(error: CocoaError(.featureUnsupported))
        XCTAssertEqual(calls.n, 6, "a good frame in between starts the count again")

        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            var draws = 0
            try t.setContent { Box(Modifier.fillMaxSize().drawBehind { _ in draws += 1 }) {} }
            _ = try t.onRoot().captureToImage()
            let view = try XCTUnwrap(t.view)
            XCTAssertNotNil(view.renderer.gpuTiming.onFailure)
            let before = draws
            view.redrawAfterGPUFailure()
            view.runTestFrame(nanos: 1_000_000_000, draw: true)
            XCTAssertGreaterThan(draws, before, "every layer is recorded again")
        }
    }
    private final class Counter: @unchecked Sendable { var n = 0 }

    /// A view taller than the GPU texture limit renders at a lower scale instead of crashing.
    func testHugeViewDoesNotCrash() throws {
        try runComposeUiTest(size: CGSize(width: 390, height: 20_000)) { t in
            try t.setContent { Text("tall", modifier: Modifier.testTag("t")) }
            try t.onNodeWithTag("t").assertIsDisplayed()
            XCTAssertLessThanOrEqual((t.view?.contentScaleFactor ?? 3) * 20_000, 16_384)
        }
    }

    func testOffscreenTexturesAreReused() throws {
        let ctx = try XCTUnwrap(MetalRenderer()).context
        let pool = ctx.textures
        let tex = try XCTUnwrap(pool.make(64, 32))
        pool.recycle(tex)
        // Not reusable until the frame being built (which may still reference it) has committed and completed.
        let deadline = Date().addingTimeInterval(2)
        while ctx.fence.completed < ctx.fence.submitted, Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
        let done = ctx.fence.willCommit()
        done()
        let purgedBefore = pool.purged
        let again = try XCTUnwrap(pool.make(64, 32))
        if pool.purged == purgedBefore { XCTAssertTrue(again === tex) } else { XCTAssertFalse(again === tex, "purged: replaced") }
    }
}
#endif
