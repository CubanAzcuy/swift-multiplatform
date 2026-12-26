#if canImport(UIKit)
import UIKit
import Metal

// Experimental, only in builds with MC_RENDER_THREAD: the main thread builds a frame as always, and a thread of its own waits for
// the drawable and encodes it, as Compose's RenderThread on Android. The main thread then shows it, as Compose Multiplatform does.

#if MC_RENDER_THREAD
/// One slot between the main thread and another. Work is offered only while the slot is free, so none is dropped or
/// overtaken, and at most one hand-over is not yet committed while the main thread builds the next.
final class FrameMailbox<Work>: @unchecked Sendable {
    private let state = NSCondition()
    private var slot: Work?
    private var working = false

    var isFree: Bool { state.lock(); defer { state.unlock() }; return slot == nil }
    /// Nothing waits and nothing runs.
    var isIdle: Bool { state.lock(); defer { state.unlock() }; return slot == nil && !working }

    /// False, and nothing happens, while the last one still waits to be taken.
    func offer(_ work: Work) -> Bool {
        state.lock(); defer { state.unlock() }
        guard slot == nil else { return false }
        slot = work
        state.broadcast()
        return true
    }

    /// The next work, waiting for one. It runs until `done`.
    func take() -> Work {
        state.lock(); defer { state.unlock() }
        while slot == nil { state.wait() }
        let work = slot!
        slot = nil
        working = true
        return work
    }

    func done() { state.lock(); working = false; state.broadcast(); state.unlock() }

    /// Returns once nothing waits and nothing runs.
    func drain() {
        state.lock(); defer { state.unlock() }
        while slot != nil || working { state.wait() }
    }
}

/// One view's frame on its way to the screen. The render thread owns it until it is in the view's inbox again: the frame
/// holds layers, which only the main thread may let go of.
final class RenderJob {
    let renderer: MetalRenderer, layer: CAMetalLayer, frame: Frame, inbox: RenderInbox, present: MetalRenderer.Present
    /// The touch this frame answers (`LatencyHarness`).
    let touched: CFTimeInterval?
    private(set) var sent: MetalRenderer.Sent?
    private(set) var encodeMs = 0.0

    init(renderer: MetalRenderer, layer: CAMetalLayer, frame: Frame, inbox: RenderInbox, present: MetalRenderer.Present, touched: CFTimeInterval?) {
        self.renderer = renderer; self.layer = layer; self.frame = frame; self.inbox = inbox; self.present = present; self.touched = touched
    }

    func run() {
        let start = CACurrentMediaTime()
        sent = renderer.send(layer: layer, frame: frame, present: present, touched: touched)
        encodeMs = (CACurrentMediaTime() - start) * 1000
    }
}

/// The frames of one view that the render thread has finished with.
final class RenderInbox: @unchecked Sendable {
    private let lock = NSLock()
    private var finished: [RenderJob] = []
    /// Handed over and not taken back yet. Main thread.
    var outstanding = 0
    /// Called on the main thread after each finished frame.
    var onFinished: (() -> Void)?

    /// Takes the caller's reference too, before the main thread can see the job.
    func publish(_ job: inout RenderJob?) {
        lock.lock()
        finished.append(job!)
        job = nil
        lock.unlock()
        DispatchQueue.main.async { self.onFinished?() }
    }

    func take() -> [RenderJob] {
        lock.lock(); defer { lock.unlock() }
        let jobs = finished
        finished = []
        outstanding -= jobs.count
        return jobs
    }
}

/// One thread for all views, which share the GPU context, and so commit in the order they handed over.
final class RenderThread: @unchecked Sendable {
    static let shared = RenderThread()
    let mailbox = FrameMailbox<RenderJob>()

    private init() {
        let mailbox = mailbox
        let thread = Thread {
            while true {
                autoreleasepool {
                    var job: RenderJob? = mailbox.take()
                    job?.run()
                    let inbox = job?.inbox
                    inbox?.publish(&job)
                    mailbox.done()
                }
            }
        }
        thread.name = "SwiftMultiplatform render"
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    static var isIdle: Bool { shared.mailbox.isIdle }
}

extension ComposeView {
    /// Who shows a frame of the render thread. `MC_RENDER_THREAD` in the environment: `0` (no render thread), `main` (the main
    /// thread, in a transaction, as every other frame; what is left out means this) or `gpu` (the GPU, once it is done).
    enum RenderThreadMode: String { case off = "0", main, gpu }
    static var renderThreadMode = ProcessInfo.processInfo.environment["MC_RENDER_THREAD"].flatMap(RenderThreadMode.init) ?? .main

    /// Native views move with Core Animation's transaction, and so does a new size: those frames stay on the main thread.
    var mayRenderOnThread: Bool {
        Self.renderThreadMode != .off && interopContainers.isEmpty && contentHost == nil && overlayHost == nil && !resizing
    }

    /// Whether another frame may be built for the thread. One that the main thread shows holds its drawable until then: were a second one
    /// on its way, all three could be held, and the thread would wait for a fourth.
    var renderThreadIsFree: Bool {
        RenderThread.shared.mailbox.isFree && (Self.renderThreadMode == .gpu || renderInbox.outstanding == 0)
    }

    func handToRenderThread(_ frame: Frame) {
        let present: MetalRenderer.Present = Self.renderThreadMode == .gpu ? .whenDone : .byCaller
        // Layer properties are the main thread's, changed while no frame is on its way.
        if metalLayer.presentsWithTransaction != (present == .byCaller) {
            drainRenderThread()
            renderer.prepare(metalLayer, for: frame, transactional: present == .byCaller, transparent: false)
        }
        // Lazy, and not safe to make from two threads at once.
        let context = renderer.context
        _ = (context.effects, context.offscreenWide)
        if renderInbox.onFinished == nil { renderInbox.onFinished = { [weak self] in self?.takeRenderResults() } }
        context.fence.queue()
        renderInbox.outstanding += 1
        framesHandedOver += 1
        let offered = RenderThread.shared.mailbox.offer(RenderJob(renderer: renderer, layer: metalLayer, frame: frame, inbox: renderInbox,
                                                                  present: present, touched: LatencyHarness.shared.touchBeganTime))
        assert(offered, "a frame is built only when the slot is free")
    }

    /// Shows the frames the render thread finished, and draws again what it could not.
    func takeRenderResults() {
        let jobs = renderInbox.take()
        guard !jobs.isEmpty else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for job in jobs {
            guard let sent = job.sent, sent.submitted else { job.frame.notSubmitted(); needsDraw = true; wake(); continue }
            sent.drawable?.present()
            lastRenderJob = ((sent.drawableWait ?? 0) * 1000, job.encodeMs, sent.encoded.drawCalls)
        }
        CATransaction.commit()
    }

    /// Before the main thread commits to the GPU, or changes anything a handed-over frame reads.
    func drainRenderThread() {
        RenderThread.shared.mailbox.drain()
        takeRenderResults()
    }
}
#else
extension ComposeView {
    /// Builds without the render thread have nothing to wait for.
    @inline(__always) func drainRenderThread() {}
}
#endif
#endif
