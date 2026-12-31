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

public typealias LocalMap = [ObjectIdentifier: Any]

/// Whether the two are one and the same map, as Kotlin's `===` asks: then they hold the same values, and nobody needs to compare them.
/// A dictionary is a reference to its storage, which isn't written while two hold it.
@inline(__always) public func isSameLocalMap(_ a: LocalMap, _ b: LocalMap) -> Bool {
    unsafeBitCast(a, to: UInt.self) == unsafeBitCast(b, to: UInt.self)
}

/// Objects returned from `remember` that want lifecycle callbacks (Compose's RememberObserver).
/// Dispatched after the composition's changes are applied: forgotten (reverse order), then remembered.
public protocol RememberObserver: AnyObject {
    func onRemembered()
    func onForgotten()
    /// The pass that created this object was abandoned before apply (it was never remembered).
    func onAbandoned()
}

/// A remembered object that stays when its content is deactivated or reused (Compose's ReusableRememberObserverHolder).
protocol ReusableRememberObserver: RememberObserver {}

public extension RememberObserver {
    func onAbandoned() {}
}

/// Receives the node tree edits recorded during composition (Compose's Applier).
///
/// Every new node is reported twice, as in Compose: `insertTopDown` when its group starts (before its
/// children exist; default: `insert`) and `insertBottomUp` when its group ends (after its children were
/// inserted into it; default: nothing). Implement one and leave the other empty: bottom-up is faster
/// for trees that notify ancestors on insert, since each node is attached once, fully built.
public protocol Applier: AnyObject {
    func onBeginChanges()
    func insert(parent: AnyObject, index: Int, node: AnyObject)
    func insertTopDown(parent: AnyObject, index: Int, node: AnyObject)
    func insertBottomUp(parent: AnyObject, index: Int, node: AnyObject)
    func remove(parent: AnyObject, index: Int, count: Int)
    /// Remove `count` nodes at `from`, then insert them at `to`. The composer always emits `to < from`.
    func move(parent: AnyObject, from: Int, to: Int, count: Int)
    func onEndChanges()
    func clear()
    /// Runs a node's property update (`Updater.set`).
    func apply(_ node: AnyObject, _ update: () -> Void)
    /// The content around `node` is being reused.
    func reuse(_ node: AnyObject)
}

public extension Applier {
    func apply(_ node: AnyObject, _ update: () -> Void) { update() }
    func reuse(_ node: AnyObject) { (node as? ComposeNodeLifecycleCallback)?.onReuse() }
    func onBeginChanges() {}
    func onEndChanges() {}
    func insertTopDown(parent: AnyObject, index: Int, node: AnyObject) { insert(parent: parent, index: index, node: node) }
    func insertBottomUp(parent: AnyObject, index: Int, node: AnyObject) {}
}

/// Compose's AbstractApplier: tracks a `current` node (`down`/`up`) and forwards edits as index-based
/// calls on it. Subclass and override `insertTopDown(index:instance:)` or
/// `insertBottomUp(index:instance:)`, `remove(index:count:)`, `move(from:to:count:)` and `onClear()`.
open class AbstractApplier<N: AnyObject>: Applier {
    public let root: N
    public private(set) var current: N
    private var stack: [N] = []

    public init(root: N) {
        self.root = root
        current = root
    }

    open func down(_ node: N) {
        stack.append(current)
        current = node
    }

    /// Takes `count` children out of the array that holds them.
    public func remove<T>(_ list: inout [T], index: Int, count: Int) { list.removeSubrange(index..<(index + count)) }
    /// Moves `count` children from `from` to before what is at `to`, in either direction.
    public func move<T>(_ list: inout [T], from: Int, to: Int, count: Int) {
        if from == to || count == 0 { return }
        if count == 1 && abs(from - to) == 1 { list.swapAt(from, to); return }      // (0, 1) too changes places, as Compose's
        let chunk = Array(list[from..<(from + count)])
        list.removeSubrange(from..<(from + count))
        list.insert(contentsOf: chunk, at: from > to ? to : to - count)
    }

    open func up() {
        precondition(!stack.isEmpty, "up() without down()")
        current = stack.removeLast()
    }

    open func onBeginChanges() {}
    open func onEndChanges() {}
    open func insertTopDown(index: Int, instance: N) {}
    open func insertBottomUp(index: Int, instance: N) {}
    open func remove(index: Int, count: Int) { fatalError("override remove(index:count:)") }
    open func move(from: Int, to: Int, count: Int) { fatalError("override move(from:to:count:)") }
    open func onClear() {}
    /// Runs a property update of `current`.
    open func apply(_ update: () -> Void) { update() }
    /// `current` is being reused.
    open func reuse() { (current as? ComposeNodeLifecycleCallback)?.onReuse() }
    public func apply(_ node: AnyObject, _ update: () -> Void) {
        if let n = node as? N { current = n }
        apply(update)
    }
    public func reuse(_ node: AnyObject) { focus(node); reuse() }

    // Applier: edits carry their parent, which becomes `current`.
    private func focus(_ parent: AnyObject) {
        guard let p = parent as? N else { preconditionFailure("node of unexpected type \(type(of: parent))") }
        current = p
    }
    public func insert(parent: AnyObject, index: Int, node: AnyObject) { insertTopDown(parent: parent, index: index, node: node) }
    public func insertTopDown(parent: AnyObject, index: Int, node: AnyObject) {
        focus(parent); insertTopDown(index: index, instance: node as! N)
    }
    public func insertBottomUp(parent: AnyObject, index: Int, node: AnyObject) {
        focus(parent); insertBottomUp(index: index, instance: node as! N)
    }
    public func remove(parent: AnyObject, index: Int, count: Int) { focus(parent); remove(index: index, count: count) }
    public func move(parent: AnyObject, from: Int, to: Int, count: Int) { focus(parent); move(from: from, to: to, count: count) }
    public func clear() {
        stack.removeAll()
        current = root
        onClear()
    }
}

enum Change {
    case insert(parent: AnyObject, index: Int, node: AnyObject)
    case insertBottomUp(parent: AnyObject, index: Int, node: AnyObject)
    case remove(parent: AnyObject, index: Int, count: Int)
    case move(parent: AnyObject, from: Int, to: Int, count: Int)
    case update(AnyObject, () -> Void)
    case reuse(AnyObject)
}

/// FNV-1a of the file ID's bytes, cached by the static string's address: stable across app launches
/// (so rememberSaveable keys can be persisted), and a dictionary lookup per call.
/// The cache is per thread (ComposeThreadState), so off-main compositions need no lock.
@inline(__always)
private func fileHash(_ file: StaticString, _ t: ComposeThreadState) -> UInt64 {
    let address = UInt(bitPattern: UnsafeRawPointer(file.utf8Start))
    if let h = t.fileHashes[address] { return h }
    var h: UInt64 = 0xcbf2_9ce4_8422_2325
    file.withUTF8Buffer { for b in $0 { h ^= UInt64(b); h = h &* 0x100_0000_01b3 } }
    t.fileHashes[address] = h
    return h
}

/// Key for a source location (plus the macro's statement salt). Stands in for the keys the Kotlin
/// compiler plugin bakes into each call site. Stable across launches.
@inline(__always)
public func siteKey(_ file: StaticString, _ line: UInt, _ column: UInt) -> Int {
    let t = ComposeThreadState.current
    var h = fileHash(file, t) &* 0x9E37_79B9_7F4A_7C15
    h ^= UInt64(line) &* 0xBF58_476D_1CE4_E5B9
    h ^= UInt64(column) &* 0x94D0_49BB_1331_11EB
    h ^= UInt64(bitPattern: Int64(t.callSite)) &* 0xD6E8_FEB8_6659_FD93   // statement salt from @Composable
    h ^= UInt64(bitPattern: Int64(t.turns.all)) &* 0xFF51_AFD7_ED55_8CCD  // which turn of a loop
    h ^= h >> 31
    return Int(truncatingIfNeeded: h)
}

/// Keys that can describe themselves stably across launches (for saved state keyed by item key).
public protocol StableKeyConvertible {
    var stableKey: String { get }
}

/// A launch-stable string for common key types (nil if the key can't be persisted).
public func stableKeyString(_ k: AnyHashable) -> String? {
    switch k.base {
    case let s as String: return "s:" + s
    case let i as Int: return "i:\(i)"
    case let u as UUID: return "u:" + u.uuidString
    case let b as Bool: return b ? "b:1" : "b:0"
    case let d as Double: return "d:\(d.bitPattern)"
    case let f as Float: return "f:\(f.bitPattern)"
    case let ch as Character: return "c:" + String(ch)
    case let c as StableKeyConvertible: return "k:" + c.stableKey
    // Enums with raw values and the other integers.
    case let i as any FixedWidthInteger: return "i:\(i)"
    case let r as any RawRepresentable:
        return (r.rawValue as? any Hashable).flatMap { stableKeyString(AnyHashable($0)) }.map { "r:\(type(of: r)):" + $0 }
    case let a as [AnyHashable]:
        let parts = a.map(stableKeyString)
        return parts.contains(where: { $0 == nil }) ? nil : "[" + parts.map { $0! }.joined(separator: ",") + "]"
    default: return stableKeyParts(k.base)
    }
}

