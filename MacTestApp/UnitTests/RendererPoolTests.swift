#if canImport(UIKit) && DEBUG   // @testable needs a testable (Debug) build
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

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

    /// A refused frame (no free drawable) never drew its cached layers: the next frame has to, not show an empty texture.
    @MainActor func testRefusedFramesDrawTheirLayersAgain() throws {
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            let red = mutableStateOf(false)
            try t.setContent {
                Box(Modifier.fillMaxSize().graphicsLayer { $0.compositingStrategy = .offscreen }
                    .drawBehind { s in s.drawRect(red.value ? Color(1, 0, 0) : Color(0, 0, 1)) }) {}
            }
            let view = try XCTUnwrap(t.view)
            XCTAssertEqual(try middle(view), [0, 0, 255])
            red.value = true
            view.renderer.refuseFrames = 1
            view.runTestFrame(nanos: 1_000_000_000, draw: true)
            XCTAssertEqual(view.renderer.refuseFrames, 0, "a frame was refused")
            XCTAssertEqual(try middle(view), [255, 0, 0])
        }
    }
    @MainActor private func middle(_ view: ComposeView) throws -> [Int] {
        let img = try XCTUnwrap(view.captureImage(redrawAll: false))
        let data = try XCTUnwrap(img.dataProvider?.data) as Data      // BGRA
        let o = img.height / 2 * img.bytesPerRow + img.width / 2 * 4
        return [Int(data[o + 2]), Int(data[o + 1]), Int(data[o])]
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

    /// Once full of sizes nobody asks for any more, the pool used to refuse new textures: every frame allocated its own.
    func testFullTexturePoolMakesRoom() throws {
        let ctx = try XCTUnwrap(MetalRenderer()).context, pool = ctx.textures
        func commit() {
            let deadline = Date().addingTimeInterval(2)
            while ctx.fence.completed < ctx.fence.submitted, Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
            ctx.fence.willCommit()()
        }
        for i in 0..<40 { pool.recycle(try XCTUnwrap(pool.make(1000 + i, 700))) }     // 40 sizes, 107 MB
        commit()
        let late = try XCTUnwrap(pool.make(333, 222))
        pool.recycle(late); commit()
        let purged = pool.purged, again = try XCTUnwrap(pool.make(333, 222))
        // A purge of this size also means it was kept: the simulator empties volatile textures at once.
        XCTAssertTrue(again === late || pool.purged > purged, "the newest texture is kept, old ones make room")
        pool.trim()
    }

    /// Glass that changes its size every frame shares a few backdrop textures.
    func testStretchingGlassReusesTextures() throws {
        let pool = try XCTUnwrap(MetalRenderer()).context.textures
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            let w = mutableStateOf(CGFloat(60))
            try t.setContent {
                Box(Modifier.fillMaxSize().background(Color(0.2, 0.5, 0.9))) { Box(Modifier.size(w.value, 60).glassEffect()) {} }
            }
            _ = try t.onRoot().captureToImage()
            // Not those replacing textures the system emptied while idle: the simulator does that at once.
            func fresh() -> Int { pool.allocated - pool.purged }
            let before = fresh()
            for i in 0..<60 { w.value = 60 + CGFloat(i) * 0.7; _ = try t.onRoot().captureToImage() }
            XCTAssertLessThan(fresh() - before, 30, "three textures per frame would be 180")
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

    /// The first blur or glass finds its programs built, without anything having asked for them.
    func testTheCommonEffectsAreBuiltAside() throws {
        let context = try XCTUnwrap(MetalContext.shared(wideColor: false))
        let built = expectation(for: NSPredicate { _, _ in context.effects.ready >= EffectPipelines.common.count }, evaluatedWith: nil)
        wait(for: [built], timeout: 20)
        for (name, format) in EffectPipelines.common { XCTAssertNotNil(context.effects.builtin(name, format), name) }
    }

}
#endif
