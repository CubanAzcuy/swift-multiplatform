/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android) || os(Linux) || os(WASI)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif

struct WeakComposition { weak var value: Composition? }

/// Frame-synchronised clock (Compose's BroadcastFrameClock). Awaiters run once on the next frame.
/// Frames are sent and awaited on the main thread. `@unchecked Sendable` so it can be a task-local (`FrameClock.current`): the list
/// of awaiters is locked, for a call from a task that runs elsewhere.
public final class FrameClock: MonotonicFrameClock, @unchecked Sendable {
    /// The clock of the composition whose effect/task is running (task-local).
    @TaskLocal public static var current: FrameClock?

    private typealias Awaiter = (id: Int, run: (Int64) -> Void, fail: ((Error) -> Void)?)
    private var awaiters: [Awaiter] = [], spare: [Awaiter] = []
    /// Set by `cancel`: nothing waits for a frame here any more.
    private var failureCause: Error?
    private var lastAwaiter = 0
    private let lock = UnfairLock()
    var onAwaiterAdded: (() -> Void)?

    public init() {}

    public var hasAwaiters: Bool { lock.withLock { !awaiters.isEmpty } }
    /// Number of callbacks waiting for the next frame (test synchronisation).
    public var awaiterCount: Int { lock.withLock { awaiters.count } }
    /// Test clocks (ui-test's mainClock): `delay` inside this clock's effects waits for virtual frame
    /// time instead of wall time, as under Compose's test dispatcher.
    public var isVirtual = false {
        // A test's time starts anew: the last frame may be one Android sent this window's clock, hours after the test clock's.
        didSet { if isVirtual { lastFrameNanos = 0 } }
    }
    /// This composition's own MotionDurationScale (0 = animations jump to their end, 2 = half speed); nil: the process's.
    public var motionDurationScale: Float?
    /// The virtual time, where it can be ahead of the last frame sent.
    public var virtualNanos: (() -> Int64)?
    /// Whether animations that never end stand still (Compose's InfiniteAnimationPolicy in tests): a test would wait for them for ever.
    public var stopsInfiniteAnimations: (() -> Bool)?
    /// Time of the last frame sent (nanoseconds).
    public private(set) var lastFrameNanos: Int64 = 0

    public func withFrameNanos(_ onFrame: @escaping (Int64) -> Void) {
        add(onFrame)
    }
    @discardableResult private func add(_ onFrame: @escaping (Int64) -> Void, fail: ((Error) -> Void)? = nil) -> Int {
        let (id, cause): (Int, Error?) = lock.withLock {
            if let failureCause { return (0, failureCause) }
            lastAwaiter += 1
            awaiters.append((lastAwaiter, onFrame, fail))
            return (lastAwaiter, nil)
        }
        if let cause { fail?(cause); return 0 }
        onAwaiterAdded?()
        return id
    }

    private func remove(_ id: Int) { lock.withLock { awaiters.removeAll { $0.id == id } } }
    private var isCancelled: Bool { lock.withLock { failureCause != nil } }

