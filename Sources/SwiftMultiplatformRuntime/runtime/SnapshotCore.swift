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

// MVCC snapshots, ported line for line from Tools/AlgorithmCheck/snapshot_mvcc.py (randomized against a
// copy-on-write reference model). Same design as androidx.compose.runtime.snapshots:
//
//  * every record-backed state object holds a chain of StateRecords (snapshotId, value);
//  * a snapshot reads the record with the highest id that is <= its id and not in its invalid set;
//  * a write copies the readable record into one tagged with the writing snapshot's id;
//  * apply checks each modified state for a concurrent change (record identity) and merges through the
//    state's policy; a conflict fails the whole apply;
//  * nested mutable snapshots apply into their parent by advancing the parent's id;
//  * records that no open snapshot can read are recycled.
//
// Writes outside any snapshot go to the global snapshot and become "applied" (observers notified) when
// the global snapshot advances: on `sendApplyNotifications()` (scheduled on the main queue after a write,
// and called by hosts each frame) or when a new snapshot is taken.

/// Anything whose reads are observed and whose writes invalidate readers.
public protocol StateObject: AnyObject {}

/// One version of a state object's value.
class StateRecord {
    var snapshotId: SnapshotId
    var next: StateRecord?
    /// Counts the writes into this record: a snapshot writes a state again and again in one record.
    var writes = 0
    init(_ snapshotId: SnapshotId) { self.snapshotId = snapshotId }
    /// Copies the value of `other` (same concrete type) into this record.
    func assign(from other: StateRecord) { fatalError("override") }
    /// A new record of the same type holding this record's value.
    func cloned(_ snapshotId: SnapshotId) -> StateRecord { fatalError("override") }
}

final class ValueRecord<T>: StateRecord {
    var value: T
    /// How often a state list was changed in size (Compose's structuralChange): what its iterators and views check.
    var structure = 0
    init(_ snapshotId: SnapshotId, _ value: T) { self.value = value; super.init(snapshotId) }
    override func assign(from other: StateRecord) {
        let other = other as! ValueRecord<T>
        value = other.value
        structure = other.structure
    }
    override func cloned(_ snapshotId: SnapshotId) -> StateRecord {
        let copy = ValueRecord(snapshotId, value)
        copy.structure = structure
        return copy
    }
}

/// A state object whose value lives in snapshot records (MutableState, state list/map/set).
protocol RecordStateObject: StateObject {
    var firstRecord: StateRecord { get }
    /// Called when a snapshot applies a value that was also changed concurrently. Return `current`
    /// to keep the concurrent value, `applied` to take the snapshot's, a new record to merge, or nil
    /// for a conflict.
    func mergeRecords(previous: StateRecord, current: StateRecord, applied: StateRecord) -> StateRecord?
}

/// A state object that can report a version token for dependency validation (derived state).
protocol SnapshotTokenProvider: AnyObject {
    func snapshotToken(in snapshot: Snapshot) -> Int
}

/// Compose's snapshot ids are Long: a new one for every apply would use up an `Int` of 32 bits (WebAssembly). Where `Int` has
/// 64 bits this is `Int`.
#if _pointerBitWidth(_64)
public typealias SnapshotId = Int
#else
public typealias SnapshotId = Int64
#endif

let INVALID_SNAPSHOT: SnapshotId = 0
let PREEXISTING_SNAPSHOT: SnapshotId = 1

// MARK: - Thread-local snapshot state

final class SnapshotThreadState {
    var current: Snapshot?                                   // nil: the global snapshot
    /// The innermost hears of a read. nil: nobody does, not even the snapshot's own observer.
    var readObservers: [((StateObject) -> Void)?] = []
    var writeObservers: [(StateObject) -> Void] = []
    /// The read observers of `Snapshot.observe` in force: they also hear of the states a derived state was made of (the runtime's
    /// own observers follow the derived state alone, as Compose's do).
    var dependencyObservers: [(StateObject) -> Void] = []
    /// Derived states being worked out, one inside another.
    var derivedDepth = 0
    /// Layout or drawing is observing its reads: it doesn't take changes in its middle.
    var holdsNotifications = 0
    /// Inside a calculation that only reads (Compose's `Snapshot.readOnly`).
    var readOnlyDepth = 0
}

enum SnapshotThreadLocal {
    static let main = SnapshotThreadState()
    private static let key = "SwiftMultiplatform.SnapshotThreadState"

    static var state: SnapshotThreadState {
        if onMainThread() { return main }
        let d = Thread.current.threadDictionary
        if let s = d[key] as? SnapshotThreadState { return s }
        let s = SnapshotThreadState()
        d[key] = s
        return s
    }
}

// MARK: - Engine (all mutable state guarded by `lock`)

/// A plain state object's count of writes; the object, to know when the entry is of no use.
struct PlainVersion {
    weak var object: AnyObject?
    var version: Int
}

enum SnapshotEngine {
    /// Recursive so engine helpers can nest. User code runs under it in merge policies, in derived states' equality, and in the
    /// deinit of values that a write or record recycling lets go of.
    static let lock = NSRecursiveLock()
    static var nextId: SnapshotId = 2
    static var open = SnapshotIdSet()
    /// What every open snapshot keeps readable (Compose's pinningTable). A snapshot's place is taken as it is made and given up as it
    /// closes; it holds no reference to the snapshot.
    static var pinningTable = SnapshotDoubleIndexHeap()
    static var global: GlobalSnapshot = makeInitialGlobal()
    /// Writes to non-record state objects (Lifecycle, bridges) since the last global advance.
    static var plainPending: [ObjectIdentifier: StateObject] = [:]
    static var plainVersions: [ObjectIdentifier: PlainVersion] = [:]
    /// The size at which the entries of objects that are gone are dropped.
    static var plainVersionsLimit = 256
    static var applyScheduled = false

