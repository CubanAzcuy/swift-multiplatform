#if os(WASI)
// WebAssembly (wasm32-unknown-wasip1) has one thread and no libdispatch. The runtime only uses Dispatch to
// hop to the main thread, to wait a frame, and to name a queue for concurrent recomposition. Here "the main
// queue" is the main actor: its blocks are run by tasks of whatever executor Swift Concurrency has (the
// cooperative one under WasmKit, JavaScriptKit's JavaScriptEventLoop in a browser), in the order of
// `WasiMainQueue` (WasiDispatchCore.swift). A browser needs that executor installed before the first block:
// what is posted before runs only when something is posted after, or `runIfNoneHasRun` is called.
public struct DispatchQoS: Sendable {
    public enum QoSClass: Sendable { case background, utility, `default`, userInitiated, userInteractive, unspecified }
}

public final class DispatchQueue: @unchecked Sendable {
    public static let main = DispatchQueue()
    /// There is one thread, so every queue is the main one, and they share its order.
    public static func global(qos: DispatchQoS.QoSClass = .default) -> DispatchQueue { main }
    public init(label: String = "") {}

    nonisolated(unsafe) private static let order = WasiMainQueue(now: { DispatchTime.now().uptimeNanoseconds }) { sleep, job in
        nonisolated(unsafe) let job = job
        // Detached: a block of Dispatch takes neither the priority nor the task locals of who posts it.
        Task.detached(priority: .userInitiated) { @MainActor in
            if sleep > 0 { try? await Task.sleep(nanoseconds: sleep) }
            job()
        }
    }

    public func async(execute work: @escaping () -> Void) {
        Self.order.async(work)
    }
    /// For a host, or what waits for a block of its own: runs what was posted before there was an executor. Does nothing
    /// once a block has run. Not in Dispatch.
    public func runIfNoneHasRun() { Self.order.runIfNoneHasRun() }
    public func asyncAfter(deadline: DispatchTime, execute work: @escaping () -> Void) {
        Self.order.asyncAfter(deadline: deadline.uptimeNanoseconds, work)
    }
    /// Runs `work` at once, ahead of the blocks that wait (there is no thread to stop until they are done).
    public func sync<T>(execute work: () throws -> T) rethrows -> T { try work() }
}
#endif