/// An enum's case and what it holds, or a struct's fields: like the hash of a Kotlin enum's name or a data class. nil with an object
/// inside: that is another one in the next launch.
private func stableKeyParts(_ value: Any) -> String? {
    let m = Mirror(reflecting: value)
    var out = "\(type(of: value)):"
    switch m.displayStyle {
    case .enum: if m.children.isEmpty { return "e:" + out + "\(value)" }
    case .struct: if m.children.isEmpty { return nil }
    case .optional, .tuple, .collection: break
    default: return nil
    }
    for c in m.children {
        let part = (c.value as? any Hashable).map { stableKeyString(AnyHashable($0)) } ?? stableKeyParts(c.value)
        guard let part else { return nil }
        out += "\(c.label ?? ""):\(part.utf8.count):\(part),"
    }
    return "p:" + out
}
/// Reading a value's parts is slow, and the same keys come again on every pass.
nonisolated(unsafe) private var knownKeyHashes: [AnyHashable: Int] = [:]
private let knownKeyHashesLock = UnfairLock()

/// Hash of an object key that is the same on every launch for the types `stableKeyString` knows
/// (Swift's `hashValue` is randomly seeded per process, which would break restored saved state).
public func stableHash(_ k: AnyHashable) -> Int {
    let base = k.base
    if type(of: base) == Int.self { return fnv(integer: inlineValue(base, Int.self)) }
    let parts: Bool
    switch base {
    case is String, is any FixedWidthInteger, is UUID, is Bool, is Double, is Float, is Character, is StableKeyConvertible, is any RawRepresentable: parts = false
    default: parts = true
    }
    if parts, let h = knownKeyHashesLock.withLock({ knownKeyHashes[k] }) { return h }
    let h = stableKeyString(k).map(fnv) ?? k.hashValue
    if parts { knownKeyHashesLock.withLock { if knownKeyHashes.count > 4096 { knownKeyHashes.removeAll() }; knownKeyHashes[k] = h } }
    return h
}

/// What tells apart the groups of one place in the code (`key`). A number, the key of most lists and loops, stays as it is: boxed as an
/// AnyHashable, making it and comparing it was 3 % of the processor work of the live dashboard. Equal to whatever AnyHashable says it is.
enum ObjectKey: Hashable {
    case int(Int)
    case other(AnyHashable)

    var any: AnyHashable {
        switch self {
        case .int(let i): return AnyHashable(i)
        case .other(let k): return k
        }
    }
    var stableHash: Int {
        switch self {
        case .int(let i): return fnv(integer: i)
        case .other(let k): return SwiftMultiplatformRuntime.stableHash(k)
        }
    }
    static func == (a: ObjectKey, b: ObjectKey) -> Bool {
        if case .int(let x) = a, case .int(let y) = b { return x == y }
        return a.any == b.any
    }
    func hash(into h: inout Hasher) { any.hash(into: &h) }
}

private func fnv(_ s: String) -> Int {
    var h: UInt64 = 0xcbf2_9ce4_8422_2325
    for b in s.utf8 { h ^= UInt64(b); h = h &* 0x100_0000_01b3 }
    return Int(truncatingIfNeeded: h)
}

/// The value of a type known to be `T`, which is small enough to lie in the `Any` itself: `as!` takes many times as long.
@inline(__always)
private func inlineValue<T: BitwiseCopyable>(_ v: Any, _: T.Type) -> T { withUnsafeBytes(of: v) { $0.load(as: T.self) } }

/// The same for a `Double`. With 32-bit pointers (WebAssembly) an `Any` keeps what is aligned to 8 bytes in a box, not in itself.
@inline(__always)
private func inlineDouble<T: BitwiseCopyable>(_ v: Any, _: T.Type) -> T {
    #if _pointerBitWidth(_64)
    return inlineValue(v, T.self)
    #else
    return v as! T
    #endif
}

/// `fnv("i:\(i)")` without making the text: the key of most lists and loops.
private func fnv(integer i: Int) -> Int {
    var digits: (UInt64, UInt64, UInt64) = (0, 0, 0)
    return withUnsafeMutableBytes(of: &digits) { d in
        var at = d.count, rest = i.magnitude
        repeat { at -= 1; d[at] = UInt8(48 + rest % 10); rest /= 10 } while rest > 0
        if i < 0 { at -= 1; d[at] = 45 }
        at -= 1; d[at] = 58
        at -= 1; d[at] = 105
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        while at < d.count { h ^= UInt64(d[at]); h = h &* 0x100_0000_01b3; at += 1 }
        return Int(truncatingIfNeeded: h)
    }
}

/// Strong-skipping equality: `==` for Equatable values, `===` for class instances, other structs field by field (`fieldsEqual`),
/// otherwise "changed" (closures must go through `rememberCallback`, which gives them identity).
public func areEqual(_ a: Any, _ b: Any) -> Bool {
    // The commonest ones, without asking the runtime for their `==`.
    let kind = storedType(a)
    if kind == storedType(b) {
        if kind == Int.self { return inlineValue(a, Int.self) == inlineValue(b, Int.self) }
        if kind == Bool.self { return inlineValue(a, Bool.self) == inlineValue(b, Bool.self) }
        if kind == Double.self {
            let x = inlineDouble(a, Double.self), y = inlineDouble(b, Double.self)
            return x == y || (x.isNaN && y.isNaN)
        }
        // These answer only for what is equal; NaN goes on to the rules below.
        if kind == String.self { return (a as! String) == (b as! String) }
        if kind == Float.self, inlineValue(a, Float.self) == inlineValue(b, Float.self) { return true }
        if kind == CGFloat.self, inlineDouble(a, CGFloat.self) == inlineDouble(b, CGFloat.self) { return true }
    }
    if let ea = a as? any Equatable { return ea.isEqualTo(b) }
    // Optionals of non-Equatable types (e.g. `SomeClass?`): compare like Kotlin, null == null,
    // otherwise compare the wrapped values.
    if let oa = a as? any _AnyOptional {
        let wa = oa._wrappedAny, wb = (b as? any _AnyOptional).map { $0._wrappedAny } ?? .some(b)
        switch (wa, wb) {
        case (nil, nil): return true
        case let (x?, y?): return areEqual(x, y)
        default: return false
        }
    }
    if let ob = b as? any _AnyOptional {
        guard let y = ob._wrappedAny else { return false }
        return areEqual(a, y)
    }
    if type(of: a) is AnyClass && type(of: b) is AnyClass {
        if kind is AnyClass, storedType(b) is AnyClass { return slotObject(a) === slotObject(b) }
        return (a as AnyObject) === (b as AnyObject)
    }
    return fieldsEqual(a, b)
}

protocol _AnyOptional { var _wrappedAny: Any? { get }; static var _wrapsClass: Bool { get } }
extension Optional: _AnyOptional {
    var _wrappedAny: Any? { self.map { $0 as Any } }
    static var _wrapsClass: Bool { Wrapped.self is AnyClass }
}

extension Equatable {
    fileprivate func isEqualTo(_ other: Any) -> Bool {
        guard let o = other as? Self else { return false }
        if self == o { return true }
        // Not a number is the same as itself here, or what gets it would run every time (as since Compose 1.13).
        if let a = self as? Double, let b = o as? Double { return a.isNaN && b.isNaN }
        if let a = self as? Float, let b = o as? Float { return a.isNaN && b.isNaN }
        // The same for a value that holds one, as a data class in Kotlin: bit for bit the same is unchanged.
        if _isPOD(Self.self) {
            return withUnsafeBytes(of: self) { x in withUnsafeBytes(of: o) { y in x.elementsEqual(y) } }
        }
        return false
    }
}

/// Marks the locals below a provider whose static values changed, so that a composition made apart from its parent (a lazy
/// item, a SubcomposeLayout slot) sees it: Compose compares the parent's whole map there (Composer.startRoot). Comparing
/// one object costs less, and values that can't be compared don't count as changed every time.
private final class StaticLocalsStamp {
    static let key = ObjectIdentifier(StaticLocalsStamp.self)
    /// The stamp of the providers above when this one was made.
    weak var parent: StaticLocalsStamp?
    init(_ parent: StaticLocalsStamp?) { self.parent = parent }
}

var staticLocalsStampKey: ObjectIdentifier { StaticLocalsStamp.key }

/// Another object than before: a static or computed value in the map is another.
func staticLocalsStamp(_ locals: LocalMap) -> AnyObject? { locals[StaticLocalsStamp.key] as? StaticLocalsStamp }

/// One recorded slot-table edit (Compose's ChangeList operations). Positions are implicit: the
/// SlotWriter replays them in the composer's traversal order, so each op applies at the writer's
/// cursor or to the group it has entered.
enum SlotOp {
    case enter                                         // step into the existing group at the cursor
    case insert(key: Int, objectKey: ObjectKey?, flags: GroupFlags, anchor: Anchor?)
    case move(rank: Int)                               // bring the rank-th following sibling to the cursor
    case skip                                          // step over the group at the cursor
    case skipToEnd                                     // step over all remaining children
    case remove                                        // delete the group at the cursor
    case removeKeeping([NestedMovable])                // delete it, first lifting movable content out of it
    case liftMovable                                   // lift the movable group at the cursor out of the table
    case setObjectKey(ObjectKey?)                    // retag the entered group (ReusableContent)
    case deactivateToEnd                               // clear remembered values and scopes in the remaining children, keep them
    case appendSlot(Any)                               // add an own slot to the entered group
    case setSlot(index: Int, value: Any)               // overwrite own slot `index`
    case trimSlots(keep: Int)                          // drop own slots past `keep`
    case end                                           // leave the group, fixing its sizes
}

/// Movable content found inside a removed group (offsets relative to that group and its data).
struct NestedMovable {
    let groupOffset: Int
    let dataOffset: Int
}

