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

// State objects on top of the MVCC engine (SnapshotCore.swift). Every value lives in snapshot records,
// so reads inside `Snapshot.enter { }` see that snapshot's isolated view, and writes from any thread are
// safe (they are applied and observed on the main thread).

// MARK: - Policies

/// Decides whether a write is a change, and how to merge concurrent writes on apply
/// (Compose's SnapshotMutationPolicy). `merge(previous, current, applied)` returns the merged value,
/// or nil for a conflict.
public struct SnapshotMutationPolicy<T> {
    public let equivalent: (T, T) -> Bool
    public let merge: ((T, T, T) -> T?)?
    public init(equivalent: @escaping (T, T) -> Bool, merge: ((T, T, T) -> T?)? = nil) {
        self.equivalent = equivalent
        self.merge = merge
    }
}

public func structuralEqualityPolicy<T: Equatable>() -> SnapshotMutationPolicy<T> { .init { structurallyEqual($0, $1) } }
/// Kotlin's equals: a number that is none equals another that is none.
func structurallyEqual<T: Equatable>(_ a: T, _ b: T) -> Bool {
    if a == b { return true }
    guard a != a, b != b else { return false }
    return T.self is any FloatingPoint.Type || T.self is any OptionalNumber.Type
}
protocol OptionalNumber {}
extension Optional: OptionalNumber where Wrapped: FloatingPoint {}
/// For values without an equality of their own: the same object is the same value, anything else is new.
func sameObject<T>() -> (T, T) -> Bool {
    // In code generic over `T` this is picked also for a type that has an equality when it runs: that is asked for then.
    guard T.self is AnyClass || (T.self as? any _AnyOptional.Type)?._wrapsClass == true else { return { a, b in a is any Equatable && areEqual(a, b) } }
    return { areEqual($0, $1) }
}
public func referentialEqualityPolicy<T: AnyObject>() -> SnapshotMutationPolicy<T> { .init { $0 === $1 } }
public func neverEqualPolicy<T>() -> SnapshotMutationPolicy<T> { .init { _, _ in false } }

/// Read-only state (Compose's `State<T>`): `MutableState`, `DerivedState`, `Lifecycle` and others conform.
/// Named ComposeState so files importing both SwiftUI and SwiftMultiplatform keep `@State` unambiguous.
public protocol ComposeState<Value>: AnyObject {
    associatedtype Value
    var value: Value { get }
}

extension SnapshotEngine {
    /// Reads the value of the record visible to the current snapshot (under the engine lock).
    static func readValue<T>(_ state: RecordStateObject, as _: T.Type) -> T {
        withLock {
            let snap = SnapshotThreadLocal.state.current ?? global
            guard let r = readable(state.firstRecord, snap.snapshotId, snap.invalid) else {
                preconditionFailure("Reading a state object that was created inside a snapshot that was disposed")
            }
            return unsafeDowncast(r, to: ValueRecord<T>.self).value   // a state's records are all of its own T: read without a cast
        }
    }
}

// MARK: - MutableState

public final class MutableState<T>: RecordStateObject, ComposeState {
    let firstRecord: StateRecord
    public let policy: SnapshotMutationPolicy<T>

    public init(_ value: T, mutationPolicy: SnapshotMutationPolicy<T>) {
        firstRecord = ValueRecord(PREEXISTING_SNAPSHOT, value)
        policy = mutationPolicy
    }

    public convenience init(_ value: T, policy: @escaping (T, T) -> Bool) {
        self.init(value, mutationPolicy: SnapshotMutationPolicy(equivalent: policy))
    }

    public var value: T {
        get {
            Snapshot.recordRead(self)
            return SnapshotEngine.readValue(self, as: T.self)
        }
        set {
            if policy.equivalent(SnapshotEngine.readValue(self, as: T.self), newValue) { return }
            SnapshotEngine.write(self, as: T.self) { $0.value = newValue }
        }
    }

    /// Read without subscribing the current scope.
    public var untrackedValue: T { SnapshotEngine.readValue(self, as: T.self) }

    func mergeRecords(previous: StateRecord, current: StateRecord, applied: StateRecord) -> StateRecord? {
        let p = previous as! ValueRecord<T>, c = current as! ValueRecord<T>, a = applied as! ValueRecord<T>
        if policy.equivalent(c.value, a.value) { return current }
        guard let merged = policy.merge?(p.value, c.value, a.value) else { return nil }
        return ValueRecord(INVALID_SNAPSHOT, merged)
    }
}

/// Structural equality policy: writing an equal value notifies nobody.
public func mutableStateOf<T: Equatable>(_ value: T) -> MutableState<T> {
    MutableState(value, mutationPolicy: structuralEqualityPolicy())
}

/// Values without an equality of their own: every write notifies, unless it is the same object again.
public func mutableStateOf<T>(_ value: T) -> MutableState<T> {
    MutableState(value, mutationPolicy: SnapshotMutationPolicy(equivalent: sameObject()))
}

public func mutableStateOf<T>(_ value: T, policy: SnapshotMutationPolicy<T>) -> MutableState<T> {
    MutableState(value, mutationPolicy: policy)
}

extension MutableState: CustomStringConvertible {
    /// Without telling read observers, as Compose's toString.
    public var description: String { "MutableState(value=\(untrackedValue))@\(ObjectIdentifier(self).hashValue)" }
}

// MARK: - Derived state

