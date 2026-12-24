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

/// Value of a slot that has never been written (Compose's `Composer.Empty`).
public struct EmptySlot: CustomStringConvertible {
    public static let value = EmptySlot()
    public var description: String { "<empty>" }
}

/// Wraps a value produced by `remember` that is a `RememberObserver`, so the composer can tell a
/// remembered observer apart from an object that merely flows through as a parameter
/// (Compose's `RememberObserverHolder`). Only holders receive `onForgotten`.
/// Exact-type check instead of `as?` (a protocol-aware dynamic cast from `Any` is ~10x slower).
/// RememberedHolder is final, so this is equivalent.
@inline(__always)
func rememberedHolder(_ v: Any) -> RememberedHolder? {
    guard Swift.type(of: v) == RememberedHolder.self else { return nil }
    return unsafeDowncast(v as AnyObject, to: RememberedHolder.self)
}

/// The same for a scope. With Foundation in the app, `as?` turns a dictionary in a slot into an NSDictionary just to answer no.
@inline(__always)
func recomposeScope(_ v: Any) -> RecomposeScope? {
    guard Swift.type(of: v) == RecomposeScope.self else { return nil }
    return unsafeDowncast(v as AnyObject, to: RecomposeScope.self)
}

final class RememberedHolder {
    let value: Any
    let observer: RememberObserver
    init(_ value: Any, _ observer: RememberObserver) {
        self.value = value
        self.observer = observer
    }
}

struct GroupFlags: OptionSet {
    let rawValue: UInt8
    static let node = GroupFlags(rawValue: 1 << 0)      // own slot 0 holds the emitted node
    static let restart = GroupFlags(rawValue: 1 << 1)   // own slot 0 holds a RecomposeScope
    static let provider = GroupFlags(rawValue: 1 << 2)  // own slot 0 holds the CompositionLocal map
}

/// A stable reference to a group whose index moves as the table is edited (Compose's `Anchor`).
public final class Anchor {
    public internal(set) var location: Int
    init(_ location: Int) { self.location = location }
    public var isValid: Bool { location >= 0 }
}

/// The slot table: a pre-order flattened tree of groups plus a parallel array of slots.
///
/// Mirrors androidx.compose.runtime.SlotTable's model:
///  - every group has a key (+ optional object key from `key(...)`), a size (groups in its subtree,
///    itself included), a node count, and a data range;
///  - a group's own slots come first, then the slots of its children, so data positions can be
///    derived while walking and are never stored as absolute indices;
///  - anchors give scopes a location that survives inserts, removals and moves.
///
/// As in Compose, groups and slots live in gap buffers (`GapArray`): the SlotWriter applies a pass's
/// edits in traversal order, so runs of inserts/removes are amortized O(1).
/// The composer never edits the table; only `SlotWriter` does, on apply.
final class SlotTable {
    var keys = GapArray<Int>()
    var objectKeys = GapArray<AnyHashable?>()
    var flags = GapArray<GroupFlags>()
    var sizes = GapArray<Int>()
    var nodeCounts = GapArray<Int>()
    var dataCounts = GapArray<Int>()   // own slots
    var dataSizes = GapArray<Int>()    // own slots + all descendant slots
    var slots = GapArray<Any>()
    private var anchors: [Anchor] = []

    var groupsCount: Int { keys.count }

    var allAnchors: [Anchor] { anchors }

    // MARK: Anchors

    func anchor(at group: Int) -> Anchor {
        if let existing = anchors.first(where: { $0.location == group }) { return existing }
        let a = Anchor(group)
        anchors.append(a)
        return a
    }

    /// Binds an anchor created during composition (for a group that did not exist yet) when the
    /// writer inserts that group.
    func bind(_ a: Anchor, to group: Int) {
        a.location = group
        anchors.append(a)
    }

    func releaseAnchor(_ a: Anchor) {
        anchors.removeAll { $0 === a }
        a.location = -1
    }

    // MARK: Edits

    func insertGroup(at g: Int, key: Int, objectKey: AnyHashable?, flags f: GroupFlags) {
        keys.insert(key, at: g)
        objectKeys.insert(objectKey, at: g)
        flags.insert(f, at: g)
        sizes.insert(1, at: g)
        nodeCounts.insert(0, at: g)
        dataCounts.insert(0, at: g)
        dataSizes.insert(0, at: g)
    }

    /// Anchors at or after `g` move by `n` groups. Separate from `insertGroup`, so the writer can do it once
    /// for a whole run of inserts.
    func shiftAnchors(from g: Int, by n: Int) {
        for a in anchors where a.location >= g { a.location += n }
    }

    func reserve(groups n: Int, slots s: Int) {
        if n > 0 {
            keys.reserveGap(n); objectKeys.reserveGap(n); flags.reserveGap(n); sizes.reserveGap(n)
            nodeCounts.reserveGap(n); dataCounts.reserveGap(n); dataSizes.reserveGap(n)
        }
        if s > 0 { slots.reserveGap(s) }
    }

