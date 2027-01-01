#if canImport(UIKit)
import Foundation
import Metal
import QuartzCore

/// GPU time of the most recent completed frame. The command buffer's completion handler holds only this
/// object (and the frame semaphore), never the view or renderer, so no reference cycle can form.
public final class GPUTiming: @unchecked Sendable {
    private let lock = NSLock()
    private var _lastMs: Double = 0
    public var lastMs: Double { lock.lock(); defer { lock.unlock() }; return _lastMs }
    func record(_ cb: MTLCommandBuffer) {
        let ms = (cb.gpuEndTime - cb.gpuStartTime) * 1000
        finished(error: cb.status == .error ? cb.error ?? CocoaError(.featureUnsupported) : nil)
        guard ms > 0 else { return }
        lock.lock(); _lastMs = ms; lock.unlock()
    }

    /// Frames the GPU gave up on (timeout, out of memory, a fault of another app). Such a frame is still shown, with
    /// the unfinished tiles black, so the view has to draw it again.
    public var failedFrames: Int { lock.lock(); defer { lock.unlock() }; return _failed }
    private var _failed = 0, inARow = 0
    /// Called on Metal's thread; capture weakly.
    var onFailure: (@Sendable () -> Void)?

    func finished(error: Error?) {
        lock.lock()
        inARow = error == nil ? 0 : inARow + 1
        if error != nil { _failed += 1 }
        // A frame that fails every time must not keep the GPU busy for ever.
        let retry = error != nil && inARow <= 5
        lock.unlock()
        if let error { NSLog("SwiftMultiplatform: the GPU did not finish a frame: %@", "\(error)") }
        if retry { onFailure?() }
    }
}

/// The Metal device, command queue and pipeline states shared by all ComposeViews in the process (several
/// windows/scenes, or many small embedded views): shaders compile once and every view draws through one
/// queue. Held weakly: released when the last view goes away.
final class MetalContext {
    let device: MTLDevice
    let queue: MTLCommandQueue
    let main: MetalRenderer.Pipelines
    let offscreen: MetalRenderer.Pipelines
    let pixelFormat: MTLPixelFormat
    let library: MTLLibrary
    /// Stencil attachments and states for exact nested clips.
    let stencil: StencilSupport
    /// Offscreen pipelines for wide-colour layers (`rgba16Float`), built on first use. Nil when the drawable
    /// isn't extended range (nothing to preserve).
    private(set) lazy var offscreenWide: MetalRenderer.Pipelines? =
        pixelFormat == .bgra8Unorm ? nil : Self.makePipelines(device: device, library: library, format: .rgba16Float)
    /// RenderEffect pass pipelines (blur, downsample, color matrix, shift, RuntimeShaders), built on first use.
    private(set) lazy var effects = EffectPipelines(device: device, library: library)
    /// The glyph atlas shared by all views (pages retire by time, so any view's frames can use them).
    private(set) lazy var atlas = GlyphAtlas(device: device)
    /// Submitted/completed command buffer counts on `queue` (completion is in submission order).
    let fence = GPUFence()
    /// Reused instance buffers for layer recordings.
    private(set) lazy var buffers = InstanceBufferPool(device: device, fence: fence)
    /// Reused offscreen layer textures.
    private(set) lazy var textures = OffscreenTexturePool(device: device, fence: fence)

    private static weak var instance: MetalContext?
    private static weak var narrowInstance: MetalContext?

    static func shared(wideColor: Bool) -> MetalContext? {
        if wideColor, let c = instance { return c }
        if !wideColor, let c = narrowInstance { return c }
        guard let c = MetalContext(wideColor: wideColor) else { return nil }
        if wideColor { instance = c } else { narrowInstance = c }
        c.effects.warmUp()
        return c
    }

    private init?(wideColor: Bool) {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
              let lib = try? device.makeLibrary(source: Shaders.source, options: Shaders.options) else { return nil }
        self.device = device
        self.queue = queue
        self.library = lib
        self.stencil = StencilSupport(device: device)
        queue.label = "SwiftMultiplatform"

        guard let off = Self.makePipelines(device: device, library: lib, format: .bgra8Unorm) else { return nil }
        offscreen = off
        if wideColor, ProcessInfo.processInfo.environment["MC_NOWIDE"] == nil, device.supportsFamily(.apple3),
           let wide = Self.makePipelines(device: device, library: lib, format: .bgr10_xr) {
            main = wide; pixelFormat = .bgr10_xr
        } else {
            main = off; pixelFormat = .bgra8Unorm
        }
    }

    static func makePipelines(device: MTLDevice, library lib: MTLLibrary, format: MTLPixelFormat,
                              squareBoxes: Bool = MetalRenderer.measuresSquareBoxes) -> MetalRenderer.Pipelines? {
        func pipeline(_ v: String, _ f: String, _ pixelFormat: MTLPixelFormat) -> MTLRenderPipelineState? {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = lib.makeFunction(name: v)
            d.fragmentFunction = lib.makeFunction(name: f)
            let c = d.colorAttachments[0]!
            c.pixelFormat = pixelFormat
            c.isBlendingEnabled = true                       // premultiplied alpha
            c.sourceRGBBlendFactor = .one; c.sourceAlphaBlendFactor = .one
            c.destinationRGBBlendFactor = .oneMinusSourceAlpha; c.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            d.stencilAttachmentPixelFormat = StencilSupport.format
            if f == "clipFragment" { c.isBlendingEnabled = false; c.writeMask = [] }
            if f == "solidFragment" { c.isBlendingEnabled = false }
            return try? device.makeRenderPipelineState(descriptor: d)
        }
        func set(_ f: MTLPixelFormat) -> MetalRenderer.Pipelines? {
            guard let rp = pipeline("rectVertex", "rectFragment", f),
                  let sp = pipeline("rectVertex", "solidFragment", f),
                  let pp = pipeline("rectVertex", "plainFragment", f),
                  let gp = pipeline("glyphVertex", "glyphFragment", f),
                  let gpp = pipeline("glyphVertex", "plainGlyphFragment", f),
                  let cp = pipeline("compositeVertex", "compositeFragment", f),
                  let ip = pipeline("imageVertex", "imageFragment", f),
                  let clp = pipeline("compositeVertex", "clipFragment", f),
                  let shp = pipeline("compositeVertex", "shadowFragment", f) else { return nil }
            return MetalRenderer.Pipelines(rect: rp, solid: sp, plain: pp, glyph: gp, plainGlyph: gpp, composite: cp, image: ip, clip: clp, shadow: shp,
                                           blends: BlendPipelines(device: device, library: lib, pixelFormat: f),
                                           glass: pipeline("glassVertex", "glassFragment", f),
                                           box: squareBoxes ? pipeline("boxVertex", "solidFragment", f) : nil)
        }
        return set(format)
    }
}

/// Counts command buffers submitted to and completed by the shared queue. Thread-safe (completion handlers).
final class GPUFence: @unchecked Sendable {
    private let lock = NSLock()
    private var _submitted: UInt64 = 0
    private var _completed: UInt64 = 0
    private var _queued: UInt64 = 0
    var submitted: UInt64 { lock.lock(); defer { lock.unlock() }; return _submitted }
    var completed: UInt64 { lock.lock(); defer { lock.unlock() }; return _completed }
    /// Run (main thread) with the new submission number each time a command buffer is about to commit:
    /// pools stamp what was released since the previous commit with it.
    private var commitHooks: [(UInt64) -> Void] = []
    func onCommit(_ f: @escaping (UInt64) -> Void) { commitHooks.append(f) }

    /// A frame handed to another thread, which commits it later (`willCommit(queued:)`).
    func queue() { lock.lock(); _queued += 1; lock.unlock() }
    /// A queued frame that will not be committed after all.
    func unqueue() { lock.lock(); _queued -= 1; lock.unlock() }
    /// The number of the last commit that may still use what is released now, the frame being built aside.
    var horizon: UInt64 { lock.lock(); defer { lock.unlock() }; return _submitted + _queued }

    /// Call right before `commit()`; the returned handler goes in `addCompletedHandler`.
    func willCommit(queued: Bool = false) -> @Sendable () -> Void {
        lock.lock(); _submitted += 1; if queued { _queued -= 1 }; let n = _submitted; lock.unlock()
        for h in commitHooks { h(n) }
        return { [self] in self.lock.lock(); self._completed += 1; self.lock.unlock() }
    }
}

/// Pooled MTLBuffers for layer instance data (rects, glyphs, images), by power-of-two size class.
/// A buffer released at fence value `n` (frames submitted so far) is reused only once the GPU has
/// completed `n` frames: every frame that could reference it has finished.
final class InstanceBufferPool {
    private let device: MTLDevice
    private let fence: GPUFence
    private var free: [Int: [(buffer: MTLBuffer, stamp: UInt64)]] = [:]
    private var freeBytes = 0
    static let maxFreeBytes = 16 << 20
    /// Diagnostics: allocations and reuses since launch.
    private(set) var allocated = 0, reused = 0

    /// Released since the last commit: the command buffer being built may still read them, so they get the
    /// stamp of that commit (not the previous one) before they can be reused. A later one, if frames were queued then.
    private var pending: [(buffer: MTLBuffer, horizon: UInt64)] = []
    /// A frame may be committed on another thread while the next one is built.
    private let lock = NSLock()

    init(device: MTLDevice, fence: GPUFence) {
        self.device = device; self.fence = fence
        fence.onCommit { [weak self] n in self?.stampPending(n) }
    }

    private func stampPending(_ n: UInt64) {
        lock.lock(); defer { lock.unlock() }
        for p in pending { free[p.buffer.length, default: []].append((p.buffer, max(n, p.horizon))) }
        pending.removeAll(keepingCapacity: true)
    }

    static func sizeClass(_ n: Int) -> Int { max(256, 1 << (Int.bitWidth - (n - 1).leadingZeroBitCount)) }

    func make(_ bytes: UnsafeRawBufferPointer) -> MTLBuffer? {
        let n = bytes.count
        guard n > 0 else { return nil }
        let cls = Self.sizeClass(n)
        lock.lock(); defer { lock.unlock() }
        let done = fence.completed
        if var list = free[cls], let i = list.firstIndex(where: { $0.stamp <= done }) {
            let b = list.remove(at: i).buffer
            free[cls] = list
            freeBytes -= cls
            b.contents().copyMemory(from: bytes.baseAddress!, byteCount: n)
            reused += 1
            return b
        }
        guard let b = device.makeBuffer(length: cls, options: .storageModeShared) else { return nil }
        b.contents().copyMemory(from: bytes.baseAddress!, byteCount: n)
        allocated += 1
        return b
    }

    func recycle(_ b: MTLBuffer?) {
        guard let b else { return }
        let cls = b.length
        guard cls == Self.sizeClass(cls) else { return }
        lock.lock(); defer { lock.unlock() }
        // Full of sizes nobody asks for any more: they make room (a command buffer keeps the ones it still reads).
        if freeBytes + cls > Self.maxFreeBytes {
            for other in free.keys where other != cls {
                while freeBytes + cls > Self.maxFreeBytes, free[other]?.popLast() != nil { freeBytes -= other }
            }
        }
        guard freeBytes + cls <= Self.maxFreeBytes else { return }
        pending.append((b, fence.horizon))
        freeBytes += cls
    }

    /// Memory warning: drop every pooled buffer (pending ones may still be in use; they just aren't kept).
    func trim() { lock.lock(); defer { lock.unlock() }; free.removeAll(); pending.removeAll(); freeBytes = 0 }
}