/// Reads the current slot table (never writes it) and records what must change.
///
/// Same algorithm as androidx.compose.runtime.ComposerImpl:
///  - groups are matched positionally while keys agree; on the first mismatch in a parent, the
///    remaining old children are collected into `Pending` key infos and each new child takes the first
///    unused info with its key (a move if others precede it) or is inserted;
///  - unvisited old children are removed when the parent ends (their remembered values forgotten,
///    their nodes removed);
///  - restart groups store a RecomposeScope and the parameters; unchanged parameters skip the body,
///    and recomposition walks from the root only into groups that contain invalid scopes.
/// Everything the pass decides (table ops, node changes, scope releases, observations, lambda refreshes,
/// RememberObserver callbacks, SideEffects) goes into a PendingComposition; nothing is visible until apply.
public final class Composer {
    /// The composer currently composing on this thread, if any (`currentComposer`).
    public static var current: Composer? { ComposeThreadState.current.composers.last }
    static let rootKey = 0x00C0_FFEE
    /// Group key of movable content; its object key is the MovableContent instance.
    static let movableKey = 0x4D0F_C0DE
    static let movableBodyKey = 0x4D0F_B0D1

    public unowned let composition: Composition
    /// The composition's own. Kept here too: asking through `composition` counts a reference each time, and every group asks several times.
    let table: SlotTable

    struct KeyInfo {
        let key: Int, objectKey: ObjectKey?, index: Int, data: Int, nodes: Int, size: Int, dataSize: Int
        var used = false
    }

    /// The old children that are left once keys stopped matching (Compose's Pending). Finding one by its key and counting what is
    /// still in front of it take the logarithm of their number, so a long list turned around isn't worked through for each child.
    final class Pending {
        private(set) var infos: [KeyInfo]
        private struct Key: Hashable { let key: Int, objectKey: ObjectKey? }
        /// The children of each key, the next one last.
        private var byKey: [Key: [Int]] = [:]
        /// Fenwick trees over the unused children: how many, and how many nodes they have.
        private var counts: [Int] = [], nodes: [Int] = []
        private var first = 0
        private var indexed = false

        init(_ infos: [KeyInfo]) { self.infos = infos }

        /// Takes the next unused child with this key, with the number of unused ones in front of it and their nodes.
        func take(_ key: Int, _ objectKey: ObjectKey?) -> (info: KeyInfo, rank: Int, nodesBefore: Int)? {
            while first < infos.count, infos[first].used { first += 1 }
            guard first < infos.count else { return nil }
            if infos[first].key == key, infos[first].objectKey == objectKey { return (use(first), 0, 0) }
            if infos.count - first <= 16 {
                var rank = 1, before = infos[first].nodes
                for i in (first + 1)..<infos.count where !infos[i].used {
                    if infos[i].key == key, infos[i].objectKey == objectKey { return (use(i), rank, before) }
                    rank += 1; before += infos[i].nodes
                }
                return nil
            }
            if !indexed { index() }
            let k = Key(key: key, objectKey: objectKey)
            while let i = byKey[k]?.popLast() {
                if infos[i].used { continue }
                let rank = sum(counts, i), before = sum(nodes, i)
                return (use(i), rank, before)
            }
            return nil
        }
        /// Every child that nobody took, in order.
        func takeRest(_ f: (KeyInfo) -> Void) {
            for i in first..<infos.count where !infos[i].used { infos[i].used = true; f(infos[i]) }
        }

        private func use(_ i: Int) -> KeyInfo {
            infos[i].used = true
            if indexed {
                let n = infos[i].nodes
                var k = i + 1
                while k <= infos.count { counts[k] -= 1; nodes[k] -= n; k += k & -k }
            }
            return infos[i]
        }
        /// The sum over the children before `i`.
        private func sum(_ tree: [Int], _ i: Int) -> Int {
            var k = i, out = 0
            while k > 0 { out += tree[k]; k -= k & -k }
            return out
        }
        private func index() {
            indexed = true
            counts = [Int](repeating: 0, count: infos.count + 1); nodes = counts
            for i in infos.indices.reversed() where !infos[i].used {
                byKey[Key(key: infos[i].key, objectKey: infos[i].objectKey), default: []].append(i)
                counts[i + 1] = 1; nodes[i + 1] = infos[i].nodes
            }
            for k in 1..<counts.count {
                let up = k + (k & -k)
                if up < counts.count { counts[up] += counts[k]; nodes[up] += nodes[k] }
            }
        }
    }

    struct Frame {
        var group: Int              // old group index (-1 for the virtual top frame or an inserted group)
        var inserting: Bool
        var flags: GroupFlags
        var end: Int                // old end of the children range
        var reader: Int             // next old child (positional mode)
        var ownStart: Int           // old data start of own slots
        var ownCount: Int           // old own slot count
        var ownRead: Int
        var childrenStarted: Bool
        var slotCursor: Int         // old data position of `reader`
        var pending: Pending?       // remaining old children once keys stopped matching
        var nodes: Int              // nodes emitted by children so far (new order)
        var nodeBase: Int
        var node: AnyObject
        var providersInvalid: Bool
        var locals: LocalMap
        var keyHash: Int            // Compose's compositeKeyHash: path of group keys from the root
        var createdAt = -1          // node groups: index the new node was inserted at (bottom-up insert on end)
        var movable = false         // inside movable content
    }

    @exclusivity(unchecked) private var frames: [Frame] = []
    @exclusivity(unchecked) private var ops: [SlotOp] = []
    @exclusivity(unchecked) private var changes: [Change] = []
    private var remembered: [RememberObserver] = []
    private var forgotten: [RememberObserver] = []
    /// The old data position of each of `forgotten`.
    private var forgottenAt: [Int] = []
    private var sideEffects: [() -> Void] = []
    private var releases: [RecomposeScope] = []
    private var ran: [RecomposeScope] = []
    private var reads: [(ObjectIdentifier, RecomposeScope)] = []
    /// Position in `reads` of each state's last write during this pass (Compose's imminent invalidation:
    /// a scope that read a state only after the pass wrote it already saw the new value).
    private var writePositions: [ObjectIdentifier: Int] = [:]
    /// How many ops the last pass made, to make room for as many at once.
    private var lastOpsCount = 0
    private var undo: [Undo] = []
    private var scopeStack: [RecomposeScope] = []
    private var passObserver: CompositionObserver?
    /// Movable content of this pass that waits for state from somewhere else (`MovableContentStore`).
    private var movableInserts: [MovableInsert] = []
    /// ReusableContent groups being reused: restore `reusing` when the group at that depth ends.
    private var reusingRestore: [(depth: Int, previous: Bool)] = []
    public private(set) var reusing = false
    public private(set) var isComposing = false
    private var fullPass = false

    // Pausable composition and error recovery.
    /// > 0 inside a `disallowComposableCalls` lambda (remember's calculation).
    public internal(set) var disallowDepth = 0
    /// Hot reload: no body skips in the next pass (new code runs everywhere, state is kept).
    var forceRecomposeAll = false
    /// Set by PausedComposition.resume: asked before running each restart group body.
    var shouldPause: (() -> Bool)?
    private var bodiesRunThisPass = 0
    private var pausedScopes: [RecomposeScope] = []
    /// First error reported in this pass (`reportCompositionError`); the pass is abandoned on apply.
    public private(set) var failure: Error?
    private var failureTrace: ComposeStackTrace?
    /// For errors that happen later, in layout or draw.
    public var errorContext: CompositionErrorContext { CompositionErrorContext(composition: composition) }

    init(composition: Composition) { self.composition = composition; table = composition.table }

    public var currentLocals: LocalMap { frames.last?.locals ?? composition.parentLocals }
    var stackSizes: [Int] { [frames.count, ops.count, changes.count, remembered.count, forgotten.count, sideEffects.count, undo.count, scopeStack.count] }
    /// Hash of the group-key path to the current position: stable across recompositions and launches,
    /// used by rememberSaveable to find its saved value.
    /// What a pass leaves on the composer's stacks: the same after every pass (tests; Compose's `stacksSize`).
    public var currentCompositeKeyHash: Int { frames.last?.keyHash ?? 0 }

    private static func combineKey(_ parent: Int, _ key: Int, _ objectKey: ObjectKey?) -> Int {
        // Movable content has the same keys wherever it is composed, and after a restart: as in Compose, what it saves
        // comes back. Its object key is the instance, new in every process.
        if key == Composer.movableKey { return key }
        var h = parent &* 31 &+ key
        if let ok = objectKey { h = h &* 31 &+ ok.stableHash }
        return h
    }
    /// Asking for it makes the scope one that can be invalidated (Compose's `recordUsed`).
    public var currentRecomposeScope: RecomposeScope? {
        let scope = scopeStack.last
        scope?.used = true
        return scope
    }
    /// Tooling looks into this composition: every restart scope is kept (Compose's forceRecomposeScopes).
    private var keepsAllScopes = false

    // MARK: Passes

    func composeRoot(reusing: Bool) -> PendingComposition {
        begin(full: true, reusing: reusing)
        if let tables = LocalInspectionTables.value(in: composition.parentLocals) { tables.add(composition); keepsAllScopes = true }
        // The parent's static locals changed since this composition was last made: nothing may skip.
        let stamp = composition.parentLocals[StaticLocalsStamp.key] as? StaticLocalsStamp
        let forced = composition.forcesNextPass, previous = composition.parentStamp
        if forced || previous !== stamp {
            composition.forcesNextPass = false
            composition.parentStamp = stamp
            frames[0].providersInvalid = true
            // An abandoned pass hasn't taken the change: the next one still has it to do.
            undo.append(.run { [unowned composition] in composition.parentStamp = previous; composition.forcesNextPass = forced; composition.parentChanged = true })
        }
        let content = composition.content ?? {}
        restartable(Composer.rootKey, [composition.contentGeneration], content)
        return end()
    }

