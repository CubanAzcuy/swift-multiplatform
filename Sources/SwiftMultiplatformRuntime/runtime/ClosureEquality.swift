// Compose remembers a lambda whose captured values are unchanged (strong skipping), so what receives it can skip. Kotlin's compiler
// compares the captures; here the Swift runtime's own description of a closure's captures (written for reflection) does.
// "Not equal" is always a safe answer: the caller then recomposes as before.
#if canImport(Darwin)
import Darwin
#elseif canImport(Android)
import Android
#elseif canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#endif

/// Whether two closures run the same code over equal captured values.
///
/// Both must have been handed over in the same place (each place has its own wrapper around a closure). A captured local `var` is
/// compared by its box, except when it is all a closure captured: the box then stands for the closure's captures, and its value counts.
/// In an optimised WebAssembly build, what reads as one place can be compiled to two wrappers, which stay two functions there:
/// such a pair is found different (the safe answer).
@inline(never) @_semantics("optimize.sil.specialize.generic.never")
public func closuresEqual<F>(_ a: F, _ b: F) -> Bool {
    #if ((os(macOS) || os(iOS) || os(tvOS) || os(Linux) || os(Android)) && _pointerBitWidth(_64) && !_ptrauth(_arm64e)) || os(WASI)
    guard closureLayoutIsKnown, ClosureLayout.kind(of: F.self) == .function else { return false }
    return withUnsafeBytes(of: a) { x in withUnsafeBytes(of: b) { y in
        ClosureLayout.sameFunction(x.baseAddress!, y.baseAddress!, depth: 0)
    } }
    #else
    return false
    #endif
}

/// The same for structs that hold one closure (or an optional one) and nothing else: a struct keeps it without a wrapper.
/// Two closures of one place in the code need this too: handed over bare, each gets a wrapper of its own there.
/// Not for a bare optional closure: each argument would get a wrapper of its own and be found different (use `SameClosure`).
public func closuresEqual<S>(in a: S, _ b: S) -> Bool {
    #if ((os(macOS) || os(iOS) || os(tvOS) || os(Linux) || os(Android)) && _pointerBitWidth(_64) && !_ptrauth(_arm64e)) || os(WASI)
    return closureLayoutIsKnown && withUnsafeBytes(of: a) { x in withUnsafeBytes(of: b) { y in
        ClosureLayout.sameFunction(x.baseAddress!, y.baseAddress!, depth: 0)
    } }
    #else
    return false
    #endif
}

#if ((os(macOS) || os(iOS) || os(tvOS) || os(Linux) || os(Android)) && _pointerBitWidth(_64) && !_ptrauth(_arm64e)) || os(WASI)
/// Asked once, of closures whose answer is known: a toolchain that laid them out otherwise gets "not equal" for every pair, which
/// composes too often instead of leaving stale UI.
let closureLayoutIsKnown: Bool = {
    // Held in a struct: a bare closure handed to a generic function gets a wrapper of its own each time, and two of those are never the same.
    func same(_ x: LayoutProbe, _ y: LayoutProbe) -> Bool {
        withUnsafeBytes(of: x) { p in withUnsafeBytes(of: y) { q in ClosureLayout.sameFunction(p.baseAddress!, q.baseAddress!, depth: 0) } }
    }
    let known = same(makeProbe(1, "a"), makeProbe(1, "a")) && !same(makeProbe(1, "a"), makeProbe(2, "a"))
    if !known { print("SwiftMultiplatform: this Swift version lays closures out in a way the library doesn't know. Composables that take closures never skip.") }
    return known
}()
private struct LayoutProbe { let f: () -> Int }
@_optimize(none) private func makeProbe(_ n: Int, _ s: String) -> LayoutProbe { LayoutProbe { n &+ s.utf8.count } }
#endif

/// Which code the closure at `p` (a function value) runs, as a key: one that captured nothing but another closure (a wrapper, or the
/// compiler's own) counts with that one's code. What else it captured doesn't count.
func closureCode(_ p: UnsafeRawPointer) -> UInt {
    #if ((os(macOS) || os(iOS) || os(tvOS) || os(Linux) || os(Android)) && _pointerBitWidth(_64) && !_ptrauth(_arm64e)) || os(WASI)
    return ClosureLayout.code(p, depth: 0)
    #else
    return p.load(as: UInt.self)
    #endif
}

