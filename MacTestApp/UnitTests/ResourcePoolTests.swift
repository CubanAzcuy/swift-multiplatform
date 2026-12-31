import XCTest
import Metal
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// Pooled GPU resources released while a frame is being built may still be referenced by that frame's
/// command buffer: they must not be reused or made volatile until that commit completes (the
/// `setPurgeableState` / `commit` validation aborts).
final class ResourcePoolTests: XCTestCase {
    func testTextureRecycledMidFrameWaitsForThatFramesCommit() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let fence = GPUFence()
        let pool = OffscreenTexturePool(device: device, fence: fence)
        // Frame 1 completes normally.
        fence.willCommit()()
        let t = try XCTUnwrap(pool.make(64, 64))
        // Frame 2 is being built: t is recycled, then the same frame asks for a texture of that size.
        pool.recycle(t)
        let other = try XCTUnwrap(pool.make(64, 64))
        XCTAssertFalse(other === t, "a texture recycled in the frame being built must not be reused by that frame")
        XCTAssertNotEqual(t.setPurgeableState(.keepCurrent), .volatile, "nor made volatile while the frame may use it")
        // Frame 2 commits (t gets its stamp) but has not completed yet.
        let done = fence.willCommit()
        XCTAssertNotEqual(t.setPurgeableState(.keepCurrent), .volatile)
        pool.recycle(other)                                  // frame 3 being built
        XCTAssertFalse(try XCTUnwrap(pool.make(64, 64)) === t, "frame 2 is still running")
        done()                                               // frame 2 completes
        let purgedBefore = pool.purged
        let reused = try XCTUnwrap(pool.make(64, 64))
        // Reused once its frame completed — unless the OS purged it while it was idle and volatile (the simulator
        // does at once), in which case it must be replaced, never handed out empty.
        if pool.purged == purgedBefore { XCTAssertTrue(reused === t, "reused once its frame has completed") }
        else { XCTAssertFalse(reused === t, "a purged texture is replaced") }
    }

    func testBufferRecycledMidFrameIsNotOverwrittenByThatFrame() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let fence = GPUFence()
        let pool = InstanceBufferPool(device: device, fence: fence)
        fence.willCommit()()
        var bytes = [UInt8](repeating: 1, count: 300)
        let b = try XCTUnwrap(bytes.withUnsafeBytes { pool.make($0) })
        pool.recycle(b)
        bytes = [UInt8](repeating: 2, count: 300)
        let c = try XCTUnwrap(bytes.withUnsafeBytes { pool.make($0) })
        XCTAssertFalse(b === c, "the frame being built still reads b's old contents")
        XCTAssertEqual(b.contents().load(as: UInt8.self), 1)
    }

    /// A frame handed to another thread is not committed yet: what is released meanwhile waits for that commit,
    /// not for an earlier frame's.
    func testReleaseWaitsForTheFrameStillQueued() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let fence = GPUFence()
        let buffers = InstanceBufferPool(device: device, fence: fence)
        let textures = OffscreenTexturePool(device: device, fence: fence)
        let bytes = [UInt8](repeating: 1, count: 300)
        let b = try XCTUnwrap(bytes.withUnsafeBytes { buffers.make($0) })
        let t = try XCTUnwrap(textures.make(64, 64))
        fence.queue(); fence.queue()                         // the frame before, and the one drawing both, are handed over
        buffers.recycle(b); textures.recycle(t)
        fence.willCommit(queued: true)()                     // the frame before commits and completes
        XCTAssertFalse(try XCTUnwrap(bytes.withUnsafeBytes { buffers.make($0) }) === b)
        XCTAssertFalse(try XCTUnwrap(textures.make(64, 64)) === t)
        fence.willCommit(queued: true)()
        XCTAssertTrue(try XCTUnwrap(bytes.withUnsafeBytes { buffers.make($0) }) === b)
    }

    /// One thread commits and takes temporary textures while another builds.
    func testPoolsTakeTwoThreads() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let fence = GPUFence()
        let buffers = InstanceBufferPool(device: device, fence: fence)
        let textures = OffscreenTexturePool(device: device, fence: fence)
        DispatchQueue.concurrentPerform(iterations: 4) { thread in
            let bytes = [UInt8](repeating: 1, count: 300)
            for i in 0..<3000 {
                let b = bytes.withUnsafeBytes { buffers.make($0) }
                let t = textures.make(8 + i % 4, 8)
                buffers.recycle(b); textures.recycle(t)
                if thread == 0 { fence.willCommit()() }
            }
        }
    }

    /// The gradient table may start over between building a frame and encoding it: the frame keeps the one its rows are in.
    @MainActor func testFrameKeepsItsGradients() throws {
        try runComposeUiTest(size: CGSize(width: 40, height: 40)) { t in
            try t.setContent {
                Box(Modifier.fillMaxSize().background(Brush.horizontalGradient([Color(1, 0, 0), Color(1, 0, 0), Color(1, 0, 0)]))) {}
            }
            let view = try XCTUnwrap(t.view), device = view.renderer.device, ramps = GradientRamps.shared
            let frame = view.frameBuilder.build(root: view.rootNode, scale: 1, viewportPx: CGSize(width: 40, height: 40))
            for i in 0...GradientRamps.large {
                let g = Float(i) / Float(GradientRamps.large)
                _ = ramps.row(for: [ColorStop(0, Color(0, g, 1)), ColorStop(1, Color(0, g, 1))], device: device)
            }
            let before = ramps.generation
            ramps.beginFrame()
            XCTAssertNotEqual(ramps.generation, before, "the table started over")
            for i in 0..<64 {
                let g = Float(i) / 64
                _ = ramps.row(for: [ColorStop(0, Color(0, g, 1)), ColorStop(1, Color(0, g, 1))], device: device)
            }
            let image = try XCTUnwrap(view.renderer.renderToImage(frame: frame, width: 40, height: 40))
            let data = try XCTUnwrap(image.dataProvider?.data) as Data, p = 20 * image.bytesPerRow + 20 * 4
            XCTAssertGreaterThan(data[p + 2], 250, "still red")
            XCTAssertLessThan(data[p], 5)
        }
    }

    /// Backgrounded (or idle 30 s): image textures and glyph pages become purgeable. The next frame may only
    /// move a cached layer (no re-record, no texture lookups), yet it encodes those textures: they must be
    /// made resident first, or Metal validation / GPU capture aborts at `commit`.
    @MainActor
    func testFrameAfterBackgroundMakesPurgeableCachesResident() throws {
        let ctx = CGContext(data: nil, width: 8, height: 8, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        let bitmap = ImageBitmap(cgImage: ctx.makeImage()!)
        let offset = mutableStateOf(CGFloat(0))
        try runComposeUiTest { t in
            try t.setContent {
                Column(Modifier.graphicsLayer { $0.translationX = offset.value }) {
                    Text("Hello")
                    Image(bitmap: bitmap, contentDescription: nil, modifier: Modifier.size(20))
                }
            }
            let view = try XCTUnwrap(t.view)
            TextureCache.shared.setPurgeable(true)
            view.atlas.setIdlePurgeable(true)
            XCTAssertTrue(TextureCache.shared.isVolatile); XCTAssertTrue(view.atlas.isVolatile)
            offset.value = 10                 // transform only: cached layers are re-encoded, not re-recorded
            view.runTestFrame(nanos: 1_000_000_000, sendClock: false, draw: true)
            XCTAssertFalse(TextureCache.shared.isVolatile, "image textures encoded while purgeable")
            XCTAssertFalse(view.atlas.isVolatile, "glyph pages encoded while purgeable")
        }
    }
}