/// Offscreen layer render targets, reused by exact pixel size once the GPU is done with them (same fence
/// rule as InstanceBufferPool). Pooled textures are purgeable (volatile) so iOS can reclaim their memory;
/// reuse re-renders them anyway. Capped at 64 MB.
final class OffscreenTexturePool {
    private let device: MTLDevice
    private let fence: GPUFence
    private struct Key: Hashable { let w, h: Int; let format: UInt }
    private var free: [Key: [(texture: MTLTexture, stamp: UInt64)]] = [:]
    private var freeBytes = 0
    static let maxFreeBytes = 64 << 20
    private(set) var allocated = 0, reused = 0

    private var pending: [(texture: MTLTexture, horizon: UInt64)] = []
    private let lock = NSLock()

    init(device: MTLDevice, fence: GPUFence) {
        self.device = device; self.fence = fence
        fence.onCommit { [weak self] n in self?.stampPending(n) }
    }

    /// Textures recycled while a frame was being built belong to that frame's commit: only once it completes
    /// may they be reused or made volatile.
    private func stampPending(_ n: UInt64) {
        lock.lock(); defer { lock.unlock() }
        for (t, h) in pending { free[Key(w: t.width, h: t.height, format: t.pixelFormat.rawValue), default: []].append((t, max(n, h))) }
        pending.removeAll(keepingCapacity: true)
        markIdleVolatile()
    }

    static func bytesPerPixel(_ f: MTLPixelFormat) -> Int { f == .rgba16Float ? 8 : 4 }

    func make(_ w: Int, _ h: Int, format: MTLPixelFormat = .bgra8Unorm) -> MTLTexture? {
        let key = Key(w: w, h: h, format: format.rawValue)
        lock.lock(); defer { lock.unlock() }
        let done = fence.completed
        while var list = free[key], let i = list.firstIndex(where: { $0.stamp <= done }) {
            let t = list.remove(at: i).texture
            free[key] = list
            volatileTextures.remove(ObjectIdentifier(t))
            inPool.remove(ObjectIdentifier(t))
            freeBytes -= w * h * Self.bytesPerPixel(format)
            // Purged while idle (the simulator purges volatile textures at once): Metal treats an emptied texture
            // as unusable even after it is set non-volatile again — validation aborts at commit
            // (`lockPurgeableObjects`), verified by reverting this. Drop it; take the next one or allocate.
            if t.setPurgeableIfAllowed(.nonVolatile) == .empty { purged += 1; continue }
            reused += 1
            return t
        }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: w, height: h, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]
        d.storageMode = .private
        let t = device.makeTexture(descriptor: d)
        t?.label = "RenderNode.offscreen"
        allocated += 1
        return t
    }

    /// Pooled textures iOS reclaimed (diagnostics).
    private(set) var purged = 0

    func recycle(_ t: MTLTexture?) {
        guard let t else { return }
        // Only textures this pool would have made (private render targets that own their memory): a video
        // frame (IOSurface), a heap or buffer-backed texture or a view must not enter the pool.
        guard t.storageMode == .private, t.usage.contains(.renderTarget), t.textureType == .type2D, t.isPurgeableAllowed
        else { return }
        let id = ObjectIdentifier(t)
        lock.lock(); defer { lock.unlock() }
        // Recycled twice (two owners gave back one texture): the second copy would later be handed out or made
        // volatile while the other owner still draws it — `RenderNode.offscreen ... volatile at commit`.
        guard !inPool.contains(id) else {
            #if DEBUG
            NSLog("MCPOOL double recycle of %@\n%@", "\(t)", Thread.callStackSymbols.prefix(12).joined(separator: "\n"))
            #endif
            return
        }
        let bytes = t.width * t.height * Self.bytesPerPixel(t.pixelFormat)
        guard bytes <= Self.maxFreeBytes else { return }
        if freeBytes + bytes > Self.maxFreeBytes { evictOldest(toFit: bytes) }
        guard freeBytes + bytes <= Self.maxFreeBytes else { return }
        inPool.insert(id)
        pending.append((t, fence.horizon))
        freeBytes += bytes
    }
    /// The longest unused make room. (Refusing the new one instead left a full pool of sizes nobody asked for any more,
    /// and every later frame allocated all its textures.)
    private func evictOldest(toFit bytes: Int) {
        let all = free.flatMap { key, list in list.map { (key: key, texture: $0.texture, stamp: $0.stamp) } }.sorted { $0.stamp < $1.stamp }
        for e in all {
            guard freeBytes + bytes > Self.maxFreeBytes / 2 else { return }       // some slack, not once per texture
            let id = ObjectIdentifier(e.texture)
            free[e.key]?.removeAll { $0.texture === e.texture }
            if free[e.key]?.isEmpty == true { free[e.key] = nil }
            inPool.remove(id); volatileTextures.remove(id)
            freeBytes -= e.key.w * e.key.h * Self.bytesPerPixel(e.texture.pixelFormat)
        }
    }

    /// Textures currently owned by the pool (pending or free); a handed-out texture is not in it.
    private var inPool = Set<ObjectIdentifier>()

    /// Pooled textures become volatile only once the GPU is done with them: a texture still referenced by
    /// an uncommitted or running command buffer must not change purgeable state.
    private var volatileTextures = Set<ObjectIdentifier>()
    private func markIdleVolatile() {
        let done = fence.completed
        for list in free.values {
            for e in list where e.stamp <= done && !volatileTextures.contains(ObjectIdentifier(e.texture)) {
                e.texture.setPurgeableIfAllowed(.volatile)
                volatileTextures.insert(ObjectIdentifier(e.texture))
            }
        }
    }

    func trim() {
        lock.lock(); defer { lock.unlock() }
        // Pending ones may still be read by the frame being built: keep them (their stamp comes at commit).
        for list in free.values { for e in list { inPool.remove(ObjectIdentifier(e.texture)) } }
        free.removeAll(); volatileTextures.removeAll()
        freeBytes = pending.reduce(0) { $0 + $1.texture.width * $1.texture.height * Self.bytesPerPixel($1.texture.pixelFormat) }
    }
}

/// Encodes a `Frame` into one command buffer: offscreen layer passes that need re-rendering (plus RenderEffect
/// passes), then the main pass. Instance data lives in each layer's immutable buffers,
/// so per frame the CPU only encodes draw calls; nothing is copied.
public final class MetalRenderer {
    public static let framesInFlight = 3

    public let device: MTLDevice
    private let queue: MTLCommandQueue
    /// Device, queue and compiled pipelines shared by every ComposeView (windows, scenes, embedded views).
    let context: MetalContext
    struct Pipelines {
        /// `solid`: the inside of a large opaque shape, not blended. `plain`: `rect` for shapes that are `isPlain`.
        let rect, solid, plain, glyph, plainGlyph, composite, image: MTLRenderPipelineState
        /// Stencil clip push/pop (no color writes).
        let clip: MTLRenderPipelineState
        /// Layer shadows (analytic Gaussian rounded rect).
        let shadow: MTLRenderPipelineState
        /// Non-srcOver blend modes, built on first use.
        let blends: BlendPipelines
        /// Liquid Glass lens (premultiplied over, stencil-aware).
        let glass: MTLRenderPipelineState?
        /// Opaque square boxes whole with `solidFragment`; only with `measuresSquareBoxes`.
        let box: MTLRenderPipelineState?
    }
    /// `MC_GPU_S4=1`, to measure.
    static let measuresSquareBoxes = ProcessInfo.processInfo.environment["MC_GPU_S4"] == "1"
    /// Pipelines for the drawable (may be wide colour `bgr10_xr`) and for offscreen layers (`bgra8Unorm`).
    private let main: Pipelines
    private let offscreen: Pipelines
    /// Drawable format: `.bgr10_xr` (extended-range sRGB, so Display P3 colours aren't clipped) when the
    /// GPU supports it, else `.bgra8Unorm`.
    public let pixelFormat: MTLPixelFormat
    /// `MC_GPUPROF=1`: where the GPU's time goes.
    private lazy var profile = GPUProfile(device)
    private let inflight = DispatchSemaphore(value: MetalRenderer.framesInFlight)
    public var clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
    public let gpuTiming = GPUTiming()
    /// The last frame drew glass without a backdrop because its drawable was still framebuffer-only (pooled
    /// before glass turned readability on): the view draws again until a readable drawable comes round.
    public internal(set) var glassFellBack = false

    public init?(wideColor: Bool = true) {
        guard let ctx = MetalContext.shared(wideColor: wideColor) else { return nil }
        context = ctx
        device = ctx.device
        queue = ctx.queue
        main = ctx.main
        offscreen = ctx.offscreen
        pixelFormat = ctx.pixelFormat
    }

    /// Returns false if all frame slots are still in flight or no drawable was available
    /// (the caller retries next vsync; the main thread never blocks).
    /// `waits` (resize): wait briefly for a slot. `transactional` (every frame of a running view): commit, wait until scheduled and present
    /// the drawable inside the current CATransaction (sets `layer.presentsWithTransaction`).
    @discardableResult
    func render(layer: CAMetalLayer, frame: Frame, transactional: Bool = false, transparent: Bool = false,
                waits: Bool = false) -> Bool {
        #if MC_RENDER_THREAD
        assert(RenderThread.isIdle, "a frame handed over earlier would come after this one")
        RenderThread.shared.mailbox.drain()
        #endif
        prepare(layer, for: frame, transactional: transactional, transparent: transparent)
        let sent = submit(layer: layer, frame: frame, present: transactional ? .inTransaction : .whenDone, transparent: transparent,
                          deadline: waits ? .now() + .milliseconds(20) : .now(), under: transparent ? lastMainTarget : nil,
                          touched: transparent ? nil : MainActor.assumeIsolated { LatencyHarness.shared.touchBeganTime })
        glassFellBack = sent.encoded.glassFellBack
        if let wait = sent.drawableWait {
            lastDrawableWait = wait
            lastDrawCalls = sent.encoded.drawCalls
            lastGlassPasses = sent.encoded.glassPasses
            lastParallelChunks = sent.encoded.parallelChunks
        }
        if let wait = sent.scheduleWait { lastScheduleWait = wait }
        if let target = sent.mainTarget { lastMainTarget = target; lastMainLayer = layer }
        if !sent.submitted { frame.notSubmitted() }
        return sent.submitted
    }

    /// The gradients a frame is encoded with, and what that counted. Encoding writes nothing into the renderer.
    struct Encoded {
        let ramp: MTLTexture?
        var drawCalls = 0, glassPasses = 0, parallelChunks = 0
        var glassFellBack = false
    }

    /// How a frame reaches the screen: with Core Animation's transaction, by the GPU as soon as it is done, or by whoever takes `Sent.drawable`.
    enum Present { case inTransaction, whenDone, byCaller }

    struct Sent {
        var submitted = false
        /// `Present.byCaller`: scheduled, to be presented on the main thread.
        var drawable: CAMetalDrawable?
        var encoded: Encoded
        /// nil: it never had a drawable.
        var drawableWait: CFTimeInterval?
        var scheduleWait: CFTimeInterval?
        /// The drawable's texture of an opaque pass.
        var mainTarget: MTLTexture?
    }

    /// The layer's own settings, before a drawable is asked for.
    func prepare(_ layer: CAMetalLayer, for frame: Frame, transactional: Bool, transparent: Bool) {
        // Glass samples what is drawn so far: drawables must be readable (applies from the next drawable;
        // until then lenses use the frosted fallback). Kept once on: switching costs a drawable reallocation.
        if frame.hasGlass {
            if layer.framebufferOnly { layer.framebufferOnly = false }
            if transparent { lastMainLayer?.framebufferOnly = false }
        }
        if layer.presentsWithTransaction != transactional { layer.presentsWithTransaction = transactional }
    }