/// The same for closures kept as `Any`: taking them out by their type would wrap each in a new one.
func closuresEqual(boxed a: Any, _ b: Any) -> Bool {
    func open<F>(_ x: F) -> Bool { type(of: b) == F.self && closuresEqual(x, b as! F) }
    return _openExistential(a, do: open)
}

/// Whether two structs (or tuples) without `==` hold the same: field by field, each by the rules of `areEqual`. Kotlin compares such a
/// parameter by instance; a Swift struct has none, so this follows SwiftUI, which looks at the fields too. Bits that are the same are the same
/// value: the stored one keeps every object in it alive. In an app with the UI layer (which sets `parameterSnapshotType`) an enum with
/// values and no `==` always counts as changed.
func fieldsEqual(_ a: Any, _ b: Any) -> Bool {
    #if ((os(macOS) || os(iOS) || os(tvOS) || os(Linux) || os(Android)) && _pointerBitWidth(_64) && !_ptrauth(_arm64e)) || os(WASI)
    func open<T>(_ x: T) -> Bool {
        guard type(of: b) == T.self, let y = b as? T else { return false }
        return withUnsafeBytes(of: x) { p in withUnsafeBytes(of: y) { q in
            guard let u = p.baseAddress, let v = q.baseAddress else { return true }
            return FieldLayout.same(T.self, u, v, size: p.count, depth: 0)
        } }
    }
    return _openExistential(a, do: open)
    #else
    return false
    #endif
}

/// A callback as a parameter of `restartable`: the same while its code and what it captured are.
public struct SameClosure: Equatable {
    let f: (() -> Void)?
    public init(f: (() -> Void)?) { self.f = f }
    public static func == (a: Self, b: Self) -> Bool { closuresEqual(in: a, b) }
}

/// The same for a closure of any other shape, or an optional one. Only for closures: a value of another kind is not looked into.
public struct SameFunction<F>: Equatable {
    let f: F
    public init(_ f: F) { self.f = f }
    public static func == (a: Self, b: Self) -> Bool { closuresEqual(in: a, b) }
}

/// A parameter that `restartable` compares by a snapshot of it: for a value whose parts are replaced in place
/// (a Modifier's lambdas keep their identity when the closure they hold is replaced).
public protocol ParameterSnapshot {
    var parameterSnapshot: Any { get }
}
/// The one type that has it, set by the UI layer: comparing types is one instruction, asking each parameter whether it conforms is not.
public nonisolated(unsafe) var parameterSnapshotType: Any.Type? = nil { didSet { inputSnapshotType = parameterSnapshotType } }
/// The parameters a composable is given that are compared by their snapshot. Apple's hosts set this one alone: how closures compare stays.
public nonisolated(unsafe) var inputSnapshotType: Any.Type? = nil

#if ((os(macOS) || os(iOS) || os(tvOS) || os(Linux) || os(Android)) && _pointerBitWidth(_64) && !_ptrauth(_arm64e)) || os(WASI)
/// The fields of a struct or tuple, from what the compiler writes down for reflection.
private struct FieldLayout {
    struct Field { let offset: Int, size: Int, kind: ClosureLayout.Kind, type: Any.Type }
    private static let lock = UnfairLock()
    nonisolated(unsafe) private static var known: [ObjectIdentifier: [Field]?] = [:]

    static func isPlain(_ type: Any.Type) -> Bool {
        let kind = unsafeBitCast(type, to: UnsafeRawPointer.self).load(as: Int.self)
        return kind == 0x200 || kind == 0x301
    }

    static func same(_ type: Any.Type, _ a: UnsafeRawPointer, _ b: UnsafeRawPointer, size: Int, depth: Int) -> Bool {
        // What a Modifier holds is replaced in place, so an old one says nothing: see ParameterSnapshot.
        guard depth < 8, type != parameterSnapshotType, isPlain(type) || parameterSnapshotType == nil && memcmp(a, b, size) == 0 else { return false }
        if memcmp(a, b, size) == 0 { return !holdsSnapshot(type) }
        guard let fields = fields(type) else { return false }
        for f in fields {
            let u = a + f.offset, v = b + f.offset
            if memcmp(u, v, f.size) == 0 { continue }
            guard ClosureLayout.sameContent(f.kind, f.type, u, v, size: f.size, depth: depth) else { return false }
        }
        return true
    }

    private static func fields(_ type: Any.Type) -> [Field]? {
        let id = ObjectIdentifier(type)
        if let l = lock.withLock({ known[id] }) { return l }
        let l = read(type)
        lock.withLock { known[id] = .some(l) }
        return l
    }

