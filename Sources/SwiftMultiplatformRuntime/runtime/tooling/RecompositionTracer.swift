/*
 * Copyright 2026 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift: states and scopes by identity, a stack trace is the call stack's symbols, and it is installed on a recomposer (or on all) instead of following a coroutine context's
#if os(Android) || os(Linux) || os(WASI)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif

/// Connects what a recomposition reads, writes and invalidates with flow ids, so that a trace can show why a scope ran again. Install it
/// with `installTracing()`; while not installed, or while the collector is not enabled, composing does nothing for it.
public final class RecompositionTracer {
    public protocol TraceCollector: AnyObject {
        func beginSection(_ sectionName: String, flowIds: [Int64])
        func endSection()
        func instantEvent(_ sectionName: String, stackTrace: [String], id: Int, flowIds: [Int64])
        func isEnabled() -> Bool
    }

    private let collector: TraceCollector

    public init(_ collector: TraceCollector) { self.collector = collector }

    /// Follows the recomposer, or with none given every recomposer there is and that comes. Cancel to stop.
    /// With no recomposer, call this and `cancel()` on the main thread.
    public func installTracing(_ recomposer: Recomposer? = nil) -> CancellationHandle {
        precondition(recomposer != nil || onMainThread(), "installTracing() without a recomposer is main-thread only")
        let observer = RecompositionFlowObserver(collector)
        var handles: [CompositionObserverHandle] = []
        var installed: Int?
        if let recomposer {
            handles.append(recomposer.observe(observer))
        } else {
            installed = HotReloader.observeRecomposers { handles.append($0.observe(observer)) }
        }
        let snapshots = Snapshot.observeSnapshots(observer)
        let writes = Snapshot.registerGlobalWriteObserver { [weak observer] in observer?.onStateWrite($0) }
        return OneShotCancellationHandle {
            if let installed { HotReloader.stopObservingRecomposers(installed) }
            handles.forEach { $0.dispose() }
            snapshots.dispose()
            writes.dispose()
            observer.close()
        }
    }
}

private final class RecompositionFlowObserver: CompositionObserver, CompositionRegistrationObserver, SnapshotObserver {
    private final class ScopeData {
        var invalidationIds: [Int64] = []
        var readFlowIds: [ObjectIdentifier?: Int64] = [:]
        var writeFlowIds: [ObjectIdentifier: Int64] = [:]
        var enterFlowId: Int64 = -1
        func valid(_ id: Int64?) -> Int64? { id.flatMap { $0 > enterFlowId ? $0 : nil } }
    }

    private let collector: RecompositionTracer.TraceCollector
    private let lock = UnfairLock()
    /// One count for the process, as in Compose: ids of two installations don't join each other's events.
    private static let flowLock = UnfairLock()
    nonisolated(unsafe) private static var lastFlowId: Int64 = 0      // under flowLock
    private var compositionHandles: [ObjectIdentifier: CompositionObserverHandle] = [:]
    private var scopeMetadata: [ObjectIdentifier: ScopeData] = [:]
    private var readsToScopes: [ObjectIdentifier: [ObjectIdentifier: ScopeData]] = [:]
    /// Under the lock. The state goes with its last reader.
    private func removeReader(_ id: ObjectIdentifier, of state: ObjectIdentifier) {
        readsToScopes[state]?[id] = nil
        if readsToScopes[state]?.isEmpty == true { readsToScopes[state] = nil }
    }
    private var invalidatedScopeStack: [ObjectIdentifier] = []

    init(_ collector: RecompositionTracer.TraceCollector) { self.collector = collector }

    private func nextFlowId() -> Int64 {
        Self.flowLock.withLock { Self.lastFlowId += 1; return Self.lastFlowId }
    }

    func onCompositionRegistered(_ composition: any ObservableComposition) {
        let handle = composition.setObserver(self)
        lock.withLock { compositionHandles[ObjectIdentifier(composition)] = handle }
    }
    func onCompositionUnregistered(_ composition: any ObservableComposition) {
        lock.withLock { compositionHandles[ObjectIdentifier(composition)] = nil }
    }
    func onPreCreate(_ parent: Snapshot?, readonly: Bool) -> SnapshotInstanceObservers? {
        SnapshotInstanceObservers(writeObserver: { [weak self] in self?.onStateWrite($0) })
    }
    func onBeginComposition(_ composition: any ObservableComposition) {}
    func onEndComposition(_ composition: any ObservableComposition) {}

    func onScopeEnter(_ scope: RecomposeScope) {
        guard collector.isEnabled() else { return }
        let id = ObjectIdentifier(scope)
        let ids: [Int64]? = lock.withLock {
            guard let data = scopeMetadata[id] else { return nil }
            data.enterFlowId = Self.flowLock.withLock { Self.lastFlowId }
            guard !data.invalidationIds.isEmpty else { return nil }
            invalidatedScopeStack.append(id)
            defer { data.invalidationIds = [] }
            return data.invalidationIds
        }
        if let ids { collector.beginSection("Recompose group", flowIds: ids) }
    }

    func onReadInScope(_ scope: RecomposeScope, _ value: AnyObject) {
        guard collector.isEnabled() else { return }
        let id = ObjectIdentifier(scope), state = ObjectIdentifier(value)
        let flowId: Int64 = lock.withLock {
            let data = scopeMetadata[id] ?? ScopeData()
            scopeMetadata[id] = data
            let flowId = data.valid(data.readFlowIds[state]) ?? nextFlowId()
            data.readFlowIds[state] = flowId
            readsToScopes[state, default: [:]][id] = data
            return flowId
        }
        collector.instantEvent("State read of \(describe(value))", stackTrace: stackTrace(), id: state.hashValue, flowIds: [flowId])
    }

    func onStateWrite(_ value: StateObject) {
        guard collector.isEnabled() else { return }
        let state = ObjectIdentifier(value)
        let flows: [Int64] = lock.withLock {
            (readsToScopes[state] ?? [:]).values.map { data in
                let flowId = data.valid(data.writeFlowIds[state]) ?? nextFlowId()
                data.writeFlowIds[state] = flowId
                return flowId
            }
        }
        if !flows.isEmpty { collector.instantEvent("State write of \(describe(value))", stackTrace: stackTrace(), id: state.hashValue, flowIds: flows) }
    }

    func onScopeExit(_ scope: RecomposeScope) {
        guard collector.isEnabled() else { return }
        let id = ObjectIdentifier(scope)
        let ends: Bool = lock.withLock {
            if let data = scopeMetadata[id] {
                for (state, flowId) in data.readFlowIds where data.valid(flowId) == nil {
                    data.readFlowIds[state] = nil
                    if let state { removeReader(id, of: state) }
                }
                data.writeFlowIds = data.writeFlowIds.filter { data.valid($0.value) != nil }
            }
            guard invalidatedScopeStack.last == id else { return false }
            invalidatedScopeStack.removeLast()
            return true
        }
        if ends { collector.endSection() }
    }

    func onScopeInvalidated(_ scope: RecomposeScope, _ value: Any?) {
        guard collector.isEnabled() else { return }
        let id = ObjectIdentifier(scope)
        let direct: Int64? = lock.withLock {
            guard let state = value as? ObjectIdentifier else {
                let data = scopeMetadata[id] ?? ScopeData()
                scopeMetadata[id] = data
                let flowId = data.valid(data.readFlowIds[nil]) ?? nextFlowId()
                data.readFlowIds[nil] = flowId
                data.invalidationIds.append(flowId)
                return flowId
            }
            guard let data = scopeMetadata[id] else { return nil }
            for flowId in [data.valid(data.readFlowIds[state]), data.valid(data.writeFlowIds[state])] {
                if let flowId, !data.invalidationIds.contains(flowId) { data.invalidationIds.append(flowId) }
            }
            removeReader(id, of: state)
            return nil
        }
        if let direct { collector.instantEvent("Direct invalidation", stackTrace: stackTrace(), id: 0, flowIds: [direct]) }
    }

    func onScopeDisposed(_ scope: RecomposeScope) {
        let id = ObjectIdentifier(scope)
        lock.withLock {
            guard let data = scopeMetadata.removeValue(forKey: id) else { return }
            for case let state? in data.readFlowIds.keys { removeReader(id, of: state) }
        }
    }

    func close() {
        let handles: [CompositionObserverHandle] = lock.withLock {
            defer { compositionHandles = [:]; scopeMetadata = [:]; readsToScopes = [:] }
            return Array(compositionHandles.values)
        }
        handles.forEach { $0.dispose() }
    }

    private func describe(_ value: AnyObject) -> String { Snapshot.withoutReadObservation { String(describing: value) } }

    /// The call stack without the tracer's own frames.
    private func stackTrace() -> [String] {
        #if os(WASI)
        return []       // no call stack to read in WebAssembly
        #elseif os(Android) || os(Linux)
        let frames = callStackSymbols()
        // The frames up to the tracer's last one are its own; where names are missing, its few stay at the top.
        let own = frames.prefix(8).lastIndex { $0.contains("RecompositionFlowObserver") } ?? -1
        return Array(frames[(own + 1)...])
        #else
        return Array(Thread.callStackSymbols.drop { $0.contains("RecompositionFlowObserver") })
        #endif
    }
}