    func removeGroups(at g: Int, count n: Int, dataAt s: Int, dataCount d: Int) {
        let r = g..<(g + n)
        keys.removeSubrange(r)
        objectKeys.removeSubrange(r)
        flags.removeSubrange(r)
        sizes.removeSubrange(r)
        nodeCounts.removeSubrange(r)
        dataCounts.removeSubrange(r)
        dataSizes.removeSubrange(r)
        slots.removeSubrange(s..<(s + d))
        var kept: [Anchor] = []
        kept.reserveCapacity(anchors.count)
        for a in anchors {
            if r.contains(a.location) {
                a.location = -1
            } else {
                if a.location >= g + n { a.location -= n }
                kept.append(a)
            }
        }
        anchors = kept
    }

    /// Moves the group at `j` (with its subtree and data) to `i`, where `i < j` and `di <= dj`.
    func moveGroup(from j: Int, to i: Int, dataFrom dj: Int, dataTo di: Int) {
        precondition(i < j && di <= dj)
        let n = sizes[j], d = dataSizes[j]
        SlotTable.moveRange(&keys, from: j, count: n, to: i)
        SlotTable.moveRange(&objectKeys, from: j, count: n, to: i)
        SlotTable.moveRange(&flags, from: j, count: n, to: i)
        SlotTable.moveRange(&sizes, from: j, count: n, to: i)
        SlotTable.moveRange(&nodeCounts, from: j, count: n, to: i)
        SlotTable.moveRange(&dataCounts, from: j, count: n, to: i)
        SlotTable.moveRange(&dataSizes, from: j, count: n, to: i)
        SlotTable.moveRange(&slots, from: dj, count: d, to: di)
        for a in anchors {
            if a.location >= i && a.location < j {
                a.location += n
            } else if a.location >= j && a.location < j + n {
                a.location -= (j - i)
            }
        }
    }

    // MARK: Subtrees (movable content)

    /// A group subtree lifted out of the table with its slots and anchors (anchor offsets are relative).
    struct Subtree {
        var keys: [Int], objectKeys: [AnyHashable?], flags: [GroupFlags], sizes: [Int]
        var nodeCounts: [Int], dataCounts: [Int], dataSizes: [Int], slots: [Any]
        var anchors: [(Anchor, Int)]
        var groupCount: Int { keys.count }
    }

    /// Removes the `n` groups at `g` (data `d` slots at `ds`) and returns them; their anchors stay alive.
    func extract(_ g: Int, _ n: Int, dataAt ds: Int, dataCount d: Int) -> Subtree {
        let r = g..<(g + n)
        let sub = Subtree(keys: Array(keys[r]), objectKeys: Array(objectKeys[r]), flags: Array(flags[r]),
                          sizes: Array(sizes[r]), nodeCounts: Array(nodeCounts[r]), dataCounts: Array(dataCounts[r]),
                          dataSizes: Array(dataSizes[r]), slots: Array(slots[ds..<(ds + d)]),
                          anchors: anchors.filter { r.contains($0.location) }.map { ($0, $0.location - g) })
        anchors.removeAll { r.contains($0.location) }
        keys.removeSubrange(r); objectKeys.removeSubrange(r); flags.removeSubrange(r); sizes.removeSubrange(r)
        nodeCounts.removeSubrange(r); dataCounts.removeSubrange(r); dataSizes.removeSubrange(r)
        slots.removeSubrange(ds..<(ds + d))
        for a in anchors where a.location >= g + n { a.location -= n }
        return sub
    }

    /// Inserts a subtree at group `g`, data position `ds`, rebinding its anchors.
    func insertSubtree(at g: Int, dataAt ds: Int, _ sub: Subtree) {
        let n = sub.groupCount
        for a in anchors where a.location >= g { a.location += n }
        keys.insert(contentsOf: sub.keys, at: g); objectKeys.insert(contentsOf: sub.objectKeys, at: g)
        flags.insert(contentsOf: sub.flags, at: g); sizes.insert(contentsOf: sub.sizes, at: g)
        nodeCounts.insert(contentsOf: sub.nodeCounts, at: g); dataCounts.insert(contentsOf: sub.dataCounts, at: g)
        dataSizes.insert(contentsOf: sub.dataSizes, at: g)
        slots.insert(contentsOf: sub.slots, at: ds)
        for (a, rel) in sub.anchors {
            a.location = g + rel
            anchors.append(a)
        }
    }

    /// Walks to `target`: its data start, its ancestors (outermost first), and the node it emits into
    /// with its index there.
    func locate(_ target: Int, rootNode: AnyObject) -> (data: Int, ancestors: [Int], node: AnyObject, index: Int) {
        var g = 0, d = 0, end = groupsCount, idx = 0
        var anc: [Int] = []
        var node = rootNode
        while g < end {
            if g == target { return (d, anc, node, idx) }
            if g < target && target < g + sizes[g] {
                anc.append(g)
                if flags[g].contains(.node) { node = slots[d] as AnyObject; idx = 0 }
                end = g + sizes[g]
                d += dataCounts[g]
                g += 1
            } else {
                idx += nodeCounts[g]
                d += dataSizes[g]
                g += sizes[g]
            }
        }
        preconditionFailure("group \(target) not found")
    }

