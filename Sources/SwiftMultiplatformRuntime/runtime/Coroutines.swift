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

// kotlinx.coroutines vocabulary on Swift concurrency, so Compose code ports line by line.
//
//   Kotlin                                   Swift (SwiftMultiplatform)
//   suspend fun load(): T                    func load() async -> T
//   LaunchedEffect(id) { … }                 LaunchedEffect(id) { _ in … }       (SwiftUI's .task(id:))
//   val job = scope.launch { … }             let job = scope.launch { … }        (job.cancel())
//   scope.launch(Dispatchers.Default) { … }  scope.launch(Dispatchers.Default) { … }
//   withContext(Dispatchers.IO) { … }        await withContext(Dispatchers.IO) { … }
//   delay(300)                               try await delay(300)
//   isActive / ensureActive()                isActive / try ensureActive()
//   flow.collectLatest { … }                 await seq.collectLatest { … }
//
// Effects and `launch` run on the main actor, like Dispatchers.Main in Compose. Blocks passed to
// `withContext(Dispatchers.Default/IO)` are `@Sendable`, so with Swift 6 language mode the compiler
// flags captures of non-Sendable UI state there: those are the threading warnings Kotlin can't give.

/// Where a coroutine runs. `Main` is the main actor; `Default` and `IO` are the global concurrent pool
/// (CPU-bound and blocking work), at the priorities kotlinx gives them.
public struct CoroutineDispatcher: Sendable, Equatable, CustomStringConvertible {
    enum Kind: Sendable { case main, `default`, io, unconfined }
    let kind: Kind
    public var description: String {
        switch kind {
        case .main: return "Dispatchers.Main"
        case .default: return "Dispatchers.Default"
        case .io: return "Dispatchers.IO"
        case .unconfined: return "Dispatchers.Unconfined"
        }
    }
    var priority: TaskPriority {
        switch kind {
        case .main: return .userInitiated
        case .default, .unconfined: return .medium
        case .io: return .utility
        }
    }
}

public enum Dispatchers {
    public static let Main = CoroutineDispatcher(kind: .main)
    public static let Default = CoroutineDispatcher(kind: .default)
    public static let IO = CoroutineDispatcher(kind: .io)
    /// Runs where the caller is (no hop).
    public static let Unconfined = CoroutineDispatcher(kind: .unconfined)
}

/// Kotlin's `withContext(dispatcher) { }`: runs `block` there and returns its result. Cancellation
/// of the calling task cancels the block (it must check `isActive` or await something cancellable).
public func withContext<T: Sendable>(_ dispatcher: CoroutineDispatcher,
                                     _ block: @escaping @Sendable () async throws -> T) async throws -> T {
    switch dispatcher.kind {
    case .unconfined:
        return try await block()
    case .main:
        let task = Task { @MainActor in try await runOnMainExecutor(block) }
        return try await withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }
    case .default, .io:
        let clock = FrameClock.current      // a detached task has no task-locals: the context's frame clock goes along
        let task = Task.detached(priority: dispatcher.priority) { try await FrameClock.$current.withValue(clock) { try await block() } }
        return try await withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }
    }
}

/// Non-throwing `withContext`.
public func withContext<T: Sendable>(_ dispatcher: CoroutineDispatcher,
                                     _ block: @escaping @Sendable () async -> T) async -> T {
    switch dispatcher.kind {
    case .unconfined:
        return await block()
    case .main:
        let task = Task { @MainActor in await runOnMainExecutor(block) }
        return await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
    case .default, .io:
        let clock = FrameClock.current
        let task = Task.detached(priority: dispatcher.priority) { await FrameClock.$current.withValue(clock) { await block() } }
        return await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
    }
}

/// A nonisolated async block hops to the global pool even when called from the main actor (SE-0338).
/// A task executor preference keeps it, and the nonisolated code it calls, on the main thread, which is
/// what `withContext(Dispatchers.Main)` means. Before iOS 18 / macOS 15 only the synchronous start of
/// a nonisolated `block` can't be moved to main at all; annotate UI code `@MainActor` there.
@available(iOS 18, tvOS 18, macOS 15, *)
final class MainQueueTaskExecutor: TaskExecutor, @unchecked Sendable {
    static let shared = MainQueueTaskExecutor()
    func enqueue(_ job: consuming ExecutorJob) {
        let unowned = UnownedJob(job)
        let executor = asUnownedTaskExecutor()
        DispatchQueue.main.async { unowned.runSynchronously(on: executor) }
    }
}

