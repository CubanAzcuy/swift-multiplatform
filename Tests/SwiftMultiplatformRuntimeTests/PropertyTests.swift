import Foundation
import XCTest
@testable import SwiftMultiplatformRuntime

// Randomized property tests run against the real Swift implementation. They replace the Python models in
// Tools/AlgorithmCheck (written when no Swift toolchain was available): same scenarios, same reference
// models, but the code under test is the code that ships. Seeds are fixed, so failures reproduce.

/// Deterministic PRNG (SplitMix64), so every run sees the same sequence.
struct SeededRNG: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func int(_ range: ClosedRange<Int>) -> Int { Int.random(in: range, using: &self) }
    mutating func below(_ n: Int) -> Int { Int.random(in: 0..<n, using: &self) }
    mutating func chance(_ p: Double) -> Bool { Double.random(in: 0..<1, using: &self) < p }
}

/// Counts RememberObserver callbacks so tests can check nothing leaks or is forgotten twice.
final class PObs: RememberObserver {
    static var remembered = 0, forgotten = 0, abandoned = 0
    static func reset() { remembered = 0; forgotten = 0; abandoned = 0 }
    let id: Int
    init(_ id: Int) { self.id = id }
    func onRemembered() { PObs.remembered += 1 }
    func onForgotten() { PObs.forgotten += 1 }
    func onAbandoned() { PObs.abandoned += 1 }
}

// MARK: - GapArray

final class GapArrayPropertyTests: XCTestCase {
    /// GapArray must behave exactly like Array under random insert / remove / assign (400 × 300 ops).
    func testGapArrayMatchesArray() {
        var rng = SeededRNG(seed: 5)
        for trial in 0..<400 {
            var g = GapArray<Int>()
            var ref: [Int] = []
            for step in 0..<300 {
                let op = Double.random(in: 0..<1, using: &rng)
                if op < 0.45 {
                    let i = rng.int(0...ref.count)
                    let vs = (0..<rng.int(1...4)).map { _ in rng.int(0...999) }
                    if vs.count == 1 { g.insert(vs[0], at: i) } else { g.insert(contentsOf: vs, at: i) }
                    ref.insert(contentsOf: vs, at: i)
                } else if op < 0.75, !ref.isEmpty {
                    let lo = rng.below(ref.count)
                    let hi = rng.int(lo...min(ref.count, lo + 5))
                    g.removeSubrange(lo..<hi)
                    ref.removeSubrange(lo..<hi)
                } else if !ref.isEmpty {
                    let i = rng.below(ref.count), v = rng.int(0...999)
                    g[i] = v
                    ref[i] = v
                }
                if Array(g) != ref {
                    XCTFail("trial \(trial) step \(step): \(Array(g)) != \(ref)")
                    return
                }
            }
        }
    }
}

private final class Held { static var alive = 0; let n: Int; init(_ n: Int) { self.n = n; Held.alive += 1 }; deinit { Held.alive -= 1 } }

final class GapArrayMemoryTests: XCTestCase {
    /// Objects in it are kept once and let go once, through moves of ranges too.
    func testObjectsLiveExactlyAsLongAsTheyAreInIt() {
        var rng = SeededRNG(seed: 9)
        for trial in 0..<200 {
            do {
                let g = GapArray<Held>()
                var ref: [Int] = []
                for step in 0..<200 {
                    let op = Double.random(in: 0..<1, using: &rng)
                    if op < 0.4 {
                        let i = rng.int(0...ref.count), vs = (0..<rng.int(1...6)).map { _ in rng.int(0...999) }
                        g.insert(contentsOf: vs.map(Held.init), at: i); ref.insert(contentsOf: vs, at: i)
                    } else if op < 0.6, !ref.isEmpty {
                        let lo = rng.below(ref.count), hi = rng.int(lo...min(ref.count, lo + 5))
                        g.removeSubrange(lo..<hi); ref.removeSubrange(lo..<hi)
                    } else if op < 0.9, ref.count > 1 {
                        let from = rng.int(1...(ref.count - 1)), n = rng.int(1...(ref.count - from)), to = rng.below(from)
                        g.moveRange(from: from, count: n, to: to)
                        let chunk = Array(ref[from..<(from + n)])
                        ref.removeSubrange(from..<(from + n)); ref.insert(contentsOf: chunk, at: to)
                    } else if !ref.isEmpty {
                        let i = rng.below(ref.count); g[i] = Held(7); ref[i] = 7
                    }
                    if g.map(\.n) != ref { return XCTFail("trial \(trial) step \(step): \(g.map(\.n)) != \(ref)") }
                    if Held.alive != ref.count { return XCTFail("trial \(trial) step \(step): \(Held.alive) alive, \(ref.count) in it") }
                }
            }
            XCTAssertEqual(Held.alive, 0)
        }
    }
}