    func recompose() -> PendingComposition {
        begin(full: false, reusing: false)
        recomposeToGroupEnd()
        return end()
    }

    private var savedCallSite = 0, savedTurns = CallSite.Turns()

    private func begin(full: Bool, reusing: Bool) {
        precondition(!isComposing, "A composition cannot be composed re-entrantly")
        isComposing = true
        savedCallSite = CallSite.current
        savedTurns = ComposeThreadState.current.turns
        CallSite.current = 0                 // every composition starts from the same salt, also one made inside a loop
        ComposeThreadState.current.turns = CallSite.Turns()
        fullPass = full
        self.reusing = reusing
        ops = []; ops.reserveCapacity(lastOpsCount); changes = []; remembered = []; forgotten = []; forgottenAt = []; sideEffects = []
        releases = []; ran = []; reads = []; undo = []
        movableInserts = []; reusingRestore = []
        bodiesRunThisPass = 0; pausedScopes = []; failure = nil; disallowDepth = 0
        frames.removeAll(keepingCapacity: true)
        frames.append(Frame(group: -1, inserting: false, flags: [], end: table.groupsCount, reader: 0, ownStart: 0,
                            ownCount: 0, ownRead: 0, childrenStarted: true, slotCursor: 0, pending: nil, nodes: 0,
                            nodeBase: 0, node: composition.rootNode, providersInvalid: false,
                            locals: composition.parentLocals, keyHash: composition.parentKeyHash))
        ComposeThreadState.current.composers.append(self)
        // Asked once a pass (Compose pins it): one set while composing hears the next pass.
        passObserver = composition.currentObserver
        if let observer = passObserver {
            observer.onBeginComposition(composition)
            Snapshot.pushReadObserver { [unowned self] state in
                self.recordRead(state)
                if let scope = self.scopeStack.last { observer.onReadInScope(scope, state) }
            }
        } else {
            Snapshot.pushReadObserver { [unowned self] state in self.recordRead(state) }
        }
        writePositions = [:]
        Snapshot.pushWriteObserver { [unowned self] state in
            let id = ObjectIdentifier(state)
            self.writePositions[id] = self.reads.count
            self.invalidateAhead(id)
        }
    }

    private func end() -> PendingComposition {
        if fullPass { removeRemaining() } else { skipRemaining() }
        precondition(frames.count == 1, "unbalanced startGroup/endGroup")
        frames.removeAll(keepingCapacity: true)
        lastOpsCount = ops.count
        Snapshot.popReadObserver()
        Snapshot.popWriteObserver()
        ComposeThreadState.current.composers.removeLast()
        CallSite.current = savedCallSite
        ComposeThreadState.current.turns = savedTurns
        isComposing = false
        reusing = false
        passObserver?.onEndComposition(composition)
        passObserver = nil
        let pending = PendingComposition(
            composition: composition, ops: ops, changes: changes, remembered: remembered,
            forgotten: inSlotOrder(forgotten, forgottenAt), sideEffects: sideEffects, releases: releases, ran: ran, reads: reads,
            undo: undo)
        pending.movableInserts = movableInserts
        pending.error = failure
        if failure != nil { pending.composeStackTrace = failureTrace }
        pending.pausedScopes = pausedScopes
        pending.satisfiedReads = satisfiedReads()
        writePositions = [:]
        pausedScopes = []; failure = nil
        ops = []; changes = []; remembered = []; forgotten = []; forgottenAt = []; sideEffects = []
        releases = []; ran = []; reads = []; undo = []
        movableInserts = []
        return pending
    }

    /// Compose's imminent invalidation: a scope further on in the table that read what this pass writes runs in this pass. What it
    /// reads then comes after the write, so applying does not invalidate it again (`satisfiedReads`).
    private func invalidateAhead(_ state: ObjectIdentifier) {
        guard !composition.isComposingConcurrently, composition.observations.isRead(state),
              let next = frames.last(where: { !$0.inserting })?.reader else { return }
        composition.observations.forEachScope(of: state) { scope in
            if let anchor = scope.anchor, anchor.isValid, anchor.location >= next { scope.invalidate(by: state) }
        }
    }

    /// For each state written in this pass: the scopes whose reads of it all came after its last write.
    private func satisfiedReads() -> [ObjectIdentifier: Set<ObjectIdentifier>] {
        guard !writePositions.isEmpty else { return [:] }
        var after: [ObjectIdentifier: Set<ObjectIdentifier>] = [:], before: [ObjectIdentifier: Set<ObjectIdentifier>] = [:]
        for (i, (state, scope)) in reads.enumerated() {
            guard let w = writePositions[state] else { continue }
            if i >= w { after[state, default: []].insert(ObjectIdentifier(scope)) }
            else { before[state, default: []].insert(ObjectIdentifier(scope)) }
        }
        for (state, b) in before { after[state]?.subtract(b) }
        return after
    }

    private func recordRead(_ state: StateObject) {
        if let scope = scopeStack.last {
            scope.used = true
            reads.append((ObjectIdentifier(state), scope))
        }
    }

    // MARK: Frames

    private func pushExisting(_ g: Int, data: Int) {
        let p = frames.count - 1
        let own = table.dataCounts[g]
        frames.append(Frame(group: g, inserting: false, flags: table.flags[g], end: g + table.sizes[g],
                            reader: g + 1, ownStart: data, ownCount: own, ownRead: 0, childrenStarted: false,
                            slotCursor: data + own, pending: nil, nodes: 0, nodeBase: frames[p].nodeBase + frames[p].nodes,
                            node: frames[p].node, providersInvalid: frames[p].providersInvalid, locals: frames[p].locals,
                            keyHash: Composer.combineKey(frames[p].keyHash, table.keys[g], table.objectKeys[g]),
                            movable: frames[p].movable || table.keys[g] == Composer.movableKey))
    }

    private func pushInserted(_ flags: GroupFlags, key: Int, objectKey: ObjectKey?) {
        let p = frames.count - 1
        frames.append(Frame(group: -1, inserting: true, flags: flags, end: 0, reader: 0, ownStart: 0, ownCount: 0,
                            ownRead: 0, childrenStarted: false, slotCursor: 0, pending: nil, nodes: 0,
                            nodeBase: frames[p].nodeBase + frames[p].nodes, node: frames[p].node, providersInvalid: frames[p].providersInvalid,
                            locals: frames[p].locals, keyHash: Composer.combineKey(frames[p].keyHash, key, objectKey),
                            movable: frames[p].movable || key == Composer.movableKey))
    }

    // MARK: Groups

    /// Starts a plain group. Returns true if it was newly inserted.
    @discardableResult
    public func startGroup(_ key: Int, objectKey: AnyHashable? = nil) -> Bool {
        startGroup(key, objectKey: objectKey.map(ObjectKey.other), flags: [])
    }

    @discardableResult
    func startGroup(_ key: Int, objectKey: ObjectKey?, flags: GroupFlags) -> Bool {
        assert(disallowDepth == 0, "Composable calls are not allowed inside a @DisallowComposableCalls lambda (e.g. remember's calculation)")
        finishOwnSlots()
        let p = frames.count - 1
        if frames[p].inserting {
            insertNewGroup(key, objectKey, flags)
            return true
        }
        if frames[p].pending == nil, frames[p].reader < frames[p].end,
           table.keys[frames[p].reader] == key, table.objectKeys[frames[p].reader] == objectKey {
            let g = frames[p].reader, data = frames[p].slotCursor
            frames[p].reader += table.sizes[g]
            frames[p].slotCursor += table.dataSizes[g]
            ops.append(.enter)
            pushExisting(g, data: data)
            return false
        }
        if frames[p].pending == nil { buildPending(p) }
        guard let (info, rank, nodesBefore) = frames[p].pending!.take(key, objectKey) else {
            insertNewGroup(key, objectKey, flags)
            return true
        }
        if rank > 0 {
            ops.append(.move(rank: rank))
            if info.nodes > 0, nodesBefore > 0 {        // (to its own place is no move)
                let base = frames[p].nodeBase + frames[p].nodes
                // Neighbours that move together go in one step, as in Compose.
                if case let .move(parent, from, to, count)? = changes.last, parent === frames[p].node,
                   from == base + nodesBefore - count, to == base - count {
                    changes[changes.count - 1] = .move(parent: parent, from: from, to: to, count: count + info.nodes)
                } else {
                    changes.append(.move(parent: frames[p].node, from: base + nodesBefore, to: base, count: info.nodes))
                }
            }
        }
        ops.append(.enter)
        pushExisting(info.index, data: info.data)
        return false
    }

    private func insertNewGroup(_ key: Int, _ objectKey: ObjectKey?, _ flags: GroupFlags) {
        ops.append(.insert(key: key, objectKey: objectKey, flags: flags, anchor: nil))
        pushInserted(flags, key: key, objectKey: objectKey)
    }

    // MARK: Movable content

    /// Whether the current position is inside movable content, which may move to other locals.
    var isInMovableContent: Bool { frames.last?.movable ?? false }

    /// The movable group's own slot: what this invocation was called with (Compose's `updateSlot(parameter)`).
    func movableParameter<Args>(_ args: Args) -> MovableParameter<Args> {
        let old = nextSlot()
        if let box = old as? MovableParameter<Args> {
            let previous = box.value, previousLocals = box.locals
            box.value = args
            box.locals = currentLocals
            undo.append(.run { box.value = previous; box.locals = previousLocals })
            return box
        }
        let box = MovableParameter(args)
        box.locals = currentLocals
        updateSlot(box)
        return box
    }