    private static func read(_ type: Any.Type) -> [Field]? {
        var out: [Field] = []
        for i in 0 ..< _childCount(type) {
            var about = ChildMetadata()
            let t = _childType(type, index: i, metadata: &about)
            about.free?(about.name)
            // `()` is also what the runtime says of a type it knows nothing about.
            guard t != Void.self, t != parameterSnapshotType, !holdsSnapshot(t) else { return nil }
            let size = ClosureLayout.measure(t).0
            if size > 0 { out.append(Field(offset: _childOffset(type, index: i), size: size, kind: about.isStrong ? ClosureLayout.kind(of: t) : .reference, type: t)) }
        }
        return out.isEmpty && ClosureLayout.measure(type).0 > 0 ? nil : out
    }
    private static func holdsSnapshot(_ type: Any.Type) -> Bool {
        guard parameterSnapshotType != nil, isPlain(type), !(type is any Equatable.Type) else { return false }
        return fields(type) == nil
    }
}

// The runtime functions behind Mirror and key paths (stdlib/public/core/ReflectionMirror.swift).
private struct ChildMetadata {
    var name: UnsafePointer<CChar>?
    var free: (@convention(c) (UnsafePointer<CChar>?) -> Void)?
    var isStrong = false, isVar = false
}
@_silgen_name("swift_reflectionMirror_recursiveCount") private func _childCount(_: Any.Type) -> Int
@_silgen_name("swift_reflectionMirror_recursiveChildOffset") private func _childOffset(_: Any.Type, index: Int) -> Int
@_silgen_name("swift_reflectionMirror_recursiveChildMetadata") private func _childType(_: Any.Type, index: Int, metadata: UnsafeMutablePointer<ChildMetadata>) -> Any.Type

private struct ClosureLayout {
    // What the offsets below are counted in: a word is a pointer (8 bytes, 4 in WebAssembly).
    private static var word: Int { MemoryLayout<UnsafeRawPointer>.size }
    private static var functionSize: Int { 2 * word }           // the code and what it captured
    private static var header: Int { 2 * word }                 // of an object on the heap: its type and its counts
    private static var pointerBits: UInt { UInt(MemoryLayout<UnsafeRawPointer>.alignment - 1) }
    /// A name's symbolic reference: a byte and 4 more (a relative reference) or a pointer (an absolute one).
    private static func length(_ c: UInt8) -> Int { c < 0x18 ? 5 : c < 0x20 ? 1 + word : 1 }
    /// `reference`: weak or unowned, which can't be read like a value.
    enum Kind { case function, optionalFunction, equatable, bits, reference }
    struct Capture { let offset: Int, size: Int, kind: Kind, type: Any.Type }
    let captures: [Capture]

    private static let lock = UnfairLock()
    nonisolated(unsafe) private static var known: [UnsafeRawPointer: ClosureLayout?] = [:]

    static func kind(of type: Any.Type) -> Kind {
        let m = unsafeBitCast(type, to: UnsafeRawPointer.self)
        switch m.load(as: Int.self) {
        case 0x302: return .function
        case 0x202:                                        // Optional: its payload's type follows the descriptor
            let payload = m.load(fromByteOffset: 2 * word, as: UnsafeRawPointer.self)
            if payload.load(as: Int.self) == 0x302 { return .optionalFunction }
        default: break
        }
        return type is any Equatable.Type ? .equatable : .bits
    }

    /// Where a function is an index in a table, the codes are small numbers, and a small multiplier would give two pairs one key.
    #if _pointerBitWidth(_64)
    private static var mix: UInt { 31 }
    #else
    private static var mix: UInt { 0x9E37_79B1 }
    #endif

    static func code(_ a: UnsafeRawPointer, depth: Int) -> UInt {
        let code = a.load(as: UInt.self), x = a.load(fromByteOffset: word, as: UInt.self)
        guard depth < 8, x & pointerBits == 0, let p = UnsafeRawPointer(bitPattern: x) else { return code }
        let meta = p.load(as: UnsafeRawPointer.self)
        guard UInt(bitPattern: meta) & pointerBits == 0 else { return code }
        if let layout = layout(meta) {
            guard layout.captures.count == 1, layout.captures[0].kind == .function else { return code }
            return code &* mix &+ Self.code(p + layout.captures[0].offset, depth: depth + 1)
        }
        guard let offset = wrappedFunction(meta) else { return code }
        return code &* mix &+ Self.code(p + offset, depth: depth + 1)
    }