final class KeyedChildrenPropertyTests: ParityTestCase {
    /// Long lists turned around at random: the nodes in order, what is remembered stays with its key, and the table stays whole.
    @MainActor func testRandomOrders() {
        var rng = SeededRNG(seed: 21)
        for _ in 0..<40 {
            let root = TNode("root"), recomposer = Recomposer()
            let composition = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
            let items = mutableStateOf([Int]())
            var made: [Int: Int] = [:], kept: [Int: Int] = [:]
            composition.setContent {
                for i in items.value {
                    key(i) {
                        let owner = remember { () -> Int in made[i, default: 0] += 1; return i }
                        XCTAssertEqual(owner, i, "another key's state")
                        kept[i] = owner
                        Label("\(i)")
                        if i % 3 == 0 { Label("+\(i)") }
                    }
                }
            }
            var shown = Set<Int>()
            for _ in 0..<12 {
                var next = items.value
                switch rng.below(5) {
                case 0: next.reverse()
                case 1: next.shuffle(using: &rng)
                case 2: next = next.filter { _ in rng.below(2) == 0 }
                case 3 where next.count > 3: next.swapAt(1, next.count - 2)
                default: break
                }
                for _ in 0..<rng.int(0...40) {
                    let n = rng.int(0...300)
                    if !next.contains(n) { next.insert(n, at: rng.int(0...next.count)) }
                }
                let before = made
                items.value = next
                Snapshot.sendApplyNotifications(); recomposer.performRecompose()
                XCTAssertEqual(root.texts, next.flatMap { $0 % 3 == 0 ? ["\($0)", "+\($0)"] : ["\($0)"] })
                for i in next where shown.contains(i) { XCTAssertEqual(made[i], before[i], "remembered again") }
                shown = Set(next)
                composition.table.validate()
            }
        }
    }
}

// MARK: - MVCC snapshots

/// Copy-on-write reference for snapshot isolation: every snapshot owns full copies of values and
/// versions; apply takes changes the target hasn't touched, drops equal ones, and fails on conflicts.
private final class RefSnap {
    var vals: [Int], vers: [Int]
    let baseVers: [Int]
    var modified = Set<Int>()
    let parent: RefSnap?
    let readOnly: Bool
    init(vals: [Int], vers: [Int], parent: RefSnap?, readOnly: Bool) {
        self.vals = vals; self.vers = vers; baseVers = vers; self.parent = parent; self.readOnly = readOnly
    }
}

private final class RefModel {
    var vals: [Int], vers: [Int]
    var counter = 0
    init(_ n: Int) { vals = Array(repeating: 0, count: n); vers = Array(repeating: 0, count: n) }

    func take(_ parent: RefSnap?, readOnly: Bool) -> RefSnap {
        RefSnap(vals: parent?.vals ?? vals, vers: parent?.vers ?? vers, parent: parent, readOnly: readOnly)
    }

    func write(_ s: RefSnap?, _ k: Int, _ value: Int) {
        if (s?.vals[k] ?? vals[k]) == value { return }    // structural equality: equal writes are no-ops
        counter += 1
        if let s { s.vals[k] = value; s.vers[k] = counter; s.modified.insert(k) }
        else { vals[k] = value; vers[k] = counter }
    }