    /// Leaves a movable body that waits for state from elsewhere as it is (empty when new). It is filled
    /// after apply, by moved state or by composing it then (Compose's `insertMovableContent`).
    func leaveForMovableInsert(_ scope: RecomposeScope) {
        scope.used = true
        ran.append(scope)
        if scope.isInvalid { undo.append(.run { scope.isInvalid = true }) }
        scope.isInvalid = false
        finishOwnSlots()
        skipRemaining()
    }

    func recordMovableInsert(_ insert: MovableInsert) { movableInserts.append(insert) }

    private func buildPending(_ p: Int) {
        var infos: [KeyInfo] = []
        var g = frames[p].reader, data = frames[p].slotCursor
        while g < frames[p].end {
            infos.append(KeyInfo(key: table.keys[g], objectKey: table.objectKeys[g], index: g, data: data,
                                 nodes: table.nodeCounts[g], size: table.sizes[g], dataSize: table.dataSizes[g]))
            data += table.dataSizes[g]
            g += table.sizes[g]
        }
        frames[p].pending = Pending(infos)
        frames[p].reader = frames[p].end
        frames[p].slotCursor = data
    }

    /// Compose's ReusableContent group: when `objectKey` changes at the same position, the group's
    /// nodes are reused and its state is reset (remembered values recomputed, no skipping), instead of
    /// removing the group and inserting a new one.
    public func startReusableGroup(_ key: Int, objectKey id: AnyHashable) {
        let objectKey = ObjectKey.other(id)
        finishOwnSlots()
        let p = frames.count - 1
        if !frames[p].inserting, frames[p].pending == nil, frames[p].reader < frames[p].end,
           table.keys[frames[p].reader] == key, table.objectKeys[frames[p].reader] != objectKey {
            let g = frames[p].reader, data = frames[p].slotCursor
            frames[p].reader += table.sizes[g]
            frames[p].slotCursor += table.dataSizes[g]
            ops.append(.enter)
            ops.append(.setObjectKey(objectKey))
            pushExisting(g, data: data)
            frames[frames.count - 1].keyHash = Composer.combineKey(frames[p].keyHash, key, objectKey)
            reusingRestore.append((frames.count, reusing))
            reusing = true
            return
        }
        startGroup(key, objectKey: objectKey, flags: [])
    }

    public func endGroup() {
        if let r = reusingRestore.last, r.depth == frames.count {
            reusing = r.previous
            reusingRestore.removeLast()
        }
        finishOwnSlots()
        removeRemaining()
        let f = frames.removeLast()
        ops.append(.end)
        frames[frames.count - 1].nodes += f.flags.contains(.node) ? 1 : f.nodes
        if f.createdAt >= 0 {
            changes.append(.insertBottomUp(parent: frames[frames.count - 1].node, index: f.createdAt, node: f.node))
        }
    }

    // MARK: ReusableContentHost

    /// Group of `ReusableContentHost(active)`: own slot 0 is the last `active`. Becoming active again
    /// composes the kept children in reuse mode (nodes reused, state recreated).
    /// Returns whether `active` is another value than last time, which `deactivateToEndGroup` takes.
    @discardableResult
    public func startReusableContentHost(_ key: Int, active: Bool) -> Bool {
        startGroup(key, objectKey: nil, flags: [])
        let old = nextSlot()
        let wasActive = old as? Bool
        if wasActive != active { updateSlot(active) }
        if active, wasActive == false {
            reusingRestore.append((frames.count, reusing))
            reusing = true
        }
        return wasActive != active
    }

    /// Inactive ReusableContentHost: the remaining children stay (with their nodes) but their remembered
    /// values are forgotten and their restart scopes released, as if deleted (Compose's
    /// `deactivateToEndGroup`).
    public func deactivateToEndGroup(changed: Bool = true) {
        // It was inactive already: its nodes have heard of it, and nothing in there is left to forget.
        if !changed { return skipRemaining() }
        finishOwnSlots()
        let i = frames.count - 1
        if frames[i].inserting { return }
        precondition(frames[i].pending == nil, "deactivateToEndGroup after keys diverged")
        guard frames[i].reader < frames[i].end else { return }
        var g = frames[i].reader
        var d = frames[i].slotCursor
        while g < frames[i].end {
            for k in d..<(d + table.dataSizes[g]) { forget(k, deactivating: true) }
            frames[i].nodes += table.nodeCounts[g]
            d += table.dataSizes[g]
            g += table.sizes[g]
        }
        frames[i].reader = g
        frames[i].slotCursor = d
        ops.append(.deactivateToEnd)
    }

    private func removeOld(index: Int, data: Int, dataSize: Int, nodes: Int) {
        let i = frames.count - 1
        if nodes > 0 {
            let node = frames[i].node, at = frames[i].nodeBase + frames[i].nodes
            // Neighbours go in one step, as in Compose.
            if case let .remove(parent, index, count)? = changes.last, parent === node, index == at {
                changes[changes.count - 1] = .remove(parent: node, index: at, count: count + nodes)
            } else {
                changes.append(.remove(parent: node, index: at, count: nodes))
            }
        }
        // Movable content is not forgotten: it is lifted out on apply and offered to whoever composes the
        // same content, here or in another composition (Compose's `reportFreeMovableContent`).
        if composition.holdsMovableState(at: index, data: data) {
            ops.append(.liftMovable)
            return
        }
        // Movable content nested in the removed group is lifted out too (outermost ones only).
        var nested: [NestedMovable] = []
        var kept: [Range<Int>] = []
        func scan(_ start: Int, _ startData: Int, _ end: Int) {
            var g = start, d = startData
            while g < end {
                if composition.holdsMovableState(at: g, data: d) {
                    nested.append(NestedMovable(groupOffset: g - index, dataOffset: d - data))
                    kept.append(d..<(d + table.dataSizes[g]))
                } else {
                    scan(g + 1, d + table.dataCounts[g], g + table.sizes[g])
                }
                d += table.dataSizes[g]
                g += table.sizes[g]
            }
        }
        if composition.hasMovableContent { scan(index + 1, data + table.dataCounts[index], index + table.sizes[index]) }
        for k in data..<(data + dataSize) where !kept.contains(where: { $0.contains(k) }) { forget(k) }
        ops.append(nested.isEmpty ? .remove : .removeKeeping(nested))
    }

    private func removeRemaining() {
        let i = frames.count - 1
        if frames[i].inserting { return }
        if let pending = frames[i].pending {
            pending.takeRest { removeOld(index: $0.index, data: $0.data, dataSize: $0.dataSize, nodes: $0.nodes) }
        } else {
            while frames[i].reader < frames[i].end {
                let g = frames[i].reader
                removeOld(index: g, data: frames[i].slotCursor, dataSize: table.dataSizes[g], nodes: table.nodeCounts[g])
                frames[i].slotCursor += table.dataSizes[g]
                frames[i].reader += table.sizes[g]
            }
        }
    }

    private func forget(_ k: Int, deactivating: Bool = false) {
        let v = table.slots[k]
        if let h = rememberedHolder(v) {
            if deactivating && h.observer is ReusableRememberObserver { return }
            forgotten.append(h.observer)
            forgottenAt.append(k)
        } else if let s = recomposeScope(v) {
            releases.append(s)           // released on apply; an abandoned pass keeps it alive
        } else if hasLifecycleNodes, let node = v as? ComposeNodeLifecycleCallback {
            forgotten.append(LeavingNode(node, released: !deactivating))
            forgottenAt.append(k)
        }
    }

    /// Compose's RememberEventDispatcher tells what a pass dropped from the last slot to the first. A group that left is only seen
    /// when its parent ends, after the siblings behind it have run, so what was dropped is put back in the order of its slots.
    private func inSlotOrder(_ observers: [RememberObserver], _ at: [Int]) -> [RememberObserver] {
        var sorted = true
        for i in at.indices.dropFirst() where at[i] < at[i - 1] { sorted = false; break }
        if sorted { return observers }
        return at.indices.sorted { at[$0] < at[$1] }.map { observers[$0] }
    }

    // MARK: Slots

    /// Own slots are read before any child group starts; unread old ones are dropped.
    private func finishOwnSlots() {
        let i = frames.count - 1
        if frames[i].childrenStarted { return }
        frames[i].childrenStarted = true
        // Field by field, here and below: a copy of the frame counts the references of all it holds, for every group.
        if !frames[i].inserting && frames[i].ownRead < frames[i].ownCount {
            let read = frames[i].ownRead, start = frames[i].ownStart, count = frames[i].ownCount
            for k in (start + read)..<(start + count) { forget(k) }
            ops.append(.trimSlots(keep: read))
        }
    }

    @usableFromInline func nextSlot() -> Any {
        let i = frames.count - 1
        precondition(!frames[i].childrenStarted, "slots must be read before child groups start")
        let index = frames[i].ownRead
        frames[i].ownRead += 1
        if !frames[i].inserting && index < frames[i].ownCount {
            return table.slots[frames[i].ownStart + index]
        }
        ops.append(.appendSlot(EmptySlot.value))
        return EmptySlot.value
    }

    /// Overwrites own slot `index` of the current group (already read with nextSlot).
    func updateSlot(_ v: Any, at index: Int) {
        let f = frames[frames.count - 1]
        if (f.inserting || index >= f.ownCount) {
            // Appended this pass: patch the appendSlot op for that slot.
            var appended = 0
            for k in stride(from: ops.count - 1, through: 0, by: -1) {
                if case .appendSlot = ops[k] {
                    let slotIndex = f.ownRead - 1 - appended
                    if slotIndex == index { ops[k] = .appendSlot(v); return }
                    appended += 1
                } else if case .enter = ops[k] { break } else if case .insert = ops[k] { break }
            }
            ops.append(.setSlot(index: index, value: v))
        } else {
            ops.append(.setSlot(index: index, value: v))
        }
    }