    /// Where a generic wrapper keeps the closure it wraps: a `(Node) -> Void` passed as `(T) -> Void` is one thunk for all of them,
    /// holding the types it is generic over and then the closure.
    private static func wrappedFunction(_ meta: UnsafeRawPointer) -> Int? {
        guard meta.load(as: Int.self) == 0x400, let d = meta.load(fromByteOffset: 2 * word, as: UnsafeRawPointer?.self),
              d.load(as: UInt32.self) == 1 else { return nil }
        let bindings = Int(d.load(fromByteOffset: 8, as: UInt32.self))
        guard bindings > 0, bindings < 8, meta.load(fromByteOffset: word, as: UInt32.self) == header else { return nil }
        let field = d + 12
        let name = (field + Int(field.load(as: Int32.self))).assumingMemoryBound(to: UInt8.self)
        var n = 0
        while name[n] != 0 { n += length(name[n]) }
        return loweredFunction(name, n) ? header + word * bindings : nil
    }

    /// A function value: the code's address, then what it captured.
    static func sameFunction(_ a: UnsafeRawPointer, _ b: UnsafeRawPointer, depth: Int) -> Bool {
        let f = a.load(as: UInt.self), g = b.load(as: UInt.self)
        guard f == g || target(f) == target(g) else { return false }
        let x = a.load(fromByteOffset: word, as: UInt.self), y = b.load(fromByteOffset: word, as: UInt.self)
        if x == y { return true }
        guard depth < 8, let p = UnsafeRawPointer(bitPattern: x), let q = UnsafeRawPointer(bitPattern: y), x & pointerBits == 0, y & pointerBits == 0 else { return false }
        let meta = p.load(as: UnsafeRawPointer.self)
        // A method's closure holds the object itself: another object is another closure.
        let other = q.load(as: UnsafeRawPointer.self)
        guard UInt(bitPattern: meta) & pointerBits == 0, UInt(bitPattern: other) & pointerBits == 0, let layout = layout(meta),
              meta == other || alikeForwarders(layout, other) else { return false }
        for c in layout.captures {
            let u = p + c.offset, v = q + c.offset
            if memcmp(u, v, c.size) == 0 { continue }
            guard sameContent(c.kind, c.type, u, v, size: c.size, depth: depth) else { return false }
        }
        return true
    }

    /// The contexts of two merged forwarders are described apart and alike.
    private static func alikeForwarders(_ a: ClosureLayout, _ meta: UnsafeRawPointer) -> Bool {
        guard let b = layout(meta), a.captures.count == 1, b.captures.count == 1 else { return false }
        return a.captures[0].kind == .function && b.captures[0].kind == .function && a.captures[0].offset == b.captures[0].offset
    }

    /// Where the function at `f` really is. Of the forwarders the compiler makes for each place that wraps a closure, alike
    /// ones are merged, leaving a single `b` to the one that stays. Apple's linker folds most of those, Android's and Linux's don't.
    private static func target(_ f: UInt) -> UInt {
        #if arch(arm64)
        var at = f
        for _ in 0 ..< 4 {
            guard let p = UnsafeRawPointer(bitPattern: at) else { break }
            let i = p.load(as: UInt32.self)
            guard i >> 26 == 0b000101 else { break }
            at = UInt(bitPattern: Int(at) + Int(Int32(bitPattern: i << 6) >> 6) * 4)
        }
        return at
        #else
        return f
        #endif
    }

    /// Two values whose bits differ.
    static func sameContent(_ kind: Kind, _ type: Any.Type, _ u: UnsafeRawPointer, _ v: UnsafeRawPointer, size: Int, depth: Int) -> Bool {
        switch kind {
        case .function: return size == functionSize && sameFunction(u, v, depth: depth + 1)
        case .optionalFunction: return size == functionSize && u.load(as: UInt.self) != 0 && v.load(as: UInt.self) != 0 && sameFunction(u, v, depth: depth + 1)
        case .equatable: return (type as? any Equatable.Type).map { sameValue($0, u, v) } ?? false
        case .reference: return false
        case .bits:
            if let t = type as? any _AnyOptional.Type { return depth < 8 && sameOptional(t, u, v) }
            return FieldLayout.isPlain(type) && FieldLayout.same(type, u, v, size: size, depth: depth + 1)
        }
    }
    private static func sameOptional<T: _AnyOptional>(_ t: T.Type, _ u: UnsafeRawPointer, _ v: UnsafeRawPointer) -> Bool {
        areEqual(u.assumingMemoryBound(to: T.self).pointee, v.assumingMemoryBound(to: T.self).pointee)
    }

