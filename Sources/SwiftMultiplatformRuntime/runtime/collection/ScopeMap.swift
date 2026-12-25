/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; keys are ObjectIdentifiers; androidx.collection's scatter map and set are one open-addressing table here.

/// androidx.collection's MutableScatterMap, keyed by ObjectIdentifier (a MutableScatterSet is one whose values are its members):
/// open addressing with linear probing over object addresses. 0 is an empty slot, 1 a removed one; no object is at either.
final class ScatterTable<Value> {
    private final class Storage {
        let capacity: Int
        let keys: UnsafeMutablePointer<UInt>
        let values: UnsafeMutablePointer<Value>
        init(_ c: Int) {
            capacity = c
            keys = .allocate(capacity: c)
            keys.initialize(repeating: 0, count: c)
            values = .allocate(capacity: c)
        }
        deinit {
            for i in 0..<capacity where keys[i] > 1 { (values + i).deinitialize(count: 1) }
            keys.deallocate()
            values.deallocate()
        }
    }

    private var storage: Storage?
    private(set) var count = 0
    /// Slots that are not empty: the entries and what removed ones left.
    private var used = 0

    var isEmpty: Bool { count == 0 }

    @inline(__always) private static func hash(_ k: UInt, _ mask: Int) -> Int {
        Int(truncatingIfNeeded: (UInt64(k) &* 0x9E3779B97F4A7C15) >> 32) & mask
    }
    // ObjectIdentifier is a frozen struct around the address.
    @inline(__always) private static func raw(_ key: ObjectIdentifier) -> UInt { unsafeBitCast(key, to: UInt.self) }
    @inline(__always) private static func key(_ raw: UInt) -> ObjectIdentifier { unsafeBitCast(raw, to: ObjectIdentifier.self) }

    private func find(_ k: UInt) -> Int? {
        guard let s = storage else { return nil }
        let mask = s.capacity - 1
        var i = Self.hash(k, mask)
        while true {
            let have = s.keys[i]
            if have == k { return i }
            if have == 0 { return nil }
            i = (i + 1) & mask
        }
    }

    private func grow() -> Storage {
        var c = 8
        while c * 3 < (count + 1) * 4 { c *= 2 }
        let new = Storage(c)
        if let old = storage {
            for i in 0..<old.capacity where old.keys[i] > 1 {
                var j = Self.hash(old.keys[i], c - 1)
                while new.keys[j] != 0 { j = (j + 1) & (c - 1) }
                new.keys[j] = old.keys[i]
                (new.values + j).initialize(to: old.values[i])
            }
        }
        storage = new
        used = count
        return new
    }

    subscript(_ key: ObjectIdentifier) -> Value? {
        guard let i = find(Self.raw(key)) else { return nil }
        return storage!.values[i]
    }

    func contains(_ key: ObjectIdentifier) -> Bool { find(Self.raw(key)) != nil }

    /// Stores `value` at `key` and returns what was there.
    @discardableResult
    func put(_ key: ObjectIdentifier, _ value: Value) -> Value? {
        let k = Self.raw(key)
        var s: Storage
        if let have = storage, used * 8 < have.capacity * 7 { s = have } else { s = grow() }
        let mask = s.capacity - 1
        var i = Self.hash(k, mask), free = -1
        while true {
            let have = s.keys[i]
            if have == k {
                let old = s.values[i]
                s.values[i] = value
                return old
            }
            if have == 0 { break }
            if have == 1 && free < 0 { free = i }
            i = (i + 1) & mask
        }
        if free >= 0 { i = free } else { used += 1 }
        s.keys[i] = k
        (s.values + i).initialize(to: value)
        count += 1
        return nil
    }

    @discardableResult
    func remove(_ key: ObjectIdentifier) -> Bool {
        guard let i = find(Self.raw(key)) else { return false }
        remove(at: i, storage!)
        return true
    }

    private func remove(at i: Int, _ s: Storage) {
        s.keys[i] = 1
        (s.values + i).deinitialize(count: 1)
        count -= 1
    }

    func removeAll() {
        storage = nil
        count = 0
        used = 0
    }

    func forEach(_ body: (ObjectIdentifier, Value) -> Void) {
        guard let s = storage else { return }
        for i in 0..<s.capacity where s.keys[i] > 1 { body(Self.key(s.keys[i]), s.values[i]) }
    }

    func removeIf(_ predicate: (ObjectIdentifier, Value) -> Bool) {
        guard let s = storage else { return }
        for i in 0..<s.capacity where s.keys[i] > 1 && predicate(Self.key(s.keys[i]), s.values[i]) { remove(at: i, s) }
    }
}

/// Maps values to a set of scopes.
final class ScopeMap<Scope: AnyObject> {
    enum Entry {
        case one(Scope)
        case many(ScatterTable<Scope>)
    }

    let map = ScatterTable<Entry>()

    /// The number of keys in the map.
    var size: Int { map.count }

    var isEmpty: Bool { map.isEmpty }

    /// Adds a key-scope pair into the map.
    func add(_ key: ObjectIdentifier, _ scope: Scope) {
        switch map[key] {
        case nil:
            map.put(key, .one(scope))
        case let .many(set):
            set.put(ObjectIdentifier(scope), scope)
        case let .one(value):
            if value !== scope {
                let set = ScatterTable<Scope>()
                set.put(ObjectIdentifier(value), value)
                set.put(ObjectIdentifier(scope), scope)
                map.put(key, .many(set))
            }
        }
    }

    /// Returns true if the key is in the map.
    func contains(_ key: ObjectIdentifier) -> Bool { map.contains(key) }

    /// Executes `block` for all scopes mapped to the given `key`.
    func forEachScopeOf(_ key: ObjectIdentifier, _ block: (Scope) -> Void) {
        switch map[key] {
        case nil: return
        case let .one(value): block(value)
        case let .many(set): set.forEach { _, scope in block(scope) }
        }
    }

    /// Removes all scopes and keys from the map.
    func clear() { map.removeAll() }

    /// Removes the given `key`-`scope` pair from the map. Returns true if the pair was removed.
    @discardableResult
    func remove(_ key: ObjectIdentifier, _ scope: Scope) -> Bool {
        switch map[key] {
        case nil:
            return false
        case let .many(set):
            let removed = set.remove(ObjectIdentifier(scope))
            if removed && set.isEmpty { map.remove(key) }
            return removed
        case let .one(value):
            if value !== scope { return false }
            map.remove(key)
            return true
        }
    }

    /// Removes all scopes matching `predicate` from the map.
    func removeScopeIf(_ predicate: (Scope) -> Bool) {
        map.removeIf { _, value in
            switch value {
            case let .one(scope):
                return predicate(scope)
            case let .many(set):
                set.removeIf { _, scope in predicate(scope) }
                return set.isEmpty
            }
        }
    }
}
