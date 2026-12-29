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

/// Compose's SnapshotStateObserver: tracks which state objects a block reads, per scope object, and
/// calls back when any of them changes. Custom owners use it the way the UI layer tracks reads made
/// during layout and drawing.
///
/// ```swift
/// let observer = SnapshotStateObserver { DispatchQueue.main.async(execute: $0) }
/// observer.start()
/// observer.observeReads(node, onValueChangedForScope: { $0.requestLayout() }) { node.measure() }
/// ```
/// Observing a scope again with the same callback replaces its previous reads; a scope observed with another callback keeps both, as in
/// Compose. "The same callback" is one written in the same place (Compose goes by instance, which a Swift closure has none of: two made
/// at one place with other captured values are one here, and the newest is called). Only the innermost `observeReads` sees a
/// read. Callbacks go through `onChangedExecutor`, once per scope per apply.
public final class SnapshotStateObserver {
    private struct ScopeEntry {
        // Android and Linux hold a scope until it is cleared, as Compose does. Apple's systems let it go with its last owner.
        #if os(Android) || os(Linux) || os(WASI)
        var scope: AnyObject?
        #else
        weak var scope: AnyObject?
        #endif
        var onChanged: (AnyObject) -> Void
        var reads: Set<ObjectIdentifier>
        /// The derived and computed states among them: a change reaches the observer through them, so they live as long as the reads.
        let derived: [StateObject]
    }

    /// A scope and its callback's code (Compose's ObservedScopeMap is per callback).
    private struct Key: Hashable {
        let scope: ObjectIdentifier
        let code: UInt
    }

    private let onChangedExecutor: (@escaping () -> Void) -> Void
    private let lock = NSLock()
    private var scopes: [Key: ScopeEntry] = [:]
    private var scopesByState: [ObjectIdentifier: Set<Key>] = [:]
    /// The callbacks seen so far: an owner has a few.
    private var codes: [UInt] = []
    private var handle: ApplyObserverHandle?
    private var paused = 0
    /// The blocks that run now, on any thread. A change that arrives while one runs counts for what it has read by then, as in Compose.
    private final class Running { let key: Key; var reads = Set<ObjectIdentifier>(); var isStale = false; init(_ key: Key) { self.key = key } }
    private var running: [Running] = []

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
        let code = withUnsafeBytes(of: onValueChangedForScope) { closureCode($0.baseAddress!) }
        let key = Key(scope: ObjectIdentifier(scope), code: code)
        let now = Running(key)
        var derived: [StateObject] = []
        lock.lock(); running.append(now); lock.unlock()
        let before = paused
        paused = 0                      // inside withNoObservations this scope's own reads count again
        defer { paused = before }
        Snapshot.observeReads({ [weak self] state in
            guard let self, self.paused == 0 else { return }
            self.lock.lock()
            let isNew = now.reads.insert(ObjectIdentifier(state)).inserted
            self.lock.unlock()
            if isNew, state is AnyDerivedState { derived.append(state) }
        }, block)
        let erased: (AnyObject) -> Void = { onValueChangedForScope($0 as! T) }
        lock.lock()
        running.removeAll { $0 === now }
        let reads = now.reads, isStale = now.isStale
        if !codes.contains(code) { codes.append(code) }
        // Only the difference is linked: most observations read what they read last time.
        let old = scopes[key]?.reads ?? []
        if old != reads {
            unlink(key, old.subtracting(reads))
            for r in reads.subtracting(old) { scopesByState[r, default: []].insert(key) }
        }
        scopes[key] = ScopeEntry(scope: scope, onChanged: erased, reads: reads, derived: derived)
        lock.unlock()
        if isStale { onChangedExecutor { erased(scope) } }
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
        for code in codes {
            let key = Key(scope: sid, code: code)
            if let old = scopes.removeValue(forKey: key) { unlink(key, old.reads) }
        }
    }

    /// Forgets the reads of every scope matching `predicate` (and of scopes that were deallocated).
    public func clearIf(_ predicate: (AnyObject) -> Bool) {
        lock.lock(); defer { lock.unlock() }
        for (key, e) in scopes where e.scope.map(predicate) ?? true {
            scopes[key] = nil
            unlink(key, e.reads)
        }
    }

    /// Forgets everything.
    public func clear() {
        lock.lock(); defer { lock.unlock() }
        scopes.removeAll()
        scopesByState.removeAll()
    }

    private func unlink(_ key: Key, _ reads: Set<ObjectIdentifier>) {
        for r in reads {
            scopesByState[r]?.remove(key)
            if scopesByState[r]?.isEmpty == true { scopesByState[r] = nil }
        }
    }

    private func onApplied(_ changed: Set<ObjectIdentifier>) {
        lock.lock()
        var hit = Set<Key>()
        for id in changed { if let s = scopesByState[id] { hit.formUnion(s) } }
        // A scope that is being observed again hears of it once, when its block is done.
        for r in running {
            let was = hit.remove(r.key) != nil
            if was || !r.reads.isDisjoint(with: changed) { r.isStale = true }
        }
        let targets: [(AnyObject, (AnyObject) -> Void)] = hit.compactMap { key in
            guard let e = scopes[key] else { return nil }
            guard let scope = e.scope else { scopes[key] = nil; unlink(key, e.reads); return nil }     // it is gone (Apple)
            return (scope, e.onChanged)
        }
        lock.unlock()
        for (scope, f) in targets { onChangedExecutor { f(scope) } }
    }
}