protocol AnyDerivedState: AnyObject {
    /// Recompute after a dependency changed (global snapshot); true if the value changed.
    func dependencyChanged() -> Bool
    /// The states it is listed under (`follow`); under the engine's lock.
    var listedUnder: Set<ObjectIdentifier> { get set }
}

extension AnyDerivedState {
    /// Lists it under the states it was made of, whose changes lead to it. `only`: under no others.
    func follow(_ states: [ObjectIdentifier], only: Bool) {
        let ids = Set(states)
        // Only what changed: listing under a state searches all that are listed there.
        // All under the lock (it is recursive): another thread calculating it must not come between the list and the listing.
        SnapshotEngine.withLock {
            let added = ids.subtracting(listedUnder)
            let left = only ? listedUnder.subtracting(ids) : []
            if only { listedUnder = ids } else { listedUnder.formUnion(added) }
            Snapshot.untrack(self, dependencies: left)
            Snapshot.track(self, dependencies: added)
        }
    }
}

/// A derived state among the states another was made of: its own are reported too.
private protocol NestedDependencies: AnyObject {
    func reportNested(snapshotHeard: Bool)
}

struct WeakDerived { weak var value: AnyDerivedState? }
/// A weak reference that a `@Sendable` callback carries back to the main thread; only read it there.
package struct WeakMainRef<T: AnyObject>: @unchecked Sendable {
    package private(set) weak var value: T?
    package init(_ value: T) { self.value = value }
}

private var derivedTokenCounter = 0

/// Compose's DerivedState: cached, recomputed only when a dependency's record changes. Validity is
/// checked per snapshot by comparing dependency record tokens, so a snapshot that modified a dependency
/// gets its own value while everyone else keeps the cache.
public final class DerivedState<T>: StateObject, AnyDerivedState, NestedDependencies, SnapshotTokenProvider, ComposeState {
    private struct Cache {
        let value: T
        let deps: [(object: StateObject, token: Int)]
    }

    private let calculation: () -> T
    private let isEqual: (T, T) -> Bool
    /// Made with a policy: a new result that is equivalent to the last one leaves the last one, as Compose does.
    private var keepsEquivalent = false
    private var cache: Cache?                       // valid in the global snapshot when deps match
    var listedUnder = Set<ObjectIdentifier>()
    /// The value the readers have. nil: nobody reads it.
    private var told: T?
    /// Counts the cached values; `toldVersion` is the one the readers have.
    private var version = 0, toldVersion = -1
    /// A reader got another value than `told`: the next change tells everyone.
    private var differs = false

    init(_ calculation: @escaping () -> T, isEqual: @escaping (T, T) -> Bool) {
        self.calculation = calculation
        self.isEqual = isEqual
    }

    deinit { GoneDerivedStates.add(listedUnder) }

    private func depsValid(_ c: Cache, _ snap: Snapshot) -> Bool {
        c.deps.allSatisfy { SnapshotEngine.token(of: $0.object, in: snap) == $0.token }
    }

    convenience init(policy: SnapshotMutationPolicy<T>, _ calculation: @escaping () -> T) {
        self.init(calculation, isEqual: policy.equivalent)
        keepsEquivalent = true
    }

    private func compute(_ snap: Snapshot) -> Cache {
        var seen = Set<ObjectIdentifier>()
        var objects: [StateObject] = []
        let ts = SnapshotThreadLocal.state
        ts.derivedDepth += 1
        defer { ts.derivedDepth -= 1 }
        var v = Snapshot.observeReads({ obj in
            if seen.insert(ObjectIdentifier(obj)).inserted { objects.append(obj) }
        }, calculation)
        if keepsEquivalent, let old = SnapshotEngine.withLock({ cache?.value }), isEqual(old, v) { v = old }
        return Cache(value: v, deps: objects.map { ($0, SnapshotEngine.token(of: $0, in: snap)) })
    }

    private func store(_ c: Cache) {
        SnapshotEngine.withLock { cache = c; version &+= 1 }
        follow(c, only: true)
    }

    private func follow(_ c: Cache, only: Bool) { follow(c.deps.map { ObjectIdentifier($0.object) }, only: only) }

    public var value: T {
        Snapshot.recordRead(self)
        let snap = Snapshot.current
        if let c = SnapshotEngine.withLock({ cache }), depsValid(c, snap) {
            hand(c.value, cached: true)
            reportDependencies(c, snapshotHeard: false)
            return c.value
        }
        let fresh = compute(snap)
        reportDependencies(fresh, snapshotHeard: true)
        // Cache when this value is also the global one (the snapshot didn't modify any dependency).
        let global = SnapshotEngine.withLock { SnapshotEngine.global }
        if snap.isGlobal || fresh.deps.allSatisfy({ SnapshotEngine.token(of: $0.object, in: global) == $0.token }) {
            store(fresh)
            hand(fresh.value, cached: true)
        } else {
            // Not the value everybody has, so not kept; but its reader has to hear of what it was made of. (A composition
            // that wrote one of them before reading is otherwise never told of another change.)
            if SnapshotEngine.isReadObserved { follow(fresh, only: false) }
            hand(fresh.value, cached: false)
        }
        if SnapshotThreadLocal.state.derivedDepth == 0 { Snapshot.notifyObjectsInitialized() }
        return fresh.value
    }