    private static func makeInitialGlobal() -> GlobalSnapshot {
        let id = nextId
        nextId += 1
        open.insert(id)
        let g = GlobalSnapshot(id: id, invalid: .empty)
        trackPinning(g)
        return g
    }

    static func trackPinning(_ snap: Snapshot) {
        snap.pinningTrackingHandle = pinningTable.add(min(snap.invalid.lowest(snap.snapshotId), snap.snapshotId))
    }

    static func releasePinning(_ snap: Snapshot) {
        if snap.pinningTrackingHandle >= 0 {
            pinningTable.remove(snap.pinningTrackingHandle)
            snap.pinningTrackingHandle = -1
        }
    }

    @inline(__always)
    static func withLock<R>(_ body: () throws -> R) rethrows -> R {
        lock.lock()
        defer { lock.unlock() }
        return try body()
    }

    static func lowestPinned() -> SnapshotId { pinningTable.lowestOrDefault(.max) }

    // MARK: Records no snapshot can read (Compose's overwriteUnusedRecordsLocked)

    private struct ExtraState { weak var value: AnyObject? }
    /// States that had more than one record to keep when last looked at.
    private static var extraStates: [ObjectIdentifier: ExtraState] = [:]

    /// After an apply: what no open snapshot can read any more lets go of its value.
    static func reclaimRecords(_ changed: [StateObject], checkingEarlier: Bool = false) {
        if changed.isEmpty, !checkingEarlier { return }
        withLock {
            if !extraStates.isEmpty {
                for (id, extra) in extraStates {
                    if let state = extra.value as? RecordStateObject, overwriteUnusedRecords(state) { continue }
                    extraStates[id] = nil
                }
            }
            for case let state as RecordStateObject in changed where overwriteUnusedRecords(state) {
                extraStates[ObjectIdentifier(state)] = ExtraState(value: state)
            }
        }
    }

    /// True if more than one record is left to keep.
    private static func overwriteUnusedRecords(_ state: RecordStateObject) -> Bool {
        let limit = pinningTable.lowestOrDefault(nextId)
        let head = state.firstRecord
        var current: StateRecord? = head
        var source: StateRecord?, valid: StateRecord?
        var retained = 0
        while let record = current {
            if record.snapshotId != INVALID_SNAPSHOT {
                if record.snapshotId >= limit {
                    retained += 1
                } else if let kept = valid {
                    let unused: StateRecord
                    if record.snapshotId < kept.snapshotId { unused = record } else { unused = kept; valid = record }
                    if source == nil { source = youngest(head, from: limit) }
                    unused.snapshotId = INVALID_SNAPSHOT
                    unused.assign(from: source!)
                } else {
                    valid = record
                    retained += 1
                }
            }
            current = record.next
        }
        return retained > 1
    }

    /// The first record at or after `limit`, or the youngest there is.
    private static func youngest(_ head: StateRecord, from limit: SnapshotId) -> StateRecord {
        var current: StateRecord? = head
        var best = head
        while let record = current {
            if record.snapshotId >= limit { return record }
            if best.snapshotId < record.snapshotId { best = record }
            current = record.next
        }
        return best
    }

    // MARK: Records

    @inline(__always)
    static func valid(_ rid: SnapshotId, _ sid: SnapshotId, _ invalid: SnapshotIdSet) -> Bool {
        rid != INVALID_SNAPSHOT && rid <= sid && !invalid.contains(rid)
    }

    static func readable(_ head: StateRecord, _ sid: SnapshotId, _ invalid: SnapshotIdSet) -> StateRecord? {
        var best: StateRecord?
        var r: StateRecord? = head
        while let x = r {
            if valid(x.snapshotId, sid, invalid), best == nil || x.snapshotId > best!.snapshotId { best = x }
            r = x.next
        }
        return best
    }

    /// A record no open snapshot can read: INVALID, or below the lowest pin and shadowed by a newer
    /// record that is also below the pin.
    static func overwritableRecord(_ head: StateRecord) -> StateRecord? {
        let pinned = lowestPinned()
        var newestBelow: StateRecord?
        var r: StateRecord? = head
        while let x = r {
            if x.snapshotId == INVALID_SNAPSHOT { return x }
            if x.snapshotId < pinned, newestBelow == nil || x.snapshotId > newestBelow!.snapshotId { newestBelow = x }
            r = x.next
        }
        r = head
        while let x = r {
            if x.snapshotId < pinned, x !== newestBelow { return x }
            r = x.next
        }
        return nil
    }

    /// Writes `source`'s value into a recycled or new record tagged `sid`.
    static func newRecord(_ head: StateRecord, _ sid: SnapshotId, from source: StateRecord) -> StateRecord {
        if let rec = overwritableRecord(head) {
            rec.assign(from: source)
            rec.snapshotId = sid
            return rec
        }
        let rec = source.cloned(sid)
        rec.next = head.next
        head.next = rec
        return rec
    }

    static func writableRecord(_ state: RecordStateObject, _ snap: MutableSnapshot) -> StateRecord {
        let head = state.firstRecord
        let r = readable(head, snap.snapshotId, snap.invalid)!
        if r.snapshotId == snap.snapshotId { return r }
        let rec = newRecord(head, snap.snapshotId, from: r)
        snap.modified[ObjectIdentifier(state)] = state
        return rec
    }

    // MARK: Snapshot ids

    /// Gives `snap` a fresh id; ids opened meanwhile become invalid for it (Compose's advance()).
    static func advance(_ snap: Snapshot) {
        let prev = snap.snapshotId
        let nid = nextId
        nextId += 1
        snap.previousIds.insert(prev)
        if nid > prev + 1 { snap.invalid.formUnion((prev + 1)..<nid) }
        open.insert(nid)
        snap.snapshotId = nid
    }