private func runOnMainExecutor<T>(_ block: @escaping @Sendable () async throws -> T) async throws -> T {
    if #available(iOS 18, tvOS 18, macOS 15, *) {
        return try await withTaskExecutorPreference(MainQueueTaskExecutor.shared) { try await block() }
    }
    return try await block()
}

private func runOnMainExecutor<T>(_ block: @escaping @Sendable () async -> T) async -> T {
    if #available(iOS 18, tvOS 18, macOS 15, *) {
        return await withTaskExecutorPreference(MainQueueTaskExecutor.shared) { await block() }
    }
    return await block()
}

/// Kotlin's `delay(ms)`: throws `CancellationError` when the task is cancelled, like Kotlin's
/// CancellationException, so code after it doesn't run in a cancelled effect.
public func delay(_ milliseconds: Int) async throws {
    let milliseconds = min(max(0, milliseconds), Int(clamping: 9_000_000_000_000 as Int64))   // `delay(Int.max)` waits until cancelled, it doesn't overflow
    if let clock = FrameClock.current, clock.isVirtual {
        let end = max(clock.virtualNanos?() ?? 0, clock.lastFrameNanos) + Int64(milliseconds) * 1_000_000
        while await clock.awaitFrame() < end { try Task.checkCancellation() }
        try Task.checkCancellation()
        return
    }
    try await Task.sleep(nanoseconds: UInt64(milliseconds) * 1_000_000)
}

/// Kotlin's `isActive`: false once the surrounding effect or job was cancelled.
public var isActive: Bool { !Task.isCancelled }

/// Kotlin's `ensureActive()`: throws `CancellationError` if cancelled.
public func ensureActive() throws { try Task.checkCancellation() }

/// Kotlin's `Job`: what `launch` returns. `cancel()`, `isActive` (not cancelled: still true once it has finished), `join()`.
public typealias Job = Task<Void, Never>

public extension Task where Success == Void, Failure == Never {
    var isActive: Bool { !isCancelled }
    /// Waits for the job to finish (Kotlin's `join()`).
    func join() async { await value }
}

public extension AsyncSequence where Self: Sendable, Element: Sendable {
    /// Kotlin's `collectLatest`: when a new element arrives while `action` still runs for the previous
    /// one, the previous run is cancelled (search-as-you-type, `snapshotFlow { query }`).
    func collectLatest(_ action: @escaping @MainActor @Sendable (Element) async -> Void) async {
        var current: Task<Void, Never>?
        do {
            for try await element in self {
                current?.cancel()
                await current?.value            // as kotlinx: the cancelled one has ended before the next starts
                current = Task { @MainActor in await action(element) }
            }
        } catch {}
        // The action is the caller's child, as in Kotlin: cancelled with it.
        if Task.isCancelled { current?.cancel() }
        let last = current
        await withTaskCancellationHandler { await last?.value } onCancel: { last?.cancel() }
    }
}

// MARK: - Diagnostics

/// Debug-time warnings for effect and threading mistakes that Compose catches with lint
/// (e.g. `CoroutineCreationDuringComposition`) or that show up as jank. Each distinct message is
/// reported once. Set `handler` to route them (tests, a debug overlay); `isEnabled` is on in DEBUG.
public enum ComposeDiagnostics {
    #if DEBUG
    nonisolated(unsafe) public static var isEnabled = true
    #else
    nonisolated(unsafe) public static var isEnabled = false
    #endif
    nonisolated(unsafe) public static var handler: (String) -> Void = { print("⚠️ SwiftMultiplatform: \($0)") }
    nonisolated(unsafe) private static var reported = Set<String>()
    private static let lock = NSLock()

    public static func warn(_ id: String, _ message: @autoclosure () -> String) {
        guard isEnabled else { return }
        lock.lock()
        let first = reported.insert(id).inserted
        lock.unlock()
        if first { handler(message()) }
    }

    /// Forgets which warnings were shown (tests).
    public static func reset() { lock.lock(); reported.removeAll(); lock.unlock() }
}
