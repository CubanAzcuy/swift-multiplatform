import XCTest
import Metal
@testable import SwiftMultiplatform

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