    /// Closes the current global id and opens a new one. Returns what the old global modified.
    static func advanceGlobal() -> [StateObject] {
        let old = global
        var changed: [StateObject] = Array(old.modified.values)
        changed.append(contentsOf: plainPending.values)
        plainPending.removeAll()
        open.remove(old.snapshotId)
        releasePinning(old)
        let gid = nextId
        nextId += 1
        open.insert(gid)
        let g = GlobalSnapshot(id: gid, invalid: openBut(gid))
        trackPinning(g)
        global = g
        return changed
    }

    static func openBut(_ id: SnapshotId) -> SnapshotIdSet {
        var ids = open
        ids.remove(id)
        return ids
    }

    static func ownIds(_ snap: Snapshot) -> SnapshotIdSet {
        var ids = snap.previousIds
        ids.insert(snap.snapshotId)
        return ids
    }

    // MARK: Taking snapshots

    /// Tooling (`Snapshot.observeSnapshots`); read under the lock.
    nonisolated(unsafe) private static var snapshotObservers: [(id: Int, observer: SnapshotObserver)] = []
    nonisolated(unsafe) private static var nextObserverId = 0

    static func addObserver(_ observer: SnapshotObserver) -> ApplyObserverHandle {
        let id: Int = withLock {
            nextObserverId += 1
            snapshotObservers.append((nextObserverId, observer))
            hasSnapshotObservers = true
            return nextObserverId
        }
        return ApplyObserverHandle(id: id) { gone in withLock {
            snapshotObservers.removeAll { $0.id == gone }
            hasSnapshotObservers = !snapshotObservers.isEmpty
        } }
    }

    /// Read without the lock, as Compose reads its list: no snapshot pays for observers that are not there.
    nonisolated(unsafe) private static var hasSnapshotObservers = false
    private static var observers: [SnapshotObserver] { hasSnapshotObservers ? withLock { snapshotObservers.map(\.observer) } : [] }

    static func takeSnapshot(parent: Snapshot?, readOnly: Bool, readObserver: ((StateObject) -> Void)?,
                             writeObserver: ((StateObject) -> Void)?) -> Snapshot {
        let observers = observers
        if observers.isEmpty { return makeSnapshot(parent: parent, readOnly: readOnly, readObserver: readObserver, writeObserver: writeObserver) }
        var read = readObserver, write = writeObserver
        let made = observers.map { observer -> SnapshotInstanceObservers? in
            let instance = observer.onPreCreate(parent, readonly: readOnly)
            read = mergeObservers(instance?.readObserver, read)
            write = mergeObservers(instance?.writeObserver, write)
            return instance
        }
        let snapshot = makeSnapshot(parent: parent, readOnly: readOnly, readObserver: read, writeObserver: write)
        for (observer, instance) in zip(observers, made) { observer.onCreated(snapshot, parent, instance) }
        return snapshot
    }

    private static func makeSnapshot(parent: Snapshot?, readOnly: Bool, readObserver: ((StateObject) -> Void)?,
                                     writeObserver: ((StateObject) -> Void)?) -> Snapshot {
        var changed: [StateObject] = []
        let s: Snapshot = withLock {
            let parentSnap = parent ?? global
            if parentSnap.isGlobal {
                changed = advanceGlobal()
                let sid = nextId
                nextId += 1
                let invalid = open                 // includes the global id: its later writes stay invisible
                open.insert(sid)
                let snap: Snapshot = readOnly
                    ? Snapshot(id: sid, invalid: invalid, parent: nil, readObserver: readObserver)
                    : MutableSnapshot(id: sid, invalid: invalid, parent: nil, readObserver: readObserver,
                                      writeObserver: writeObserver)
                global.invalid.insert(sid)
                trackPinning(snap)
                return snap
            }
            precondition(!parentSnap.isDisposed, "snapshot is disposed")
            let sid = nextId
            nextId += 1
            var invalid = parentSnap.invalid
            if sid > parentSnap.snapshotId + 1 { invalid.formUnion((parentSnap.snapshotId + 1)..<sid) }
            open.insert(sid)
            let mergedRead = mergeObservers(readObserver, parentSnap.readObserver)
            let snap: Snapshot
            if readOnly {
                snap = Snapshot(id: sid, invalid: invalid, parent: parentSnap, readObserver: mergedRead)
            } else {
                guard let p = parentSnap as? MutableSnapshot else {
                    preconditionFailure("Cannot take a mutable snapshot inside a read-only snapshot")
                }
                precondition(!p.applied || p.announcing > 0, "snapshot already applied")
                snap = NestedMutableSnapshot(id: sid, invalid: invalid, parent: p, readObserver: mergedRead,
                                             writeObserver: mergeObservers(writeObserver, p.writeObserver))
            }
            // An applied one writes no more, and an id opened for it would never close.
            if let p = parentSnap as? MutableSnapshot, !p.applied { advance(p) }    // parent's later writes stay invisible to the child
            trackPinning(snap)
            if let p = parentSnap as? MutableSnapshot, !p.isGlobal, snap is NestedMutableSnapshot { p.openNested += 1 }
            // A read-only one reads the records too, as does one taken of it: they stay until it is gone.
            if readOnly, let p = (parentSnap as? MutableSnapshot) ?? parentSnap.keptParent, !p.isGlobal, !p.applied {
                p.openNested += 1
                snap.keptParent = p
            }
            return snap
        }
        deliver(changed)
        reclaimRecords(changed)
        return s
    }

    static func mergeObservers(_ a: ((StateObject) -> Void)?, _ b: ((StateObject) -> Void)?) -> ((StateObject) -> Void)? {
        guard let a else { return b }
        guard let b else { return a }
        return { a($0); b($0) }
    }

    // MARK: Apply

    enum Action { case take, drop, merged(StateRecord) }