    /// The next frame's time. In a cancelled task it returns without a frame, with the time of the last one: check `Task.isCancelled`
    /// (Kotlin throws there). A loop that doesn't check goes on at the pace of frames, it never spins.
    @MainActor
    public func awaitFrame() async -> Int64 {
        if Task.isCancelled || isCancelled {
            await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
                DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(16)) { c.resume() }
            }
            return lastFrameNanos
        }
        let wait = FrameWait()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { (c: CheckedContinuation<Int64, Never>) in
                wait.continuation = c
                wait.id = add({ wait.end($0) }, fail: { [weak self] _ in wait.end(self?.lastFrameNanos ?? 0) })
            }
        } onCancel: {
            DispatchQueue.main.async { [weak self] in
                guard let id = wait.id else { return }
                self?.remove(id)
                wait.end(self?.lastFrameNanos ?? 0)
            }
        }
    }

    /// Suspends until the task is cancelled.
    @MainActor
    func awaitCancellation() async {
        let wait = FrameWait()
        _ = await withTaskCancellationHandler {
            await withCheckedContinuation { (c: CheckedContinuation<Int64, Never>) in
                wait.continuation = c
                if Task.isCancelled { wait.end(0) }
            }
        } onCancel: { DispatchQueue.main.async { wait.end(0) } }
    }

    /// Runs `step` in every frame until it returns something, as Kotlin's `withFrameNanos { }` runs its block: what it writes is composed
    /// and drawn in that same frame. Code after `awaitFrame()` runs once the frame is over. nil: the task was cancelled.
    @MainActor
    public func frames<R>(ending: FrameRunEnding? = nil, _ step: @escaping @MainActor (Int64) -> R?) async -> R? {
        if Task.isCancelled || isCancelled { return nil }
        let run = FrameRun<R>()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { (c: CheckedContinuation<R?, Never>) in
                run.continuation = c
                // The same two closures wait for every frame of the run.
                run.fail = { _ in run.end(nil) }
                run.tick = { [unowned self] nanos in
                    guard run.continuation != nil else { return }
                    // The frame's code has this clock, as a coroutine started in Compose's frame block has it.
                    MainActor.assumeIsolated {
                        if let r = FrameClock.$current.withValue(self, operation: { step(nanos) }) { run.end(r) } else if let tick = run.tick { run.id = add(tick, fail: run.fail) }
                    }
                }
                run.id = add(run.tick!, fail: run.fail)
                ending?.end = { [weak self] in
                    guard run.continuation != nil else { return }
                    if let id = run.id { self?.remove(id) }
                    run.end(nil)
                }
            }
        } onCancel: {
            DispatchQueue.main.async { [weak self] in
                guard let id = run.id else { return }
                self?.remove(id)
                run.end(nil)
            }
        }
    }

    /// Compose's `withFrameNanos { }`: `onFrame` runs in the frame and its result comes back after it. Throws when the task or the
    /// clock is cancelled.
    @MainActor
    public func awaitFrame<R>(_ onFrame: @escaping @MainActor (Int64) -> R) async throws -> R {
        try Task.checkCancellation()
        let wait = FrameThrowingWait<R>()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (c: CheckedContinuation<R, Error>) in
                wait.continuation = c
                wait.id = add({ [unowned self] nanos in
                    MainActor.assumeIsolated { wait.end(.success(FrameClock.$current.withValue(self, operation: { onFrame(nanos) }))) }
                }, fail: { wait.end(.failure($0)) })
            }
        } onCancel: {
            DispatchQueue.main.async { [weak self] in
                if let id = wait.id { self?.remove(id) }
                wait.end(.failure(CancellationError()))
            }
        }
    }

    /// Ends every wait with `cause` and lets nobody wait again (Compose's BroadcastFrameClock.cancel).
    public func cancel(_ cause: Error = CancellationError()) {
        let waiting = lock.withLock {
            guard failureCause == nil else { return awaiters.prefix(0) }
            failureCause = cause
            defer { awaiters.removeAll() }
            return awaiters[...]
        }
        for a in waiting { a.fail?(cause) }
    }

    public func sendFrame(_ nanos: Int64) {
        lastFrameNanos = nanos
        var ready: [Awaiter] = lock.withLock {
            guard !awaiters.isEmpty else { return [] }
            // The two lists take turns, so no frame makes a new one.
            var ready = spare
            spare = []
            swap(&ready, &awaiters)
            return ready
        }
        guard !ready.isEmpty else { return }
        trace("Recomposer:animation") { for f in ready { f.run(nanos) } }
        ready.removeAll(keepingCapacity: true)
        lock.withLock { spare = ready }
    }
}

/// Compose's name for it.
public typealias BroadcastFrameClock = FrameClock

private final class FrameThrowingWait<R>: @unchecked Sendable {
    var id: Int?
    var continuation: CheckedContinuation<R, Error>?
    func end(_ result: Result<R, Error>) {
        nonisolated(unsafe) let result = result
        continuation?.resume(with: result)
        continuation = nil
    }
}

private final class FrameRun<R>: @unchecked Sendable {
    var id: Int?
    var continuation: CheckedContinuation<R?, Never>?
    /// They hold this run, until it ends.
    var tick: ((Int64) -> Void)?, fail: ((Error) -> Void)?
    func end(_ r: R?) { nonisolated(unsafe) let r = r; tick = nil; fail = nil; continuation?.resume(returning: r); continuation = nil }
}