    /// Compose reports the states a derived state was made of to the read observers, also when nothing is calculated. Only those
    /// the app registered: the runtime's own follow the derived state. Nothing is done while there are none.
    private func reportDependencies(_ c: Cache, snapshotHeard: Bool) {
        let ts = SnapshotThreadLocal.state
        let snapshot = snapshotHeard ? nil : ts.current?.readObserver
        guard snapshot != nil || !ts.dependencyObservers.isEmpty else { return }
        if case .some(.none) = ts.readObservers.last { return }          // withoutReadObservation
        for d in c.deps {
            for f in ts.dependencyObservers { f(d.object) }
            snapshot?(d.object)
            (d.object as? NestedDependencies)?.reportNested(snapshotHeard: snapshotHeard)
        }
    }

    func reportNested(snapshotHeard: Bool) {
        if let c = SnapshotEngine.withLock({ cache }) { reportDependencies(c, snapshotHeard: snapshotHeard) }
    }

    /// Remembers what a reader was given, so that it hears of a change that somebody else looked at first.
    private func hand(_ value: T, cached: Bool) {
        guard SnapshotEngine.isReadObserved else { return }
        SnapshotEngine.withLock {
            if told == nil { told = value; toldVersion = cached ? version : -1; return }
            if cached && toldVersion == version { return }
            if !isEqual(told!, value) { differs = true } else if cached { toldVersion = version }
        }
    }

    func dependencyChanged() -> Bool {
        guard let old = SnapshotEngine.withLock({ told }) else { return false }   // nobody reads it: stay lazy
        let global = SnapshotEngine.withLock { SnapshotEngine.global }
        var now = SnapshotEngine.withLock { cache }
        if now.map({ depsValid($0, global) }) != true {
            let fresh = Snapshot.global { compute(global) }
            store(fresh)
            now = fresh
        }
        let (changed, everyReaderHadOld) = SnapshotEngine.withLock {
            defer { differs = false; told = now!.value; toldVersion = version }
            return (differs || toldVersion != version && !isEqual(old, now!.value), !differs)
        }
        if changed { noteChange(from: everyReaderHadOld ? old : nil) }
        return changed
    }

    /// For the scopes this change reaches (RecomposeScope.invalidate): whether `old`, which they have, is the value again when
    /// recomposition comes to them. nil: not every reader had it. Made only on a change, so that reading costs nothing.
    private func noteChange(from old: T?) {
        let id = ObjectIdentifier(self)
        guard let old else { SnapshotEngine.changedDerived[id] = .some(nil); return }
        guard SnapshotEngine.changedDerived[id] == nil else { return }
        SnapshotEngine.changedDerived[id] = .some({ [weak self] in
            guard let self else { return false }
            return isEqual(old, Snapshot.withoutReadObservation { self.value })
        })
    }

    func snapshotToken(in snap: Snapshot) -> Int {
        guard let c = SnapshotEngine.withLock({ cache }), depsValid(c, snap) else {
            return SnapshotEngine.withLock { derivedTokenCounter += 1; return -derivedTokenCounter }
        }
        var h = Hasher()
        for d in c.deps { h.combine(d.token) }
        return h.finalize()
    }
}

public func derivedStateOf<T: Equatable>(_ calculation: @escaping () -> T) -> DerivedState<T> {
    DerivedState(calculation, isEqual: structurallyEqual)
}

public func derivedStateOf<T>(_ calculation: @escaping () -> T) -> DerivedState<T> {
    DerivedState(calculation, isEqual: sameObject())
}

public func derivedStateOf<T>(policy: SnapshotMutationPolicy<T>, _ calculation: @escaping () -> T) -> DerivedState<T> {
    DerivedState(policy: policy, calculation)
}

extension DerivedState: CustomStringConvertible {
    public var description: String {
        let c = SnapshotEngine.withLock { cache }
        let shown = c.flatMap { depsValid($0, Snapshot.current) ? "\($0.value)" : nil } ?? "<Not calculated>"
        return "DerivedState(value=\(shown))@\(ObjectIdentifier(self).hashValue)"
    }
}

// MARK: - State list

/// Observable array (Compose's SnapshotStateList). Reads subscribe, mutations notify. Snapshot-isolated
/// like MutableState (the array is copy-on-write, so record copies are cheap). Concurrent changes to the
/// same list in two snapshots conflict on apply.
/// Passed as a parameter it compares by identity, so children skip unless they read it.
public final class SnapshotStateList<Element>: RecordStateObject, RandomAccessCollection, MutableCollection {
    let firstRecord: StateRecord

    public init(_ elements: [Element] = []) { firstRecord = ValueRecord(PREEXISTING_SNAPSHOT, elements) }

    var current: [Element] { SnapshotEngine.readValue(self, as: [Element].self) }
    func mutate(structural: Bool = true, _ f: (inout [Element]) -> Void) {
        SnapshotEngine.write(self, as: [Element].self) { f(&$0.value); if structural { $0.structure &+= 1 } }
    }

    func mergeRecords(previous: StateRecord, current: StateRecord, applied: StateRecord) -> StateRecord? { nil }

    public var startIndex: Int { 0 }
    public var endIndex: Int {
        Snapshot.recordRead(self)
        return current.count
    }

    public subscript(position: Int) -> Element {
        get {
            Snapshot.recordRead(self)
            return current[position]
        }
        set { if !areEqual(current[position], newValue) { mutate(structural: false) { $0[position] = newValue } } }
    }