    func apply(_ s: RefSnap) -> Bool {
        let tVals = s.parent?.vals ?? vals, tVers = s.parent?.vers ?? vers
        var take: [Int] = []
        for k in s.modified {
            if s.vers[k] == s.baseVers[k] { continue }
            if tVers[k] == s.baseVers[k] { take.append(k) }       // target unchanged since we forked
            else if tVals[k] == s.vals[k] { continue }             // both changed to the same value
            else { return false }                                   // conflict
        }
        for k in take {
            counter += 1
            if let p = s.parent { p.vals[k] = s.vals[k]; p.vers[k] = counter; p.modified.insert(k) }
            else { vals[k] = s.vals[k]; vers[k] = counter }
        }
        return true
    }
}

final class SnapshotPropertyTests: XCTestCase {
    private func chainLength(_ s: MutableState<Int>) -> Int {
        var n = 0
        var r: StateRecord? = s.firstRecord
        while let x = r { n += 1; r = x.next }
        return n
    }

    /// Random take / write / apply / dispose across nested, read-only and global snapshots; every live
    /// view must equal the copy-on-write reference after every op (600 seeds × 400 ops). Then all
    /// snapshots are released and record chains must stop growing (old records recycled).
    func testMVCCMatchesCopyOnWriteReference() {
        let nStates = 4
        var worstChain = 0
        for seed in 0..<600 {
            var rng = SeededRNG(seed: UInt64(seed))
            let ref = RefModel(nStates)
            var states: [MutableState<Int>] = []
            Snapshot.global {
                states = (0..<nStates).map { _ in mutableStateOf(0) }
            }
            Snapshot.sendApplyNotifications()
            var live: [(snap: Snapshot, ref: RefSnap)] = []
            func hasLiveChild(_ s: Snapshot) -> Bool { live.contains { $0.snap.parent === s } }

            for step in 0..<400 {
                let op = Double.random(in: 0..<1, using: &rng)
                if op < 0.2, live.count < 6 {
                    let ro = rng.chance(0.2)
                    if !live.isEmpty, rng.chance(0.4) {
                        let (pe, pr) = live[rng.below(live.count)]
                        guard let parent = pe as? MutableSnapshot else { continue }
                        let s: Snapshot = ro ? parent.takeNestedSnapshot() : parent.takeNestedMutableSnapshot()
                        live.append((s, ref.take(pr, readOnly: ro)))
                    } else {
                        let s: Snapshot = Snapshot.global {
                            ro ? Snapshot.takeSnapshot() : Snapshot.takeMutableSnapshot()
                        }
                        live.append((s, ref.take(nil, readOnly: ro)))
                    }
                } else if op < 0.5 {
                    let k = rng.below(nStates), v = rng.below(4)
                    if !live.isEmpty, rng.chance(0.7) {
                        let (s, r) = live[rng.below(live.count)]
                        guard s is MutableSnapshot else { continue }
                        s.enter { states[k].value = v }
                        ref.write(r, k, v)
                    } else {
                        Snapshot.global { states[k].value = v }
                        ref.write(nil, k, v)
                    }
                } else if op < 0.65, !live.isEmpty {
                    let cands = live.indices.filter { live[$0].snap is MutableSnapshot && !hasLiveChild(live[$0].snap) }
                    guard let idx = cands.isEmpty ? nil : cands[rng.below(cands.count)] else { continue }
                    let (s, r) = live[idx]
                    let ok1 = (s as! MutableSnapshot).apply().succeeded
                    let ok2 = ref.apply(r)
                    XCTAssertEqual(ok1, ok2, "seed \(seed) step \(step): apply result differs")
                    if ok1 != ok2 { return }
                    s.dispose()
                    live.remove(at: idx)
                } else if op < 0.75, !live.isEmpty {
                    let cands = live.indices.filter { !hasLiveChild(live[$0].snap) }
                    let idx = cands[rng.below(cands.count)]
                    live[idx].snap.dispose()
                    live.remove(at: idx)
                } else if op < 0.8 {
                    Snapshot.sendApplyNotifications()
                }

                for k in 0..<nStates {
                    let g = Snapshot.global { states[k].value }
                    if g != ref.vals[k] {
                        XCTFail("seed \(seed) step \(step): global state \(k) = \(g), expected \(ref.vals[k])")
                        return
                    }
                    for (s, r) in live {
                        let v = s.enter { states[k].value }
                        if v != r.vals[k] {
                            XCTFail("seed \(seed) step \(step): snapshot view of \(k) = \(v), expected \(r.vals[k])")
                            return
                        }
                    }
                }
                worstChain = max(worstChain, states.map(chainLength).max() ?? 0)
            }

            // Teardown: with no snapshot pinning old records, chains must stay bounded.
            for (s, _) in live.reversed() { s.dispose() }
            live.removeAll()
            for k in 0..<nStates {
                Snapshot.global { states[k].value = 1000 + k }
                Snapshot.sendApplyNotifications()
            }
            let before = states.map(chainLength)
            for _ in 0..<50 {
                for k in 0..<nStates {
                    Snapshot.global { states[k].value = rng.below(100) }
                    Snapshot.sendApplyNotifications()
                }
            }
            let after = states.map(chainLength)
            XCTAssertEqual(before, after, "seed \(seed): records not recycled")
            if before != after { return }
        }
        XCTAssertLessThan(worstChain, 64, "record chains grew without bound")
    }
}