    /// Seconds the last frame waited for a drawable.
    private(set) var lastDrawableWait: CFTimeInterval = 0
    /// Seconds the last frame waited for its command buffer to be scheduled.
    private(set) var lastScheduleWait: CFTimeInterval = 0
    /// Diagnostics: when frames reached the screen.
    let presents = PresentTracker()
    let waitingFrame = WaitingFrame()

    /// Tests: refuses this many frames, as when no drawable is free.
    var refuseFrames = 0

    #if MC_RENDER_THREAD
    /// Tests: runs on the render thread before each of its frames. Set while the thread is idle.
    var beforeSend: (() -> Void)?

    /// The render thread's `render`. It can wait long for a slot, and writes nothing into the renderer.
    func send(layer: CAMetalLayer, frame: Frame, present: Present, touched: CFTimeInterval?) -> Sent {
        beforeSend?()
        let sent = submit(layer: layer, frame: frame, present: present, transparent: false, deadline: .now() + 1, under: nil,
                          touched: touched, queued: true)
        if !sent.submitted { context.fence.unqueue() }
        return sent
    }
    #endif

    /// `under`: what a transparent layer's glass sees where nothing of its own lies beneath it.
    private func submit(layer: CAMetalLayer, frame: Frame, present: Present, transparent: Bool, deadline: DispatchTime, under: MTLTexture?,
                        touched: CFTimeInterval?, queued: Bool = false) -> Sent {
        var sent = Sent(encoded: Encoded(ramp: frame.ramp))
        if refuseFrames > 0 { refuseFrames -= 1; return sent }
        guard inflight.wait(timeout: deadline) == .success else { return sent }
        autoreleasepool {
            let asked = CACurrentMediaTime()
            guard let drawable = layer.nextDrawable(), let cb = queue.makeCommandBuffer() else { return }
            sent.drawableWait = CACurrentMediaTime() - asked
            if presents.isOn { presents.willPresent(drawable) }
            if !transparent { waitingFrame.willPresent(drawable) }

            profile?.begin(cb)
            encodeJobs(frame.jobs, cb, &sent.encoded)

            assert(!transparent || frame.paper == nil, "a see-through target would lose the background")
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = drawable.texture
            pass.colorAttachments[0].loadAction = .clear
            pass.colorAttachments[0].clearColor = transparent ? MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0) : Self.clear(frame.paper) ?? clearColor
            pass.colorAttachments[0].storeAction = .store
            context.stencil.attach(pass, drawable.texture.width, drawable.texture.height)
            // A transparent layer (overlay host) can't be bgr10_xr (no alpha): it is rgba16Float, drawn with the
            // wide offscreen pipelines.
            let pipes = layer.pixelFormat == .rgba16Float ? (context.offscreenWide ?? main) : main
            if !transparent { sent.mainTarget = drawable.texture }
            guard encodeMain(frame.commands, cb, pass, pipes, under: under, &sent.encoded) else { return }

            // Capture only the semaphore and the timing sink: no self, view, layer or frame.
            let sem = inflight
            let timing = gpuTiming
            let done = context.fence.willCommit(queued: queued)
            cb.addCompletedHandler { buffer in
                timing.record(buffer)
                done()
                sem.signal()
            }
            if let touched { LatencyHarness.shared.attachPresentedHandler(to: drawable, commandBuffer: cb, touched: touched) }
            if present != .whenDone {
                cb.commit()
                let committed = CACurrentMediaTime()
                cb.waitUntilScheduled()
                sent.scheduleWait = CACurrentMediaTime() - committed
                if present == .inTransaction { drawable.present() }         // lands in the same CATransaction as the bounds change
                else { sent.drawable = drawable }
            } else {
                cb.present(drawable)
                cb.commit()
            }
            sent.submitted = true
        }
        if !sent.submitted { inflight.signal() }
        return sent
    }

    /// Pixel format for a transparent layer drawn by this renderer (overlay host).
    var transparentPixelFormat: MTLPixelFormat { pixelFormat == .bgra8Unorm ? .bgra8Unorm : .rgba16Float }

    /// Renders `frame` into a new shared texture and reads it back (ui-test captureToImage / snapshots).
    /// Blocks until the GPU finishes.
    /// `transparent`: cleared to alpha 0 and read back with alpha (8-bit, offscreen pipelines) — split-mode and
    /// overlay-host content in tests.
    func renderToImage(frame: Frame, width: Int, height: Int, transparent: Bool = false) -> CGImage? {
        #if MC_RENDER_THREAD
        assert(RenderThread.isIdle, "drain the render thread before the frame is built")
        RenderThread.shared.mailbox.drain()
        #endif
        let pixelFormat = transparent ? MTLPixelFormat.bgra8Unorm : self.pixelFormat
        let maxSide = device.supportsFamily(.apple3) ? 16_384 : 8_192
        // A frame that is not submitted leaves no layer marked as rendered.
        guard width > 0, height > 0, width <= maxSide, height <= maxSide else { frame.notSubmitted(); return nil }
        guard inflight.wait(timeout: .now() + 2) == .success else { frame.notSubmitted(); return nil }
        defer { inflight.signal() }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: pixelFormat, width: width, height: height, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]
        d.storageMode = .shared
        guard let tex = device.makeTexture(descriptor: d), let cb = queue.makeCommandBuffer() else { frame.notSubmitted(); return nil }
        var encoded = Encoded(ramp: frame.ramp)
        encodeJobs(frame.jobs, cb, &encoded)
        assert(!transparent || frame.paper == nil, "a see-through target would lose the background")
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = tex
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = transparent ? MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0) : Self.clear(frame.paper) ?? clearColor
        pass.colorAttachments[0].storeAction = .store
        context.stencil.attach(pass, width, height)
        let drawn = encodeMain(frame.commands, cb, pass, transparent ? offscreen : main, under: transparent ? lastMainTarget : nil, &encoded)
        lastDrawCalls += encoded.drawCalls
        lastGlassPasses += encoded.glassPasses
        lastParallelChunks = encoded.parallelChunks
        guard drawn else { frame.notSubmitted(); return nil }
        let done = context.fence.willCommit()
        cb.addCompletedHandler { _ in done() }
        cb.commit()
        cb.waitUntilCompleted()

        var bgra = [UInt8](repeating: 0, count: width * height * 4)
        if pixelFormat == .bgr10_xr {
            // Packed 10-bit extended range (value = (v - 384) / 510), opaque; clamp to sRGB 8-bit.
            var raw = [UInt32](repeating: 0, count: width * height)
            raw.withUnsafeMutableBytes { tex.getBytes($0.baseAddress!, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0) }
            func c(_ v: UInt32) -> UInt8 { UInt8(max(0, min(255, (Double(Int(v) - 384) / 510 * 255).rounded()))) }
            for i in 0..<raw.count {
                let v = raw[i]
                bgra[i * 4] = c(v & 0x3FF); bgra[i * 4 + 1] = c((v >> 10) & 0x3FF); bgra[i * 4 + 2] = c((v >> 20) & 0x3FF); bgra[i * 4 + 3] = 255
            }
        } else {
            bgra.withUnsafeMutableBytes { tex.getBytes($0.baseAddress!, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0) }
        }
        let data = Data(bgra) as CFData
        guard let provider = CGDataProvider(data: data) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }

    private enum Bound { case none, rect, plain, small, glyph, plainGlyph, image, composite }

    /// Draw calls issued by the last encoded frame, after merging (diagnostics).
    public private(set) var lastDrawCalls = 0

    /// Commands at which the main pass is encoded on several threads (`MTLParallelRenderCommandEncoder`);
    /// `MC_PARALLEL_ENCODE=<n>` overrides (tests). Below it one encoder is cheaper.
    var parallelEncodeThreshold = ProcessInfo.processInfo.environment["MC_PARALLEL_ENCODE"].flatMap(Int.init) ?? 6000
    /// The last opaque main target rendered (this renderer): a transparent overlay pass with glass blurs it
    /// instead of transparent black when nothing has been drawn in the overlay yet.
    private var lastMainTarget: MTLTexture?
    /// Times the last frame stopped the main pass to let lenses read it (each stores and reloads the whole target).
    private(set) var lastGlassPasses = 0
    /// Tests: starts the count over (pictures add to it).
    func countPasses() { lastGlassPasses = 0 }
    /// The layer the last opaque main pass rendered into; kept non-framebuffer-only when an overlay frame
    /// needs glass (so its next drawable can be sampled).
    private weak var lastMainLayer: CAMetalLayer?
    /// Chunks used by the last parallel encode (diagnostics; 0 = serial).
    private(set) var lastParallelChunks = 0

    /// Encodes the main pass: serially, or for huge frames in chunks on concurrent threads, each with its own
    /// sub-encoder (executed in order; each chunk starts with the stencil clip depth it inherits).
    /// Filled shapes in parts, their inside without the work an edge needs (`rectVertex`). `MC_WHOLE_RECTS` in the environment: each
    /// as one quad, to measure one against the other.
    nonisolated(unsafe) static var splitsRects = ProcessInfo.processInfo.environment["MC_WHOLE_RECTS"] == nil

    private static func clear(_ paper: SIMD4<Float>?) -> MTLClearColor? {
        paper.map { MTLClearColor(red: Double($0.x), green: Double($0.y), blue: Double($0.z), alpha: 1) }
    }

    /// A layer whose shapes may be drawn without blending: full strength, no blend mode, no clip but a square one, not turned.
    /// With `isLargeAndOpaque` never more than what `rectSplit` (Shaders.swift) draws in parts.
    static func mayHideWhatIsUnder(_ u: LayerUniforms) -> Bool {
        u.params.x == 1 && (u.params.y < 0.5 || u.clipRadii == .zero) && u.viewport.z == 0 && u.aa0.w < 0.5
            && u.matrix[0].y == 0 && u.matrix[1].x == 0 && u.matrix[0].w == 0 && u.matrix[1].w == 0 && u.matrix[3].w > 0
    }

    /// A fill in one colour with the same circular corner everywhere, no larger than fits, and no clip of its own (`plainFragment`).
    static func isPlain(_ r: RectInstance) -> Bool {
        let c = r.radii.x
        return r.params.x <= 0 && r.params.y < 0.5 && r.params.z == 0 && r.params.w < 0.5 && r.clip.z < r.clip.x
            && c >= 0 && r.radii.y == c && r.radii.z == c && r.radii.w == c && c <= min(r.rect.z, r.rect.w) * 0.5
    }

    /// A box in one colour that fills its layer, whose clip rounds it (`clip(shape).background(colour)`): the same picture as a box with
    /// those corners that nothing clips. Only where the clip's edges lie on whole pixels: elsewhere both smooth them.
    static func roundedByItsClip(_ r: RectInstance, _ u: LayerUniforms) -> (RectInstance, LayerUniforms)? {
        let c = u.clipRect, k = u.clipRadii.x
        guard u.params.y > 0.5, u.params.z < 0.5, k > 0, u.clipRadii == SIMD4(repeating: k), k <= min(c.z, c.w) * 0.5,
              u.aa0.w < 0.5, u.viewport.z == 0, u.matrix[0].y == 0, u.matrix[1].x == 0, u.matrix[0].w == 0, u.matrix[1].w == 0,
              u.matrix[3].w == 1, r.radii == .zero, r.params.x <= 0, r.params.y < 0.5, r.params.z == 0, r.clip.z < r.clip.x,
              r.m.y == 0, r.m.z == 0 else { return nil }
        let x0 = r.m.x * r.rect.x + r.t.x, x1 = r.m.x * (r.rect.x + r.rect.z) + r.t.x
        let y0 = r.m.w * r.rect.y + r.t.y, y1 = r.m.w * (r.rect.y + r.rect.w) + r.t.y
        guard min(x0, x1) <= c.x + 0.001, max(x0, x1) >= c.x + c.z - 0.001, min(y0, y1) <= c.y + 0.001, max(y0, y1) >= c.y + c.w - 0.001
        else { return nil }
        for (scale, move, from, to) in [(u.matrix[0].x, u.matrix[3].x, c.x, c.x + c.z), (u.matrix[1].y, u.matrix[3].y, c.y, c.y + c.w)] {
            let a = scale * from + move, b = scale * to + move
            guard abs(a - a.rounded()) < 0.002, abs(b - b.rounded()) < 0.002 else { return nil }
        }
        var box = r, open = u
        box.rect = c; box.radii = u.clipRadii
        box.m = SIMD4(1, 0, 0, 1); box.t = .zero; box.params.w = 0
        open.params.y = 0; open.clipRect = .zero; open.clipRadii = .zero
        return (box, open)
    }

    /// Less than 64 pixels one way: its inside is too little to be worth eleven quads.
    static func isSmall(_ r: RectInstance, _ u: LayerUniforms) -> Bool {
        min(abs(r.rect.z * r.m.x * u.matrix[0].x), abs(r.rect.w * r.m.w * u.matrix[1].y)) < 64 * abs(u.matrix[3].w)
    }

    /// A box in one opaque colour, with square corners, over all of the target.
    static func covers(_ target: CGRect, _ r: RectInstance, _ u: LayerUniforms) -> Bool {
        guard r.radii == .zero, mayHideWhatIsUnder(u), isLargeAndOpaque(r, u) else { return false }
        let w = u.matrix[3].w
        let x0 = (u.matrix[0].x * (r.m.x * r.rect.x + r.t.x) + u.matrix[3].x) / w, x1 = x0 + u.matrix[0].x * r.m.x * r.rect.z / w
        let y0 = (u.matrix[1].y * (r.m.w * r.rect.y + r.t.y) + u.matrix[3].y) / w, y1 = y0 + u.matrix[1].y * r.m.w * r.rect.w / w
        return min(x0, x1) <= 0.002 && min(y0, y1) <= 0.002
            && max(x0, x1) >= Float(target.width) - 0.002 && max(y0, y1) >= Float(target.height) - 0.002
    }

    /// Opaque, one colour, square corners, in a layer that nothing clips: its colour is all `boxVertex` needs.
    static func isSquareBox(_ r: RectInstance, _ u: LayerUniforms) -> Bool {
        r.color.w == 1 && r.radii == .zero && r.params.x <= 0 && r.params.y < 0.5 && r.params.z == 0 && r.clip.z < r.clip.x
            && u.params.y < 0.5 && mayHideWhatIsUnder(u)
    }

    /// Opaque, one colour, and an inside of at least 160 x 100 pixels or as much: worth two draws of its own.
    static func isLargeAndOpaque(_ r: RectInstance, _ u: LayerUniforms) -> Bool {
        guard r.color.w == 1, r.params.x <= 0, r.params.y < 0.5, r.params.z == 0, r.clip.z < r.clip.x, r.m.y == 0, r.m.z == 0 else { return false }
        let x = abs(r.m.x * u.matrix[0].x) / u.matrix[3].w, y = abs(r.m.w * u.matrix[1].y) / u.matrix[3].w
        guard min(x, y) > 1e-3 else { return false }
        if u.params.y > 0.5 {
            // Clipped by its layer, as a scrolling page's background: only a shape that lies wholly in the clip, whose inside it leaves alone.
            let x0 = r.m.x * r.rect.x + r.t.x, x1 = r.m.x * (r.rect.x + r.rect.z) + r.t.x
            let y0 = r.m.w * r.rect.y + r.t.y, y1 = r.m.w * (r.rect.y + r.rect.w) + r.t.y, c = u.clipRect
            guard min(x0, x1) >= c.x - 0.001, max(x0, x1) <= c.x + c.z + 0.001, min(y0, y1) >= c.y - 0.001, max(y0, y1) <= c.y + c.w + 0.001
            else { return false }
        }
        let edge = 1.5 / min(x, y), a = max(abs(r.radii.x), abs(r.radii.y), abs(r.radii.z), abs(r.radii.w))
        let inset = max(a * (r.params.w > 0.5 ? 1.53 : 1), edge) + edge
        let w = (r.rect.z - 2 * inset) * x, h = (r.rect.w - 2 * inset) * y
        return min(w, h) >= 16 && w * h >= 16_000
    }

    private func encodeMain(_ commands: [DrawCommand], _ cb: MTLCommandBuffer, _ pass: MTLRenderPassDescriptor,
                            _ pipes: Pipelines, under: MTLTexture?, _ counts: inout Encoded) -> Bool {
        if commands.contains(where: { if case .glass = $0 { return true } else { return false } }) {
            return encodeWithBackdrops(commands, cb, pass, pipes, under: under, &counts)
        }
        // Asking for the cores is a call to the system: only where the answer is used.
        let cpus = commands.count >= parallelEncodeThreshold ? ProcessInfo.processInfo.activeProcessorCount : 1
        let k = min(8, max(2, cpus - 1), commands.count / max(1, parallelEncodeThreshold / 4))
        guard commands.count >= parallelEncodeThreshold, cpus > 1, k >= 2,
              let par = cb.makeParallelRenderCommandEncoder(descriptor: pass) else {
            guard let enc = cb.makeRenderCommandEncoder(descriptor: pass) else { return false }
            counts.drawCalls += encode(commands[...], enc, pipes, ramp: counts.ramp)
            enc.endEncoding()
            return true
        }
        // Chunk boundaries and the clip depth at each.
        var starts: [Int] = [], depths: [UInt32] = []
        let per = (commands.count + k - 1) / k
        var depth: UInt32 = 0
        for (i, c) in commands.enumerated() {
            if i % per == 0 { starts.append(i); depths.append(depth) }
            if case let .stencilClip(push, _, _, _, _) = c { depth = push ? depth + 1 : (depth > 0 ? depth - 1 : 0) }
        }
        let subs = starts.compactMap { _ in par.makeRenderCommandEncoder() }
        guard subs.count == starts.count else { subs.forEach { $0.endEncoding() }; par.endEncoding(); return false }
        let ramp = counts.ramp
        var calls = [Int](repeating: 0, count: subs.count)
        calls.withUnsafeMutableBufferPointer { out in
            let out = out
            DispatchQueue.concurrentPerform(iterations: subs.count) { i in
                let end = i + 1 < starts.count ? starts[i + 1] : commands.count
                out[i] = encode(commands[starts[i]..<end], subs[i], pipes, ramp: ramp, initialDepth: depths[i])
            }
        }
        subs.forEach { $0.endEncoding() }
        par.endEncoding()
        counts.parallelChunks = subs.count
        counts.drawCalls += calls.reduce(0, +)
        return true
    }

    /// Returns the draw calls issued. Thread-safe for distinct encoders (state is local; shared caches lock).
    /// Encodes commands with redundant state elided: the pipeline, scissor, uniforms, instance buffer and
    /// texture are only set when they change, and consecutive instanced draws that share all of them and
    /// have adjacent instance ranges are merged into one call.
    private func encode(_ commands: ArraySlice<DrawCommand>, _ enc: MTLRenderCommandEncoder, _ pipes: Pipelines,
                        ramp: MTLTexture?, initialDepth: UInt32 = 0) -> Int {
        if let ramp { enc.setFragmentTexture(ramp, index: 1) }
        let st = context.stencil
        var clipDepth: UInt32 = initialDepth
        enc.setDepthStencilState(st.draw)
        enc.setStencilReferenceValue(clipDepth)
        var bound = Bound.none
        var scissor = MTLScissorRect(x: -1, y: -1, width: 0, height: 0)
        var uniforms: LayerUniforms?
        var buffer: MTLBuffer?
        var bufferOffset = -1
        var texture: MTLTexture?
        var calls = 0

        // Pending merged instanced draw.
        var pendingKind = Bound.none
        var pendingStart = 0, pendingCount = 0
        var pendingBuffer: MTLBuffer?
        var pendingUniforms: LayerUniforms?
        var pendingTexture: MTLTexture?
        var pendingScissor = MTLScissorRect()

        func sameScissor(_ a: MTLScissorRect, _ b: MTLScissorRect) -> Bool {
            a.x == b.x && a.y == b.y && a.width == b.width && a.height == b.height
        }
        func sameUniforms(_ a: LayerUniforms?, _ b: LayerUniforms) -> Bool {
            guard var x = a else { return false }
            var y = b
            return memcmp(&x, &y, MemoryLayout<LayerUniforms>.size) == 0
        }
        var boundBlend = 0
        func setState(_ kind: Bound, _ u: LayerUniforms, _ sc: MTLScissorRect, _ tex: MTLTexture?) {
            let blend = Int(u.viewport.z + 0.5)
            if bound != kind || boundBlend != blend {
                if blend != 0, let p = pipes.blends.pipeline(kind == .rect ? 0 : kind == .glyph ? 1 : kind == .composite ? 3 : 2, blend) {
                    enc.setRenderPipelineState(p)
                } else {
                    switch kind {
                    case .rect: enc.setRenderPipelineState(pipes.rect)
                    case .plain, .small: enc.setRenderPipelineState(pipes.plain)
                    case .plainGlyph: enc.setRenderPipelineState(pipes.plainGlyph)
                    case .glyph: enc.setRenderPipelineState(pipes.glyph)
                    case .image: enc.setRenderPipelineState(pipes.image)
                    case .composite: enc.setRenderPipelineState(pipes.composite)
                    case .none: break
                    }
                }
                bound = kind
                boundBlend = blend
            }
            if !sameScissor(scissor, sc) { enc.setScissorRect(sc); scissor = sc }
            if !sameUniforms(uniforms, u) {
                var uu = u
                enc.setVertexBytes(&uu, length: MemoryLayout<LayerUniforms>.stride, index: 1)
                enc.setFragmentBytes(&uu, length: MemoryLayout<LayerUniforms>.stride, index: 0)
                uniforms = u
            }
            if let tex, tex !== texture { enc.setFragmentTexture(tex, index: 0); texture = tex }
        }
        func flush() {
            guard pendingCount > 0, let buf = pendingBuffer, let u = pendingUniforms else { pendingCount = 0; return }
            setState(pendingKind, u, pendingScissor, pendingTexture)
            let stride: Int
            switch pendingKind {
            case .rect, .plain, .small: stride = MemoryLayout<RectInstance>.stride
            case .image: stride = MemoryLayout<ImageInstance>.stride
            default: stride = MemoryLayout<GlyphInstance>.stride
            }
            let offset = pendingStart * stride
            if buf !== buffer {
                enc.setVertexBuffer(buf, offset: offset, index: 0)
                buffer = buf
            } else if offset != bufferOffset {
                enc.setVertexBufferOffset(offset, index: 0)
            }
            bufferOffset = offset
            if pendingKind == .rect || pendingKind == .plain, Self.splitsRects {
                enc.drawPrimitives(type: .triangle, vertexStart: 4, vertexCount: 66, instanceCount: pendingCount)
            } else {
                enc.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: pendingCount)
            }
            calls += 1
            pendingCount = 0
        }
        /// A box that isn't in a buffer as it is drawn (`roundedByItsClip`).
        func drawAlone(_ box: RectInstance, _ u: LayerUniforms, _ sc: MTLScissorRect) {
            flush()
            setState(.plain, u, sc, nil)
            var box = box
            enc.setVertexBytes(&box, length: MemoryLayout<RectInstance>.stride, index: 0)
            buffer = nil; bufferOffset = -1
            if Self.mayHideWhatIsUnder(u), Self.isLargeAndOpaque(box, u) {
                enc.setRenderPipelineState(pipes.solid)
                enc.drawPrimitives(type: .triangle, vertexStart: 70, vertexCount: 18)
                enc.setRenderPipelineState(pipes.plain)
                enc.drawPrimitives(type: .triangle, vertexStart: 88, vertexCount: 48)
                calls += 2
            } else {
                enc.drawPrimitives(type: .triangle, vertexStart: 4, vertexCount: 66)
                calls += 1
            }
        }
        /// The inside without blending, then the edges as every shape's: in the order the shapes are drawn in.
        func drawOpaque(_ kind: Bound, _ u: LayerUniforms, _ buf: MTLBuffer, _ i: Int, _ sc: MTLScissorRect) {
            setState(kind, u, sc, nil)
            let offset = i * MemoryLayout<RectInstance>.stride
            if buf !== buffer { enc.setVertexBuffer(buf, offset: offset, index: 0); buffer = buf } else { enc.setVertexBufferOffset(offset, index: 0) }
            bufferOffset = offset
            enc.setRenderPipelineState(pipes.solid)
            enc.drawPrimitives(type: .triangle, vertexStart: 70, vertexCount: 18)
            enc.setRenderPipelineState(kind == .rect ? pipes.rect : pipes.plain)
            enc.drawPrimitives(type: .triangle, vertexStart: 88, vertexCount: 48)
            calls += 2
        }
        /// `MC_GPU_S4`: the whole box without blending.
        func drawBox(_ pipe: MTLRenderPipelineState, _ kind: Bound, _ u: LayerUniforms, _ buf: MTLBuffer, _ i: Int, _ sc: MTLScissorRect) {
            setState(kind, u, sc, nil)
            let offset = i * MemoryLayout<RectInstance>.stride
            if buf !== buffer { enc.setVertexBuffer(buf, offset: offset, index: 0); buffer = buf } else { enc.setVertexBufferOffset(offset, index: 0) }
            bufferOffset = offset
            enc.setRenderPipelineState(pipe)
            enc.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
            bound = .none
            calls += 1
        }
        func queue(_ kind: Bound, _ u: LayerUniforms, _ buf: MTLBuffer, _ range: Range<Int>, _ tex: MTLTexture?,
                   _ sc: MTLScissorRect) {
            if pendingCount > 0, pendingKind == kind, pendingBuffer === buf, pendingTexture === tex,
               pendingStart + pendingCount == range.lowerBound, sameScissor(pendingScissor, sc),
               sameUniforms(pendingUniforms, u) {
                pendingCount += range.count
                return
            }
            flush()
            pendingKind = kind; pendingBuffer = buf; pendingUniforms = u; pendingTexture = tex
            pendingScissor = sc; pendingStart = range.lowerBound; pendingCount = range.count
        }

        for cmd in commands {
            switch cmd {
            case let .rects(u, buf, range, sc):
                guard sc.width > 0, sc.height > 0, !range.isEmpty else { continue }
                guard Self.splitsRects else { queue(.rect, u, buf, range, nil, sc); continue }
                let shapes = buf.contents().assumingMemoryBound(to: RectInstance.self)
                var range = range
                while !range.isEmpty, let (box, open) = Self.roundedByItsClip(shapes[range.lowerBound], u) {
                    drawAlone(box, open, sc)
                    range = (range.lowerBound + 1)..<range.upperBound
                }
                if range.isEmpty { continue }
                let unclipped = u.params.y < 0.5 && u.aa0.w < 0.5 && u.viewport.z == 0
                var kind = Bound.rect
                if unclipped, range.allSatisfy({ Self.isPlain(shapes[$0]) }) {
                    kind = range.allSatisfy { Self.isSmall(shapes[$0], u) } ? .small : .plain
                }
                guard Self.mayHideWhatIsUnder(u) else { queue(kind, u, buf, range, nil, sc); continue }
                var from = range.lowerBound
                for i in range {
                    let square = pipes.box != nil && Self.isSquareBox(shapes[i], u)
                    guard square || Self.isLargeAndOpaque(shapes[i], u) else { continue }
                    if from < i { queue(kind, u, buf, from..<i, nil, sc) }
                    flush()
                    if square, let box = pipes.box { drawBox(box, kind, u, buf, i, sc) } else { drawOpaque(kind, u, buf, i, sc) }
                    from = i + 1
                }
                if from < range.upperBound { queue(kind, u, buf, from..<range.upperBound, nil, sc) }
            case let .glyphs(u, buf, range, page, sc):
                guard sc.width > 0, sc.height > 0, !range.isEmpty else { continue }
                let glyphs = buf.contents().assumingMemoryBound(to: GlyphInstance.self)
                let plain = Self.splitsRects && u.params.y < 0.5 && u.aa0.w < 0.5 && u.viewport.z == 0
                    && range.allSatisfy { glyphs[$0].clip.z < glyphs[$0].clip.x }
                queue(plain ? .plainGlyph : .glyph, u, buf, range, page, sc)
            case let .images(u, buf, range, tex, sc):
                guard sc.width > 0, sc.height > 0, !range.isEmpty else { continue }
                queue(.image, u, buf, range, tex, sc)
            case let .mesh(u, mesh, sc):
                guard sc.width > 0, sc.height > 0 else { continue }
                flush()
                let code = Int(u.viewport.z + 0.5)
                guard let pipe = mesh.shader.map({ context.effects.mesh($0.0, pipes.blends.pixelFormat, code) })
                    ?? pipes.blends.pipeline(4, code) else { continue }
                if let (_, bytes) = mesh.shader {
                    bytes.withUnsafeBytes { enc.setFragmentBytes($0.baseAddress!, length: $0.count, index: 2) }
                    enc.setFragmentTexture(context.effects.white, index: 0)
                    texture = nil
                }
                enc.setRenderPipelineState(pipe)
                bound = .none
                if !sameScissor(scissor, sc) { enc.setScissorRect(sc); scissor = sc }
                var uu = u
                enc.setVertexBytes(&uu, length: MemoryLayout<LayerUniforms>.stride, index: 1)
                enc.setFragmentBytes(&uu, length: MemoryLayout<LayerUniforms>.stride, index: 0)
                uniforms = nil
                var mu = mesh.uniforms
                enc.setFragmentBytes(&mu, length: MemoryLayout<MeshUniforms>.stride, index: 1)
                enc.setVertexBuffer(mesh.buffer, offset: 0, index: 0)
                buffer = nil; bufferOffset = -1
                enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: mesh.count)
                calls += 1
            case let .composite(u, tex, rect, sc, mask):
                guard sc.width > 0, sc.height > 0 else { continue }
                flush()
                setState(.composite, u, sc, tex)
                enc.setFragmentTexture(mask ?? tex, index: 1)   // always bound; sampled only when params.w = 1
                var rr = rect
                enc.setVertexBytes(&rr, length: MemoryLayout<SIMD4<Float>>.stride, index: 0)
                buffer = nil; bufferOffset = -1                 // index 0 now holds bytes
                enc.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
                if let ramp { enc.setFragmentTexture(ramp, index: 1) }      // for the gradients after it
                calls += 1
            case let .shadow(u, rect, params, sc):
                guard sc.width > 0, sc.height > 0 else { continue }
                flush()
                enc.setRenderPipelineState(pipes.shadow)
                bound = .none
                if !sameScissor(scissor, sc) { enc.setScissorRect(sc); scissor = sc }
                var uu = u
                enc.setVertexBytes(&uu, length: MemoryLayout<LayerUniforms>.stride, index: 1)
                enc.setFragmentBytes(&uu, length: MemoryLayout<LayerUniforms>.stride, index: 0)
                uniforms = nil
                var pp = params
                enc.setFragmentBytes(&pp, length: pp.count * 16, index: 1)
                var rr = rect
                enc.setVertexBytes(&rr, length: MemoryLayout<SIMD4<Float>>.stride, index: 0)
                buffer = nil; bufferOffset = -1
                enc.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
                calls += 1
            case let .stencilClip(push, u, rect, sc, mask):
                guard sc.width > 0, sc.height > 0 else { continue }
                flush()
                enc.setRenderPipelineState(pipes.clip)
                bound = .none
                if !sameScissor(scissor, sc) { enc.setScissorRect(sc); scissor = sc }
                var uu = u
                enc.setVertexBytes(&uu, length: MemoryLayout<LayerUniforms>.stride, index: 1)
                enc.setFragmentBytes(&uu, length: MemoryLayout<LayerUniforms>.stride, index: 0)
                uniforms = nil
                if let mask { enc.setFragmentTexture(mask, index: 1) }
                var rr = rect
                enc.setVertexBytes(&rr, length: MemoryLayout<SIMD4<Float>>.stride, index: 0)
                buffer = nil; bufferOffset = -1
                if push {
                    // Pixels inside the parent clip (stencil == depth) and the shape go to depth + 1.
                    enc.setDepthStencilState(st.push)
                    enc.setStencilReferenceValue(clipDepth)
                    enc.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
                    clipDepth += 1
                } else {
                    // Back to the parent's depth wherever this clip raised it.
                    clipDepth = clipDepth > 0 ? clipDepth - 1 : 0
                    enc.setDepthStencilState(st.pop)
                    enc.setStencilReferenceValue(clipDepth)
                    enc.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
                }
                enc.setDepthStencilState(st.draw)
                enc.setStencilReferenceValue(clipDepth)
                if mask != nil, let ramp { enc.setFragmentTexture(ramp, index: 1) }
                calls += 1
            case let .glass(g, sc):
                // No backdrop here (offscreen target, or inside a stencil clip): frosted fallback.
                guard sc.width > 0, sc.height > 0 else { continue }
                flush()
                if drawGlass(g, sc, enc, pipes, backdrop: nil) { calls += 1 }
                bound = .none; uniforms = nil; texture = nil; buffer = nil; bufferOffset = -1
                scissor = sc
                if let ramp { enc.setFragmentTexture(ramp, index: 1) }
            }
        }
        flush()
        return calls
    }

    // MARK: Liquid Glass backdrop

    /// Frames with glass: the main pass stops where lenses need what is beneath them; that is copied (half/quarter
    /// resolution) and blurred, then the pass resumes and the lenses sample it. `GlassPasses` finds the fewest stops.
    private func encodeWithBackdrops(_ commands: [DrawCommand], _ cb: MTLCommandBuffer, _ pass: MTLRenderPassDescriptor,
                                     _ pipes: Pipelines, under: MTLTexture?, _ counts: inout Encoded) -> Bool {
        guard let target = pass.colorAttachments[0].texture else { return false }
        if target.isFramebufferOnly {
            counts.glassFellBack = true
            guard let enc = cb.makeRenderCommandEncoder(descriptor: pass) else { return false }
            counts.drawCalls += encode(commands[...], enc, pipes, ramp: counts.ramp)       // frosted fallback
            enc.endEncoding()
            return true
        }
        // One item per command; a stencil clip and all it holds stay together (a new pass starts with a cleared stencil,
        // so lenses in there keep the frosted fallback).
        var ranges: [Range<Int>] = [], items: [GlassPasses.Item] = []
        var i = 0
        while i < commands.count {
            let from = i
            var box = GlassPasses.box(commands[i]), reads: CGRect?
            if case .stencilClip(push: true, _, _, _, _) = commands[i] {
                var depth = 1
                while depth > 0, i + 1 < commands.count {
                    i += 1
                    if case let .stencilClip(push, _, _, _, _) = commands[i] { depth += push ? 1 : -1 }
                    box = box.union(GlassPasses.box(commands[i]))
                }
            } else if case let .glass(g, _) = commands[i], !box.isEmpty {
                reads = captureRect(g)          // not what lies under its shadow alone: the shadow is laid over that
            }
            i += 1
            ranges.append(from..<i); items.append(.init(box: box, reads: reads))
        }
        let level = GlassPasses.assign(items), last = level.max() ?? 0
        var order = Array(repeating: [Int](), count: last + 1)
        for (n, l) in level.enumerated() { order[l].append(n) }

        profile?.attach(pass, .main)
        guard var enc = cb.makeRenderCommandEncoder(descriptor: pass) else { return false }
        // A transparent overlay (popup host) is cleared to transparent: a lens with nothing beneath it there would blur
        // black. It reads the last opaque main target instead (same renderer, same size, readable).
        var overlaySource: MTLTexture?
        if let main = under, !main.isFramebufferOnly,
           main.width == target.width, main.height == target.height { overlaySource = main }
        var temps: [MTLTexture] = []
        for l in 0...last {
            var backdrops: [Int: (MTLTexture, SIMD4<Float>)] = [:]
            if l > 0 {
                enc.endEncoding()
                counts.glassPasses += 1
                var lenses: [(n: Int, draw: GlassDraw, from: MTLTexture)] = []
                for n in order[l] {
                    guard let reads = items[n].reads, case let .glass(g, _) = commands[ranges[n].lowerBound] else { continue }
                    let bare = overlaySource != nil && !items[..<n].contains { $0.box.intersects(reads) }
                    lenses.append((n, g, bare ? overlaySource! : target))
                }
                var blit: MTLBlitCommandEncoder?
                for (n, bd) in encodeBackdrops(lenses, cb, &temps, &counts) {
                    backdrops[n] = bd
                    guard let g = lenses.first(where: { $0.n == n })?.draw, let probe = g.spec.probe else { continue }
                    // Only what is on the target has a backdrop.
                    let r = CGRect(x: CGFloat(g.rectPx.x), y: CGFloat(g.rectPx.y), width: CGFloat(g.rectPx.z), height: CGFloat(g.rectPx.w))
                        .intersection(CGRect(x: 0, y: 0, width: target.width, height: target.height))
                    if !r.isEmpty { probe.sample(bd.0, region: bd.1, rect: SIMD4(Float(r.minX), Float(r.minY), Float(r.width), Float(r.height)), cb, &blit) }
                }
                blit?.endEncoding()
                let resume = pass.copy() as! MTLRenderPassDescriptor
                resume.colorAttachments[0].loadAction = .load
                profile?.attach(resume, .main)
                guard let next = cb.makeRenderCommandEncoder(descriptor: resume) else { return false }
                enc = next
            }
            var run: [DrawCommand] = []
            func flush() {
                if !run.isEmpty { counts.drawCalls += encode(run[...], enc, pipes, ramp: counts.ramp); run.removeAll(keepingCapacity: true) }
            }
            for n in order[l] {
                if items[n].reads != nil, case let .glass(g, sc) = commands[ranges[n].lowerBound] {
                    flush()
                    enc.setDepthStencilState(context.stencil.draw)
                    enc.setStencilReferenceValue(0)
                    if drawGlass(g, sc, enc, pipes, backdrop: backdrops[n]) { counts.drawCalls += 1 }
                } else { run += commands[ranges[n]] }
            }
            flush()
        }
        enc.endEncoding()
        temps.forEach { context.textures.recycle($0) }     // stamped at this frame's commit
        return true
    }

    /// The region `encodeBackdrop` copies for a lens (target pixels, unclamped): the lens (including a
    /// metaball union) plus room for blur and refraction.
    private func captureRect(_ g: GlassDraw) -> CGRect {
        let sigmaPx = Float(g.spec.blur) * g.pxPerPt
        // A lens that shows its content smaller sees past its own outline.
        let c = g.spec.contentScale
        let beyond = c > 0 && c < 1 ? max(g.rectPx.z, g.rectPx.w) * 0.5 * (1 / c - 1) : 0
        // The bezel bends inward: the shader looks from the rim toward the middle, by `refraction` and with the colours apart a
        // little more. It sees past the outline only where the shape is thinner than that. Merged shapes have thinner necks.
        let bend = Float(g.spec.refraction) * g.pxPerPt
        let across = g.more.isEmpty && !GlassDraw.testWideBounds ? max(0, bend * (1 + abs(g.spec.dispersion)) - min(g.rectPx.z, g.rectPx.w)) : bend * 1.2
        let margin = 3 * sigmaPx + max(across, beyond) + 2
        return g.boundsPx.insetBy(dx: -CGFloat(margin), dy: -CGFloat(margin))
    }

    static func sharedSize(_ n: Int) -> Int { let step = n <= 256 ? 32 : n <= 1024 ? 64 : 128; return (n + step - 1) / step * step }

    /// Places cells (with room for their borders) in rows, tallest first. Returns each cell's corner and the size needed.
    static func pack(_ sizes: [(w: Int, h: Int)], border: Int = 2) -> (at: [(x: Int, y: Int)], w: Int, h: Int) {
        let area = sizes.reduce(0) { $0 + ($1.w + 2 * border) * ($1.h + 2 * border) }
        let width = max(sizes.map { $0.w + 2 * border }.max() ?? 1, Int(Double(area).squareRoot().rounded(.up)))
        var at = Array(repeating: (x: 0, y: 0), count: sizes.count), x = 0, y = 0, row = 0, used = 0
        for i in sizes.indices.sorted(by: { (sizes[$0].h, sizes[$0].w, $1) > (sizes[$1].h, sizes[$1].w, $0) }) {
            let w = sizes[i].w + 2 * border, h = sizes[i].h + 2 * border
            if x + w > width { x = 0; y += row; row = 0 }
            at[i] = (x + border, y + border)
            x += w; row = max(row, h); used = max(used, x)
        }
        return (at, used, y + row)
    }

    /// Copies what lies under each lens (with room for blur and refraction) at reduced resolution and blurs it: all lenses of a
    /// stop share one texture, so it takes three passes and not three for each. (A pass costs the GPU time however little it
    /// draws: a page of glass cards spent most of a frame on them.)
    /// Returns per lens the texture and the region that texture spans (target pixels: x, y, w, h), its own cell in the right place.
    private func encodeBackdrops(_ lenses: [(n: Int, draw: GlassDraw, from: MTLTexture)], _ cb: MTLCommandBuffer,
                                 _ temps: inout [MTLTexture], _ counts: inout Encoded) -> [(Int, (MTLTexture, SIMD4<Float>))] {
        struct Cell { var n: Int, from: MTLTexture, x0: Int, y0: Int, w: Int, h: Int, factor: Int, sigma: Float, material: Float }
        var cells: [Cell] = []
        for (n, g, from) in lenses {
            let cap = captureRect(g).intersection(CGRect(x: 0, y: 0, width: from.width, height: from.height))
            guard !cap.isEmpty else { continue }
            let sigmaPx = Float(g.spec.blur) * g.pxPerPt
            let x0 = Int(cap.minX.rounded(.down)), y0 = Int(cap.minY.rounded(.down))
            let x1 = Int(cap.maxX.rounded(.up)), y1 = Int(cap.maxY.rounded(.up))
            guard x1 > x0, y1 > y0 else { continue }
            let f = sigmaPx > 96 ? 8 : sigmaPx > 12 ? 4 : (sigmaPx > 1.5 ? 2 : 1)
            cells.append(Cell(n: n, from: from, x0: x0, y0: y0, w: (x1 - x0 + f - 1) / f, h: (y1 - y0 + f - 1) / f, factor: f, sigma: sigmaPx / Float(f), material: g.spec.tone >= 10 ? g.spec.tone - 9 : 0))
        }
        guard !cells.isEmpty else { return [] }
        let place = Self.pack(cells.map { ($0.w, $0.h) })
        // Shared sizes: glass that grows and stretches would otherwise need new textures every frame.
        let w = Self.sharedSize(place.w), h = Self.sharedSize(place.h), fmt = MTLPixelFormat.rgba16Float
        guard max(w, h) <= 8192, let copy = context.textures.make(w, h, format: fmt),
              let copyPso = context.effects.builtin("fxCellCopy", fmt), let blurPso = context.effects.builtin("fxCellBlur", fmt) else { return [] }
        temps.append(copy)
        func pass(_ dst: MTLTexture, _ pso: MTLRenderPipelineState, _ kind: GPUProfile.Kind, _ draw: (MTLRenderCommandEncoder, Cell, inout [SIMD4<Float>]) -> Bool) -> Bool {
            let p = MTLRenderPassDescriptor()
            p.colorAttachments[0].texture = dst
            p.colorAttachments[0].loadAction = .dontCare                 // only cells are read, and they are drawn whole
            p.colorAttachments[0].storeAction = .store
            profile?.attach(p, kind)
            guard let enc = cb.makeRenderCommandEncoder(descriptor: p) else { return false }
            enc.setRenderPipelineState(pso)
            for (i, c) in cells.enumerated() {
                var v = [SIMD4(Float(place.at[i].x), Float(place.at[i].y), Float(c.w), Float(c.h)), SIMD4(Float(w), Float(h), 0, 0)]
                guard draw(enc, c, &v) else { continue }
                enc.setVertexBytes(&v, length: 32, index: 0)
                enc.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
                counts.drawCalls += 1
            }
            enc.endEncoding()
            return true
        }
        guard pass(copy, copyPso, .copy, { enc, c, v in
            enc.setFragmentTexture(c.from, index: 0)
            var u = [v[0], SIMD4(Float(c.x0), Float(c.y0), Float(c.factor), c.material)]
            enc.setFragmentBytes(&u, length: 32, index: 0)
            return true
        }) else { return [] }
        var blurred: MTLTexture?
        if cells.contains(where: { $0.sigma > 0.3 }), let a = context.textures.make(w, h, format: fmt), let b = context.textures.make(w, h, format: fmt) {
            temps.append(a); temps.append(b)
            func blur(_ src: MTLTexture, _ dst: MTLTexture, _ dir: SIMD2<Float>) -> Bool {
                pass(dst, blurPso, .blur) { enc, c, v in
                    guard c.sigma > 0.3 else { return false }
                    let taps = FrameBuilder.linearTaps(c.sigma)
                    // BlurU: dir, count, mode, rect, dstSize, pad, taps[32] (float4 each).
                    var u = [Float](repeating: 0, count: 12 + 32 * 4)
                    u[0] = dir.x; u[1] = dir.y; u[2] = Float(bitPattern: UInt32(taps.count))
                    u[4] = v[0].x; u[5] = v[0].y; u[6] = v[0].z; u[7] = v[0].w
                    for (i, t) in taps.enumerated() { u[12 + i * 4] = t.x; u[12 + i * 4 + 1] = t.y }
                    enc.setFragmentTexture(src, index: 0)
                    enc.setFragmentBytes(u, length: u.count * 4, index: 0)
                    return true
                }
            }
            if blur(copy, a, SIMD2(1, 0)), blur(a, b, SIMD2(0, 1)) { blurred = b }
        }
        return cells.enumerated().map { i, c in
            let f = Float(c.factor), at = place.at[i]
            return (c.n, (c.sigma > 0.3 ? blurred ?? copy : copy,
                          SIMD4(Float(c.x0) - Float(at.x) * f, Float(c.y0) - Float(at.y) * f, Float(w) * f, Float(h) * f)))
        }
    }

    /// GlassU (Shaders.swift): rect, radii, shape (bezel px, refraction px, corner style, alpha), tint
    /// (premultiplied), look (saturation, highlight, dispersion, has backdrop), region (backdrop px),
    /// viewport (w, h, dark, px/pt), extra (touch light px + intensity, edge fade), box, group, params, more shapes.
    @discardableResult
    private func drawGlass(_ g: GlassDraw, _ sc: MTLScissorRect, _ enc: MTLRenderCommandEncoder, _ pipes: Pipelines,
                           backdrop: (MTLTexture, SIMD4<Float>)?) -> Bool {
        guard let pso = pipes.glass else { return false }
        enc.setRenderPipelineState(pso)
        enc.setScissorRect(sc)
        let s = g.spec, k = g.pxPerPt
        let t = s.tint
        // `lightPoint` is unit coordinates of `rect`; convert to target pixels so layer translation and
        // scale are handled once, here.
        var light = SIMD2<Float>(-1, -1)
        if s.lightPoint.x >= 0 {
            light = SIMD2(g.rectPx.x + s.lightPoint.x * g.rectPx.z, g.rectPx.y + s.lightPoint.y * g.rectPx.w)
        }
        let box = g.paintedPx
        var u: [SIMD4<Float>] = [
            g.rectPx, g.radiiPx,
            SIMD4(Float(s.bezel) * k, Float(s.refraction) * k, s.cornerStyle, g.alpha),
            SIMD4(t.r * t.alpha, t.g * t.alpha, t.b * t.alpha, t.alpha),
            SIMD4(s.saturation, s.highlight, s.dispersion, backdrop == nil ? 0 : 1),
            backdrop?.1 ?? SIMD4(0, 0, 1, 1),
            SIMD4(g.viewport.x, g.viewport.y, s.dark ? 1 : 0, k),
            SIMD4(light.x, light.y, s.lightIntensity, s.fades.isEmpty ? Float(s.edgeFade) : 100 + Float(min(s.fades.count, 2))),
            SIMD4(Float(box.minX), Float(box.minY), Float(box.width), Float(box.height)),
            SIMD4(Float(g.more.count), s.shadow, Float(s.shadowRadius) * k, Float(s.shadowOffset) * k),
            SIMD4(Float(s.spacing) * k, s.highContrast, s.contentScale, s.rimWidth),
            SIMD4(s.tone, s.lift, s.rimLift, Float(s.feather) * k),
            g.clip?.row0 ?? .zero, g.clip?.row1 ?? .zero, g.clip?.rect ?? .zero, g.clip?.radii ?? .zero,
        ]
        for f in s.fades.prefix(2) {
            // glassFade: the line in target pixels from the glass's corner, its kind, the strengths.
            let across = SIMD2(g.rectPx.z, g.rectPx.w), from = f.from * across, to = f.isRadial ? SIMD2(f.to.x * k, 0) : f.to * across
            u += [SIMD4(from.x, from.y, to.x, to.y), SIMD4(f.isRadial ? 1 : 0, 0, 0, 0)]
            for n in 0..<4 { u.append(SIMD4(f.strengths[4 * n], f.strengths[4 * n + 1], f.strengths[4 * n + 2], f.strengths[4 * n + 3])) }
        }
        let filled = u.count
        for i in 0..<(GlassSpec.maxShapes - 1) where s.fades.isEmpty {
            guard i < g.more.count else { u += [.zero, .zero, .zero, .zero]; continue }
            let c = s.more[i].tint
            u += [g.more[i].rectPx, g.more[i].radiiPx, SIMD4(c.r * c.alpha, c.g * c.alpha, c.b * c.alpha, c.alpha),
                  SIMD4(s.more[i].cornerStyle, g.reach(of: i), 0, 0)]
        }
        if !s.fades.isEmpty { u += Array(repeating: .zero, count: 16 + 4 * (GlassSpec.maxShapes - 1) - filled) }
        enc.setVertexBytes(&u, length: u.count * 16, index: 0)
        enc.setFragmentBytes(&u, length: u.count * 16, index: 0)
        if let tex = backdrop?.0 { enc.setFragmentTexture(tex, index: 0) }
        enc.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        return true
    }

    /// Offscreen layers (children first): content pass, then the layer's RenderEffect passes.
    private func encodeJobs(_ jobs: [OffscreenJob], _ cb: MTLCommandBuffer, _ counts: inout Encoded) {
        for job in jobs where job.needsRender {
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = job.target
            pass.colorAttachments[0].loadAction = .clear
            pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
            pass.colorAttachments[0].storeAction = .store
            context.stencil.attach(pass, job.target.width, job.target.height)
            guard let enc = cb.makeRenderCommandEncoder(descriptor: pass) else { continue }
            let pipes = job.target.pixelFormat == .rgba16Float ? (context.offscreenWide ?? offscreen) : offscreen
            counts.drawCalls += encode(job.commands[...], enc, pipes, ramp: counts.ramp)
            enc.endEncoding()
            for fx in job.effects { encodeEffect(fx, cb, &counts) }
        }
    }

    private func encodeEffect(_ fx: EffectPass, _ cb: MTLCommandBuffer, _ counts: inout Encoded) {
        let fxp = context.effects
        let pso: MTLRenderPipelineState?
        let f = fx.dst.pixelFormat
        switch fx.kind {
        case .blur: pso = fxp.builtin("fxBlur", f)
        case .downsample: pso = fxp.builtin("fxDownsample", f)
        case .progressive: pso = fxp.builtin("fxProgressiveBlur", f)
        case .colorMatrix: pso = fxp.builtin("fxColorMatrix", f)
        case .shift: pso = fxp.builtin("fxShift", f)
        case let .shader(s, _, _, _, brush): pso = fxp.runtime(s, f, brush: brush)
        }
        guard let pso else {
            // A RuntimeShader that does not compile: the content goes on as it is (a brush draws nothing), never an unwritten texture.
            guard case let .shader(_, _, _, _, brush) = fx.kind else { return }
            if !brush { encodeEffect(EffectPass(kind: .shift(.zero), src: fx.src, dst: fx.dst), cb, &counts); return }
            let clear = MTLRenderPassDescriptor()
            clear.colorAttachments[0].texture = fx.dst
            clear.colorAttachments[0].loadAction = .clear
            clear.colorAttachments[0].storeAction = .store
            cb.makeRenderCommandEncoder(descriptor: clear)?.endEncoding()
            return
        }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = fx.dst
        pass.colorAttachments[0].loadAction = .dontCare          // the triangle covers every pixel
        pass.colorAttachments[0].storeAction = .store
        guard let enc = cb.makeRenderCommandEncoder(descriptor: pass) else { return }
        enc.setRenderPipelineState(pso)
        enc.setFragmentTexture(fx.src, index: 0)
        let dstSize = SIMD2(Float(fx.dst.width), Float(fx.dst.height))
        switch fx.kind {
        case let .blur(dir, taps, mode, rect):
            // BlurU: dir, count, mode, rect, dstSize, pad, taps[32] (float4 each).
            var buf = [Float](repeating: 0, count: 12 + 32 * 4)
            buf[0] = dir.x; buf[1] = dir.y
            buf[2] = Float(bitPattern: UInt32(taps.count)); buf[3] = Float(bitPattern: UInt32(bitPattern: mode))
            buf[4] = rect.x; buf[5] = rect.y; buf[6] = rect.z; buf[7] = rect.w
            buf[8] = dstSize.x; buf[9] = dstSize.y
            for (i, t) in taps.enumerated() { buf[12 + i * 4] = t.x; buf[12 + i * 4 + 1] = t.y }
            enc.setFragmentBytes(buf, length: buf.count * 4, index: 0)
        case .downsample:
            var d = dstSize
            enc.setFragmentBytes(&d, length: 8, index: 0)
        case let .colorMatrix(r0, r1, r2, r3, off):
            var u = [r0, r1, r2, r3, off, SIMD4(dstSize.x, dstSize.y, 0, 0)]
            enc.setFragmentBytes(&u, length: u.count * 16, index: 0)
        case let .progressive(u, mask):
            u.withUnsafeBytes {     // ProgU's 16 words, then the stops
                enc.setFragmentBytes($0.baseAddress!, length: 64, index: 0)
                enc.setFragmentBytes($0.baseAddress! + 64, length: $0.count - 64, index: 1)
            }
            enc.setFragmentTexture(mask ?? fx.src, index: 1)
        case let .shift(delta):
            var u = SIMD4(delta.x, delta.y, dstSize.x, dstSize.y)
            enc.setFragmentBytes(&u, length: 16, index: 0)
        case let .shader(_, uniforms, geo0, geo1, _):
            uniforms.withUnsafeBytes { enc.setFragmentBytes($0.baseAddress!, length: max(16, $0.count), index: 0) }
            var g = [geo0, geo1]
            enc.setFragmentBytes(&g, length: 32, index: 1)
        }
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        enc.endEncoding()
        counts.drawCalls += 1
    }

    /// Memory-warning path (layer textures are dropped by the host).
    public func trimMemory() {
        context.stencil.trim()
        context.buffers.trim()
        context.textures.trim()
    }
}
#endif