    public var values: [Element] {
        Snapshot.recordRead(self)
        return current
    }
    /// One read for the whole loop, over the list as it was when the loop began.
    public func makeIterator() -> IndexingIterator<[Element]> { values.makeIterator() }

    public func append(_ e: Element) { mutate { $0.append(e) } }
    public func insert(_ e: Element, at i: Int) { mutate { $0.insert(e, at: i) } }
    @discardableResult
    public func remove(at i: Int) -> Element {
        var removed: Element!
        mutate { removed = $0.remove(at: i) }
        return removed
    }
    public func removeAll() { mutate { $0.removeAll() } }
    public func replaceAll(_ elements: [Element]) { mutate { $0 = elements } }
    public func move(from: Int, to: Int) { mutate { let e = $0.remove(at: from); $0.insert(e, at: to) } }
    public func append<S: Sequence>(contentsOf s: S) where S.Element == Element { let new = Array(s); if !new.isEmpty { mutate { $0.append(contentsOf: new) } } }
    public func addAll<S: Sequence>(_ s: S) where S.Element == Element { append(contentsOf: s) }
    public func removeAll(where shouldRemove: (Element) -> Bool) {
        update { $0.filter { !shouldRemove($0) } }
    }
    /// The app's code runs outside the engine's lock, so again when the list was changed meanwhile.
    func update(structural: Bool = true, _ change: ([Element]) -> [Element]) {
        while true {
            let (before, token) = SnapshotEngine.withLock { (current, SnapshotEngine.token(of: self, in: SnapshotEngine.current())) }
            let new = change(before)
            if new.count == before.count, zip(new, before).allSatisfy({ areEqual($0, $1) }) { return }
            let unchanged = SnapshotEngine.withLock {
                guard token == SnapshotEngine.token(of: self, in: SnapshotEngine.current()) else { return false }
                SnapshotEngine.write(self, as: [Element].self, quiet: true) { $0.value = new; if structural { $0.structure &+= 1 } }
                return true
            }
            if unchanged { SnapshotEngine.notifyWrite(self, in: SnapshotEngine.current()); return }
        }
    }
    public func removeSubrange(_ r: Range<Int>) { if !r.isEmpty { mutate { $0.removeSubrange(r) } } }
    public func swapAt(_ i: Int, _ j: Int) { mutate(structural: false) { $0.swapAt(i, j) } }
    public func sort(by areInIncreasingOrder: (Element, Element) -> Bool) {
        update(structural: false) { $0.sorted(by: areInIncreasingOrder) }
    }
    /// Replaces the element at `i` and returns the one that was there.
    @discardableResult public func set(_ i: Int, _ e: Element) -> Element {
        let old = current[i]
        self[i] = e
        return old
    }
    public func toList() -> [Element] { values }
}

extension SnapshotStateList: CustomStringConvertible {
    public var description: String { "SnapshotStateList(value=\(current))@\(ObjectIdentifier(self).hashValue)" }
}

public extension SnapshotStateList where Element: Hashable {
    /// Keeps only the elements that are in `elements`.
    @discardableResult func retainAll<S: Sequence>(_ elements: S) -> Bool where S.Element == Element {
        let kept = Set(elements), before = current
        guard before.contains(where: { !kept.contains($0) }) else { return false }
        removeAll { !kept.contains($0) }
        return true
    }
}

public func mutableStateListOf<T>(_ elements: T...) -> SnapshotStateList<T> {
    SnapshotStateList(elements)
}

public extension Sequence {
    func toMutableStateList() -> SnapshotStateList<Element> { SnapshotStateList(Array(self)) }
    /// A state map of pairs; of two with the same key the later one stays.
    func toMutableStateMap<K: Hashable, V>() -> SnapshotStateMap<K, V> where Element == (K, V) {
        SnapshotStateMap(Dictionary(self.map { $0 }, uniquingKeysWith: { _, b in b }))
    }
}

public extension Dictionary {
    func toMutableStateMap() -> SnapshotStateMap<Key, Value> { SnapshotStateMap(self) }
}

// MARK: - State map / set

/// Observable dictionary (Compose's SnapshotStateMap), snapshot-isolated.
public final class SnapshotStateMap<Key: Hashable, Value>: RecordStateObject, SnapshotStateMapViews, Sequence {
    let firstRecord: StateRecord
    public init(_ entries: [Key: Value] = [:]) { firstRecord = ValueRecord(PREEXISTING_SNAPSHOT, entries) }

    private var current: [Key: Value] { SnapshotEngine.readValue(self, as: [Key: Value].self) }
    private func mutate(_ f: (inout [Key: Value]) -> Void) { SnapshotEngine.write(self, as: [Key: Value].self) { f(&$0.value) } }
    func mergeRecords(previous: StateRecord, current: StateRecord, applied: StateRecord) -> StateRecord? { nil }