    /// The top-level nodes emitted by group `g` (whose data starts at `d`).
    func topNodes(_ g: Int, _ d: Int) -> [AnyObject] {
        if flags[g].contains(.node) { return [slots[d] as AnyObject] }
        var out: [AnyObject] = []
        var c = g + 1, cd = d + dataCounts[g]
        let end = g + sizes[g]
        while c < end {
            out += topNodes(c, cd)
            cd += dataSizes[c]
            c += sizes[c]
        }
        return out
    }

    func reset() {
        keys.removeAll(); objectKeys.removeAll(); flags.removeAll(); sizes.removeAll()
        nodeCounts.removeAll(); dataCounts.removeAll(); dataSizes.removeAll(); slots.removeAll()
        for a in anchors { a.location = -1 }
        anchors.removeAll()
    }

    private static func moveRange<T>(_ a: inout GapArray<T>, from: Int, count: Int, to: Int) {
        guard count > 0, from != to else { return }
        let chunk = Array(a[from..<(from + count)])
        a.removeSubrange(from..<(from + count))
        a.insert(contentsOf: chunk, at: to)
    }

    // MARK: Debug

    /// Verifies the structural invariants (sizes and data sizes add up). Used by tests.
    func validate() {
        var g = 0, d = 0
        while g < groupsCount { (g, d) = validateGroup(g, d) }
        precondition(g == groupsCount, "group sizes overrun the table")
        precondition(d == slots.count, "data sizes (\(d)) do not cover the slots (\(slots.count))")
        for (k, f) in flags.enumerated() where f.contains(.node) {
            precondition(nodeCounts[k] == 1, "node group must count as one node")
        }
    }

    private func validateGroup(_ g: Int, _ d: Int) -> (Int, Int) {
        let end = g + sizes[g]
        var child = g + 1
        var data = d + dataCounts[g]
        while child < end { (child, data) = validateGroup(child, data) }
        precondition(child == end, "group \(g) size mismatch")
        precondition(data - d == dataSizes[g], "group \(g) data size mismatch")
        return (end, data)
    }
}

extension SlotTable {
    /// Adds what was put into or taken out of a group to its ancestors (outermost first).
    func resize(_ ancestors: [Int], groups: Int, data: Int, nodes: Int) {
        for a in ancestors {
            sizes[a] += groups
            dataSizes[a] += data
        }
        for a in ancestors.reversed() {          // node counts stop at the nearest node group
            if flags[a].contains(.node) { break }
            nodeCounts[a] += nodes
        }
    }
}

extension SlotTable.Subtree {
    /// Where group `g`'s data starts.
    private func dataStart(of g: Int) -> Int { dataCounts[0..<g].reduce(0, +) }

    /// The movable group at `g` has a composed body (see `Composition.holdsMovableState`).
    func holdsMovableState(at g: Int) -> Bool {
        guard sizes[g] > 1, let scope = recomposeScope(slots[dataStart(of: g) + dataCounts[g]]) else { return false }
        return !scope.awaitingInsert
    }

    /// Takes the group at `g` (not the root) out of this subtree.
    mutating func extract(_ g: Int) -> SlotTable.Subtree {
        let n = sizes[g], d = dataSizes[g], nodes = nodeCounts[g], ds = dataStart(of: g)
        let r = g..<(g + n)
        let out = SlotTable.Subtree(keys: Array(keys[r]), objectKeys: Array(objectKeys[r]), flags: Array(flags[r]),
                                    sizes: Array(sizes[r]), nodeCounts: Array(nodeCounts[r]),
                                    dataCounts: Array(dataCounts[r]), dataSizes: Array(dataSizes[r]),
                                    slots: Array(slots[ds..<(ds + d)]),
                                    anchors: anchors.filter { r.contains($0.1) }.map { ($0.0, $0.1 - g) })
        let ancestors = (0..<g).filter { $0 + sizes[$0] > g }
        for a in ancestors {
            sizes[a] -= n
            dataSizes[a] -= d
        }
        for a in ancestors.reversed() {
            if flags[a].contains(.node) { break }
            nodeCounts[a] -= nodes
        }
        keys.removeSubrange(r); objectKeys.removeSubrange(r); flags.removeSubrange(r); sizes.removeSubrange(r)
        nodeCounts.removeSubrange(r); dataCounts.removeSubrange(r); dataSizes.removeSubrange(r)
        slots.removeSubrange(ds..<(ds + d))
        anchors = anchors.filter { !r.contains($0.1) }.map { ($0.0, $0.1 >= g + n ? $0.1 - n : $0.1) }
        return out
    }
}