// MARK: - Composer

final class ComposerPropertyTests: XCTestCase {
    private func frame(_ r: Recomposer) {
        Snapshot.sendApplyNotifications()
        r.performRecompose()
    }

    /// Random keyed reorders/inserts/removes with remembered state, conditional nodes and nested restart
    /// scopes. The node tree must match the data, and remembered objects must stay matched to their key
    /// (300 trials × 6 steps).
    func testKeyedMovesRandom() {
        var rng = SeededRNG(seed: 7)
        for trial in 0..<300 {
            PObs.reset()
            let root = TNode("r")
            let recomposer = Recomposer()
            let comp = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
            let items = mutableStateOf(Array(0..<rng.int(0...8)))
            var mismatched = false
            comp.setContent {
                for i in items.value {
                    key(i) {
                        let o = remember { PObs(i) }
                        if o.id != i { mismatched = true }
                        if i % 2 == 1 {
                            Leaf("\(i)")
                        } else {
                            Leaf("\(i)")
                            Leaf("\(i)b")
                        }
                        Restartable(i) { Leaf("in\(i)") }
                    }
                }
            }
            for step in 0..<6 {
                var next = Array(0..<12).shuffled(using: &rng)
                next = Array(next.prefix(rng.int(0...9)))
                items.value = next
                frame(recomposer)
                var expected: [String] = []
                for i in next {
                    expected += i % 2 == 1 ? ["\(i)"] : ["\(i)", "\(i)b"]
                    expected.append("in\(i)")
                }
                if root.texts != expected || mismatched {
                    XCTFail("trial \(trial) step \(step): \(root.texts) != \(expected) (state mismatch: \(mismatched))")
                    comp.dispose()
                    return
                }
                comp.table.validate()
            }
            XCTAssertEqual(PObs.remembered - PObs.forgotten, items.value.count, "trial \(trial): leaked or double-forgot")
            comp.dispose()
        }
    }

    /// Whole blocks of nested scopes come and go in front of, between and behind existing ones: every scope must
    /// still point at its own group (the writer moves saved positions once per run of inserts).
    func testScopesPointAtTheirGroupsAfterBlockInserts() {
        var rng = SeededRNG(seed: 23)
        for trial in 0..<200 {
            let root = TNode("r"), recomposer = Recomposer()
            let comp = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
            let sizes = (0..<5).map { _ in mutableStateOf(rng.int(0...3)) }
            comp.setContent {
                for (b, size) in sizes.enumerated() {
                    key(b) {
                        Restartable(b) {
                            for i in 0..<size.value { key(i) { Restartable(i) { Leaf("\(b).\(i)"); Restartable(-1) { Leaf("in") } } } }
                            Leaf("end\(b)")
                        }
                    }
                }
            }
            for step in 0..<6 {
                for s in sizes where rng.int(0...1) == 0 { s.value = rng.int(0...6) }
                frame(recomposer)
                comp.table.validate()
                let t = comp.table
                var data = 0, scopes = 0
                for g in 0..<t.groupsCount {
                    if t.flags[g].contains(.restart), let s = t.slots[data] as? RecomposeScope {
                        scopes += 1
                        XCTAssertEqual(s.anchor?.location, g, "trial \(trial) step \(step)")
                    }
                    data += t.dataCounts[g]
                }
                XCTAssertGreaterThanOrEqual(scopes, 5 + 2 * sizes.reduce(0) { $0 + $1.value })
            }
            comp.dispose()
        }
    }