    func updateSlot(_ v: Any) {
        let f = frames[frames.count - 1]
        let index = f.ownRead - 1
        if (f.inserting || index >= f.ownCount), case .appendSlot(let placeholder)? = ops.last, placeholder is EmptySlot {
            ops[ops.count - 1] = .appendSlot(v)
        } else {
            ops.append(.setSlot(index: index, value: v))
        }
    }

    // MARK: Skipping and recomposition

    private func skipCurrentGroup() {
        let i = frames.count - 1
        let g = frames[i].reader
        frames[i].slotCursor += table.dataSizes[g]
        frames[i].nodes += table.nodeCounts[g]
        frames[i].reader += table.sizes[g]
        ops.append(.skip)
    }

    private func skipRemaining() {
        finishOwnSlots()
        let i = frames.count - 1
        if frames[i].inserting { return }
        precondition(frames[i].pending == nil, "cannot skip after keys diverged")
        guard frames[i].reader < frames[i].end else { return }
        while frames[i].reader < frames[i].end {
            let g = frames[i].reader
            frames[i].slotCursor += table.dataSizes[g]
            frames[i].nodes += table.nodeCounts[g]
            frames[i].reader += table.sizes[g]
        }
        ops.append(.skipToEnd)
    }

    /// Skips the rest of the current group, but still recomposes invalid scopes nested inside it.
    public func skipToGroupEnd() {
        finishOwnSlots()
        let f = frames[frames.count - 1]
        if !f.inserting && composition.hasInvalidation(in: f.reader..<f.end) {
            recomposeToGroupEnd()
        } else {
            skipRemaining()
        }
    }

    private func recomposeToGroupEnd() {
        finishOwnSlots()
        while true {
            let i = frames.count - 1
            guard let scope = composition.nextInvalidScope(from: frames[i].reader, to: frames[i].end),
                  let loc = scope.anchor?.location else { break }
            while frames[i].reader + table.sizes[frames[i].reader] <= loc { skipCurrentGroup() }
            if frames[i].reader == loc {
                let runs = scope.stillNeedsToRun()
                if !runs { scope.isInvalid = false }
                if runs, let block = scope.block {
                    block()                       // re-enters its own restart group at the reader
                } else {
                    composition.dropSatisfied(scope)
                    skipCurrentGroup()
                }
            } else {
                enterGroupWithoutRunning()
                recomposeToGroupEnd()
                endGroup()
            }
        }
        skipRemaining()
    }

    /// Steps into an ancestor of an invalid scope without running its code.
    private func enterGroupWithoutRunning() {
        let p = frames.count - 1
        let g = frames[p].reader, data = frames[p].slotCursor
        frames[p].reader += table.sizes[g]
        frames[p].slotCursor += table.dataSizes[g]
        ops.append(.enter)
        pushExisting(g, data: data)
        let i = frames.count - 1
        frames[i].ownRead = frames[i].ownCount
        if frames[i].flags.contains(.node) {
            frames[i].node = slotObject(table.slots[frames[i].ownStart])
            frames[i].nodeBase = 0
        }
        if frames[i].flags.contains(.provider), let m = table.slots[frames[i].ownStart] as? LocalMap {
            frames[i].locals = m
        }
    }

    // MARK: Restart groups (what the compiler plugin emits around every @Composable)

    private var lastRestartKey = 0

    /// The group of a `@Composable` function that doesn't restart by itself. `key`: the function's.
    public func startReplaceGroup(_ key: Int) { startGroup(CallSite.groupKey(key), objectKey: nil, flags: []) }

    public func startRestartGroup(_ key: Int) -> RecomposeScope {
        lastRestartKey = key
        startGroup(CallSite.groupKey(key), objectKey: nil, flags: .restart)
        let v = nextSlot()
        if let s = recomposeScope(v) {
            s.key = key
            if keepsAllScopes { s.used = true }
            if s.localsChanged {
                s.localsChanged = false
                undo.append(.run { s.localsChanged = true })
                frames[frames.count - 1].providersInvalid = true
            }
            return s
        }
        let f = frames[frames.count - 1]
        let scope: RecomposeScope
        if f.inserting {
            // The group doesn't exist yet: the anchor is bound when the writer inserts it.
            scope = RecomposeScope(composition: composition, anchor: Anchor(-1))
            if let idx = ops.lastIndex(where: { if case .insert = $0 { return true } else { return false } }),
               case let .insert(k, ok, fl, _) = ops[idx] {
                ops[idx] = .insert(key: k, objectKey: ok, flags: fl, anchor: scope.anchor)
            }
        } else {
            scope = RecomposeScope(composition: composition, anchor: table.anchor(at: f.group))
        }
        scope.key = key
        if keepsAllScopes { scope.used = true }
        updateSlot(scope)
        return scope
    }

    /// Stores `value` in the next slot; true if it differs from the stored one (Compose's `changed`).
    public func changed(_ value: Any) -> Bool {
        let old = nextSlot()
        if reusing || isEmptySlot(old) || !areEqual(old, value) {
            updateSlot(value)
            return true
        }
        return false
    }

    // The same for a value whose type is known: no protocol casts while it stays equal.
    public func changed(_ value: Int) -> Bool { changedValue(value) }
    public func changed(_ value: Float) -> Bool { changedValue(value) }
    public func changed(_ value: Double) -> Bool { changedValue(value) }
    public func changed(_ value: Bool) -> Bool { changedValue(value) }
    public func changed(_ value: String) -> Bool { changedValue(value) }

    private func changedValue<V: Equatable>(_ value: V) -> Bool {
        let old = nextSlot()
        if !reusing {
            if storedType(old) == V.self, (old as! V) == value { return false }
            // NaN, or another type was stored.
            if !isEmptySlot(old), areEqual(old, value) { return false }
        }
        updateSlot(value)
        return true
    }

    /// `changed` for a key of `remember`. Inlinable so that `==` is specialized where the key's type is known.
    @inlinable func changedKey<K: Hashable>(_ key: K) -> Bool {
        let old = nextSlot()
        if !reusing, storedType(old) == K.self, (old as! K) == key { return false }
        return replaceKey(old, AnyHashable(key), key)
    }

    /// What isn't simply equal is compared as the variadic `remember` does it, both as AnyHashable: NaN, another stored type.
    @usableFromInline func replaceKey(_ old: Any, _ key: AnyHashable, _ value: Any) -> Bool {
        if !reusing, !isEmptySlot(old) {
            let erased: Any = (old as? AnyHashable).map { $0 as Any } ?? old
            if areEqual(erased, key) { return false }
        }
        updateSlot(value)
        return true
    }

    // MARK: Pausing and failure

    /// Whether `restartable` should postpone this body: a pausable pass asked to pause (after at least
    /// one body ran in this slice), or the pass already failed (its result is discarded anyway).
    public func shouldDeferBody() -> Bool {
        if failure != nil { return true }
        guard let check = shouldPause, bodiesRunThisPass > 0 else { return false }
        return check()
    }

    /// Android and Linux ask as Compose does: only for content being inserted or reused, and never for a body that was
    /// put off before, so a slice runs all of those. The composition's own content is never put off either (`invokeComposable`
    /// runs it with the flag of a restart). Apple keeps its shorter slices, which hold a frame's time better.
    func shouldDeferBody(_ scope: RecomposeScope) -> Bool {
        #if os(Android) || os(Linux) || os(WASI)
        if failure != nil { return true }
        guard let check = shouldPause, !scope.isPaused, frames.count > 2, reusing || frames[frames.count - 1].inserting else { return false }
        return check()
        #else
        return shouldDeferBody()
        #endif
    }

    /// Leaves the restart group's children as they are and, in a pausable pass, queues the body for the
    /// next slice (its parameters were already stored).
    public func deferBody(_ scope: RecomposeScope) {
        scope.used = true                // its body is run from its block
        if failure == nil {
            pausedScopes.append(scope)
            if !scope.isPaused { undo.append(.run { scope.isPaused = false; scope.pausedReusing = false }) }     // a pass that is given up leaves no mark
            scope.isPaused = true
            if reusing { scope.pausedReusing = true }
        }
        finishOwnSlots()
        skipRemaining()
    }

    /// Records an error for this pass (first one wins). The pass is abandoned instead of applied.
    public func reportError(_ error: Error) {
        if failure == nil {
            failure = error
            failureTrace = currentComposeStackTrace
        }
    }

    public func canSkip(_ scope: RecomposeScope) -> Bool {
        let f = frames[frames.count - 1]
        return !scope.isInvalid && !reusing && !f.providersInvalid && !f.inserting && !forceRecomposeAll
    }

    /// Whether the locals here are the ones of the last pass, for what keeps them (a lazy list's items).
    public var localsUnchanged: Bool {
        let f = frames[frames.count - 1]
        return !reusing && !f.providersInvalid && !f.inserting && !forceRecomposeAll
    }

    /// Bodies that re-ran (recompositions: not first compositions or lazy reuse refills), since launch.
    /// Diagnostics read the per-frame difference.
    nonisolated(unsafe) public static var recomposedBodies = 0