    public subscript(key: Key) -> Value? {
        get { Snapshot.recordRead(self); return current[key] }
        set {
            if let newValue { if let old = current[key], unchanged(old, newValue) { return } }
            else if current[key] == nil { return }
            mutate { $0[key] = newValue }
        }
    }
    /// As Kotlin's persistent map: the same object, or an equal value, changes nothing.
    private func unchanged(_ a: Value, _ b: Value) -> Bool {
        if Value.self is AnyClass { return (a as AnyObject) === (b as AnyObject) }
        return areEqual(a, b)
    }
    public func containsKey(_ key: Key) -> Bool { Snapshot.recordRead(self); return current[key] != nil }
    /// Sets the value and returns the one before.
    @discardableResult public func put(_ key: Key, _ value: Value) -> Value? {
        let old = current[key]
        self[key] = value
        return old
    }
    public var count: Int { Snapshot.recordRead(self); return current.count }
    public var isEmpty: Bool { count == 0 }
    /// Over the map as it was when the loop began.
    public func makeIterator() -> Dictionary<Key, Value>.Iterator { entries.makeIterator() }
    /// The value of `key`, or the one `defaultValue` makes, which is put in.
    public func getOrPut(_ key: Key, _ defaultValue: () -> Value) -> Value {
        if let v = self[key] { return v }
        let v = defaultValue()
        self[key] = v
        return v
    }
    public var keys: [Key] { Snapshot.recordRead(self); return Array(current.keys) }
    public var values: [Value] { Snapshot.recordRead(self); return Array(current.values) }
    public var entries: [Key: Value] { Snapshot.recordRead(self); return current }
    @discardableResult
    public func removeValue(forKey key: Key) -> Value? {
        guard current[key] != nil else { return nil }
        var removed: Value?
        mutate { removed = $0.removeValue(forKey: key) }
        return removed
    }
    public func removeAll() { if !current.isEmpty { mutate { $0.removeAll() } } }
    fileprivate func removeKeys(_ matches: (Key, Value) -> Bool) -> Bool {
        while true {   // again when somebody wrote in between, as the list does
            let (before, token) = SnapshotEngine.withLock { (current, SnapshotEngine.token(of: self, in: SnapshotEngine.current())) }
            let gone = before.filter { matches($0.key, $0.value) }.map(\.key)
            if gone.isEmpty { return false }
            let done = SnapshotEngine.withLock {
                guard token == SnapshotEngine.token(of: self, in: SnapshotEngine.current()) else { return false }
                SnapshotEngine.write(self, as: [Key: Value].self, quiet: true) { for key in gone { $0.value[key] = nil } }
                return true
            }
            if done { SnapshotEngine.notifyWrite(self, in: SnapshotEngine.current()); return true }
        }
    }
    public func putAll(_ other: [Key: Value]) {
        let now = current
        if other.allSatisfy({ e in now[e.key].map { unchanged($0, e.value) } ?? false }) { return }
        mutate { $0.merge(other) { _, new in new } }
    }
}

public extension SnapshotStateMap where Value: Equatable {
    func containsValue(_ value: Value) -> Bool { let all: [Value] = values; return all.contains(value) }
}

extension SnapshotStateMap: CustomStringConvertible {
    public var description: String { "SnapshotStateMap(value=\(current))@\(ObjectIdentifier(self).hashValue)" }
}

// MARK: Views

/// Compose's `keys`, `values` and `entries` of a state map are views that remove through to the map. Ours are also arrays and a
/// dictionary under those names (above), which are what is taken where nothing says otherwise; a view is what `map.keys.remove(k)`,
/// `map.entries.removeAll(…)`, `map.values.clear()` or a declared type get. They are a protocol's so that both can have the name.
public protocol SnapshotStateMapViews: AnyObject {
    associatedtype Key: Hashable
    associatedtype Value
}

public extension SnapshotStateMapViews {
    var keys: SnapshotStateMapKeys<Key, Value> { SnapshotStateMapKeys(map: self as! SnapshotStateMap<Key, Value>) }
    var values: SnapshotStateMapValues<Key, Value> { SnapshotStateMapValues(map: self as! SnapshotStateMap<Key, Value>) }
    var entries: SnapshotStateMapEntries<Key, Value> { SnapshotStateMapEntries(map: self as! SnapshotStateMap<Key, Value>) }
}

/// Over a view as it was when the loop began; `remove()` takes the element last handed out from the map.
public final class SnapshotStateMapIterator<Key: Hashable, Value, Element>: IteratorProtocol {
    private let map: SnapshotStateMap<Key, Value>
    private var rest: Dictionary<Key, Value>.Iterator
    private let element: (Key, Value) -> Element
    private var last: Key?

    fileprivate init(_ map: SnapshotStateMap<Key, Value>, _ element: @escaping (Key, Value) -> Element) {
        self.map = map
        let all: [Key: Value] = map.entries
        rest = all.makeIterator()
        self.element = element
    }

    public func next() -> Element? {
        guard let e = rest.next() else { return nil }
        last = e.key
        return element(e.key, e.value)
    }

    public func remove() {
        guard let key = last else { preconditionFailure("remove() before next()") }
        last = nil
        map.removeValue(forKey: key)
    }
}

public struct SnapshotStateMapKeys<Key: Hashable, Value>: Sequence {
    public let map: SnapshotStateMap<Key, Value>
    public var count: Int { map.count }
    public var isEmpty: Bool { map.isEmpty }
    public func makeIterator() -> SnapshotStateMapIterator<Key, Value, Key> { SnapshotStateMapIterator(map) { k, _ in k } }
    public func contains(_ key: Key) -> Bool { map.containsKey(key) }
    public func containsAll<S: Sequence>(_ keys: S) -> Bool where S.Element == Key { keys.allSatisfy(contains) }
    @discardableResult public func remove(_ key: Key) -> Bool { map.removeKeys { k, _ in k == key } }
    @discardableResult public func removeAll<S: Sequence>(_ keys: S) -> Bool where S.Element == Key {
        let gone = Set(keys)
        return map.removeKeys { k, _ in gone.contains(k) }
    }
    @discardableResult public func removeAll(where matches: (Key) -> Bool) -> Bool { map.removeKeys { k, _ in matches(k) } }
    @discardableResult public func retainAll<S: Sequence>(_ keys: S) -> Bool where S.Element == Key {
        let kept = Set(keys)
        return map.removeKeys { k, _ in !kept.contains(k) }
    }
    public func clear() { map.removeAll() }
}