    /// Building a large page once: printed, not asserted (`swift test -c release` for real numbers).
    func testFirstCompositionTime() {
        for n in [40, 400, 2000] {
            var best = Double.infinity
            for _ in 0..<12 {
                let root = TNode("r"), comp = Composition(rootNode: root, applier: TApplier(root), recomposer: Recomposer())
                let t0 = DispatchTime.now().uptimeNanoseconds
                comp.setContent { for i in 0..<n { key(i) { Restartable(i) { _ = remember { i }; Leaf("a"); Restartable(0) { Leaf("b") } } } } }
                best = min(best, Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6)
                XCTAssertEqual(root.children.count, 2 * n)
                comp.dispose()
            }
            print("FIRST|\(n) rows|\(best) ms")
        }
    }

    /// A precomposed pass that is abandoned must leave the table, nodes and observers untouched; applying
    /// the same change afterwards must still work (200 trials).
    func testAbandonedPrecomposeLeavesEverythingUntouched() {
        var rng = SeededRNG(seed: 11)
        func make(_ vals: [Int]) -> () -> Void {
            return {
                for i in vals {
                    key(i) {
                        _ = remember { PObs(i) }
                        Leaf("\(i)")
                        Restartable(i) { Leaf("in\(i)") }
                    }
                }
            }
        }
        func tableSnapshot(_ c: Composition) -> String {
            let t = c.table
            return "\(Array(t.keys))|\(Array(t.objectKeys))|\(Array(t.sizes))|\(Array(t.dataSizes))|\(Array(t.nodeCounts))|\(t.slots.count)|\(t.allAnchors.map(\.location))"
        }
        for trial in 0..<200 {
            PObs.reset()
            let root = TNode("r")
            let comp = Composition(rootNode: root, applier: TApplier(root), recomposer: nil)
            let initial = Array(0..<rng.int(0...6))
            comp.setContent(make(initial))
            let before = tableSnapshot(comp), beforeTexts = root.texts
            let (rem0, forg0) = (PObs.remembered, PObs.forgotten)

            var next = Array(0..<9).shuffled(using: &rng)
            next = Array(next.prefix(rng.int(0...7)))
            let pending = comp.precompose(make(next), reuse: false)
            XCTAssertEqual(tableSnapshot(comp), before, "trial \(trial): precompose mutated the live table")
            XCTAssertEqual(root.texts, beforeTexts, "trial \(trial): precompose touched nodes")
            pending.abandon()
            XCTAssertEqual(tableSnapshot(comp), before, "trial \(trial): abandon didn't restore the table")
            XCTAssertEqual(root.texts, beforeTexts)
            XCTAssertEqual(PObs.remembered, rem0)
            XCTAssertEqual(PObs.forgotten, forg0)
            XCTAssertEqual(PObs.abandoned, next.filter { !initial.contains($0) }.count, "trial \(trial): onAbandoned count")

            comp.setContent(make(next))
            comp.table.validate()
            XCTAssertEqual(root.texts, next.flatMap { ["\($0)", "in\($0)"] }, "trial \(trial)")
            comp.dispose()
        }
    }

