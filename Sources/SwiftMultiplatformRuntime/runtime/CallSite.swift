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

/// Call-site salt mixed into every `siteKey`.
///
/// `#line`/`#column` defaults inside a macro-expanded `@Composable` body all resolve to the function's
/// own location, so without help every call in a body would get the same group key (the crash where a
/// reused lazy slot matched the wrong group). The `@Composable` macro wraps each statement in
/// `withCallSite(<its source position>) { ... }`, which gives each call its own key, as the Kotlin
/// compiler plugin does. Restart scopes capture the value so recomposing a scope alone reproduces
/// the same keys.
public enum CallSite {
    public internal(set) static var current: Int {
        get { ComposeThreadState.current.callSite }
        set { ComposeThreadState.current.callSite = newValue }
    }

    /// Statement-level salt used by `@Composable` where a closure can't be used (statements with
    /// `return`/`break`/`continue`, `$0`, `await`, `guard`, loops). Returns the previous value; the macro
    /// restores it with `leave` (in a `defer`, so early exits restore too).
    @inlinable @inline(__always)
    public static func enter(_ site: Int) -> Int {
        let t = ComposeThreadState.current
        let saved = t.callSite
        t.callSite = saved &* 1_000_003 &+ site
        return saved
    }

    @inlinable @inline(__always)
    public static func leave(_ saved: Int) { ComposeThreadState.current.callSite = saved }

    /// The turns of the loops around a statement, and those without the innermost loop. The first turn of a loop counts for nothing.
    public struct Turns {
        @usableFromInline var all = 0, outer = 0
        @usableFromInline init(all: Int = 0, outer: Int = 0) { self.all = all; self.outer = outer }
    }
    /// At the start of each turn of a loop: what the turn composes and saves is its own, also without a `key`. Kotlin's compiler
    /// puts a group around every `if` in the loop instead, so that the turns can be told apart by their position.
    @inlinable @inline(__always)
    public static func enterTurn(_ count: inout Int) -> Turns {
        let t = ComposeThreadState.current
        let saved = t.turns
        t.turns = Turns(all: saved.all &* 1_000_003 &+ count &* Int(truncatingIfNeeded: 0x2545_F491_4F6C_DD1D as UInt64), outer: saved.all)
        count &+= 1
        return saved
    }
    @inlinable @inline(__always)
    public static func leaveTurn(_ saved: Turns) { ComposeThreadState.current.turns = saved }

    /// The key of a `@Composable` function's group, with where it is called: two calls of one function are two groups, so that
    /// `if show { Card() }` before another `Card()` doesn't take over its state.
    @inline(__always)
    static func groupKey(_ key: Int) -> Int {
        let t = ComposeThreadState.current
        if t.callSite == 0, t.turns.all == 0 { return key }
        var h = UInt64(bitPattern: Int64(t.callSite)) &* 0xD6E8_FEB8_6659_FD93 ^ UInt64(bitPattern: Int64(t.turns.all)) &* 0xFF51_AFD7_ED55_8CCD
        h ^= h >> 31
        return key ^ Int(truncatingIfNeeded: h)
    }

    /// For content with a key of its own: the key says which one it is, so the turn it comes in doesn't count, and it can move.
    static func keyed<R>(_ body: () throws -> R) rethrows -> R {
        let t = ComposeThreadState.current, saved = t.turns
        t.turns = Turns(all: saved.outer, outer: saved.outer)
        defer { t.turns = saved }
        return try body()
    }
}

/// Per-thread composition state: the composer stack, the call-site salt and the file-hash cache.
/// The main thread uses a static instance (no lookup); other threads use their thread dictionary, so
/// compositions can run off the main thread (`Composition.recomposeConcurrently`).
@usableFromInline final class ComposeThreadState {
    // Read and written several times by every call, by one thread, and never while they change.
    @exclusivity(unchecked) @usableFromInline var callSite = 0
    @exclusivity(unchecked) @usableFromInline var turns = CallSite.Turns()
    @exclusivity(unchecked) var composers: [Composer] = []
    @exclusivity(unchecked) var fileHashes: [UInt: UInt64] = [:]

    static let main = ComposeThreadState()
    private static let key = "SwiftMultiplatform.ComposeThreadState"

    @usableFromInline static var current: ComposeThreadState {
        if onMainThread() { return main }
        let d = Thread.current.threadDictionary
        if let s = d[key] as? ComposeThreadState { return s }
        let s = ComposeThreadState()
        d[key] = s
        return s
    }
}

@inlinable @inline(__always)
@discardableResult   // wraps whole statements, whose callee may itself be @discardableResult
public func withCallSite<R>(_ site: Int, _ body: () throws -> R) rethrows -> R {
    let t = ComposeThreadState.current
    let saved = t.callSite
    t.callSite = saved &* 1_000_003 &+ site
    defer { t.callSite = saved }
    return try body()
}

/// Runs `body` with an absolute call-site value (used to replay a restart scope).
@inline(__always)
func withCallSiteValue<R>(_ value: Int, turns: CallSite.Turns = .init(), _ body: () throws -> R) rethrows -> R {
    let t = ComposeThreadState.current
    let saved = t.callSite, savedTurns = t.turns
    t.callSite = value; t.turns = turns
    defer { t.callSite = saved; t.turns = savedTurns }
    return try body()
}