/// Ends a `frames` run before its next frame: the run returns nil. For what takes over from it (Compose cancels the one that ran).
public final class FrameRunEnding {
    public init() {}
    public var end: (() -> Void)?
}

/// One task's wait for a frame, on the main thread: it ends once, with the frame or with the task.
private final class FrameWait: @unchecked Sendable {
    var id: Int?
    var continuation: CheckedContinuation<Int64, Never>?
    func end(_ nanos: Int64) { continuation?.resume(returning: nanos); continuation = nil }
}

/// The tasks of a recomposer's effects (Compose's effectJob and its children): `cancel` cancels them, `join` waits for them.
final class EffectJobs: @unchecked Sendable {
    private let lock = NSLock()
    /// nil: begun, its task not here yet.
    private var tasks: [Int: Task<Void, Never>?] = [:]
    private var last = 0
    private var cancelled = false
    private var emptied: [() -> Void] = []

    var isCancelled: Bool { lock.lock(); defer { lock.unlock() }; return cancelled }
    var isEmpty: Bool { lock.lock(); defer { lock.unlock() }; return tasks.isEmpty }

    func begin() -> Int {
        lock.lock(); defer { lock.unlock() }
        last += 1
        tasks.updateValue(nil, forKey: last)
        return last
    }

    func started(_ id: Int, _ task: Task<Void, Never>) {
        lock.lock()
        if tasks.index(forKey: id) != nil { tasks[id] = .some(task) }
        let cancel = cancelled
        lock.unlock()
        if cancel { task.cancel() }
    }

    func ended(_ id: Int) {
        lock.lock()
        tasks.removeValue(forKey: id)
        let done = tasks.isEmpty ? emptied : []
        if tasks.isEmpty { emptied = [] }
        lock.unlock()
        for f in done { f() }
    }

    func cancel() {
        lock.lock()
        cancelled = true
        let all = tasks.values.compactMap { $0 }
        lock.unlock()
        for t in all { t.cancel() }
    }

    /// Calls `f` when none is left, at once if none is.
    func whenEmpty(_ f: @escaping () -> Void) {
        lock.lock()
        if !tasks.isEmpty { emptied.append(f); lock.unlock(); return }
        lock.unlock()
        f()
    }
}

/// Schedules and runs recomposition for a set of compositions (Compose's Recomposer).
/// Holds compositions weakly; the host owns the root composition, lazy lists own theirs.
public final class Recomposer {
    /// Compose's Recomposer.State.
    public enum State: Comparable { case shutDown, shuttingDown, inactive, idle, pendingWork }

    private var compositions: [WeakComposition] = []
    private var closed = false
    let effects = EffectJobs()
    private var joiners: [Int: CheckedContinuation<Void, Never>] = [:]
    private var lastJoiner = 0
    /// Closed, and still recomposing while effects run.
    private var closing = false
    /// Movable content on its way between compositions.
    let movableStore = MovableContentStore()
    public let frameClock = FrameClock()
    private let frameEndCallbacks = NextFrameEndCallbackQueue()
    /// Host hook: wake the display link. Capture the host weakly.
    public var onFrameRequested: (() -> Void)?
    private var applyHandle: ApplyObserverHandle?
    /// The views that share this recomposer (WindowRecomposer.swift in the UI module).
    package var views: AnyObject?
    /// Runs around each composition's recomposition while views share the recomposer: each one's view is the current one.
    package var around: ((Composition, () -> Void) -> Void)?

    public init() {
        checkForSecondCopy()
        applyHandle = Snapshot.registerApplyObserver { [weak self] changed in
            self?.statesChanged(changed)
        }
        frameClock.onAwaiterAdded = { [weak self] in self?.requestFrame() }
        frameEndCallbacks.onNewAwaiters = { [weak self] in self?.requestFrame() }
        movableStore.onWork = { [weak self] in self?.requestFrame() }
        HotReloader.register(self)
    }

    deinit { movableStore.discardAll() }

    /// Live compositions (for hot reload and tooling).
    var liveCompositions: [Composition] { compositions.compactMap { $0.value } }

    // MARK: Errors