public struct SnapshotStateMapValues<Key: Hashable, Value>: Sequence {
    public let map: SnapshotStateMap<Key, Value>
    public var count: Int { map.count }
    public var isEmpty: Bool { map.isEmpty }
    public func makeIterator() -> SnapshotStateMapIterator<Key, Value, Value> { SnapshotStateMapIterator(map) { _, v in v } }
    @discardableResult public func removeAll(where matches: (Value) -> Bool) -> Bool { map.removeKeys { _, v in matches(v) } }
    public func clear() { map.removeAll() }
}

public extension SnapshotStateMapValues where Value: Equatable {
    func contains(_ value: Value) -> Bool { map.containsValue(value) }
    /// Removes the first entry that has `value`, as Compose does.
    @discardableResult func remove(_ value: Value) -> Bool {
        let all: [Key: Value] = map.entries
        guard let key = all.first(where: { $0.value == value })?.key else { return false }
        return map.removeValue(forKey: key) != nil
    }
    @discardableResult func removeAll<S: Sequence>(_ values: S) -> Bool where S.Element == Value {
        let gone = Array(values)
        return removeAll(where: { gone.contains($0) })
    }
    @discardableResult func retainAll<S: Sequence>(_ values: S) -> Bool where S.Element == Value {
        let kept = Array(values)
        return removeAll(where: { !kept.contains($0) })
    }
}

public struct SnapshotStateMapEntries<Key: Hashable, Value>: Sequence {
    public typealias Element = (key: Key, value: Value)
    public let map: SnapshotStateMap<Key, Value>
    public var count: Int { map.count }
    public var isEmpty: Bool { map.isEmpty }
    public func makeIterator() -> SnapshotStateMapIterator<Key, Value, Element> { SnapshotStateMapIterator(map) { ($0, $1) } }
    @discardableResult public func removeAll(where matches: (Element) -> Bool) -> Bool { map.removeKeys { matches(($0, $1)) } }
    public func clear() { map.removeAll() }
}

public extension SnapshotStateMapEntries where Value: Equatable {
    @discardableResult func remove(_ entry: Element) -> Bool { map.removeKeys { $0 == entry.key && $1 == entry.value } }
    @discardableResult func removeAll<S: Sequence>(_ entries: S) -> Bool where S.Element == Element {
        let gone = Dictionary(entries.map { ($0.key, $0.value) }, uniquingKeysWith: { a, _ in a })
        return map.removeKeys { gone[$0] == $1 }
    }
    @discardableResult func retainAll<S: Sequence>(_ entries: S) -> Bool where S.Element == Element {
        let kept = Dictionary(entries.map { ($0.key, $0.value) }, uniquingKeysWith: { a, _ in a })
        return map.removeKeys { kept[$0] != $1 }
    }
}

public func mutableStateMapOf<K: Hashable, V>(_ pairs: (K, V)...) -> SnapshotStateMap<K, V> {
    SnapshotStateMap(Dictionary(pairs, uniquingKeysWith: { _, b in b }))
}

/// Observable set, snapshot-isolated.
public final class SnapshotStateSet<Element: Hashable>: RecordStateObject, Sequence {
    let firstRecord: StateRecord
    public init(_ elements: Set<Element> = []) { firstRecord = ValueRecord(PREEXISTING_SNAPSHOT, OrderedElements(elements)) }
    /// Keeps the order of the array (the first of equal members).
    public init(_ elements: [Element]) { firstRecord = ValueRecord(PREEXISTING_SNAPSHOT, OrderedElements(elements)) }

    private var current: OrderedElements<Element> { SnapshotEngine.readValue(self, as: OrderedElements<Element>.self) }
    private func mutate(_ f: (inout OrderedElements<Element>) -> Void) {
        SnapshotEngine.write(self, as: OrderedElements<Element>.self) { f(&$0.value) }
    }
    private func read() -> OrderedElements<Element> { Snapshot.recordRead(self); return current }
    func mergeRecords(previous: StateRecord, current: StateRecord, applied: StateRecord) -> StateRecord? {
        nil                 // as in Compose: two snapshots that changed one set conflict, also with the same change
    }

    public func contains(_ e: Element) -> Bool { read().contains(e) }
    public var count: Int { read().count }
    /// The members without their order. Made at each call: loop over the set itself where the order or the cost matters.
    public var elements: Set<Element> { Set(read().array) }

    /// In the order the members were inserted, over the set as it was when the loop began.
    public struct Iterator: IteratorProtocol {
        fileprivate var members: OrderedElements<Element>.Iterator
        public mutating func next() -> Element? { members.next() }
    }
    public func makeIterator() -> Iterator { Iterator(members: read().makeIterator()) }
    public var underestimatedCount: Int { read().count }
    /// The members in the order they were inserted, for what saves them.
    var orderedElements: [Element] { read().array }