#if canImport(UIKit)
/// Stencil buffer support for exact nested clips: one stencil8 attachment per target size (memoryless on
/// Apple-family GPUs, so it never leaves tile memory) and the three states of the clip stack.
/// Every draw passes only where stencil == current clip depth; with no clip pushed that is 0 everywhere.
final class StencilSupport {
    static let format = MTLPixelFormat.stencil8
    let draw: MTLDepthStencilState
    let push: MTLDepthStencilState
    let pop: MTLDepthStencilState
    private let device: MTLDevice
    private let memoryless: Bool
    private var textures: [Int: MTLTexture] = [:]
    private var order: [Int] = []
    private let lock = NSLock()

    init(device: MTLDevice) {
        self.device = device
        #if targetEnvironment(simulator)
        memoryless = false
        #else
        memoryless = device.supportsFamily(.apple2)
        #endif
        func state(_ compare: MTLCompareFunction, _ op: MTLStencilOperation) -> MTLDepthStencilState {
            let s = MTLStencilDescriptor()
            s.stencilCompareFunction = compare
            s.depthStencilPassOperation = op
            s.stencilFailureOperation = .keep
            let d = MTLDepthStencilDescriptor()
            d.frontFaceStencil = s; d.backFaceStencil = s
            return device.makeDepthStencilState(descriptor: d)!
        }
        draw = state(.equal, .keep)
        push = state(.equal, .incrementClamp)
        pop = state(.less, .replace)          // reference (new depth) < stored → back to the reference
    }