    static func conflicts(_ snap: MutableSnapshot, _ targetId: SnapshotId, _ targetInvalid: SnapshotIdSet)
        -> [(RecordStateObject, Action, StateRecord)]? {
        let own = ownIds(snap)
        var actions: [(RecordStateObject, Action, StateRecord)] = []
        for st in snap.modified.values {
            let head = st.firstRecord
            guard let applied = readable(head, snap.snapshotId, snap.invalid),
                  let previous = readable(head, snap.snapshotId, snap.invalid.union(own)),
                  let current = readable(head, targetId, targetInvalid) else { continue }
            if applied === previous { continue }
            if current === previous {
                actions.append((st, .take, applied))
                continue
            }
            guard let merged = st.mergeRecords(previous: previous, current: current, applied: applied) else { return nil }
            if merged === applied {
                actions.append((st, .take, applied))
            } else if merged === current {
                actions.append((st, .drop, applied))
            } else {
                actions.append((st, .merged(merged), applied))
            }
        }
        return actions
    }

    /// Every record tagged with one of the snapshot's ids, except a record being taken, becomes INVALID:
    /// otherwise an older own record would surface once those ids close.
    static func releaseOwnRecords(_ snap: MutableSnapshot, _ actions: [(RecordStateObject, Action, StateRecord)]) {
        let own = ownIds(snap)
        var keep = Set<ObjectIdentifier>()
        for (_, action, payload) in actions { if case .take = action { keep.insert(ObjectIdentifier(payload)) } }
        for st in snap.modified.values {
            var r: StateRecord? = st.firstRecord
            while let x = r {
                if own.contains(x.snapshotId) && !keep.contains(ObjectIdentifier(x)) { x.snapshotId = INVALID_SNAPSHOT }
                r = x.next
            }
        }
    }

    static func apply(_ snap: MutableSnapshot) -> SnapshotApplyResult {
        precondition(!snap.isDisposed && !snap.applied, "snapshot already applied or disposed")
        if let nested = snap as? NestedMutableSnapshot { return applyToParent(nested) }
        var changedGlobal: [StateObject] = []
        var changedSnapshot: [StateObject] = []
        let ok: Bool = withLock {
            changedGlobal = advanceGlobal()
            let g = global
            guard let actions = conflicts(snap, g.snapshotId, g.invalid) else { return false }
            releaseOwnRecords(snap, actions)
            snap.removeDropped(actions)
            ownIds(snap).forEach { open.remove($0) }
            releasePinning(snap)
            snap.applied = true
            // A new global that sees the applied ids.
            let old = global
            open.remove(old.snapshotId)
            releasePinning(old)
            let gid = nextId
            nextId += 1
            open.insert(gid)
            let ng = GlobalSnapshot(id: gid, invalid: openBut(gid))
            ng.modified = old.modified
            trackPinning(ng)
            global = ng
            for (st, action, _) in actions {
                if case .merged(let m) = action { _ = newRecord(st.firstRecord, gid, from: m) }
            }
            changedSnapshot = Array(snap.modified.values)
            return true
        }
        guard ok else { return .failure(snap) }
        deliver(changedGlobal)
        deliver(changedSnapshot, snap)
        for observer in observers { observer.onApplied(snap, changedSnapshot) }
        reclaimRecords(changedGlobal + changedSnapshot, checkingEarlier: true)
        return .success
    }

    static func applyToParent(_ snap: NestedMutableSnapshot) -> SnapshotApplyResult {
        let ok: Bool = withLock {
            let p = snap.parentSnapshot
            guard !p.isDisposed, !p.applied else { return false }
            guard let actions = conflicts(snap, p.snapshotId, p.invalid) else { return false }
            releaseOwnRecords(snap, actions)
            snap.removeDropped(actions)
            let own = ownIds(snap)
            advance(p)
            p.previousIds.formUnion(own)
            p.invalid.subtract(own)
            releasePinning(snap)
            snap.applied = true
            closed(snap)
            for (k, v) in snap.modified { p.modified[k] = v }
            for (st, action, _) in actions {
                if case .merged(let m) = action { let r = writableRecord(st, p); r.assign(from: m); r.writes &+= 1 }
            }
            return true
        }
        guard ok else { return .failure(snap) }
        // Compose tells its snapshot observers of a nested apply too.
        for observer in observers { observer.onApplied(snap, Array(snap.modified.values)) }
        return .success
    }

    static func dispose(_ snap: Snapshot) {
        if !snap.isDisposed { for observer in observers { observer.onPreDispose(snap) } }
        withLock {
            if snap.isDisposed { return }
            if let m = snap as? MutableSnapshot, m.applied { snap.isDisposed = true; closed(snap); return }
            // A nested one still reads what this one wrote: its records go when the last of those is gone.
            if let m = snap as? MutableSnapshot, m.openNested > 0 { m.isDisposed = true; m.recordsLeft = true; return }
            abandon(snap)
            closed(snap)
        }
    }

    private static func closed(_ snap: Snapshot) {
        let p: MutableSnapshot
        if let n = snap as? NestedMutableSnapshot, !n.isClosed {
            n.isClosed = true
            p = n.parentSnapshot
        } else if let kept = snap.keptParent {
            snap.keptParent = nil
            p = kept
        } else { return }
        guard !p.isGlobal else { return }
        p.openNested -= 1
        if p.openNested == 0, p.recordsLeft { p.recordsLeft = false; abandon(p); closed(p) }
    }

    private static func abandon(_ snap: Snapshot) {
        do {
            let own = ownIds(snap)
            if let m = snap as? MutableSnapshot {
                for st in m.modified.values {
                    var r: StateRecord? = st.firstRecord
                    while let x = r {
                        if own.contains(x.snapshotId) { x.snapshotId = INVALID_SNAPSHOT }
                        r = x.next
                    }
                }
            }
            own.forEach { open.remove($0) }
            releasePinning(snap)
            snap.isDisposed = true
        }
    }

    // MARK: Notifications