    @discardableResult public func insert(_ e: Element) -> Bool {
        guard !current.contains(e) else { return false }
        var added = false         // another thread may have inserted it since: said again under the lock
        mutate { added = !$0.contains(e); $0.insert(e) }
        return added
    }
    @discardableResult public func remove(_ e: Element) -> Element? {
        guard current.contains(e) else { return nil }
        var r: Element?
        mutate { r = $0.remove(e) }
        return r
    }
    public func toggle(_ e: Element) { mutate { if $0.remove(e) == nil { $0.insert(e) } } }
    public func removeAll() { if !current.isEmpty { mutate { $0 = OrderedElements() } } }
    public var isEmpty: Bool { count == 0 }
    public func toSet() -> Set<Element> { elements }
    public func containsAll<S: Sequence>(_ s: S) -> Bool where S.Element == Element {
        let set = read()
        return s.allSatisfy { set.contains($0) }
    }
    @discardableResult public func addAll<S: Sequence>(_ s: S) -> Bool where S.Element == Element {
        let have = current, new = s.filter { !have.contains($0) }
        guard !new.isEmpty else { return false }
        mutate { for e in new { $0.insert(e) } }
        return true
    }
    @discardableResult public func removeAll<S: Sequence>(_ s: S) -> Bool where S.Element == Element {
        let have = current, gone = s.filter { have.contains($0) }
        guard !gone.isEmpty else { return false }
        mutate { for e in gone { $0.remove(e) } }
        return true
    }
    @discardableResult public func retainAll<S: Sequence>(_ s: S) -> Bool where S.Element == Element {
        let kept = Set(s), gone = current.array.filter { !kept.contains($0) }
        guard !gone.isEmpty else { return false }
        mutate { for e in gone { $0.remove(e) } }
        return true
    }
}

extension SnapshotStateSet: CustomStringConvertible {
    public var description: String { "SnapshotStateSet(value=\(current.array))@\(ObjectIdentifier(self).hashValue)" }
}

/// In the order of the arguments, as Compose's.
public func mutableStateSetOf<T: Hashable>(_ elements: T...) -> SnapshotStateSet<T> { SnapshotStateSet(elements) }

/// The value of a state set (Compose's PersistentOrderedSet, as far as a state set needs it): each member's place in an array, in
/// the order they were inserted. A removed one leaves a hole; the array is packed when half of it is holes. Copied on write.
struct OrderedElements<Element: Hashable>: Sequence {
    private var places: [Element: Int] = [:]
    private var slots: [Element?] = []

    init() {}
    init<S: Sequence>(_ elements: S) where S.Element == Element { for e in elements { insert(e) } }

    var count: Int { places.count }
    var isEmpty: Bool { places.isEmpty }
    func contains(_ e: Element) -> Bool { places[e] != nil }

    mutating func insert(_ e: Element) {
        if let place = places.updateValue(slots.count, forKey: e) { places[e] = place } else { slots.append(e) }
    }

    @discardableResult
    mutating func remove(_ e: Element) -> Element? {
        guard let place = places.removeValue(forKey: e) else { return nil }
        let removed = slots[place]
        slots[place] = nil
        if places.count * 2 < slots.count { pack() }
        return removed
    }

    private mutating func pack() {
        var to = 0
        for from in slots.indices {
            guard let e = slots[from] else { continue }
            if to != from {
                slots[to] = e
                places[e] = to
            }
            to += 1
        }
        slots.removeSubrange(to...)
    }

    struct Iterator: IteratorProtocol {
        fileprivate var slots: [Element?]
        private var position = 0
        fileprivate init(_ slots: [Element?]) { self.slots = slots }
        mutating func next() -> Element? {
            while position < slots.count {
                let e = slots[position]
                position += 1
                if let e { return e }
            }
            return nil
        }
    }
    func makeIterator() -> Iterator { Iterator(slots) }
    var array: [Element] { slots.compactMap { $0 } }
}

// MARK: - snapshotFlow

/// Compose's `snapshotFlow`: the block's result, then each new one when a state it read changes (distinct values only). Cold: the block
/// runs on the main thread when the collector comes for a value, so changes made while it is busy are one value; each collector runs it
/// on its own, until it ends its loop or is cancelled.
public func snapshotFlow<T>(_ block: @escaping () -> T) -> SnapshotFlow<T> { SnapshotFlow(block) }

public struct SnapshotFlow<Element>: AsyncSequence, @unchecked Sendable {
    private let block: () -> Element
    private let manager: SnapshotFlowManager?
    init(_ block: @escaping () -> Element, _ manager: SnapshotFlowManager? = nil) {
        self.block = block
        self.manager = manager
    }

    public func makeAsyncIterator() -> AsyncIterator { AsyncIterator(collector: Collector(block, manager)) }

    public struct AsyncIterator: AsyncIteratorProtocol {
        let collector: Collector
        public mutating func next() async -> Element? {
            while true {
                // The first value waits for nothing; each later one for a change since the block last ran.
                if collector.started {
                    guard await collector.changes.next() != nil else { return nil }
                }
                if Task.isCancelled { return nil }
                if let value = await MainActor.run(resultType: Box.self, body: { [collector] in Box(collector.run()) }).value { return value }
            }
        }
        private struct Box: @unchecked Sendable {
            let value: Element?
            init(_ value: Element?) { self.value = value }
        }
    }