    func attach(_ pass: MTLRenderPassDescriptor, _ w: Int, _ h: Int) {
        guard let t = texture(w, h) else { return }
        pass.stencilAttachment.texture = t
        pass.stencilAttachment.loadAction = .clear
        pass.stencilAttachment.clearStencil = 0
        pass.stencilAttachment.storeAction = .dontCare
    }

    private func texture(_ w: Int, _ h: Int) -> MTLTexture? {
        let key = w << 20 | h
        lock.lock(); defer { lock.unlock() }
        if let t = textures[key] { return t }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Self.format, width: w, height: h, mipmapped: false)
        d.usage = .renderTarget
        d.storageMode = memoryless ? .memoryless : .private
        guard let t = device.makeTexture(descriptor: d) else { return nil }
        textures[key] = t
        order.append(key)
        if order.count > 24 { textures[order.removeFirst()] = nil }   // only matters without memoryless
        return t
    }

    func trim() { lock.lock(); textures.removeAll(); order.removeAll(); lock.unlock() }
}

/// RenderEffect pass pipelines (offscreen format, no blending). RuntimeShaders compile on first use and
/// are cached by source; a shader that fails to compile logs `MCSHADER` and its pass is skipped.
final class EffectPipelines: @unchecked Sendable {
    private let device: MTLDevice
    private let library: MTLLibrary
    private let lock = NSLock()
    private var builtins: [String: MTLRenderPipelineState?] = [:]
    private var runtimeLibs: [String: MTLLibrary?] = [:]
    private var runtimeCache: [String: MTLRenderPipelineState?] = [:]
    /// What `content.eval` reads under a RuntimeShader on a mesh: all of it covered.
    private(set) lazy var white: MTLTexture? = {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: 1, height: 1, mipmapped: false)
        d.usage = .shaderRead
        let t = device.makeTexture(descriptor: d)
        var pixel: UInt32 = .max
        t?.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: &pixel, bytesPerRow: 4)
        return t
    }()

    init(device: MTLDevice, library: MTLLibrary) { self.device = device; self.library = library }

    /// The passes a first blur, glass or colour filter asks for, built aside once the first frame is out, so that no frame waits for them.
    static let common: [(name: String, format: MTLPixelFormat)] =
        ["fxBlur", "fxDownsample", "fxProgressiveBlur", "fxColorMatrix", "fxShift"].map { ($0, .bgra8Unorm) } + ["fxCellCopy", "fxCellBlur"].map { ($0, .rgba16Float) }
    func warmUp() {
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.3) { [weak self] in
            for (name, format) in Self.common { _ = self?.builtin(name, format) }
        }
    }
    /// How many built-in passes are ready.
    var ready: Int { lock.lock(); defer { lock.unlock() }; return builtins.count }

    private func make(_ lib: MTLLibrary, _ v: String, _ f: String, _ format: MTLPixelFormat) -> MTLRenderPipelineState? {
        let d = MTLRenderPipelineDescriptor()
        d.vertexFunction = lib.makeFunction(name: v)
        d.fragmentFunction = lib.makeFunction(name: f)
        d.colorAttachments[0].pixelFormat = format
        return try? device.makeRenderPipelineState(descriptor: d)
    }

    /// A built-in pass (`fxBlur`, `fxDownsample`, `fxColorMatrix`, `fxShift`) for a target format.
    func builtin(_ name: String, _ format: MTLPixelFormat) -> MTLRenderPipelineState? {
        let key = "\(name)/\(format.rawValue)"
        lock.lock(); defer { lock.unlock() }
        if let p = builtins[key] { return p }
        let p = make(library, name.hasPrefix("fxCell") ? "fxCellVertex" : "fxVertex", name, format)
        builtins[key] = p
        return p
    }

    func runtime(_ shader: RuntimeShader, _ format: MTLPixelFormat = .bgra8Unorm, brush: Bool = false) -> MTLRenderPipelineState? {
        let key = "\(format.rawValue)/\(brush)/" + shader.source
        lock.lock(); defer { lock.unlock() }
        if let p = runtimeCache[key] { return p }
        if runtimeLibs[shader.source] == nil {
            do { runtimeLibs[shader.source] = try device.makeLibrary(source: shader.librarySource, options: nil) }
            catch { print("MCSHADER compile failed: \(error)"); runtimeLibs[shader.source] = .some(nil) }
        }
        let p = runtimeLibs[shader.source]!.flatMap { make($0, "mc_fullscreen", brush ? "mc_brush" : "mc_effect", format) }
        runtimeCache[key] = p
        return p
    }

    /// A RuntimeShader over the triangles of `drawVertices`. `code`: the blend mode.
    func mesh(_ shader: RuntimeShader, _ format: MTLPixelFormat, _ code: Int) -> MTLRenderPipelineState? {
        let key = "mesh/\(format.rawValue)/\(code)/" + shader.source
        lock.lock(); defer { lock.unlock() }
        if let p = runtimeCache[key] { return p }
        let source = "mesh/" + shader.source
        if runtimeLibs[source] == nil {
            do { runtimeLibs[source] = try device.makeLibrary(source: shader.meshLibrarySource, options: Shaders.options) }
            catch { print("MCSHADER compile failed: \(error)"); runtimeLibs[source] = .some(nil) }
        }
        let p = runtimeLibs[source]!.flatMap { lib -> MTLRenderPipelineState? in
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = lib.makeFunction(name: "meshVertex")
            let c = d.colorAttachments[0]!
            c.pixelFormat = format
            d.stencilAttachmentPixelFormat = StencilSupport.format
            if code >= 15 {
                d.fragmentFunction = lib.makeFunction(name: "mc_meshFB")
                c.isBlendingEnabled = false
                if let p = try? device.makeRenderPipelineState(descriptor: d) { return p }
            }
            d.fragmentFunction = lib.makeFunction(name: "mc_mesh")
            c.isBlendingEnabled = true
            let f = BlendPipelines.factors(code)
            c.sourceRGBBlendFactor = f.0; c.destinationRGBBlendFactor = f.1
            c.sourceAlphaBlendFactor = f.2; c.destinationAlphaBlendFactor = f.3
            c.rgbBlendOperation = f.4; c.alphaBlendOperation = f.4
            return try? device.makeRenderPipelineState(descriptor: d)
        }
        runtimeCache[key] = p
        return p
    }

    /// Compiles now (e.g. off the main thread before first use); returns the compiler error, if any.
    func precompile(_ shader: RuntimeShader) -> Error? {
        do { _ = try device.makeLibrary(source: shader.librarySource, options: nil); _ = runtime(shader); return nil }
        catch { return error }
    }
}