    /// Applies whose observers are running.
    static var announcing = 0
    static var applyObservers: [Int: (Set<ObjectIdentifier>, Snapshot) -> Void] = [:] { didSet { observersInOrder = nil } }
    /// `applyObservers` in the order they came, kept until one comes or goes: every frame of an animation asks for them.
    private static var observersInOrder: [(Set<ObjectIdentifier>, Snapshot) -> Void]?
    static var globalWriteObservers: [Int: (StateObject) -> Void] = [:]
    static var nextObserverID = 0
    static var derivedByDependency: [ObjectIdentifier: [WeakDerived]] = [:]
    /// The derived states of the change being delivered, each with the question whether its readers' value stands (main thread).
    static var changedDerived: [ObjectIdentifier: (() -> Bool)?] = [:]

    /// Runs apply observers (and derived-state propagation) on the main thread.
    static func deliver(_ changedObjects: [StateObject], _ applied: Snapshot? = nil) {
        guard !changedObjects.isEmpty else { return }
        if !Thread.isMainThread {
            withLock { announcing += 1 }        // pending until the observers have run
            DispatchQueue.main.async { deliver(changedObjects, applied); withLock { announcing -= 1 } }
            return
        }
        var changed = Set(changedObjects.map(ObjectIdentifier.init))
        let outer = changedDerived              // an observer may deliver another change
        changedDerived = [:]
        defer { changedDerived = outer }
        var frontier = withLock { derivedByDependency.isEmpty } ? [] : changed
        while !frontier.isEmpty {
            var next = Set<ObjectIdentifier>()
            for id in frontier {
                guard let list = withLock({ derivedByDependency[id] }) else { continue }
                var gone = false
                for w in list {
                    guard let d = w.value else { gone = true; continue }
                    if d.dependencyChanged() {
                        let did = ObjectIdentifier(d)
                        if changed.insert(did).inserted { next.insert(did) }
                    }
                }
                // The list is taken anew: the calculations above may have changed who is in it.
                if gone {
                    withLock {
                        derivedByDependency[id]?.removeAll { $0.value == nil }
                        if derivedByDependency[id]?.isEmpty == true { derivedByDependency[id] = nil }
                    }
                }
            }
            frontier = next
        }
        let observers = withLock {
            announcing += 1
            if let observersInOrder { return observersInOrder }
            let sorted = applyObservers.sorted { $0.key < $1.key }.map(\.value)
            observersInOrder = sorted
            return sorted
        }
        defer { withLock { announcing -= 1 } }
        let snapshot: Snapshot = applied ?? withLock { global }
        // While its observers run, a snapshot just applied can still have nested ones taken of it, as in Compose.
        let mutable = applied as? MutableSnapshot
        mutable?.announcing += 1
        defer { mutable?.announcing -= 1 }
        for f in observers { f(changed, snapshot) }
    }

    static func scheduleApply() {
        let schedule: Bool = withLock {
            if applyScheduled { return false }
            applyScheduled = true
            return true
        }
        if schedule { DispatchQueue.main.async { Snapshot.sendApplyNotifications() } }
        #if os(WASI)
        // A write before the host installed its event loop posted to tasks that never run: this one has them run.
        if !schedule { DispatchQueue.main.runIfNoneHasRun() }
        #endif
    }

    static func notifyWrite(_ state: StateObject, in snap: Snapshot) {
        let ts = SnapshotThreadLocal.state
        precondition(ts.readOnlyDepth == 0, "Cannot modify a state object in a read-only snapshot")
        for f in ts.writeObservers { f(state) }
        if let m = snap as? MutableSnapshot {
            if !m.isGlobal { m.writeCount &+= 1 }       // a taken one is its thread's own
            m.writeObserver?(state)
        }
        if snap.isGlobal {
            let observers = withLock {                  // the global one is everyone's
                global.writeCount &+= 1
                return globalWriteObservers.sorted { $0.key < $1.key }.map(\.value)
            }
            for f in observers { f(state) }
            scheduleApply()
        }
    }

    // MARK: Value access for record-backed states

    static func current() -> Snapshot { SnapshotThreadLocal.state.current ?? withLock { global } }

    static func notifyRead(_ s: StateObject) {
        let ts = SnapshotThreadLocal.state
        if let innermost = ts.readObservers.last {
            guard let innermost else { return }
            innermost(s)
        }
        ts.current?.readObserver?(s)
    }

    /// Whether anyone hears of the reads made here.
    static var isReadObserved: Bool {
        let ts = SnapshotThreadLocal.state
        if let innermost = ts.readObservers.last { return innermost != nil }
        return ts.current?.readObserver != nil
    }

    static func read<T>(_ state: RecordStateObject, as _: T.Type) -> ValueRecord<T> {
        withLock {
            let snap = SnapshotThreadLocal.state.current ?? global
            guard let r = readable(state.firstRecord, snap.snapshotId, snap.invalid) else {
                preconditionFailure("Reading a state that was created after the current snapshot was taken")
            }
            return r as! ValueRecord<T>
        }
    }

    /// Runs `body` on the writable record of the current snapshot, then notifies write observers.
    static func write<T>(_ state: RecordStateObject, as _: T.Type, quiet: Bool = false, _ body: (ValueRecord<T>) -> Void) {
        let snap: Snapshot = withLock {
            let snap = SnapshotThreadLocal.state.current ?? global
            guard let m = snap as? MutableSnapshot else {
                preconditionFailure("Cannot modify a state object in a read-only snapshot")
            }
            precondition(!m.applied && !m.isDisposed, "Cannot write in an applied or disposed snapshot")
            let record = writableRecord(state, m) as! ValueRecord<T>
            body(record)
            record.writes &+= 1
            return snap
        }
        if !quiet { notifyWrite(state, in: snap) }
    }

