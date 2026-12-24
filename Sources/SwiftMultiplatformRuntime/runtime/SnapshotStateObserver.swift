/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif

/// Compose's SnapshotStateObserver: tracks which state objects a block reads, per scope object, and
/// calls back when any of them changes. Custom owners use it the way the UI layer tracks reads made
/// during layout and drawing.
///
/// ```swift
/// let observer = SnapshotStateObserver { DispatchQueue.main.async(execute: $0) }
/// observer.start()
/// observer.observeReads(node, onValueChangedForScope: { $0.requestLayout() }) { node.measure() }
/// ```
/// Observing a scope again replaces its previous reads. Only the innermost `observeReads` sees a
/// read. Callbacks go through `onChangedExecutor`, once per scope per apply.
public final class SnapshotStateObserver {
    private struct ScopeEntry {
        weak var scope: AnyObject?
        var onChanged: (AnyObject) -> Void
        var reads: Set<ObjectIdentifier>
    }

    private let onChangedExecutor: (@escaping () -> Void) -> Void
    private let lock = NSLock()
    private var scopes: [ObjectIdentifier: ScopeEntry] = [:]
    private var scopesByState: [ObjectIdentifier: Set<ObjectIdentifier>] = [:]
    private var handle: ApplyObserverHandle?
    private var paused = 0

    public init(onChangedExecutor: @escaping (@escaping () -> Void) -> Void) {
        self.onChangedExecutor = onChangedExecutor
    }

    deinit { handle?.dispose() }

    /// Starts listening for applied state changes.
    public func start() {
        guard handle == nil else { return }
        handle = Snapshot.registerApplyObserver { [weak self] changed in self?.onApplied(changed) }
    }

    /// Stops listening (recorded reads are kept until cleared).
    public func stop() {
        handle?.dispose()
        handle = nil
    }

    /// Runs `block`, recording its state reads for `scope` (replacing the previous ones).
    public func observeReads<T: AnyObject>(_ scope: T, onValueChangedForScope: @escaping (T) -> Void,
                                           _ block: () -> Void) {
        let sid = ObjectIdentifier(scope)
        var reads = Set<ObjectIdentifier>()
        let before = paused
        paused = 0                      // inside withNoObservations this scope's own reads count again
        defer { paused = before }
        Snapshot.observeReads({ [weak self] state in
            guard let self, self.paused == 0 else { return }
            reads.insert(ObjectIdentifier(state))
        }, block)
        let erased: (AnyObject) -> Void = { onValueChangedForScope($0 as! T) }
        lock.lock()
        if let old = scopes[sid] { unlink(sid, old.reads) }
        scopes[sid] = ScopeEntry(scope: scope, onChanged: erased, reads: reads)
        for r in reads { scopesByState[r, default: []].insert(sid) }
        lock.unlock()
    }

    /// Runs `block` without recording its reads in the enclosing `observeReads`.
    public func withNoObservations(_ block: () -> Void) {
        paused += 1
        defer { paused -= 1 }
        Snapshot.withoutReadObservation(block)
    }

    /// Forgets the reads recorded for `scope`.
    public func clear(_ scope: AnyObject) {
        let sid = ObjectIdentifier(scope)
        lock.lock(); defer { lock.unlock() }
        if let old = scopes.removeValue(forKey: sid) { unlink(sid, old.reads) }
    }

    /// Forgets the reads of every scope matching `predicate` (and of scopes that were deallocated).
    public func clearIf(_ predicate: (AnyObject) -> Bool) {
        lock.lock(); defer { lock.unlock() }
        for (sid, e) in scopes where e.scope.map(predicate) ?? true {
            scopes[sid] = nil
            unlink(sid, e.reads)
        }
    }

    /// Forgets everything.
    public func clear() {
        lock.lock(); defer { lock.unlock() }
        scopes.removeAll()
        scopesByState.removeAll()
    }

    private func unlink(_ sid: ObjectIdentifier, _ reads: Set<ObjectIdentifier>) {
        for r in reads {
            scopesByState[r]?.remove(sid)
            if scopesByState[r]?.isEmpty == true { scopesByState[r] = nil }
        }
    }

    private func onApplied(_ changed: Set<ObjectIdentifier>) {
        lock.lock()
        var hit = Set<ObjectIdentifier>()
        for id in changed { if let s = scopesByState[id] { hit.formUnion(s) } }
        let targets: [(AnyObject, (AnyObject) -> Void)] = hit.compactMap { sid in
            guard let e = scopes[sid], let scope = e.scope else { return nil }
            return (scope, e.onChanged)
        }
        lock.unlock()
        for (scope, f) in targets { onChangedExecutor { f(scope) } }
    }
}