/// Pipeline variants for DrawScope `blendMode`. Porter-Duff modes plus plus/modulate/screen are exact with
/// fixed-function blending (premultiplied). The W3C advanced modes read the destination in the shader
/// (framebuffer fetch, every Apple GPU); where that can't be built they fall back to the closest
/// fixed-function mode (multiply ≈ dst·src + dst·(1−sa), darken/lighten = min/max).
final class BlendPipelines {
    private let device: MTLDevice
    private let library: MTLLibrary
    let pixelFormat: MTLPixelFormat
    private var cache: [Int: MTLRenderPipelineState?] = [:]
    private let lock = NSLock()

    init(device: MTLDevice, library: MTLLibrary, pixelFormat: MTLPixelFormat) {
        self.device = device; self.library = library; self.pixelFormat = pixelFormat
    }

    /// kind: 0 rect, 1 glyph, 2 image, 3 offscreen layer, 4 mesh (which has no pipeline of its own: code 0 is here too).
    func pipeline(_ kind: Int, _ code: Int) -> MTLRenderPipelineState? {
        let key = kind * 64 + code
        lock.lock(); defer { lock.unlock() }
        if let p = cache[key] { return p }
        let p = make(kind, code)
        cache[key] = p
        return p
    }

    private func make(_ kind: Int, _ code: Int) -> MTLRenderPipelineState? {
        let names = [("rectVertex", "rectFragment"), ("glyphVertex", "glyphFragment"), ("imageVertex", "imageFragment"),
                     ("compositeVertex", "compositeFragment"),
                     ("meshVertex", "meshFragment")][kind]
        // A layer is blended in the shader: its clip must cut the result, not the source (dstIn would erase outside the shape).
        // So are the Porter-Duff modes that a see-through source or a half-covered pixel get wrong with fixed factors.
        if code >= 15 || kind == 3 || [1, 2, 5, 6, 7, 10, 13].contains(code),
           let fb = build(names.0, names.1 + "FB", blending: nil) { return fb }
        return build(names.0, code >= 29 ? names.1 + "V" : names.1, blending: Self.factors(code))
    }