    /// One collection. It ends with its iterator: a `break` out of the loop stops the changes from being followed.
    final class Collector: @unchecked Sendable {
        private let block: () -> Element
        private let manager: SnapshotFlowManager?
        var changes: AsyncStream<Void>.Iterator
        private let changed: AsyncStream<Void>.Continuation
        private(set) var started = false
        private var handle: ApplyObserverHandle?
        private var subscription = 0
        private var deps = Set<ObjectIdentifier>()
        private var last: Element?
        /// Changes that arrive while the block runs, when what it reads isn't known yet.
        private let lock = NSLock()
        private var early: Set<ObjectIdentifier>?

        init(_ block: @escaping () -> Element, _ manager: SnapshotFlowManager?) {
            self.block = block
            self.manager = manager
            let (stream, continuation) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
            changes = stream.makeAsyncIterator()
            changed = continuation
        }

        private func heard(_ states: Set<ObjectIdentifier>) {
            lock.lock()
            let running = early != nil
            early?.formUnion(states)
            let read = !running && !deps.isDisjoint(with: states)
            lock.unlock()
            if read { changed.yield() }
        }

        /// The block's value, or nil when it is the one handed over before.
        func run() -> Element? {
            if !started {
                started = true
                let listen = { [weak self] (states: Set<ObjectIdentifier>) in self?.heard(states) ?? () }
                if let manager { subscription = manager.subscribe(listen) } else { handle = Snapshot.registerApplyObserver(listen) }
            }
            lock.lock()
            early = []
            lock.unlock()
            var reads = Set<ObjectIdentifier>()
            // As Compose's: one view of the states, and no writing in the block.
            let snapshot = Snapshot.takeSnapshot(readObserver: { reads.insert(ObjectIdentifier($0)) })
            let value = snapshot.enter(block)
            snapshot.dispose()
            manager?.watch(subscription, reads)
            lock.lock()
            deps = reads
            let again = !reads.isDisjoint(with: early ?? [])
            early = nil
            lock.unlock()
            if again { changed.yield() }
            if let last, areEqual(last, value) { return nil }
            last = value
            return value
        }

        deinit {
            handle?.dispose()
            changed.finish()
            guard let manager, started else { return }
            let id = subscription
            if Thread.isMainThread { manager.unsubscribe(id) } else { nonisolated(unsafe) let m = manager; DispatchQueue.main.async { m.unsubscribe(id) } }
        }
    }
}

/// The iterator behind the `AsyncStream` form, which has one collector.
private final class SnapshotFlowUnfold<T>: @unchecked Sendable {
    var iterator: SnapshotFlow<T>.AsyncIterator
    init(_ iterator: SnapshotFlow<T>.AsyncIterator) { self.iterator = iterator }
}

/// Compose's SnapshotFlowManager: the flows made with it share one apply observer, which finds by each changed state the flows that
/// read it, instead of every flow looking at every change. For many flows; main thread. `dispose` it when they are done.
public final class SnapshotFlowManager {
    private var handle: ApplyObserverHandle?
    private var subscribers: [Int: (heard: (Set<ObjectIdentifier>) -> Void, watched: Set<ObjectIdentifier>)] = [:]
    private var byState: [ObjectIdentifier: Set<Int>] = [:]
    private var watchingNothing = Set<Int>()
    private var last = 0
    private var isDisposed = false

    public init() {
        handle = Snapshot.registerApplyObserver { [weak self] changed in self?.deliver(changed) }
    }

    public func dispose() {
        precondition(!isDisposed, "Called dispose on a manager that has been disposed of")
        isDisposed = true
        handle = nil
        subscribers = [:]
        byState = [:]
        watchingNothing = []
    }

    private func deliver(_ changed: Set<ObjectIdentifier>) {
        var ids = Set<Int>()
        for state in changed { if let readers = byState[state] { ids.formUnion(readers) } }
        // A flow that is still working out its first value watches nothing yet: it hears of everything.
        ids.formUnion(watchingNothing)
        for id in ids.sorted() { subscribers[id]?.heard(changed) }
    }

    func subscribe(_ heard: @escaping (Set<ObjectIdentifier>) -> Void) -> Int {
        precondition(!isDisposed, "Called snapshotFlow on a manager that has been disposed of")
        last += 1
        subscribers[last] = (heard, [])
        watchingNothing.insert(last)
        return last
    }

    func watch(_ id: Int, _ states: Set<ObjectIdentifier>) {
        guard let old = subscribers[id]?.watched, old != states else { return }
        for state in old.subtracting(states) { byState[state]?.remove(id); if byState[state]?.isEmpty == true { byState[state] = nil } }
        for state in states.subtracting(old) { byState[state, default: []].insert(id) }
        subscribers[id]?.watched = states
        if states.isEmpty { watchingNothing.insert(id) } else { watchingNothing.remove(id) }
    }

    func unsubscribe(_ id: Int) {
        watch(id, [])
        subscribers[id] = nil
        watchingNothing.remove(id)
    }
}

/// `snapshotFlow` through a manager that several flows share. It is collected on the main thread.
public func snapshotFlow<T>(_ manager: SnapshotFlowManager, _ block: @escaping () -> T) -> SnapshotFlow<T> { SnapshotFlow(block, manager) }

/// For where an `AsyncStream` is asked for by its type. As the other form, the block runs when the collector asks; one collector.
@_disfavoredOverload
public func snapshotFlow<T>(_ block: @escaping () -> T) -> AsyncStream<T> {
    let box = SnapshotFlowUnfold(SnapshotFlow(block).makeAsyncIterator())
    return AsyncStream(unfolding: { await box.iterator.next() })
}