    private static func sameValue<T: Equatable>(_ t: T.Type, _ a: UnsafeRawPointer, _ b: UnsafeRawPointer) -> Bool {
        a.assumingMemoryBound(to: T.self).pointee == b.assumingMemoryBound(to: T.self).pointee
    }

    private static func layout(_ meta: UnsafeRawPointer) -> ClosureLayout? {
        lock.withLock {
            if let l = known[meta] { return l }
            let l = read(meta)
            known[meta] = .some(l)
            return l
        }
    }

    /// HeapLocalVariableMetadata: kind, offset of the first capture, capture descriptor (swift/ABI/Metadata.h, RemoteInspection/Records.h).
    private static func read(_ meta: UnsafeRawPointer) -> ClosureLayout? {
        guard meta.load(as: Int.self) == 0x400,
              let d = meta.load(fromByteOffset: 2 * word, as: UnsafeRawPointer?.self) else { return nil }
        let count = Int(d.load(as: UInt32.self))
        guard count < 64, d.load(fromByteOffset: 4, as: UInt32.self) == 0, d.load(fromByteOffset: 8, as: UInt32.self) == 0 else { return nil }  // generic
        var offset = Int(meta.load(fromByteOffset: word, as: UInt32.self))
        guard offset == header else { return nil }
        var out: [Capture] = []
        for i in 0..<count {
            let field = d + 12 + i * 4
            let name = (field + Int(field.load(as: Int32.self))).assumingMemoryBound(to: UInt8.self)
            var n = 0
            while name[n] != 0 { n += length(name[n]) }
            var type: Any.Type = Int.self, kind = Kind.bits, size = word, align = word
            if n >= 2, name[n - 1] == UInt8(ascii: "b") || name[n - 1] == UInt8(ascii: "x"), name[n - 2] == UInt8(ascii: "X") {
                // A captured `var`: the box's address (`Xb`, or `Xx` with the layout of the box written out).
            } else if loweredFunction(name, n) {
                kind = .function; size = functionSize
            } else if n > 2, name[n - 1] == UInt8(ascii: "g"), name[n - 2] == UInt8(ascii: "S"), loweredFunction(name, n - 2) {
                kind = .optionalFunction; size = functionSize
            } else {
                guard let t = _getTypeByMangledNameInContext(name, UInt(n), genericContext: nil, genericArguments: nil), !(t is any Any.Type.Type) else { return nil }
                type = t; kind = Self.kind(of: t)
                // `Xw`, `Xo`, `Xu`: weak or unowned storage, as big as the reference but no value to read.
                if n >= 2, name[n - 2] == UInt8(ascii: "X"), [UInt8(ascii: "w"), UInt8(ascii: "o"), UInt8(ascii: "u")].contains(name[n - 1]) { kind = .reference }
                (size, align) = measure(t)
            }
            offset = (offset + align - 1) & ~(align - 1)
            if size > 0 { out.append(Capture(offset: offset, size: size, kind: kind, type: type)) }
            offset += size
        }
        return ClosureLayout(captures: out)
    }

    /// A captured function is described as the compiler lowers it: its types, then `Ieg` (escaping, context borrowed), letters, `_`.
    private static func loweredFunction(_ name: UnsafePointer<UInt8>, _ n: Int) -> Bool {
        // The shortest is `Ieg_`: a function of nothing that gives nothing back.
        guard n >= 4, name[n - 1] == UInt8(ascii: "_") else { return false }
        var i = n - 2
        while i > 0, name[i] >= UInt8(ascii: "A"), name[i] <= UInt8(ascii: "z"), name[i] != UInt8(ascii: "I") { i -= 1 }
        return name[i] == UInt8(ascii: "I") && name[i + 1] == UInt8(ascii: "e") && name[i + 2] == UInt8(ascii: "g")
    }

    /// From the type's value witness table (ValueWitness.def): eight functions, then size, stride, flags with the alignment's mask.
    static func measure(_ t: Any.Type) -> (Int, Int) {
        let witnesses = unsafeBitCast(t, to: UnsafeRawPointer.self).load(fromByteOffset: -word, as: UnsafeRawPointer.self)
        return (witnesses.load(fromByteOffset: 8 * word, as: Int.self), Int(witnesses.load(fromByteOffset: 10 * word, as: UInt32.self) & 0xFF) + 1)
    }
}
#endif