    /// Compose's RecomposerErrorInfo. Errors here never leave a composition half-applied: the failing
    /// pass was abandoned and the composition kept its last applied state, so they are recoverable.
    public struct ErrorInfo {
        public let cause: Error
        public let isRecoverable: Bool
        /// The composables around the error.
        public let composeStackTrace: ComposeStackTrace?
    }

    public private(set) var currentErrors: [ErrorInfo] = []
    /// Called on the main thread for each composition error.
    public var onError: ((Error) -> Void)?

    func recordError(_ error: Error, in composition: Composition, _ composeStackTrace: ComposeStackTrace? = nil) {
        logError("Error was captured in composition.\(composeStackTrace.map { "\n" + $0.description } ?? "")", error)
        // The latest only, as Compose's errorState: a composition that fails on every input would grow a list without end.
        currentErrors = [ErrorInfo(cause: error, isRecoverable: true, composeStackTrace: composeStackTrace)]
        onError?(error)
    }

    public func clearErrors() { currentErrors.removeAll() }

    func register(_ c: Composition) {
        compositions.append(WeakComposition(value: c))
        for o in registrationObservers { o.onCompositionRegistered(c) }
    }

    func unregister(_ c: Composition) {
        compositions.removeAll { $0.value == nil || $0.value === c }
        for o in registrationObservers { o.onCompositionUnregistered(c) }
    }

    private var registrationObservers: [CompositionRegistrationObserver] = []

    func addCompositionRegistrationObserver(_ observer: CompositionRegistrationObserver) -> CompositionObserverHandle {
        registrationObservers.append(observer)
        for c in liveCompositions { observer.onCompositionRegistered(c) }
        return ObserverDisposal { [weak self, weak observer] in self?.registrationObservers.removeAll { $0 === observer } }
    }

    /// Not nil while a batch of changes is handed out: the frame is asked for once, when every scope is marked.
    private var heldRequest: Bool?

    func requestFrame() {
        if Thread.isMainThread {
            if heldRequest != nil { heldRequest = true; return }
            wakeRunner(); onFrameRequested?()
        } else {
            DispatchQueue.main.async { [weak self] in self?.wakeRunner(); self?.onFrameRequested?() }
        }
    }

    // MARK: Compose's own loop

    /// What `runRecomposeAndApplyChanges` waits on while there is nothing to do.
    private var runners: [CheckedContinuation<Void, Never>] = []
    private var compositionFrameClockPaused = false

    private func wakeRunner() {
        guard !runners.isEmpty else { return }
        let waiting = runners
        runners = []
        for c in waiting { c.resume() }
    }