    /// Nested keyed groups inside nested restart scopes, with random structural edits and targeted
    /// invalidations of inner scopes only (150 trials × 8 steps).
    func testDeepRandomTrees() {
        var rng = SeededRNG(seed: 3)
        for trial in 0..<150 {
            PObs.reset()
            let root = TNode("r")
            let recomposer = Recomposer()
            let comp = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
            var initial: [Int: [Int]] = [:]
            for i in 0..<rng.int(0...5) { initial[i] = Array(0..<rng.int(0...3)) }
            let data = mutableStateOf(initial)
            var inner: [Int: MutableState<Int>] = [:]
            comp.setContent {
                for i in data.value.keys.sorted() {
                    key(i) {
                        let st = inner[i] ?? { let s = mutableStateOf(0); inner[i] = s; return s }()
                        _ = remember { PObs(i) }
                        Leaf("o\(i)")
                        Restartable(i) {
                            Leaf("v\(i):\(st.value)")
                            for j in data.value[i] ?? [] {
                                key(j) {
                                    _ = remember { PObs(100 + j) }
                                    Leaf("c\(i).\(j)")
                                }
                            }
                        }
                    }
                }
            }
            for step in 0..<8 {
                if rng.chance(0.5) {
                    var d: [Int: [Int]] = [:]
                    for i in Array(0..<7).shuffled(using: &rng).prefix(rng.int(0...6)) {
                        d[i] = Array(Array(0..<5).shuffled(using: &rng).prefix(rng.int(0...4)))
                    }
                    data.value = d
                } else {
                    for (_, s) in inner.sorted(by: { $0.key < $1.key }) where rng.chance(0.5) { s.value += 1 }
                }
                frame(recomposer)
                var expected: [String] = []
                for i in data.value.keys.sorted() {
                    expected.append("o\(i)")
                    expected.append("v\(i):\(inner[i]!.untrackedValue)")
                    expected += (data.value[i] ?? []).map { "c\(i).\($0)" }
                }
                if root.texts != expected {
                    XCTFail("trial \(trial) step \(step): \(root.texts) != \(expected)")
                    comp.dispose()
                    return
                }
            }
            let alive = data.value.values.reduce(0) { $0 + 1 + $1.count }
            XCTAssertEqual(PObs.remembered - PObs.forgotten, alive, "trial \(trial): remembered objects leaked")
            comp.dispose()
        }
    }
}

final class AreEqualOptionalTests: XCTestCase {
    final class Ref {}
    func testOptionalsOfNonEquatableTypes() {
        let r = Ref(), r2 = Ref()
        XCTAssertTrue(areEqual(Optional<Ref>.none as Any, Optional<Ref>.none as Any), "nil == nil")
        XCTAssertTrue(areEqual(Optional(r) as Any, Optional(r) as Any))
        XCTAssertFalse(areEqual(Optional(r) as Any, Optional(r2) as Any))
        XCTAssertFalse(areEqual(Optional(r) as Any, Optional<Ref>.none as Any))
        XCTAssertTrue(areEqual(Optional(r) as Any, r as Any), "wrapped vs plain")
        XCTAssertTrue(areEqual(r as Any, Optional(r) as Any))
        XCTAssertTrue(areEqual(Optional(3) as Any, Optional(3) as Any))
        XCTAssertFalse(areEqual(Optional(3) as Any, Optional(4) as Any))
    }
}

/// Many threads apply to one state at once: nothing is lost, whether a conflict is retried or merged.
final class ConcurrentApplyTests: XCTestCase {
    func testConcurrentAppliesThatConflictAreNotLost() {
        let state = mutableStateOf(0, policy: neverEqualPolicy())
        DispatchQueue.concurrentPerform(iterations: 1000) { _ in
            while true {
                let s = Snapshot.takeMutableSnapshot()
                s.enter { state.value += 1 }
                let applied = s.apply().succeeded
                s.dispose()
                if applied { return }
            }
        }
        XCTAssertEqual(state.value, 1000)
    }

    func testConcurrentAppliesMergeWithoutLosingAWrite() {
        // Never equal, so that every apply that meets another's merges: an equal result is taken as the same write, as in Compose.
        let adding = SnapshotMutationPolicy<Int>(equivalent: { _, _ in false }, merge: { previous, current, applied in current + applied - previous })
        for _ in 0..<50 {
            let state = mutableStateOf(0, policy: adding)
            DispatchQueue.concurrentPerform(iterations: 100) { _ in
                let s = Snapshot.takeMutableSnapshot()
                s.enter { state.value += 1 }
                XCTAssertTrue(s.apply().succeeded)
                s.dispose()
            }
            XCTAssertEqual(100, state.value)
        }
    }
}
