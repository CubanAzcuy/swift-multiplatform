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
    @inline(__always)
    public static func enter(_ site: Int) -> Int {
        let t = ComposeThreadState.current
        let saved = t.callSite
        t.callSite = saved &* 1_000_003 &+ site
        return saved
    }

    @inline(__always)
    public static func leave(_ saved: Int) { ComposeThreadState.current.callSite = saved }
}

/// Per-thread composition state: the composer stack, the call-site salt and the file-hash cache.
/// The main thread uses a static instance (no lookup); other threads use their thread dictionary, so
/// compositions can run off the main thread (`Composition.recomposeConcurrently`).
final class ComposeThreadState {
    var callSite = 0
    var composers: [Composer] = []
    var fileHashes: [UInt: UInt64] = [:]

    static let main = ComposeThreadState()
    private static let key = "SwiftMultiplatform.ComposeThreadState"

    static var current: ComposeThreadState {
        if onMainThread() { return main }
        let d = Thread.current.threadDictionary
        if let s = d[key] as? ComposeThreadState { return s }
        let s = ComposeThreadState()
        d[key] = s
        return s
    }
}

@inline(__always)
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
func withCallSiteValue<R>(_ value: Int, _ body: () throws -> R) rethrows -> R {
    let t = ComposeThreadState.current
    let saved = t.callSite
    t.callSite = value
    defer { t.callSite = saved }
    return try body()
}