    /// Compose's `runRecomposeAndApplyChanges`, for a host without a frame loop of its own: sends this recomposer's frames and
    /// recomposes until it is shut down or the task is cancelled, paced by `FrameClock.current` where there is one and by about
    /// 60 frames a second otherwise. A host that calls `performRecompose` itself does not run this.
    @MainActor
    public func runRecomposeAndApplyChanges() async {
        let pace = FrameClock.current === frameClock ? nil : FrameClock.current
        while !closed, !Task.isCancelled {
            // A paused clock sends no frames; what is invalid is still composed (Compose).
            let composing = compositions.contains { $0.value?.hasInvalidations == true } || movableStore.hasWork
            let animating = !compositionFrameClockPaused && (frameClock.hasAwaiters || frameEndCallbacks.hasAwaiters)
            if !composing && !animating {
                await withTaskCancellationHandler {
                    await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
                        if closed || Task.isCancelled { c.resume() } else { runners.append(c) }
                    }
                } onCancel: { DispatchQueue.main.async { [weak self] in self?.wakeRunner() } }
                continue
            }
            let nanos: Int64
            if let pace {
                nanos = await pace.awaitFrame()
            } else {
                try? await Task.sleep(nanoseconds: 16_000_000)
                nanos = Int64(DispatchTime.now().uptimeNanoseconds)
            }
            if closed || Task.isCancelled { continue }
            Snapshot.sendApplyNotifications()
            if !compositionFrameClockPaused { frameClock.sendFrame(nanos) }
            performRecompose()
        }
    }

    /// Compose's `pauseCompositionFrameClock`: `runRecomposeAndApplyChanges` sends no frames until resumed; it goes on recomposing.
    public func pauseCompositionFrameClock() { compositionFrameClockPaused = true }

    public func resumeCompositionFrameClock() {
        compositionFrameClockPaused = false
        wakeRunner()
    }

    private func statesChanged(_ ids: Set<ObjectIdentifier>) {
        compositions.removeAll { $0.value == nil }
        let holds = Thread.isMainThread && heldRequest == nil
        if holds { heldRequest = false }
        for w in compositions { w.value?.onStatesChanged(ids) }
        movableStore.statesChanged(ids)
        if holds {
            let asked = heldRequest == true
            heldRequest = nil
            if asked { requestFrame() }         // a host may compose right here (an immediate Molecule)
        }
    }

    public var hasPendingWork: Bool {
        compositions.contains { $0.value?.hasInvalidations == true } || movableStore.hasWork || frameEndCallbacks.hasAwaiters
    }

    public var currentState: State {
        if closed { return .shutDown }
        if hasPendingWork || frameClock.hasAwaiters || Snapshot.isApplyObserverNotificationPending { return .pendingWork }
        return compositions.isEmpty ? .inactive : .idle
    }

    /// Compose's `close`: recomposes on until the effects' tasks have ended, then shuts down.
    public func close() {
        guard !closed, !closing else { return }
        closing = true
        effects.whenEmpty { [weak self] in
            if Thread.isMainThread { self?.shutDown() } else { DispatchQueue.main.async { self?.shutDown() } }
        }
    }

    /// Stops recomposing and cancels the tasks of the effects (Compose's `cancel`).
    public func cancel() {
        effects.cancel()
        shutDown()
    }

    private func shutDown() {
        guard !closed else { return }
        closed = true
        applyHandle = nil
        wakeRunner()
        movableStore.discardAll()
        frameEndCallbacks.cancel()
        let waiting = joiners.values
        joiners = [:]
        for c in waiting { effects.whenEmpty { c.resume() } }
    }

    /// Suspends until the recomposer has shut down and the effects' tasks have ended (Compose's `join`), or the waiting task is cancelled.
    @MainActor
    public func join() async {
        lastJoiner += 1
        let id = lastJoiner
        await withTaskCancellationHandler {
            await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
                if closed { effects.whenEmpty { c.resume() } } else if Task.isCancelled { c.resume() } else { joiners[id] = c }
            }
        } onCancel: {
            DispatchQueue.main.async { [weak self] in self?.joiners.removeValue(forKey: id)?.resume() }
        }
    }

    /// Runs `action` once, when the next frame's recomposition is applied; the frame running now counts
    /// (Compose's `scheduleFrameEndCallback`).
    @discardableResult
    public func scheduleFrameEndCallback(_ action: @escaping () -> Void) -> CancellationHandle {
        frameEndCallbacks.scheduleFrameEndCallback(action)
    }

    /// Suspends until there is no pending recomposition, animation frame or unapplied state write.
    @MainActor
    public func awaitIdle() async {
        while currentState == .pendingWork, !Task.isCancelled {
            if frameClock.hasAwaiters || hasPendingWork {
                _ = await frameClock.awaitFrame()
            } else {
                await Task.yield()
                Snapshot.sendApplyNotifications()
            }
        }
    }

    #if os(Android) || os(Linux) || os(WASI)
    private var frameNumber = 0
    #endif

    #if os(Android) || os(Linux) || os(WASI)
    /// No cap: it ends, since every pass composes another composition (or moves content).
    private func passLimit(_ maxPasses: Int) -> Int { .max }
    private func takeInvalid() -> [Composition] {
        let dirty = compositions.compactMap { $0.value }.filter { $0.hasInvalidations && !$0.isDeactivated && $0.composedInFrame != frameNumber }
        for c in dirty { c.composedInFrame = frameNumber }         // Compose's `alreadyComposed`
        return dirty
    }
    #else
    private func passLimit(_ maxPasses: Int) -> Int { maxPasses }
    private func takeInvalid() -> [Composition] {
        compositions.compactMap { $0.value }.filter { $0.hasInvalidations && !$0.isDeactivated }
    }
    #endif

    /// Applies pending writes and recomposes every invalid composition, parents first
    /// (registration order), repeating while compositions invalidate each other. On Android and Linux, as in Compose, each
    /// composition is composed once: what invalidates it again after that waits for the next frame.
    ///
    /// A host that composes more during layout (lazy items, SubcomposeLayout) passes
    /// `deferMovableContent` and calls `finishMovableContent()` after layout.
    @discardableResult
    public func performRecompose(maxPasses: Int = 8, deferMovableContent: Bool = false) -> Bool {
        guard !closed else { return false }
        frameEndCallbacks.markFrameStarted()
        defer { frameEndCallbacks.markFrameComplete() }
        var didWork = false
        #if os(Android) || os(Linux) || os(WASI)
        frameNumber &+= 1
        #endif
        var passes = 0
        while passes < passLimit(maxPasses) {
            passes += 1
            Snapshot.sendApplyNotifications()
            let dirty = takeInvalid()
            if dirty.isEmpty {
                // Everything that could leave has left: put moved state where it goes (Compose's order).
                if movableStore.insertMoved() { didWork = true; continue }
                break
            }
            trace("Recomposer:recompose") { movableStore.holdingInserts { for c in dirty { if let around { around(c) { c.recompose() } } else { c.recompose() } } } }
            didWork = true
        }
        if !deferMovableContent, finishMovableContent() { didWork = true }
        #if os(Android) || os(Linux) || os(WASI)
        if hasPendingWork { requestFrame() }
        #endif
        return didWork
    }

    /// Movable content has left a place and not arrived, or waits to be composed: the frame isn't over for it.
    public var hasMovableContentInFlight: Bool { movableStore.hasWork }

    /// Ends the frame for movable content: what still waits for state gets it or is composed anew, and state
    /// nobody took is forgotten. Returns true if something was composed. Costs nothing without movable content.
    @discardableResult
    public func finishMovableContent() -> Bool {
        guard !closed else { return false }
        return movableStore.finish()
    }

    /// `performRecompose` with each dirty composition composed on `queue` in parallel and applied on the
    /// main thread (Compose's `runRecomposeConcurrentlyAndApplyChanges`).
    @MainActor
    @discardableResult
    public func performRecomposeConcurrently(on queue: DispatchQueue = .global(qos: .userInitiated),
                                             maxPasses: Int = 8) async -> Bool {
        guard !closed else { return false }
        if around != nil { return performRecompose(maxPasses: maxPasses) }   // each composition is composed with its view current
        frameEndCallbacks.markFrameStarted()
        defer { frameEndCallbacks.markFrameComplete() }
        var didWork = false
        for _ in 0..<maxPasses {
            Snapshot.sendApplyNotifications()
            let dirty = compositions.compactMap { $0.value }.filter { $0.hasInvalidations && !$0.isDeactivated }
            if dirty.isEmpty {
                if movableStore.insertMoved() { didWork = true; continue }
                break
            }
            let boxes = dirty.map { UncheckedBox($0) }
            await withTaskGroup(of: Void.self) { group in
                for b in boxes {
                    group.addTask { @MainActor in _ = await b.value.recomposeConcurrently(on: queue) }
                }
            }
            didWork = true
        }
        if finishMovableContent() { didWork = true }
        return didWork
    }
}