    static func token(of obj: StateObject, in snap: Snapshot) -> Int {
        if let t = obj as? SnapshotTokenProvider { return t.snapshotToken(in: snap) }
        return withLock {
            if let r = obj as? RecordStateObject, let rec = readable(r.firstRecord, snap.snapshotId, snap.invalid) {
                return (ObjectIdentifier(rec).hashValue &* 31 &+ Int(truncatingIfNeeded: rec.snapshotId)) &* 31 &+ rec.writes
            }
            return (plainVersions[ObjectIdentifier(obj)]?.version ?? 0) &* 31 &+ 7
        }
    }
}

// MARK: - Public snapshot types

public enum SnapshotApplyResult {
    case success
    case failure(Snapshot)

    public var succeeded: Bool { if case .success = self { return true } else { return false } }

    /// Throws when the apply failed (Compose's `check()`).
    public func check() throws {
        if case .failure(let s) = self { throw SnapshotApplyConflictError(snapshot: s) }
    }
}

public struct SnapshotApplyConflictError: Error {
    public let snapshot: Snapshot
}

/// An isolated, consistent view of every state object (Compose's Snapshot). Read-only unless it is a
/// `MutableSnapshot`. Dispose snapshots you take (or apply mutable ones), or they pin old records.
public class Snapshot {
    public internal(set) var snapshotId: SnapshotId
    var invalid: SnapshotIdSet
    var previousIds = SnapshotIdSet()
    let parent: Snapshot?
    let readObserver: ((StateObject) -> Void)?
    public internal(set) var isDisposed = false
    /// For a read-only one: the taken snapshot whose records it reads, which waits for it (`openNested`).
    var keptParent: MutableSnapshot?

    init(id: SnapshotId, invalid: SnapshotIdSet, parent: Snapshot?, readObserver: ((StateObject) -> Void)?) {
        snapshotId = id
        self.invalid = invalid
        self.parent = parent
        self.readObserver = readObserver
    }

    public var readOnly: Bool { true }
    var isGlobal: Bool { false }
    /// This snapshot's place in the pinning table, or -1.
    var pinningTrackingHandle = -1

    /// The outermost snapshot this one was taken from.
    public var root: Snapshot { parent?.root ?? self }

    /// Runs `block` with this snapshot as the current snapshot of this thread.
    public func enter<R>(_ block: () throws -> R) rethrows -> R {
        let ts = SnapshotThreadLocal.state
        let previous = ts.current
        ts.current = isGlobal ? nil : self
        defer { ts.current = previous }
        return try block()
    }

    public func dispose() { SnapshotEngine.dispose(self) }

    /// Makes this snapshot the thread's current one and returns the one that was, for `unsafeLeave`. Prefer `enter`.
    public func unsafeEnter() -> Snapshot? {
        let ts = SnapshotThreadLocal.state
        let previous = ts.current
        ts.current = isGlobal ? nil : self
        return previous
    }

    /// Ends what `unsafeEnter` began, with what it returned.
    public func unsafeLeave(_ previous: Snapshot?) {
        let ts = SnapshotThreadLocal.state
        precondition(isGlobal ? ts.current == nil : ts.current === self, "Cannot leave a snapshot that is not the current one")
        ts.current = previous
    }

    public func takeNestedSnapshot(readObserver: ((StateObject) -> Void)? = nil) -> Snapshot {
        SnapshotEngine.takeSnapshot(parent: self, readOnly: true, readObserver: readObserver, writeObserver: nil)
    }
}

/// A snapshot that can be written and then applied to its parent (or the global state).
public class MutableSnapshot: Snapshot {
    var modified: [ObjectIdentifier: RecordStateObject] = [:]
    var applied = false
    /// Its apply observers are running.
    var announcing = 0
    /// How many writes were made in it (Compose's writeCount).
    var writeCount = 0

    /// What the merge left as the target had it is no change of this snapshot's (Compose removes it from `modified`).
    fileprivate func removeDropped(_ actions: [(RecordStateObject, SnapshotEngine.Action, StateRecord)]) {
        for (state, action, _) in actions { if case .drop = action { modified[ObjectIdentifier(state)] = nil } }
    }
    /// Nested ones that are neither applied nor disposed, and whether this one waits for them to give up its records.
    var openNested = 0, recordsLeft = false
    let writeObserver: ((StateObject) -> Void)?

    init(id: SnapshotId, invalid: SnapshotIdSet, parent: Snapshot?, readObserver: ((StateObject) -> Void)?,
         writeObserver: ((StateObject) -> Void)?) {
        self.writeObserver = writeObserver
        super.init(id: id, invalid: invalid, parent: parent, readObserver: readObserver)
    }

    public override var readOnly: Bool { false }
    public var hasPendingChanges: Bool { SnapshotEngine.withLock { !modified.isEmpty } }
    /// State objects written in this snapshot.
    public var modifiedStates: [StateObject] { SnapshotEngine.withLock { Array(modified.values) } }

    /// Makes this snapshot's writes visible to its parent (or globally), merging with concurrent
    /// changes through each state's mutation policy. On failure nothing is applied; dispose it.
    @discardableResult
    public func apply() -> SnapshotApplyResult { SnapshotEngine.apply(self) }

    public func takeNestedMutableSnapshot(readObserver: ((StateObject) -> Void)? = nil,
                                          writeObserver: ((StateObject) -> Void)? = nil) -> MutableSnapshot {
        SnapshotEngine.takeSnapshot(parent: self, readOnly: false, readObserver: readObserver,
                                    writeObserver: writeObserver) as! MutableSnapshot
    }
}

final class NestedMutableSnapshot: MutableSnapshot {
    var parentSnapshot: MutableSnapshot { parent as! MutableSnapshot }
    var isClosed = false
}

final class GlobalSnapshot: MutableSnapshot {
    init(id: SnapshotId, invalid: SnapshotIdSet) {
        super.init(id: id, invalid: invalid, parent: nil, readObserver: nil, writeObserver: nil)
    }
    override var isGlobal: Bool { true }
    public override func apply() -> SnapshotApplyResult {
        Snapshot.sendApplyNotifications()
        return .success
    }
    public override func dispose() {}
}