    typealias Factors = (MTLBlendFactor, MTLBlendFactor, MTLBlendFactor, MTLBlendFactor, MTLBlendOperation)

    private func build(_ v: String, _ f: String, blending: Factors?) -> MTLRenderPipelineState? {
        guard let vf = library.makeFunction(name: v), let ff = library.makeFunction(name: f) else { return nil }
        let d = MTLRenderPipelineDescriptor()
        d.vertexFunction = vf
        d.fragmentFunction = ff
        let c = d.colorAttachments[0]!
        c.pixelFormat = pixelFormat
        d.stencilAttachmentPixelFormat = StencilSupport.format
        if let (sRGB, dRGB, sA, dA, op) = blending {
            c.isBlendingEnabled = true
            c.sourceRGBBlendFactor = sRGB; c.destinationRGBBlendFactor = dRGB
            c.sourceAlphaBlendFactor = sA; c.destinationAlphaBlendFactor = dA
            c.rgbBlendOperation = op
            c.alphaBlendOperation = op == .min || op == .max ? .add : op
            if op == .min || op == .max {   // min/max ignore factors: keep srcOver coverage for alpha
                c.sourceAlphaBlendFactor = .one; c.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            }
        } else {
            c.isBlendingEnabled = false
        }
        do { return try device.makeRenderPipelineState(descriptor: d) } catch {
            NSLog("MCBLEND pipeline %@ failed: %@", f, String(describing: error))
            return nil
        }
    }