    public func runBody(_ scope: RecomposeScope, _ content: () -> Void) {
        bodiesRunThisPass += 1
        // Put off while its content was being reused: it is reused when it runs, not compared with what it was.
        let wasReusing = reusing
        if scope.isPaused {
            scope.isPaused = false
            if scope.pausedReusing { scope.pausedReusing = false; reusing = true }
        }
        defer { reusing = wasReusing }
        if !frames[frames.count - 1].inserting, !reusing { Composer.recomposedBodies &+= 1 }
        ran.append(scope)
        if scope.isInvalid { undo.append(.run { scope.isInvalid = true }) }
        scope.isInvalid = false
        scope.computedValues = nil
        scopeStack.append(scope)
        let observer = passObserver
        observer?.onScopeEnter(scope)
        if let tracer = Composer.tracer {
            let key = scope.key != 0 ? scope.key : lastRestartKey
            let f = frames[frames.count - 1]
            if !f.inserting, !reusing, let c = tracer as? RecompositionCounter { c.noteRecompose(sourceInformation(forKey: key)) }
            tracer.traceEventStart(key: key, info: sourceInformation(forKey: key))
            trackingObservation(scope, content)
            tracer.traceEventEnd()
        } else {
            trackingObservation(scope, content)
        }
        observer?.onScopeExit(scope)
        scopeStack.removeLast()
    }

    /// The composables around here, the innermost first.
    public var currentComposeStackTrace: ComposeStackTrace {
        ComposeStackTrace(frames: scopeStack.reversed().compactMap { ComposeStackTraceFrame.of($0.key) })
    }

    nonisolated(unsafe) static var diagnosticStackTraceMode = ComposeStackTraceMode.SourceInformation

    /// Compose's setDiagnosticStackTraceMode: what the stack traces of errors in the composition carry. Unlike Compose's, ours cost
    /// nothing until an error, so they are on from the start.
    public static func setDiagnosticStackTraceMode(_ mode: ComposeStackTraceMode) { diagnosticStackTraceMode = mode }

    // MARK: Tracing (Compose's CompositionTracer / runtime-tracing)

    /// Receives an event per composable body run. nil (default) costs one check per body.
    public static var tracer: CompositionTracer?
    public static var isTraceInProgress: Bool { tracer != nil }

    public func endRestartGroup(_ scope: RecomposeScope, block: @escaping () -> Void) {
        let previous = scope.block
        undo.append(.block(scope, previous))
        scope.block = block
        endGroup()
    }

    // MARK: Nodes

    /// Starts a node group. Creates the node (recording an insert) only when the group is new;
    /// a reused composition keeps its nodes (Compose's ReusableComposeNode).
    /// A node's key is kept apart from the keys of other groups: components that pass their own file and line on give a node and
    /// a remembered value the same key, and one must never be taken for the other when a node appears before the value.
    /// Not `reusable` (Compose's `ComposeNode`, against `ReusableComposeNode`): a new node where content is reused.
    public func startNode(_ key: Int, reusable: Bool = true, factory: () -> AnyObject) -> AnyObject {
        // Its own kind of key: what a modifier in the same statement remembers has the same call site, and when that goes away
        // the node must not take over its group.
        if !reusable, reusing, !frames[frames.count - 1].inserting {
            // The old one stays among what nobody takes, and goes when the group around it ends.
            finishOwnSlots()
            if frames[frames.count - 1].pending == nil { buildPending(frames.count - 1) }
            insertNewGroup(key ^ Int(truncatingIfNeeded: 0x5F3A_91C7_2D4B_E681 as UInt64), nil, .node)
        } else {
            startGroup(key ^ Int(truncatingIfNeeded: 0x5F3A_91C7_2D4B_E681 as UInt64), objectKey: nil, flags: .node)
        }
        let p = frames.count - 2
        let index = frames[p].nodeBase + frames[p].nodes
        let v = nextSlot()
        let node: AnyObject
        if isEmptySlot(v) {
            node = factory()
            if node is ComposeNodeLifecycleCallback { hasLifecycleNodes = true }
            updateSlot(node)
            changes.append(.insert(parent: frames[p].node, index: index, node: node))
            frames[frames.count - 1].createdAt = index
        } else {
            node = slotObject(v)
            if reusing, hasLifecycleNodes, node is ComposeNodeLifecycleCallback { changes.append(.reuse(node)) }
        }
        let i = frames.count - 1
        frames[i].node = node
        frames[i].nodeBase = 0
        return node
    }

    public func endNode() { endGroup() }
    /// The node that what is emitted now goes into.
    public var parentNode: AnyObject? { frames.last?.node }

    /// Records a node property update, applied after composition (Compose's `Updater.set`).
    public func recordUpdate(_ f: @escaping () -> Void) {
        changes.append(.update(frames[frames.count - 1].node, f))
    }

    public func recordSideEffect(_ f: @escaping () -> Void) { sideEffects.append(f) }

    /// Runs `action` once, when the frame that is composing (or the next one) is over. Without a recomposer, on the next turn of the
    /// main queue.
    @discardableResult
    public func scheduleFrameEndCallback(_ action: @escaping () -> Void) -> CancellationHandle {
        if let recomposer = composition.recomposer { return recomposer.scheduleFrameEndCallback(action) }
        nonisolated(unsafe) var run: (() -> Void)? = action
        DispatchQueue.main.async { run?(); run = nil }
        return OneShotCancellationHandle { run = nil }
    }

    // MARK: remember / lambdas / locals

    public func rememberImpl<T>(_ key: Int, keys: [AnyHashable], _ calculation: () -> T) -> T {
        startRemember(key)
        var invalid = reusing
        for k in keys where changed(k) { invalid = true }
        return endRemember(invalid, noKeys: keys.isEmpty, calculation)
    }

    /// The group of one `remember` call: then a slot per key, then `endRemember`.
    @usableFromInline func startRemember(_ key: Int) { startGroup(key, objectKey: nil, flags: []) }

    @usableFromInline func endRemember<T>(_ keysChanged: Bool, noKeys: Bool, _ calculation: () -> T) -> T {
        var invalid = keysChanged
        let old = nextSlot()
        // Kept when its content is reused (Compose's ReusableRememberObserverHolder).
        if invalid, reusing, noKeys, rememberedHolder(old)?.observer is ReusableRememberObserver { invalid = false }
        if !invalid, !isEmptySlot(old) {
            let stored = (rememberedHolder(old))?.value ?? old
            if let v = stored as? T {
                endGroup()
                return v
            }
        }
        if let h = rememberedHolder(old) {
            forgotten.append(h.observer)
            forgottenAt.append(frames[frames.count - 1].ownStart + frames[frames.count - 1].ownRead - 1)
        }
        let v = disallowComposableCalls(calculation)       // remember's calculation is @DisallowComposableCalls
        if let o = v as? RememberObserver {
            updateSlot(RememberedHolder(v, o))
            remembered.append(o)
        } else {
            updateSlot(v)
        }
        endGroup()
        return v
    }

    /// A stable box whose function is replaced as the caller composes (and put back if the pass is abandoned), so that
    /// also a call made while composing runs the new one. Passing the box instead of the closure lets callers skip.
    public func rememberCallback(_ key: Int, _ fn: @escaping () -> Void) -> Callback {
        startGroup(key, objectKey: nil, flags: [])
        let old = nextSlot()
        let cb: Callback
        if let existing = old as? Callback {
            cb = existing
            let previous = cb.fn
            cb.fn = fn                                // latest closure for this pass; restored on abandon
            undo.append(.callback(cb, previous))
        } else {
            cb = Callback(fn)
            updateSlot(cb)
        }
        endGroup()
        return cb
    }

    /// Generic lambda memoization used by the `@Composable` macro for closure parameters.
    @_semantics("optimize.sil.specialize.generic.never")      // specialized, the closure's wrapper would differ from the stored one's
    public func rememberLambda<F>(_ key: Int, _ fn: F) -> LambdaBox<F> {
        startGroup(key, objectKey: nil, flags: [])
        let old = nextSlot()
        let box: LambdaBox<F>
        if let existing = old as? LambdaBox<F> {
            box = existing
            let previous = box.fn
            // Nothing it captured changed: what receives it can skip (Compose's strong skipping).
            if closuresEqual(previous, fn) { endGroup(); return box }
            box.fn = fn                               // latest closure for this pass; restored on abandon
            box.generation &+= 1
            undo.append(.run { box.fn = previous; box.generation &-= 1 })
        } else {
            box = LambdaBox(fn)
            updateSlot(box)
        }
        endGroup()
        return box
    }