/// Unregisters its observer on deinit (or `dispose()`), so an owner that drops it can't leak a callback.
public final class ApplyObserverHandle {
    let id: Int
    private let remove: (Int) -> Void
    private var disposed = false
    init(id: Int, remove: @escaping (Int) -> Void) { self.id = id; self.remove = remove }
    public func dispose() { if !disposed { disposed = true; remove(id) } }
    deinit { dispose() }
}

// MARK: - Static API (Compose's Snapshot.Companion)

public extension Snapshot {
    /// The current thread's snapshot (the global snapshot outside any `enter`).
    static var current: Snapshot { SnapshotEngine.current() }

    /// A read-only snapshot of the current state. Taken inside a snapshot, it is nested in it.
    static func takeSnapshot(readObserver: ((StateObject) -> Void)? = nil) -> Snapshot {
        SnapshotEngine.takeSnapshot(parent: SnapshotThreadLocal.state.current, readOnly: true,
                                    readObserver: readObserver, writeObserver: nil)
    }

    /// A mutable snapshot; writes inside `enter { }` are isolated until `apply()`.
    static func takeMutableSnapshot(readObserver: ((StateObject) -> Void)? = nil,
                                    writeObserver: ((StateObject) -> Void)? = nil) -> MutableSnapshot {
        SnapshotEngine.takeSnapshot(parent: SnapshotThreadLocal.state.current, readOnly: false,
                                    readObserver: readObserver, writeObserver: writeObserver) as! MutableSnapshot
    }

    /// Runs `block` in a new mutable snapshot and applies it. Throws SnapshotApplyConflictError if the
    /// writes conflict with concurrent ones (nothing is applied then).
    static func withMutableSnapshot<R>(_ block: () throws -> R) throws -> R {
        let s = takeMutableSnapshot()
        defer { s.dispose() }
        let result = try s.enter(block)
        try s.apply().check()
        return result
    }

    /// Runs `block` in the global snapshot, even if the thread is inside another snapshot.
    static func global<R>(_ block: () throws -> R) rethrows -> R {
        let ts = SnapshotThreadLocal.state
        let previous = ts.current
        ts.current = nil
        defer { ts.current = previous }
        return try block()
    }

    /// Observes reads and writes made by `block` on this thread, in whatever snapshot is current.
    static func observe<R>(readObserver: ((StateObject) -> Void)? = nil, writeObserver: ((StateObject) -> Void)? = nil,
                           _ block: () throws -> R) rethrows -> R {
        let ts = SnapshotThreadLocal.state
        if let readObserver {
            // Observers around this one go on hearing of the reads.
            if case let outer?? = ts.readObservers.last { ts.readObservers.append { readObserver($0); outer($0) } } else { ts.readObservers.append(readObserver) }
            ts.dependencyObservers.append(readObserver)
        }
        if let writeObserver { ts.writeObservers.append(writeObserver) }
        defer {
            if readObserver != nil { ts.readObservers.removeLast(); ts.dependencyObservers.removeLast() }
            if writeObserver != nil { ts.writeObservers.removeLast() }
        }
        return try block()
    }

    static func pushReadObserver(_ f: @escaping (StateObject) -> Void) { SnapshotThreadLocal.state.readObservers.append(f) }
    static func popReadObserver() { SnapshotThreadLocal.state.readObservers.removeLast() }
    static func pushWriteObserver(_ f: @escaping (StateObject) -> Void) { SnapshotThreadLocal.state.writeObservers.append(f) }
    static func popWriteObserver() { SnapshotThreadLocal.state.writeObservers.removeLast() }

    static func observeReads<R>(_ observer: @escaping (StateObject) -> Void, _ block: () -> R) -> R {
        pushReadObserver(observer)
        defer { popReadObserver() }
        return block()
    }

    /// Runs `block`, which may not write a state.
    static func readOnly<R>(_ block: () throws -> R) rethrows -> R {
        let ts = SnapshotThreadLocal.state
        ts.readOnlyDepth += 1
        defer { ts.readOnlyDepth -= 1 }
        return try block()
    }

    static func withoutReadObservation<R>(_ block: () -> R) -> R {
        SnapshotThreadLocal.state.readObservers.append(nil)
        defer { popReadObserver() }
        return block()
    }

    /// Records a read of `s` for the current observers (state objects call this from their getters).
    static func recordRead(_ s: StateObject) { SnapshotEngine.notifyRead(s) }

    /// Records a write to a plain (non-record) state object. Such objects are global-only: their writes
    /// are not isolated by mutable snapshots (Lifecycle, bridges, Molecule outputs).
    static func recordWrite(_ s: StateObject) {
        SnapshotEngine.withLock {
            let id = ObjectIdentifier(s)
            SnapshotEngine.plainPending[id] = s
            if SnapshotEngine.plainVersions[id]?.object === s {
                SnapshotEngine.plainVersions[id]!.version &+= 1
            } else {
                if SnapshotEngine.plainVersions.count >= SnapshotEngine.plainVersionsLimit {
                    SnapshotEngine.plainVersions = SnapshotEngine.plainVersions.filter { $0.value.object != nil }
                    SnapshotEngine.plainVersionsLimit = max(256, SnapshotEngine.plainVersions.count * 2)
                }
                SnapshotEngine.plainVersions[id] = .init(object: s, version: (SnapshotEngine.plainVersions[id]?.version ?? 0) &+ 1)
            }
        }
        SnapshotEngine.notifyWrite(s, in: SnapshotEngine.withLock { SnapshotEngine.global })
    }