    static func factors(_ code: Int) -> Factors {
        switch code {
        case 1: return (.zero, .zero, .zero, .zero, .add)                                          // clear
        case 2: return (.one, .zero, .one, .zero, .add)                                            // src
        case 3: return (.zero, .one, .zero, .one, .add)                                            // dst
        case 4: return (.oneMinusDestinationAlpha, .one, .oneMinusDestinationAlpha, .one, .add)    // dstOver
        case 5: return (.destinationAlpha, .zero, .destinationAlpha, .zero, .add)                  // srcIn
        case 6: return (.zero, .sourceAlpha, .zero, .sourceAlpha, .add)                            // dstIn
        case 7: return (.oneMinusDestinationAlpha, .zero, .oneMinusDestinationAlpha, .zero, .add)  // srcOut
        case 8: return (.zero, .oneMinusSourceAlpha, .zero, .oneMinusSourceAlpha, .add)            // dstOut
        case 9: return (.destinationAlpha, .oneMinusSourceAlpha, .destinationAlpha, .oneMinusSourceAlpha, .add)   // srcAtop
        case 10: return (.oneMinusDestinationAlpha, .sourceAlpha, .oneMinusDestinationAlpha, .sourceAlpha, .add)  // dstAtop
        case 11: return (.oneMinusDestinationAlpha, .oneMinusSourceAlpha, .oneMinusDestinationAlpha, .oneMinusSourceAlpha, .add) // xor
        case 12: return (.one, .one, .one, .one, .add)                                             // plus
        case 13: return (.destinationColor, .zero, .destinationAlpha, .zero, .add)                 // modulate
        case 14: return (.one, .oneMinusSourceColor, .one, .oneMinusSourceAlpha, .add)             // screen
        case 16: return (.one, .one, .one, .one, .min)                                             // darken (fallback)
        case 17: return (.one, .one, .one, .one, .max)                                             // lighten (fallback)
        case 24: return (.destinationColor, .oneMinusSourceAlpha, .one, .oneMinusSourceAlpha, .add) // multiply (fallback)
        default: return (.one, .oneMinusSourceAlpha, .one, .oneMinusSourceAlpha, .add)             // srcOver
        }
    }
}
#endif

#if canImport(Metal)
import Metal
extension MTLResource {
    /// setPurgeableState is only valid for resources that own their memory. Metal (with API validation, e.g.
    /// under Xcode's GPU capture) aborts for heap-backed resources, texture views, buffer-backed textures,
    /// IOSurface-backed textures (video, HDR, camera) and memoryless storage.
    var isPurgeableAllowed: Bool {
        if heap != nil || storageMode == .memoryless { return false }
        if let t = self as? MTLTexture, t.parent != nil || t.buffer != nil || t.iosurface != nil { return false }
        return true
    }

    /// Changes the purgeable state when that is allowed; returns the previous state (`.keepCurrent` if skipped).
    @discardableResult
    func setPurgeableIfAllowed(_ state: MTLPurgeableState) -> MTLPurgeableState {
        isPurgeableAllowed ? setPurgeableState(state) : .keepCurrent
    }
}
#endif