// MARK: - Hot reload (Compose's HotReloader / Live Edit)

/// Re-runs composables after code changes while keeping their state.
///
/// With InjectionIII (or any tool that interposes new function bodies), call
/// `HotReloader.observeInjection()` once at startup: after each injection every composition re-runs
/// every body from its root, skipping disabled, so the new code runs everywhere and remembered state
/// survives (what Android Studio's Live Edit does through `Recomposer.saveStateAndDisposeForHotReload`).
public enum HotReloader {
    private static var recomposers: [WeakRecomposer] = []
    private static var injectionToken: NSObjectProtocol?

    struct WeakRecomposer { weak var value: Recomposer? }

    static func register(_ r: Recomposer) {
        if Thread.isMainThread {
            recomposers.removeAll { $0.value == nil }
            recomposers.append(WeakRecomposer(value: r))
        } else {
            DispatchQueue.main.async { register(r) }
        }
        if Thread.isMainThread { for o in recomposerObservers.values { o(r) } }
    }

    /// For tooling: `observer` hears of every recomposer, the ones there are now first. Main thread.
    private static var recomposerObservers: [Int: (Recomposer) -> Void] = [:]
    private static var lastObserver = 0
    static func observeRecomposers(_ observer: @escaping (Recomposer) -> Void) -> Int {
        lastObserver += 1
        recomposerObservers[lastObserver] = observer
        for r in recomposers { if let r = r.value { observer(r) } }
        return lastObserver
    }
    static func stopObservingRecomposers(_ id: Int) { recomposerObservers[id] = nil }