    /// Provider group: own slot 0 = merged locals map, slot 1 = this provider's boxes (dynamic and
    /// computed locals). A static value change disables skipping below (Compose's static locals);
    /// a dynamic value is written into its box (state), so only readers recompose.
    public func startProviders(_ key: Int, _ values: [ProvidedValue]) {
        startGroup(key, objectKey: nil, flags: .provider)
        let i = frames.count - 1
        let parentLocals = frames[i].locals
        let oldMap = nextSlot() as? LocalMap
        let oldBoxes = nextSlot() as? [ObjectIdentifier: AnyObject] ?? [:]
        var merged = parentLocals
        var boxes: [ObjectIdentifier: AnyObject] = [:]
        var staticChanged = false
        for v in values {
            if !v.canOverride, parentLocals[v.id] != nil { continue }      // providesDefault
            switch v.kind {
            case .value:
                merged[v.id] = v.value
                if let prev = oldMap?[v.id] {
                    if !areEqual(prev, v.value) { staticChanged = true }       // boxes compare by identity
                } else {
                    staticChanged = true
                }
            case .dynamic:
                if !reusing, let box = oldBoxes[v.id] as? DynamicLocalBox {
                    if !v.equivalent(box.state.untrackedValue, v.value) { box.state.value = v.value }
                    boxes[v.id] = box
                    merged[v.id] = box
                } else {
                    let box = DynamicLocalBox(v.value)
                    boxes[v.id] = box
                    merged[v.id] = box
                    staticChanged = true                                  // a new box: readers must re-read
                }
            case .computed:
                if !reusing, let box = oldBoxes[v.id] as? ComputedLocalBox, closuresEqual(boxed: box.provided, v.value) {
                    boxes[v.id] = box
                    merged[v.id] = box
                } else {
                    let box = ComputedLocalBox(v.value)
                    boxes[v.id] = box
                    merged[v.id] = box
                    staticChanged = true
                }
            }
        }
        let stampKey = StaticLocalsStamp.key
        // The same keys or not, by count and lookup: no sets made for it.
        if let old = oldMap {
            if old.count - (old[stampKey] == nil ? 0 : 1) != merged.count - (merged[stampKey] == nil ? 0 : 1)
                || merged.keys.contains(where: { $0 != stampKey && old[$0] == nil }) { staticChanged = true }
        } else { staticChanged = true }
        // A provider keeps its own stamp, and makes a new one when its values, or the ones above, change.
        var stamp = oldBoxes[stampKey] as? StaticLocalsStamp
        let inherited = parentLocals[stampKey] as? StaticLocalsStamp
        if oldMap != nil, staticChanged || (stamp != nil && stamp?.parent !== inherited) {
            stamp = StaticLocalsStamp(inherited)
            staticChanged = true
        }
        if let stamp { merged[stampKey] = stamp; boxes[stampKey] = stamp }
        let changed = reusing || frames[i].providersInvalid || staticChanged
        if changed || oldMap == nil {
            updateSlot(merged, at: 0)
            frames[i].providersInvalid = frames[i].providersInvalid || staticChanged || reusing
        } else if let oldMap {
            merged = oldMap         // the same values: the nodes below see at a glance that nothing changed
        }
        if boxes.count != oldBoxes.count || boxes.contains(where: { oldBoxes[$0.key] !== $0.value }) {
            updateSlot(boxes, at: 1)
        }
        frames[i].locals = merged
    }


    public func endProviders() { endGroup() }
}

/// Applies recorded ops to the slot table (Compose's SlotWriter driven by the ChangeList).
/// The traversal mirrors the composer's, so positions never need to be stored in the ops.
struct SlotWriter {
    private struct Frame {
        var group: Int
        var end: Int
        var ownStart: Int
        var ownCount: Int
        var childrenStarted: Bool
        var slotCursor: Int
        var nodes: Int
    }

    let table: SlotTable
    private var frames: [Frame]
    private var cursor = 0
    /// Movable groups lifted out by `.liftMovable` / `.removeKeeping`.
    private(set) var lifted: [SlotTable.Subtree] = []

    init(_ table: SlotTable) {
        self.table = table
        frames = [Frame(group: -1, end: table.groupsCount, ownStart: 0, ownCount: 0, childrenStarted: true,
                        slotCursor: 0, nodes: 0)]
    }

    /// Groups added minus removed so far. An edit moves the end of every open group by the same amount, so frames
    /// store their end without it instead of being updated one by one.
    private var shift = 0
    private mutating func shiftEnds(_ groups: Int) { shift += groups }

    /// The current run of inserts: they all go in front of the same existing group, so the anchors behind them move
    /// once, by the length of the run. Anchors bound meanwhile lie before the next insert and don't move.
    private var runStart = -1, runLength = 0
    private var runAnchors: [(Anchor, Int)] = []

    private mutating func endRun() {
        guard runStart >= 0 else { return }
        table.shiftAnchors(from: runStart, by: runLength)
        table.bind(runAnchors)
        runAnchors.removeAll(keepingCapacity: true)
        runStart = -1
        runLength = 0
    }

    private mutating func finishOwn() {
        let i = frames.count - 1
        if frames[i].childrenStarted { return }
        frames[i].childrenStarted = true
        frames[i].slotCursor = frames[i].ownStart + frames[i].ownCount
    }

    private mutating func push(_ g: Int) {
        let p = frames[frames.count - 1]
        frames.append(Frame(group: g, end: g + table.sizes[g] - shift, ownStart: p.slotCursor, ownCount: table.dataCounts[g],
                            childrenStarted: false, slotCursor: p.slotCursor, nodes: 0))
        cursor = g + 1
    }

    mutating func apply(_ ops: [SlotOp]) {
        var groups = 0, slots = 0
        for op in ops {
            if case .insert = op { groups += 1 } else if case .appendSlot = op { slots += 1 }
        }
        if groups > 1 { table.reserve(groups: groups, slots: slots) }
        for op in ops {
            switch op {
            case .insert, .appendSlot, .setSlot, .trimSlots, .setObjectKey, .end: break
            default: endRun()       // it passes or edits existing groups
            }
            switch op {
            case .enter:
                finishOwn()
                push(cursor)
            case let .insert(key, objectKey, flags, anchor):
                finishOwn()
                table.insertGroup(at: cursor, key: key, objectKey: objectKey, flags: flags)
                shiftEnds(1)
                if runStart < 0 { runStart = cursor }
                runLength += 1
                if let anchor { runAnchors.append((anchor, cursor)) }
                push(cursor)
            case let .move(rank):
                finishOwn()
                let i = frames.count - 1
                var j = cursor, data = frames[i].slotCursor
                for _ in 0..<rank {
                    data += table.dataSizes[j]
                    j += table.sizes[j]
                }
                table.moveGroup(from: j, to: cursor, dataFrom: data, dataTo: frames[i].slotCursor)
            case .skip:
                finishOwn()
                let i = frames.count - 1
                frames[i].slotCursor += table.dataSizes[cursor]
                frames[i].nodes += table.nodeCounts[cursor]
                cursor += table.sizes[cursor]
            case .skipToEnd:
                finishOwn()
                let i = frames.count - 1
                while cursor < frames[i].end + shift {
                    frames[i].slotCursor += table.dataSizes[cursor]
                    frames[i].nodes += table.nodeCounts[cursor]
                    cursor += table.sizes[cursor]
                }
            case .remove:
                finishOwn()
                let i = frames.count - 1
                let n = table.sizes[cursor], d = table.dataSizes[cursor]
                table.removeGroups(at: cursor, count: n, dataAt: frames[i].slotCursor, dataCount: d)
                shiftEnds(-n)
            case .removeKeeping(let nested):
                finishOwn()
                let i = frames.count - 1
                let n = table.sizes[cursor], d = table.dataSizes[cursor]
                var liftedGroups = 0, liftedData = 0
                let first = lifted.count
                for m in nested.reversed() {            // later ones first, so earlier offsets stay valid
                    let g = cursor + m.groupOffset
                    let sub = table.extract(g, table.sizes[g], dataAt: frames[i].slotCursor + m.dataOffset,
                                            dataCount: table.dataSizes[g])
                    liftedGroups += sub.groupCount
                    liftedData += sub.slots.count
                    lifted.insert(sub, at: first)       // kept in composition order
                }
                table.removeGroups(at: cursor, count: n - liftedGroups, dataAt: frames[i].slotCursor,
                                   dataCount: d - liftedData)
                shiftEnds(-n)
            case .setObjectKey(let k):
                table.objectKeys[frames[frames.count - 1].group] = k
            case .deactivateToEnd:
                finishOwn()
                let i = frames.count - 1
                while cursor < frames[i].end + shift {
                    let start = frames[i].slotCursor
                    for k in start..<(start + table.dataSizes[cursor]) {
                        let v = table.slots[k]
                        if let h = rememberedHolder(v) {
                            if h.observer is ReusableRememberObserver { continue }
                            table.slots[k] = EmptySlot.value
                        } else if recomposeScope(v) != nil {
                            table.slots[k] = EmptySlot.value
                        }
                    }
                    frames[i].slotCursor += table.dataSizes[cursor]
                    frames[i].nodes += table.nodeCounts[cursor]
                    cursor += table.sizes[cursor]
                }
            case .liftMovable:
                finishOwn()
                let i = frames.count - 1
                let n = table.sizes[cursor], d = table.dataSizes[cursor]
                lifted.append(table.extract(cursor, n, dataAt: frames[i].slotCursor, dataCount: d))
                shiftEnds(-n)
            case let .appendSlot(v):
                let i = frames.count - 1
                table.slots.insert(v, at: frames[i].ownStart + frames[i].ownCount)
                table.dataCounts[frames[i].group] += 1
                frames[i].ownCount += 1
            case let .setSlot(index, v):
                let i = frames.count - 1
                table.slots[frames[i].ownStart + index] = v
            case let .trimSlots(keep):
                let i = frames.count - 1
                let start = frames[i].ownStart
                table.slots.removeSubrange((start + keep)..<(start + frames[i].ownCount))
                table.dataCounts[frames[i].group] = keep
                frames[i].ownCount = keep
            case .end:
                finishOwn()
                let f = frames.removeLast()
                let g = f.group
                precondition(cursor == f.end + shift, "SlotWriter: ops out of sync with the table")
                table.sizes[g] = cursor - g
                table.dataSizes[g] = f.slotCursor - f.ownStart
                table.nodeCounts[g] = table.flags[g].contains(.node) ? 1 : f.nodes
                let p = frames.count - 1
                frames[p].slotCursor = f.slotCursor
                frames[p].nodes += table.nodeCounts[g]
            }
        }
        endRun()
        table.settleAnchors()
        precondition(frames.count == 1, "SlotWriter: unbalanced ops")
    }
}