    /// Applies writes made in the global snapshot and notifies apply observers (main thread).
    /// Hosts call this each frame; it is also scheduled on the main queue after any global write.
    static func sendApplyNotifications() {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { sendApplyNotifications() }
            return
        }
        let changed: [StateObject] = SnapshotEngine.withLock {
            SnapshotEngine.applyScheduled = false
            guard !SnapshotEngine.global.modified.isEmpty || !SnapshotEngine.plainPending.isEmpty else { return [] }
            return SnapshotEngine.advanceGlobal()
        }
        SnapshotEngine.deliver(changed)
        SnapshotEngine.reclaimRecords(changed)
    }

    /// True while global writes are waiting for `sendApplyNotifications()`.
    static var isApplyObserverNotificationPending: Bool {
        SnapshotEngine.withLock { SnapshotEngine.announcing > 0 || !SnapshotEngine.global.modified.isEmpty || !SnapshotEngine.plainPending.isEmpty }
    }

    /// Called on the main thread with the identities of the state objects changed by each apply.
    static func registerApplyObserver(_ f: @escaping (Set<ObjectIdentifier>) -> Void) -> ApplyObserverHandle {
        registerApplyObserver { changed, _ in f(changed) }
    }

    /// Compose's form: also with the snapshot that was applied (the global one for writes made outside a snapshot).
    static func registerApplyObserver(_ f: @escaping (Set<ObjectIdentifier>, Snapshot) -> Void) -> ApplyObserverHandle {
        let id: Int = SnapshotEngine.withLock {
            SnapshotEngine.nextObserverID += 1
            SnapshotEngine.applyObservers[SnapshotEngine.nextObserverID] = f
            return SnapshotEngine.nextObserverID
        }
        return ApplyObserverHandle(id: id) { i in SnapshotEngine.withLock { SnapshotEngine.applyObservers[i] = nil } }
    }

    /// Called on the writing thread for every write made in the global snapshot.
    static func registerGlobalWriteObserver(_ f: @escaping (StateObject) -> Void) -> ApplyObserverHandle {
        let id: Int = SnapshotEngine.withLock {
            SnapshotEngine.nextObserverID += 1
            SnapshotEngine.globalWriteObservers[SnapshotEngine.nextObserverID] = f
            return SnapshotEngine.nextObserverID
        }
        return ApplyObserverHandle(id: id) { i in SnapshotEngine.withLock { SnapshotEngine.globalWriteObservers[i] = nil } }
    }

    /// Compose's notifyObjectsInitialized: the global snapshot moves on, so apply observers hear of the writes made so far.
    static func notifyObjectsInitialized() {
        let ts = SnapshotThreadLocal.state
        guard ts.holdsNotifications == 0, ts.readOnlyDepth == 0, onMainThread() else { return }
        guard SnapshotEngine.withLock({ !SnapshotEngine.global.modified.isEmpty || !SnapshotEngine.plainPending.isEmpty }) else { return }
        // The observers are not part of whatever is running here: not of its snapshot, nor of what it observes.
        let observed = ts.readObservers, written = ts.writeObservers, dependencies = ts.dependencyObservers, depth = ts.derivedDepth
        ts.readObservers = []; ts.writeObservers = []; ts.dependencyObservers = []; ts.derivedDepth = 0
        defer { ts.readObservers = observed; ts.writeObservers = written; ts.dependencyObservers = dependencies; ts.derivedDepth = depth }
        global { sendApplyNotifications() }
    }

    /// For layout and drawing: what would be told in the middle of them waits for the next time it is told anyway.
    package static func holdingNotifications<R>(_ block: () throws -> R) rethrows -> R {
        let ts = SnapshotThreadLocal.state
        ts.holdsNotifications += 1
        defer { ts.holdsNotifications -= 1 }
        return try block()
    }

    /// `d`, or one that is gone, is not found by `dependencies` anymore.
    internal static func untrack(_ d: AnyDerivedState, dependencies: Set<ObjectIdentifier>) {
        guard !dependencies.isEmpty else { return }
        SnapshotEngine.withLock {
            for dep in dependencies {
                guard var list = SnapshotEngine.derivedByDependency[dep] else { continue }
                list.removeAll { $0.value == nil || $0.value === d }
                SnapshotEngine.derivedByDependency[dep] = list.isEmpty ? nil : list
            }
        }
    }

    internal static func track(_ d: AnyDerivedState, dependencies: Set<ObjectIdentifier>) {
        let gone = GoneDerivedStates.take()
        SnapshotEngine.withLock {
            for dep in gone {
                SnapshotEngine.derivedByDependency[dep]?.removeAll { $0.value == nil }
                if SnapshotEngine.derivedByDependency[dep]?.isEmpty == true { SnapshotEngine.derivedByDependency[dep] = nil }
            }
            for dep in dependencies {
                var list = SnapshotEngine.derivedByDependency[dep] ?? []
                if !list.contains(where: { $0.value === d }) {
                    list.append(WeakDerived(value: d))
                    SnapshotEngine.derivedByDependency[dep] = list
                }
            }
        }
    }
}

#if os(Android)   // Android only
import Android
private let mainThreadID: pid_t = getpid()
/// On Android the process's first thread is the main thread.
@inline(__always) func onMainThread() -> Bool { gettid() == mainThreadID }
#elseif canImport(Darwin)
@inline(__always) func onMainThread() -> Bool { pthread_main_np() != 0 }
#else
@inline(__always) func onMainThread() -> Bool { Thread.isMainThread }
#endif

/// The states that derived states which are gone were listed under. One can go while the engine's lock is held (an old value that is
/// replaced may have held it), so its deinit only leaves them here, and the next `track` clears their lists.
enum GoneDerivedStates {
    private static let lock = UnfairLock()
    nonisolated(unsafe) private static var states = Set<ObjectIdentifier>()

    static func add(_ listedUnder: Set<ObjectIdentifier>) {
        guard !listedUnder.isEmpty else { return }
        lock.withLock { states.formUnion(listedUnder) }
    }

    static func take() -> Set<ObjectIdentifier> {
        lock.withLock {
            if states.isEmpty { return [] }
            defer { states = [] }
            return states
        }
    }
}
