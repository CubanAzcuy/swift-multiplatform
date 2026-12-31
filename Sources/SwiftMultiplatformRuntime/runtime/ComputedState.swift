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
// Modified for SwiftMultiplatform: ported to Swift from compose.runtime 1.13.1's ComputedState.kt. A composition's scope keeps the value it
// read, as Compose does; the state itself keeps the one its other readers were told about.
#if os(Android) || os(Linux) || os(WASI)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif

/// A state whose value is the result of a calculation, which runs at every read: nothing is cached. See `computedStateOf`.
public final class ComputedState<T>: StateObject, AnyDerivedState, SnapshotTokenProvider, ComposeState {
    private let calculation: () -> T
    private let policy: SnapshotMutationPolicy<T>
    /// What the readers have, and what it was made of. nil: nobody reads it, or they were told of a change and have not read since.
    private var told: T?
    private var dependencies: [StateObject] = []
    /// A reader got another value than `told`: the next change tells everyone.
    private var differs = false
    /// Somebody other than a derived state's calculation has read it. A derived state is only told that it may have changed, and works it
    /// out itself if it has a reader.
    private var direct = false
    var listedUnder = Set<ObjectIdentifier>()

    init(_ policy: SnapshotMutationPolicy<T>, _ calculation: @escaping () -> T) {
        self.policy = policy
        self.calculation = calculation
    }

    deinit { GoneDerivedStates.add(listedUnder) }

    public var value: T {
        // Nobody to tell of a change: straight to the calculation.
        guard SnapshotEngine.isReadObserved else { return Snapshot.readOnly(calculation) }
        Snapshot.recordRead(self)
        let (value, read) = calculate()
        remember(value, read)
        // A scope of a composition is asked, at the next change, whether its own value still stands.
        if let scope = Composer.current?.currentRecomposeScope {
            if scope.computedValues == nil { scope.computedValues = [:] }
            scope.computedValues![ObjectIdentifier(self)] = { self.stillHolds(value) }
        }
        return value
    }

    private func calculate() -> (T, [StateObject]) {
        var seen = Set<ObjectIdentifier>(), read: [StateObject] = []
        let value = Snapshot.observeReads({ if seen.insert(ObjectIdentifier($0)).inserted { read.append($0) } }) {
            Snapshot.readOnly(calculation)
        }
        return (value, read)
    }

    /// A reader has `value`: follow what it was made of.
    private func remember(_ value: T, _ read: [StateObject]) {
        let old = SnapshotEngine.withLock { told }
        let same = old.map { policy.equivalent($0, value) }
        let listed = SnapshotEngine.withLock { () -> Bool in
            dependencies = read
            if SnapshotThreadLocal.state.derivedDepth == 0 { direct = true }
            if same == nil { told = value } else if same == false { differs = true }
            return read.allSatisfy { listedUnder.contains(ObjectIdentifier($0)) }
        }
        // Every read comes here; most are of states it is listed under already.
        if !listed { follow(read.map { ObjectIdentifier($0) }, only: false) }
    }

    /// Compose's isInvalidFor, the other way round. A value that stands goes on being followed.
    private func stillHolds(_ previous: T) -> Bool {
        let (value, read) = calculate()            // in the snapshot of the pass that asks
        guard policy.equivalent(previous, value) else { return false }
        remember(value, read)
        return true
    }

    func dependencyChanged() -> Bool {
        // With no reader since the last change, nothing is calculated.
        guard let old = SnapshotEngine.withLock({ told }) else { return false }
        if !SnapshotEngine.withLock({ direct }) { return true }
        let (value, read) = Snapshot.global { calculate() }
        let same = policy.equivalent(old, value)
        let changed = SnapshotEngine.withLock {
            let changed = !same || differs
            differs = false
            dependencies = read
            if changed { told = nil; direct = false }       // the readers read again, and are followed from then on
            return changed
        }
        follow(read.map { ObjectIdentifier($0) }, only: true)
        return changed
    }

    func snapshotToken(in snapshot: Snapshot) -> Int {
        var h = Hasher()
        for d in SnapshotEngine.withLock({ dependencies }) { h.combine(SnapshotEngine.token(of: d, in: snapshot)) }
        return h.finalize()
    }
}

extension ComputedState: CustomStringConvertible {
    public var description: String {
        let value = Snapshot.withoutReadObservation { Snapshot.readOnly(calculation) }
        return "ComputedState(value=\(value))@\(ObjectIdentifier(self).hashValue)"
    }
}

/// A state whose value is the result of `calculation`. It runs each time the value is read; what reads it runs again only when the result
/// changes, not at every change of the states in it: `computedStateOf { scroll.value > 0 }`.
///
/// Prefer it to `derivedStateOf`, which also caches: that pays only for a calculation that is heavy or read many times between changes.
/// The calculation only reads: no side effects, no writing to states.
public func computedStateOf<T: Equatable>(_ calculation: @escaping () -> T) -> ComputedState<T> {
    ComputedState(structuralEqualityPolicy(), calculation)
}

/// With a policy that says when a new result counts as a change. `neverEqualPolicy` would defeat the purpose.
public func computedStateOf<T>(policy: SnapshotMutationPolicy<T>, _ calculation: @escaping () -> T) -> ComputedState<T> {
    ComputedState(policy, calculation)
}