    static var liveRecomposers: [Recomposer] { recomposers.compactMap { $0.value } }
    static var liveCompositions: [Composition] { liveRecomposers.flatMap { $0.liveCompositions } }

    /// Re-runs every composable body (skipping disabled) and keeps remembered state.
    public static func hotReload() {
        for c in liveCompositions { c.recomposeAllForHotReload() }
    }

    /// Recomposes only the composables whose group key is `key` (Compose's `invalidateGroupsWithKey`).
    /// A `@Composable` function's key is reported in `ComposeCompilerReports` and tracing.
    public static func invalidateGroups(withKey key: Int) {
        for c in liveCompositions { c.invalidateGroups(withKey: key) }
    }

    /// Disposes the state of every root composition and composes its content again (a cold restart
    /// of the UI without restarting the process).
    public static func reset() {
        for c in liveCompositions { c.resetForHotReload() }
    }

    /// Calls `hotReload()` after each InjectionIII injection ("INJECTION_BUNDLE_NOTIFICATION").
    public static func observeInjection() {
        #if !os(WASI)      // no InjectionIII in a browser, and Foundation there has no queue to deliver on
        guard injectionToken == nil else { return }
        injectionToken = NotificationCenter.default.addObserver(
            forName: Notification.Name("INJECTION_BUNDLE_NOTIFICATION"), object: nil, queue: .main) { _ in
            hotReload()
        }
        #endif
    }
}

// Compose's names for the same (HotReloader.kt).

/// Disposes every composition and composes it again, as after a code change that cannot keep state.
public func simulateHotReload(_ context: Any = ()) { HotReloader.reset() }
public func invalidateGroupsWithKey(_ key: Int) { HotReloader.invalidateGroups(withKey: key) }
/// The errors the recomposers hold, each with whether it can be recovered from.
public func getCurrentCompositionErrors() -> [(Error, Bool)] {
    HotReloader.liveRecomposers.flatMap { $0.currentErrors.map { ($0.cause, $0.isRecoverable) } }
}
public func currentCompositionErrors() -> [(Error, Bool)] { getCurrentCompositionErrors() }
public func clearCompositionErrors() { for r in HotReloader.liveRecomposers { r.clearErrors() } }

// MARK: - Live literals

/// Compose's live literals: constants in `@LiveLiterals @Composable` functions become editable at run
/// time. `LiveLiterals.update(key, value)` changes one and recomposes its readers; the keys
/// ("File.swift:offset") are listed by `LiveLiterals.keys`.
public enum LiveLiterals {
    /// nil: use the literal from the source.
    struct Override { let value: Any? }

    private static let lock = NSLock()
    private static var states: [String: MutableState<Override>] = [:]

    /// Keys of the literals read so far.
    public static var keys: [String] {
        lock.lock(); defer { lock.unlock() }
        return states.keys.sorted()
    }

    private static func state(_ key: String) -> MutableState<Override> {
        lock.lock(); defer { lock.unlock() }
        if let s = states[key] { return s }
        let s = MutableState(Override(value: nil), mutationPolicy: neverEqualPolicy())
        states[key] = s
        return s
    }

    /// Replaces the value of a literal; its readers recompose.
    public static func update(_ key: String, _ value: Any) {
        let s = state(key)
        Snapshot.global { s.value = Override(value: value) }
    }

    /// Drops every override: literals go back to their source values.
    public static func resetAll() {
        lock.lock()
        let all = Array(states.values)
        lock.unlock()
        for s in all { Snapshot.global { s.value = Override(value: nil) } }
    }

    static func value<T>(_ key: String, _ source: T) -> T {
        let o = state(key).value.value          // tracked read: an update recomposes the reader
        return (o as? T) ?? source
    }
}

/// What `@LiveLiterals` rewrites each literal to.
public func liveLiteral<T>(_ key: String, _ value: T) -> T { LiveLiterals.value(key, value) }
