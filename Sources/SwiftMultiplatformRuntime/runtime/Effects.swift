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
#if canImport(os)
import os
#elseif canImport(Android)
import Android
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#elseif canImport(WinSDK)
import WinSDK
#endif
#if canImport(CoreGraphics)
import CoreGraphics     // CGPoint; Foundation has it elsewhere
#endif

#if os(Windows)
/// Windows' own headers also declare a `UUID`: here it is always Foundation's.
fileprivate typealias UUID = Foundation.UUID
#endif

// MARK: - Lambdas

/// Stable-identity event handler. Its `fn` is refreshed on every composition of the caller, so a
/// skipped child that captured the box still invokes the latest closure.
public final class Callback: Equatable {
    private var _fn: () -> Void
    /// Locked: a concurrent composition may replace it while the main thread invokes it.
    public var fn: () -> Void {
        get { lambdaLock.withLock { _fn } }
        set { lambdaLock.withLock { _fn = newValue } }
    }
    /// Pressed state for indication (set by the host while a touch is down on the clickable).
    public private(set) lazy var pressedState = mutableStateOf(false)
    public init(_ fn: @escaping () -> Void) { _fn = fn }
    public var isPressed: Bool { pressedState.value }
    /// Called by the host on press changes (`cancelled` when the press ended without a click):
    /// clickable bridges it to a MutableInteractionSource.
    public var onPressChange: ((_ pressed: Bool, _ cancelled: Bool, _ position: CGPoint) -> Void)?
    /// T12 (UIScrollView.delaysContentTouches parity): the clickable's indication node installs a
    /// press gate; it owns the highlight timing (delay inside scroll containers, cancel when the
    /// gesture becomes a scroll, pulse for fast taps) and calls `forward` with the effective changes.
    public var pressGate: ((_ pressed: Bool, _ cancelled: Bool, _ position: CGPoint,
                            _ forward: @escaping (Bool, Bool, CGPoint) -> Void) -> Void)?
    /// `gated: false`: at once, for a remote or a key, which can't turn into a scroll.
    public func setPressed(_ p: Bool, cancelled: Bool = false, at position: CGPoint = .zero, gated: Bool = true) {
        if gated, let gate = pressGate { gate(p, cancelled, position, forwardPress); return }
        forwardPress(p, cancelled: cancelled, at: position)
    }
    private func forwardPress(_ p: Bool, cancelled: Bool, at position: CGPoint) {
        if pressedState.untrackedValue != p {
            pressedState.value = p
            onPressChange?(p, cancelled, position)
        }
    }
    /// Whether the remote's focus is on the clickable (Apple TV; set by the host).
    public private(set) lazy var focusedState = mutableStateOf(false)
    public var isFocused: Bool { focusedState.value }
    public var onFocusChange: ((_ focused: Bool) -> Void)?
    /// The host's: a larger area that counts as the clickable when the remote looks for the next stop.
    public var remoteArea: AnyObject?
    public func setFocused(_ f: Bool) {
        if focusedState.untrackedValue != f { focusedState.value = f; onFocusChange?(f) }
    }
    public func callAsFunction() { fn() }
    public static func == (a: Callback, b: Callback) -> Bool { a === b }
}

/// What a token reads of a box without knowing its closure's type: a protocol cast each comparison is slow.
public class LambdaBoxBase {
    public internal(set) var isComposableContent = false
    init() {}
}

/// Generic version used by the `@Composable` macro for closure parameters of any type.
///
/// The box keeps one identity per call site, so callees can skip. Its `fn` is replaced as soon as the
/// caller recomposes (restored if that pass is abandoned), and `generation` counts those replacements.
/// A box that was ever invoked *during composition* is composable content: its token then compares
/// by generation too, so a callee re-runs when the content's captures may have changed. Event
/// callbacks (invoked later) keep skipping. Strong skipping's lambda memoization: `rememberLambda` keeps the
/// old closure while `closuresEqual` finds the same code over equal captures.
public final class LambdaBox<F>: LambdaBoxBase, Equatable {
    private var _fn: F
    /// Locked: a concurrent composition may replace it while the main thread invokes it.
    public var fn: F {
        get { lambdaLock.withLock { _fn } }
        set { lambdaLock.withLock { _fn = newValue } }
    }
    public internal(set) var generation = 0
    public init(_ fn: F) { _fn = fn }
    public static func == (a: LambdaBox, b: LambdaBox) -> Bool { a === b }

    /// The generation of composable content, 0 for a callback. The `@Composable` expansion captures it in the closure that
    /// forwards to this box: that closure is otherwise equal across replacements, and a library component that compares
    /// closures by their captures would skip and keep the old content.
    public var version: Int { isComposableContent ? generation : 0 }

    /// What callees compare (the macro passes `box.token` as the parameter).
    public var token: LambdaToken { LambdaToken(box: self, generation: generation) }

    /// Called by the macro's forwarding closure: notes content lambdas.
    @inline(never) @_optimize(none)          // the argument is there to be captured: it must not be optimized away
    public func noteInvocation(_ version: Int = 0) {
        if !isComposableContent, Composer.current?.isComposing == true { isComposableContent = true }
    }
}

/// Snapshot of a lambda box for skipping decisions (see LambdaBox).
public struct LambdaToken: Equatable {
    let box: LambdaBoxBase
    let generation: Int
    public static func == (a: LambdaToken, b: LambdaToken) -> Bool {
        a.box === b.box && (!a.box.isComposableContent || a.generation == b.generation)
    }
}


/// A composable content lambda invoked during composition gets its own restart group (Compose's
/// ComposableLambda): state read inside it recomposes only the lambda, and it re-runs when its caller
/// passed a new closure. Outside composition it just runs.
/// `version` is what the forwarding closure captured of the box (`box.version`): see there.
public func invokeComposableLambda(_ key: Int, _ box: LambdaBox<() -> Void>, version: Int = 0) {
    guard let c = Composer.current, c.isComposing else { box.fn(); return }
    box.isComposableContent = true
    restartable(key, [box.token, version]) { box.fn() }
}

/// One lock for every lambda box: held only to read or swap the closure, never while calling it.
let lambdaLock = UnfairLock()

/// The platform's cheapest non-recursive lock on a stable heap address: os_unfair_lock on Apple,
/// SRWLOCK on Windows, nothing on WebAssembly without threads, a pthread mutex elsewhere.
final class UnfairLock: @unchecked Sendable {
    #if canImport(os)
    private typealias Raw = os_unfair_lock_s
    #elseif os(Windows)
    private typealias Raw = SRWLOCK
    #elseif os(WASI)
    #if _runtime(_multithreaded)
    #error("UnfairLock does nothing on WASI, which holds only without threads (wasm32-unknown-wasip1).")
    #endif
    private typealias Raw = UInt8      // one thread: nothing to lock
    #else
    private typealias Raw = pthread_mutex_t
    #endif
    private let p: UnsafeMutablePointer<Raw>

    init() {
        p = .allocate(capacity: 1)
        p.initialize(to: Raw())
        #if canImport(os)
        #elseif os(Windows)
        InitializeSRWLock(p)
        #elseif os(WASI)
        #else
        let status = pthread_mutex_init(p, nil)
        precondition(status == 0, "pthread_mutex_init failed: \(status)")
        #endif
    }

    deinit {
        #if !canImport(os) && !os(Windows) && !os(WASI)
        pthread_mutex_destroy(p)
        #endif
        p.deinitialize(count: 1)
        p.deallocate()
    }

    @inline(__always)
    func withLock<R>(_ body: () throws -> R) rethrows -> R {
        #if canImport(os)
        os_unfair_lock_lock(p)
        defer { os_unfair_lock_unlock(p) }
        #elseif os(Windows)
        AcquireSRWLockExclusive(p)
        defer { ReleaseSRWLockExclusive(p) }
        #elseif os(WASI)
        #else
        pthread_mutex_lock(p)
        defer { pthread_mutex_unlock(p) }
        #endif
        return try body()
    }
}

// MARK: - Restartable functions

@usableFromInline func composer(_ function: StaticString = #function) -> Composer {
    guard let c = Composer.current else { preconditionFailure("\(function) must be called during composition") }
    return c
}

/// A restartable, skippable composable body: exactly the shape the Compose compiler generates.
/// `params` are compared with strong-skipping rules (== / === / Callback identity).
public func restartable(_ key: Int, _ params: [Any], _ content: @escaping () -> Void) {
    let c = composer()
    if ComposeCompilerReports.isEnabled { ComposeCompilerReports.observe(key, params) }
    let site = CallSite.current, turns = ComposeThreadState.current.turns           // replayed when this scope recomposes on its own
    let scope = c.startRestartGroup(key)
    var changed = false
    for p in params {
        let snapshot = type(of: p) == inputSnapshotType ? (p as! any ParameterSnapshot).parameterSnapshot : p
        if c.changed(snapshot) { changed = true }
    }
    if !changed && c.canSkip(scope) {
        c.skipToGroupEnd()
    } else if c.shouldDeferBody(scope) {
        c.deferBody(scope)               // pausable slice boundary, or the pass already failed
    } else {
        c.runBody(scope, content)
    }
    // As in Compose, a body that read nothing and whose scope nobody asked for is not kept to run again.
    if scope.used { c.endRestartGroup(scope) { withCallSiteValue(site, turns: turns) { restartable(key, params, content) } } } else { c.endGroup() }
    CallSite.current = site; ComposeThreadState.current.turns = turns              // a statement that exited early inside the body can't leak its salt
}

/// Hand-written form of what `@Composable` expands to.
public func Restartable(_ params: Any..., file: StaticString = #fileID, line: UInt = #line,
                        column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), params, content)
}

// MARK: - remember

public func remember<T>(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                        _ calculation: () -> T) -> T {
    composer().rememberImpl(siteKey(file, line, column), keys: [], calculation)
}

/// Recomputes when any key changes. Each `remember` call is its own keyed group, so it is safe
/// inside `if`/`switch` without compiler-inserted groups.
public func remember<T>(_ key: AnyHashable, _ moreKeys: AnyHashable..., file: StaticString = #fileID,
                        line: UInt = #line, column: UInt = #column, calculation: () -> T) -> T {
    composer().rememberImpl(siteKey(file, line, column), keys: [key] + moreKeys, calculation)
}

// One to three keys, the usual cases: each is compared as its own type, without an array of AnyHashable. The slots are the
// same as above, but a key's slot holds the key itself.

@inlinable
public func remember<K1: Hashable, T>(_ key1: K1, file: StaticString = #fileID,
    line: UInt = #line, column: UInt = #column, calculation: () -> T) -> T {
    let c = composer()
    c.startRemember(siteKey(file, line, column))
    var invalid = c.reusing
    if c.changedKey(key1) { invalid = true }
    return c.endRemember(invalid, noKeys: false, calculation)
}

@inlinable
public func remember<K1: Hashable, K2: Hashable, T>(_ key1: K1, _ key2: K2, file: StaticString = #fileID,
    line: UInt = #line, column: UInt = #column, calculation: () -> T) -> T {
    let c = composer()
    c.startRemember(siteKey(file, line, column))
    var invalid = c.reusing
    if c.changedKey(key1) { invalid = true }
    if c.changedKey(key2) { invalid = true }
    return c.endRemember(invalid, noKeys: false, calculation)
}

@inlinable
public func remember<K1: Hashable, K2: Hashable, K3: Hashable, T>(_ key1: K1, _ key2: K2, _ key3: K3, file: StaticString = #fileID,
    line: UInt = #line, column: UInt = #column, calculation: () -> T) -> T {
    let c = composer()
    c.startRemember(siteKey(file, line, column))
    var invalid = c.reusing
    if c.changedKey(key1) { invalid = true }
    if c.changedKey(key2) { invalid = true }
    if c.changedKey(key3) { invalid = true }
    return c.endRemember(invalid, noKeys: false, calculation)
}

public func rememberCallback(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                             _ fn: @escaping () -> Void) -> Callback {
    composer().rememberCallback(siteKey(file, line, column), fn)
}

/// Compose's rememberUpdatedState: a State that always holds the latest value. Its readers hear of a new one, and a
/// composition that is abandoned takes its value back.
public final class UpdatedRef<T>: StateObject, ComposeState {
    private let state: MutableState<T>
    init(_ v: T) { state = MutableState(v, policy: { areEqual($0, $1) }) }
    public var value: T {
        get { state.value }
        set { state.value = newValue }
    }
}

public func rememberUpdatedState<T>(_ value: T, file: StaticString = #fileID, line: UInt = #line,
                                    column: UInt = #column) -> UpdatedRef<T> {
    let ref = composer().rememberImpl(siteKey(file, line, column), keys: []) { UpdatedRef(value) }
    ref.value = value
    return ref
}

public var currentRecomposeScope: RecomposeScope? { Composer.current?.currentRecomposeScope }

// MARK: - key

/// Movable group: siblings are matched by `id`, so reordering moves groups (and their nodes and
/// remembered state) instead of recomposing them positionally.
public func key(_ ids: AnyHashable..., file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                content: () -> Void) {
    let c = composer()
    let id: AnyHashable = ids.count == 1 ? ids[0] : AnyHashable(ids)
    CallSite.keyed {
        c.startGroup(siteKey(file, line, column), objectKey: id)
        content()
        c.endGroup()
    }
}

/// `key` with one number: no list of keys and no box around it.
public func key(_ id: Int, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: () -> Void) {
    let c = composer()
    CallSite.keyed {
        c.startGroup(siteKey(file, line, column), objectKey: .int(id), flags: [])
        content()
        c.endGroup()
    }
}

// MARK: - Effects

final class DisposableEffectImpl: RememberObserver {
    let effect: () -> (() -> Void)
    var onDispose: (() -> Void)?
    init(_ effect: @escaping () -> (() -> Void)) { self.effect = effect }
    func onRemembered() { onDispose = verboseTrace("Compose:DisposableEffect:effect", effect) }
    func onForgotten() {
        if let d = onDispose { verboseTrace("Compose:DisposableEffect:dispose", d) }
        onDispose = nil
    }
}

/// Runs `effect` after the composition is applied; its returned closure runs when the keys change
/// or the call leaves the composition.
public func DisposableEffect(_ key: AnyHashable, _ moreKeys: AnyHashable..., file: StaticString = #fileID,
                             line: UInt = #line, column: UInt = #column,
                             effect: @escaping () -> (() -> Void)) {
    _ = composer().rememberImpl(siteKey(file, line, column), keys: [key] + moreKeys) {
        DisposableEffectImpl(effect)
    }
}

// One to three keys, compared as their own type, as `remember` does.

@usableFromInline func endDisposableEffect(_ c: Composer, _ keysChanged: Bool, _ effect: @escaping () -> (() -> Void)) {
    _ = c.endRemember(keysChanged, noKeys: false) { DisposableEffectImpl(effect) }
}

@inlinable
public func DisposableEffect<K1: Hashable>(_ key1: K1, file: StaticString = #fileID,
    line: UInt = #line, column: UInt = #column, effect: @escaping () -> (() -> Void)) {
    let c = composer()
    c.startRemember(siteKey(file, line, column))
    var invalid = c.reusing
    if c.changedKey(key1) { invalid = true }
    endDisposableEffect(c, invalid, effect)
}

@inlinable
public func DisposableEffect<K1: Hashable, K2: Hashable>(_ key1: K1, _ key2: K2, file: StaticString = #fileID,
    line: UInt = #line, column: UInt = #column, effect: @escaping () -> (() -> Void)) {
    let c = composer()
    c.startRemember(siteKey(file, line, column))
    var invalid = c.reusing
    if c.changedKey(key1) { invalid = true }
    if c.changedKey(key2) { invalid = true }
    endDisposableEffect(c, invalid, effect)
}

@inlinable
public func DisposableEffect<K1: Hashable, K2: Hashable, K3: Hashable>(_ key1: K1, _ key2: K2, _ key3: K3, file: StaticString = #fileID,
    line: UInt = #line, column: UInt = #column, effect: @escaping () -> (() -> Void)) {
    let c = composer()
    c.startRemember(siteKey(file, line, column))
    var invalid = c.reusing
    if c.changedKey(key1) { invalid = true }
    if c.changedKey(key2) { invalid = true }
    if c.changedKey(key3) { invalid = true }
    endDisposableEffect(c, invalid, effect)
}

/// Runs after every successful composition of the caller.
public func SideEffect(_ effect: @escaping () -> Void) {
    composer().recordSideEffect(ComposeToolingFlags.isVerboseTracingEnabled ? { trace("Compose:SideEffect:effect", effect) } : effect)
}

/// Runs `effect` after the composition is applied, the first time and whenever a key changed. For work that needs neither a coroutine
/// (`LaunchedEffect`) nor to be undone (`DisposableEffect`).
public func SideEffect(_ key: AnyHashable, _ moreKeys: AnyHashable..., file: StaticString = #fileID, line: UInt = #line,
                       column: UInt = #column, effect: @escaping () -> Void) {
    let c = composer()
    var isNew = false
    _ = c.rememberImpl(siteKey(file, line, column), keys: [key] + moreKeys) { isNew = true; return true }
    if isNew { c.recordSideEffect(effect) }
}

@usableFromInline func endSideEffect(_ c: Composer, _ keysChanged: Bool, _ effect: @escaping () -> Void) {
    var isNew = false
    _ = c.endRemember(keysChanged, noKeys: false) { isNew = true; return true }
    if isNew { c.recordSideEffect(effect) }
}

@inlinable
public func SideEffect<K1: Hashable>(_ key1: K1, file: StaticString = #fileID,
    line: UInt = #line, column: UInt = #column, effect: @escaping () -> Void) {
    let c = composer()
    c.startRemember(siteKey(file, line, column))
    var invalid = c.reusing
    if c.changedKey(key1) { invalid = true }
    endSideEffect(c, invalid, effect)
}

@inlinable
public func SideEffect<K1: Hashable, K2: Hashable>(_ key1: K1, _ key2: K2, file: StaticString = #fileID,
    line: UInt = #line, column: UInt = #column, effect: @escaping () -> Void) {
    let c = composer()
    c.startRemember(siteKey(file, line, column))
    var invalid = c.reusing
    if c.changedKey(key1) { invalid = true }
    if c.changedKey(key2) { invalid = true }
    endSideEffect(c, invalid, effect)
}

@inlinable
public func SideEffect<K1: Hashable, K2: Hashable, K3: Hashable>(_ key1: K1, _ key2: K2, _ key3: K3, file: StaticString = #fileID,
    line: UInt = #line, column: UInt = #column, effect: @escaping () -> Void) {
    let c = composer()
    c.startRemember(siteKey(file, line, column))
    var invalid = c.reusing
    if c.changedKey(key1) { invalid = true }
    if c.changedKey(key2) { invalid = true }
    if c.changedKey(key3) { invalid = true }
    endSideEffect(c, invalid, effect)
}

final class LaunchedEffectImpl: RememberObserver {
    let block: @MainActor (FrameClock) async -> Void
    weak var clock: FrameClock?
    let jobs: EffectJobs?
    var task: Task<Void, Never>?
    init(_ block: @escaping @MainActor (FrameClock) async -> Void, clock: FrameClock?, jobs: EffectJobs?) {
        self.block = block
        self.clock = clock
        self.jobs = jobs
    }
    func onRemembered() {
        let clock = self.clock ?? FrameClock()
        let block = self.block
        let jobs = self.jobs
        let id = jobs?.begin()
        let started = Task { @MainActor in
            if !Task.isCancelled, jobs?.isCancelled != true { await FrameClock.$current.withValue(clock) { await block(clock) } }   // cancelled before it started: never runs
            if let id { jobs?.ended(id) }
        }
        task = started
        if let id { jobs?.started(id, started) }
    }
    func onForgotten() { task?.cancel(); task = nil }
}

/// Starts a task when entering the composition (or when keys change); cancels it on exit.
/// The block receives the recomposer's frame clock for `await clock.awaitFrame()` animations.
public func LaunchedEffect(_ key: AnyHashable, _ moreKeys: AnyHashable..., file: StaticString = #fileID,
                           line: UInt = #line, column: UInt = #column,
                           block: @escaping @MainActor (FrameClock) async -> Void) {
    let c = composer()
    let clock = c.composition.recomposer?.frameClock
    let jobs = c.composition.recomposer?.effects
    _ = c.rememberImpl(siteKey(file, line, column), keys: [key] + moreKeys) {
        LaunchedEffectImpl(block, clock: clock, jobs: jobs)
    }
}

/// What a `LaunchedEffect` takes from the recomposer, read before its group.
@usableFromInline struct LaunchedEffectHost {
    let clock: FrameClock?
    let jobs: EffectJobs?
    @usableFromInline init(_ c: Composer) {
        clock = c.composition.recomposer?.frameClock
        jobs = c.composition.recomposer?.effects
    }
}

@usableFromInline func endLaunchedEffect(_ c: Composer, _ keysChanged: Bool, _ host: LaunchedEffectHost,
                                         _ block: @escaping @MainActor (FrameClock) async -> Void) {
    _ = c.endRemember(keysChanged, noKeys: false) { LaunchedEffectImpl(block, clock: host.clock, jobs: host.jobs) }
}

@inlinable
public func LaunchedEffect<K1: Hashable>(_ key1: K1, file: StaticString = #fileID,
    line: UInt = #line, column: UInt = #column, block: @escaping @MainActor (FrameClock) async -> Void) {
    let c = composer()
    let host = LaunchedEffectHost(c)
    c.startRemember(siteKey(file, line, column))
    var invalid = c.reusing
    if c.changedKey(key1) { invalid = true }
    endLaunchedEffect(c, invalid, host, block)
}

@inlinable
public func LaunchedEffect<K1: Hashable, K2: Hashable>(_ key1: K1, _ key2: K2, file: StaticString = #fileID,
    line: UInt = #line, column: UInt = #column, block: @escaping @MainActor (FrameClock) async -> Void) {
    let c = composer()
    let host = LaunchedEffectHost(c)
    c.startRemember(siteKey(file, line, column))
    var invalid = c.reusing
    if c.changedKey(key1) { invalid = true }
    if c.changedKey(key2) { invalid = true }
    endLaunchedEffect(c, invalid, host, block)
}

@inlinable
public func LaunchedEffect<K1: Hashable, K2: Hashable, K3: Hashable>(_ key1: K1, _ key2: K2, _ key3: K3, file: StaticString = #fileID,
    line: UInt = #line, column: UInt = #column, block: @escaping @MainActor (FrameClock) async -> Void) {
    let c = composer()
    let host = LaunchedEffectHost(c)
    c.startRemember(siteKey(file, line, column))
    var invalid = c.reusing
    if c.changedKey(key1) { invalid = true }
    if c.changedKey(key2) { invalid = true }
    if c.changedKey(key3) { invalid = true }
    endLaunchedEffect(c, invalid, host, block)
}

// MARK: - CompositionLocal

/// One value passed to `CompositionLocalProvider` (Compose's ProvidedValue).
public struct ProvidedValue {
    enum Kind { case value, dynamic, computed }
    let id: ObjectIdentifier
    let value: Any
    let kind: Kind
    /// `providesDefault`: only provide if no ancestor provides this local.
    let canOverride: Bool
    let equivalent: (Any, Any) -> Bool
}

/// Holds a dynamic local's provided value as state: readers subscribe to it, so a changed value
/// recomposes only the scopes that read `.current` (Compose's compositionLocalOf).
final class DynamicLocalBox {
    let state: MutableState<Any>
    init(_ v: Any) { state = MutableState(v, mutationPolicy: neverEqualPolicy()) }
}

/// A `providesComputed` value: evaluated at each read from the locals visible there.
final class ComputedLocalBox {
    let provided: Any, compute: (CompositionLocalAccessorScope) -> Any
    init(_ provided: Any) { self.provided = provided; compute = provided as! (CompositionLocalAccessorScope) -> Any }
}

/// Lets computed locals read other locals (Compose's CompositionLocalAccessorScope).
public struct CompositionLocalAccessorScope {
    let map: LocalMap
    public func currentValue<T>(_ local: CompositionLocal<T>) -> T { local.resolve(map) }
}

/// The locals visible at a point in the composition (Compose's CompositionLocalContext), for carrying
/// them into another composition (dialogs, popups, subcompositions).
public struct CompositionLocalContext {
    let map: LocalMap
}

public extension CompositionContext {
    /// The locals where this context was taken.
    var compositionLocalContext: CompositionLocalContext { CompositionLocalContext(map: locals) }
}

/// The locals visible here.
public var currentCompositionLocalContext: CompositionLocalContext {
    CompositionLocalContext(map: Composer.current?.currentLocals ?? [:])
}

/// A CompositionLocal. Dynamic locals (`compositionLocalOf`) track reads: changing the provided value
/// recomposes only readers. Static locals (`staticCompositionLocalOf`) recompose the provider's whole
/// subtree on change and cost nothing to read: use them for values that rarely change.
public final class CompositionLocal<T> {
    enum Mode { case dynamic, `static` }
    private let defaultProvider: ((CompositionLocalAccessorScope) -> T)
    let mode: Mode
    let equivalent: (T, T) -> Bool
    /// Compose computes a plain default once (LazyValueHolder); computed defaults depend on the map.
    private let cachesDefault: Bool
    private var cachedDefault: T?
    private let defaultLock = NSLock()

    init(mode: Mode, equivalent: @escaping (T, T) -> Bool, cachesDefault: Bool = false,
         default defaultValue: @escaping (CompositionLocalAccessorScope) -> T) {
        self.mode = mode
        self.equivalent = equivalent
        self.cachesDefault = cachesDefault
        self.defaultProvider = defaultValue
    }

    private func defaultValue(in map: LocalMap) -> T {
        guard cachesDefault else { return defaultProvider(CompositionLocalAccessorScope(map: map)) }
        defaultLock.lock(); defer { defaultLock.unlock() }
        if let v = cachedDefault { return v }
        let v = defaultProvider(CompositionLocalAccessorScope(map: [:]))
        cachedDefault = v
        return v
    }

    /// Static local with a default (kept for existing callers).
    public convenience init(default defaultValue: @escaping () -> T) {
        self.init(mode: .static, equivalent: { _, _ in false }, cachesDefault: true, default: { _ in defaultValue() })
    }

    /// The value provided here. Compose only allows this read in composable code (a compile error
    /// elsewhere); here it asserts in debug builds and returns the default in release builds. Use
    /// `defaultValue` for a deliberate read outside composition.
    public var current: T {
        guard let c = Composer.current, c.isComposing else {
            assert(false, "CompositionLocal.current read outside composition; capture it while composing or use defaultValue")
            return defaultValue(in: [:])
        }
        return resolve(c.currentLocals)
    }

    /// The local's default, as seen with nothing provided.
    public var defaultValue: T { defaultValue(in: [:]) }

    /// Value of this local in a captured local map (`currentLocals`), e.g. at a layout node's position.
    public func value(in map: LocalMap) -> T { resolve(map) }

    func resolve(_ map: LocalMap) -> T {
        if let e = map[ObjectIdentifier(self)] {
            if Swift.type(of: e) == DynamicLocalBox.self { let box = unsafeDowncast(slotObject(e), to: DynamicLocalBox.self); return box.state.value as! T }
            if Swift.type(of: e) == ComputedLocalBox.self { let box = unsafeDowncast(slotObject(e), to: ComputedLocalBox.self); return box.compute(CompositionLocalAccessorScope(map: map)) as! T }
            if let v = e as? T { return v }
        }
        return defaultValue(in: map)
    }

    private func erasedEquivalent() -> (Any, Any) -> Bool {
        let eq = equivalent
        return { a, b in
            guard let x = a as? T, let y = b as? T else { return false }
            return eq(x, y)
        }
    }

    public func provides(_ value: T) -> ProvidedValue {
        ProvidedValue(id: ObjectIdentifier(self), value: value, kind: mode == .dynamic ? .dynamic : .value,
                      canOverride: true, equivalent: mode == .dynamic ? erasedEquivalent() : { _, _ in false })
    }

    /// Provides `value` only if no ancestor already provides this local.
    public func providesDefault(_ value: T) -> ProvidedValue {
        ProvidedValue(id: ObjectIdentifier(self), value: value, kind: mode == .dynamic ? .dynamic : .value,
                      canOverride: false, equivalent: mode == .dynamic ? erasedEquivalent() : { _, _ in false })
    }

    /// Provides a value computed at each read from other locals: `LocalX.providesComputed { $0.currentValue(LocalY) * 2 }`.
    public func providesComputed(_ compute: @escaping (CompositionLocalAccessorScope) -> T) -> ProvidedValue {
        let erased: (CompositionLocalAccessorScope) -> Any = { compute($0) }
        return ProvidedValue(id: ObjectIdentifier(self), value: erased, kind: .computed, canOverride: true,
                             equivalent: { _, _ in false })
    }
}

/// Dynamic local (Compose's `compositionLocalOf`): readers recompose when the provided value changes
/// (structural equality for Equatable values, identity for objects).
public func compositionLocalOf<T>(_ defaultValue: @escaping () -> T) -> CompositionLocal<T> {
    CompositionLocal(mode: .dynamic, equivalent: { areEqual($0, $1) }, cachesDefault: true, default: { _ in defaultValue() })
}

public func compositionLocalOf<T>(policy: SnapshotMutationPolicy<T>, _ defaultValue: @escaping () -> T) -> CompositionLocal<T> {
    CompositionLocal(mode: .dynamic, equivalent: policy.equivalent, cachesDefault: true, default: { _ in defaultValue() })
}

/// Static local (Compose's `staticCompositionLocalOf`): a change recomposes the provider's subtree.
public func staticCompositionLocalOf<T>(_ defaultValue: @escaping () -> T) -> CompositionLocal<T> {
    CompositionLocal(mode: .static, equivalent: { areEqual($0, $1) }, cachesDefault: true, default: { _ in defaultValue() })
}

/// A dynamic local whose default is computed from other locals at the read site.
public func compositionLocalWithComputedDefaultOf<T>(_ defaultComputation: @escaping (CompositionLocalAccessorScope) -> T) -> CompositionLocal<T> {
    CompositionLocal(mode: .dynamic, equivalent: { areEqual($0, $1) }, default: defaultComputation)
}

/// A static local whose default is computed from other locals at the read site: a new provided value composes the whole content again.
public func staticCompositionLocalWithComputedDefaultOf<T>(_ defaultComputation: @escaping (CompositionLocalAccessorScope) -> T) -> CompositionLocal<T> {
    CompositionLocal(mode: .static, equivalent: { areEqual($0, $1) }, default: defaultComputation)
}

public func CompositionLocalProvider(_ values: ProvidedValue..., file: StaticString = #fileID,
                                     line: UInt = #line, column: UInt = #column, content: () -> Void) {
    let c = composer()
    c.startProviders(siteKey(file, line, column), values)
    content()
    c.endProviders()
}

/// Provides every local captured in `context` (e.g. from another composition).
public func CompositionLocalProvider(_ context: CompositionLocalContext, file: StaticString = #fileID,
                                     line: UInt = #line, column: UInt = #column, content: () -> Void) {
    // Not the mark of the static locals above where it was taken: the provider makes its own when these values change.
    let values = context.map.filter { $0.key != staticLocalsStampKey }.map { ProvidedValue(id: $0.key, value: $0.value, kind: .value, canOverride: true,
                                                 equivalent: { a, b in areEqual(a, b) }) }
    let c = composer()
    c.startProviders(siteKey(file, line, column), values)
    content()
    c.endProviders()
}

/// Provides `value` to `content` and returns what that returns.
@discardableResult
public func withCompositionLocal<R>(_ value: ProvidedValue, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                    content: () -> R) -> R {
    var result: R?
    CompositionLocalProvider(value, file: file, line: line, column: column) { result = content() }
    return result!
}

/// The same for several locals.
@discardableResult
public func withCompositionLocals<R>(_ values: ProvidedValue..., file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                     content: () -> R) -> R {
    var result: R?
    let c = composer()
    c.startProviders(siteKey(file, line, column), values)
    result = content()
    c.endProviders()
    return result!
}

// MARK: - @Composable macro

/// Rewrites a function body into a restart group with parameter change checks and memoized
/// closure parameters (what the Kotlin Compose compiler plugin does). See ComposableMacro.
@attached(body)
public macro Composable() = #externalMacro(module: "SwiftMultiplatformMacros", type: "ComposableMacro")

/// Compose's `@ReadOnlyComposable`: the function only reads composition state (locals, theme getters),
/// so `@Composable` emits no group for it at all. Put it next to `@Composable`.
@attached(peer)
public macro ReadOnlyComposable() = #externalMacro(module: "SwiftMultiplatformMacros", type: "ComposeMarkerMacro")

/// Compose's `@NonRestartableComposable`: a replaceable group only, no restart scope or skipping
/// (for small wrappers whose callers recompose anyway).
@attached(peer)
public macro NonRestartableComposable() = #externalMacro(module: "SwiftMultiplatformMacros", type: "ComposeMarkerMacro")

/// Compose's `@NonSkippableComposable`: the function restarts on its own as ever, but runs whenever its caller does.
@attached(peer)
public macro NonSkippableComposable() = #externalMacro(module: "SwiftMultiplatformMacros", type: "ComposeMarkerMacro")

/// A parameter that is never the same as the last one.
public final class NonSkippableParameter {
    public init() {}
}

/// Compose's `@ExplicitGroupsComposable`: no groups are generated; the body manages its own.
@attached(peer)
public macro ExplicitGroupsComposable() = #externalMacro(module: "SwiftMultiplatformMacros", type: "ComposeMarkerMacro")

/// Compose's live literals: number, string and boolean literals passed as arguments in this function
/// become editable at run time through `LiveLiterals.update(key, value)`. Debug tooling; put it next to
/// `@Composable`.
@attached(peer)
public macro LiveLiterals() = #externalMacro(module: "SwiftMultiplatformMacros", type: "ComposeMarkerMacro")

/// Compose's `@Stable`: equal values are interchangeable and changes are observable. On a struct or
/// enum it also adds Equatable (synthesized), so parameters of this type skip by `==`.
@attached(extension, conformances: Equatable, ComposeStable)
public macro Stable() = #externalMacro(module: "SwiftMultiplatformMacros", type: "StabilityMacro")

/// Compose's `@Immutable`: like @Stable, and the value never changes after construction.
@attached(extension, conformances: Equatable, ComposeStable)
public macro Immutable() = #externalMacro(module: "SwiftMultiplatformMacros", type: "StabilityMacro")

// MARK: - Coroutine-scope equivalents

/// Compose's rememberCoroutineScope: launch tasks from event handlers; all are cancelled when the call
/// leaves the composition. Tasks see the recomposer's frame clock as `FrameClock.current`.
public final class TaskScope: RememberObserver {
    public init() {}
    private var tasks: [UUID: Task<Void, Never>] = [:]
    private let lock = NSLock()
    /// The call left the composition: nothing starts here any more.
    private var hasLeft = false
    package weak var clock: FrameClock?
    /// The recomposer's, for a scope of a composition.
    weak var jobs: EffectJobs?

    @discardableResult
    public func launch(_ operation: @escaping @MainActor () async -> Void) -> Task<Void, Never> {
        if let c = Composer.current, c.isComposing {
            ComposeDiagnostics.warn("launch-in-composition",
                "rememberCoroutineScope().launch was called during composition (Compose lint: " +
                "CoroutineCreationDuringComposition). It runs again on every recomposition and is not " +
                "cancelled if the pass is discarded. Use LaunchedEffect(key) { } or launch from an event handler.")
        }
        let id = UUID()
        let clock = self.clock
        lock.lock(); defer { lock.unlock() }
        if hasLeft {
            let never = Task<Void, Never> {}
            never.cancel()
            return never
        }
        let jobs = self.jobs
        let job = jobs?.begin()
        let task = Task { @MainActor [weak self] in
            if !Task.isCancelled, jobs?.isCancelled != true {
                if let clock {
                    await FrameClock.$current.withValue(clock) { await operation() }
                } else {
                    await operation()
                }
            }
            if let job { jobs?.ended(job) }
            self?.ended(id)
        }
        if let job { jobs?.started(job, task) }
        tasks[id] = task
        return task
    }

    /// `scope.launch(Dispatchers.Default) { }`: the job starts on the main actor and runs `operation`
    /// on `dispatcher`; cancelling the job cancels it.
    @discardableResult
    public func launch(_ dispatcher: CoroutineDispatcher,
                       _ operation: @escaping @Sendable () async -> Void) -> Task<Void, Never> {
        launch { await withContext(dispatcher) { await operation() } }
    }

    private func ended(_ id: UUID) { lock.lock(); tasks[id] = nil; lock.unlock() }

    public func cancelAll() {
        lock.lock()
        let all = Array(tasks.values)
        tasks.removeAll()
        lock.unlock()
        for t in all { t.cancel() }
    }

    private func leave() { lock.lock(); hasLeft = true; lock.unlock(); cancelAll() }
    public func onRemembered() {}
    public func onForgotten() { leave() }
    public func onAbandoned() { leave() }
}

public func rememberCoroutineScope(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> TaskScope {
    let c = composer()
    let clock = c.composition.recomposer?.frameClock
    let scope = c.rememberImpl(siteKey(file, line, column), keys: []) { TaskScope() }
    scope.clock = clock
    scope.jobs = c.composition.recomposer?.effects
    return scope
}

/// Receiver of produceState's producer: set `value` from async work.
public final class ProduceStateScope<T> {
    let state: MutableState<T>
    init(_ state: MutableState<T>) { self.state = state }
    public var value: T {
        get { state.untrackedValue }
        set { state.value = newValue }
    }
    /// Waits until the producer is cancelled (the call left or a key changed), then runs `onDispose`.
    @MainActor
    public func awaitDispose(_ onDispose: () -> Void) async {
        while !Task.isCancelled { try? await Task.sleep(nanoseconds: 3_600_000_000_000) }
        onDispose()
    }
}

/// Compose's produceState: a state whose value is produced by an async task tied to the composition
/// (restarted when `keys` change, cancelled on leave).
public func produceState<T>(initial: T, _ keys: AnyHashable..., file: StaticString = #fileID, line: UInt = #line,
                            column: UInt = #column, producer: @escaping @MainActor (ProduceStateScope<T>) async -> Void) -> T {
    produceStateImpl(initial, { areEqual($0, $1) }, keys, siteKey(file, line, column), producer).value
}

/// With a policy that says when a produced value counts as a change.
public func produceState<T>(initial: T, policy: SnapshotMutationPolicy<T>, _ keys: AnyHashable..., file: StaticString = #fileID,
                            line: UInt = #line, column: UInt = #column, producer: @escaping @MainActor (ProduceStateScope<T>) async -> Void) -> T {
    produceStateImpl(initial, policy.equivalent, keys, siteKey(file, line, column), producer).value
}

/// Compose's produceState as Compose returns it, a State: the caller is not recomposed for a new value unless it reads it, so it can
/// be read later, in drawing or in a child. `produceState` returns the value.
public func producedStateOf<T>(initial: T, _ keys: AnyHashable..., file: StaticString = #fileID, line: UInt = #line,
                               column: UInt = #column, producer: @escaping @MainActor (ProduceStateScope<T>) async -> Void) -> some ComposeState<T> {
    produceStateImpl(initial, { areEqual($0, $1) }, keys, siteKey(file, line, column), producer)
}

public func producedStateOf<T>(initial: T, policy: SnapshotMutationPolicy<T>, _ keys: AnyHashable..., file: StaticString = #fileID,
                               line: UInt = #line, column: UInt = #column,
                               producer: @escaping @MainActor (ProduceStateScope<T>) async -> Void) -> some ComposeState<T> {
    produceStateImpl(initial, policy.equivalent, keys, siteKey(file, line, column), producer)
}

private func produceStateImpl<T>(_ initial: T, _ equivalent: @escaping (T, T) -> Bool, _ keys: [AnyHashable], _ site: Int,
                                 _ producer: @escaping @MainActor (ProduceStateScope<T>) async -> Void) -> MutableState<T> {
    let c = composer()
    let state = c.rememberImpl(site, keys: []) { MutableState(initial, policy: equivalent) }
    let scope = ProduceStateScope(state)
    let effectKeys: [AnyHashable] = keys.isEmpty ? [AnyHashable(0)] : keys
    let jobs = c.composition.recomposer?.effects
    let clock = c.composition.recomposer?.frameClock
    _ = c.rememberImpl(site &+ 1, keys: effectKeys) {
        LaunchedEffectImpl({ _ in await producer(scope) }, clock: clock, jobs: jobs)
    }
    return state
}

/// Suspends until the next frame (Compose's withFrameNanos). Uses the frame clock of the composition
/// that launched the task (LaunchedEffect, rememberCoroutineScope); falls back to ~60 Hz sleeping.
@MainActor
public func withFrameNanos() async -> Int64 {
    if let clock = FrameClock.current { return await clock.awaitFrame() }
    if Task.isCancelled {       // the sleep would return at once and a loop would spin: keep the pace, as the clock does
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(16)) { c.resume() }
        }
    } else {
        try? await Task.sleep(nanoseconds: 16_666_667)
    }
    return Int64(ProcessInfo.processInfo.systemUptime * 1e9)
}

/// `step` in every frame until it returns something: see `FrameClock.frames`. Without a clock, about 60 times a second.
@MainActor
public func withFrames<R>(clock: FrameClock? = nil, ending: FrameRunEnding? = nil, _ step: @escaping @MainActor (Int64) -> R?) async -> R? {
    if let clock = FrameClock.current ?? clock { return await clock.frames(ending: ending, step) }
    while !Task.isCancelled { if let r = step(await withFrameNanos()) { return r } }
    return nil
}

@MainActor
public func withFrameMillis() async -> Int64 { await withFrameNanos() / 1_000_000 }


// MARK: - ReusableContent

/// Compose's ReusableContent: when `key` changes, the content's nodes are reused and its state reset,
/// rather than disposing the old content and building new nodes.
public func ReusableContent(_ key: AnyHashable, file: StaticString = #fileID, line: UInt = #line,
                            column: UInt = #column, content: () -> Void) {
    let c = composer()
    CallSite.keyed {
        c.startReusableGroup(siteKey(file, line, column), objectKey: key)
        content()
        c.endGroup()
    }
}

/// Compose's ReusableContentHost: when `active` turns false the content is treated as deleted (its
/// remembered values are forgotten, its effects end) but its nodes stay, so when it turns active again
/// they are reused inside the content's `ReusableContent` with fresh state.
public func ReusableContentHost(_ active: Bool, file: StaticString = #fileID, line: UInt = #line,
                                column: UInt = #column, content: () -> Void) {
    let c = composer()
    let changed = c.startReusableContentHost(siteKey(file, line, column), active: active)
    if active { content() } else { c.deactivateToEndGroup(changed: changed) }
    c.endGroup()
}

// MARK: - Composition errors (Compose's error recovery)

/// Reports an error from composable code. Swift can't unwind non-throwing composables, so the pass
/// keeps running (its remaining bodies are skipped) and is then abandoned instead of applied: the
/// composition keeps its last applied state and stays usable, as when a Compose composable throws.
/// The error reaches `Composition.onError`, `Composition.lastError` and `Recomposer.currentErrors`.
public func reportCompositionError(_ error: Error) {
    guard let c = Composer.current, c.isComposing else {
        assertionFailure("reportCompositionError called outside composition: \(error)")
        return
    }
    c.reportError(error)
}

/// Runs throwing code inside a composable; a thrown error is reported with `reportCompositionError`
/// (the pass is abandoned) and nil is returned.
public func catchingCompositionErrors<R>(_ body: () throws -> R) -> R? {
    do { return try body() } catch {
        reportCompositionError(error)
        return nil
    }
}

// MARK: - @DisallowComposableCalls

/// Compose's `@DisallowComposableCalls` lambdas (such as `remember`'s calculation): composable calls
/// inside `body` are a programming error. Compose rejects them at compile time; Swift macros can't
/// attach to parameters, so this checks at run time (assert in debug builds).
public func disallowComposableCalls<R>(_ body: () throws -> R) rethrows -> R {
    guard let c = Composer.current, c.isComposing else { return try body() }
    c.disallowDepth += 1
    defer { c.disallowDepth -= 1 }
    return try body()
}

// MARK: - ComposeNode / Updater (custom node types)

/// Compose's Updater: `set(value) { node, v in ... }` runs the block on apply only when `value`
/// changed since the last composition (or the node is new).
public struct Updater<N: AnyObject> {
    let composer: Composer
    let node: N
    let inserted: Bool

    public func set<V>(_ value: V, _ block: @escaping (N, V) -> Void) {
        if composer.changed(value as Any) || inserted {
            let node = self.node
            composer.recordUpdate { block(node, value) }
        }
    }

    /// As `set`, but not for a new node: its factory has the first value already.
    public func update<V>(_ value: V, _ block: @escaping (N, V) -> Void) {
        guard composer.changed(value as Any), !inserted else { return }
        let node = self.node
        composer.recordUpdate { block(node, value) }
    }

    /// Runs once, when the node is created.
    public func initialize(_ block: @escaping (N) -> Void) {
        if inserted { let node = self.node; composer.recordUpdate { block(node) } }
    }

    public func initialize<V>(_ value: V, _ block: @escaping (N, V) -> Void) {
        if inserted { let node = self.node; composer.recordUpdate { block(node, value) } }
    }

    /// Runs on every composition, to bring the node in line with something that has no value to compare.
    public func reconcile(_ block: @escaping (N) -> Void) {
        let node = self.node
        composer.recordUpdate { block(node) }
    }
}

/// Updates that can skip (Compose's SkippableUpdater): `update` is a group of its own.
public struct SkippableUpdater<N: AnyObject> {
    let composer: Composer
    let node: N
    let inserted: Bool

    public func update(_ block: (Updater<N>) -> Void) {
        composer.startGroup(0x1e65194f)
        block(Updater(composer: composer, node: node, inserted: inserted))
        composer.endGroup()
    }
}

/// Emits a node of a custom type into the composition's applier (Compose's ComposeNode). Where content is reused
/// (`ReusableContent`) it gets a new node; `ReusableComposeNode` keeps its own.
public func ComposeNode<N: AnyObject>(factory: @escaping () -> N, update: (Updater<N>) -> Void,
                                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                      content: () -> Void = {}) {
    emitNode(siteKey(file, line, column), false, factory, update, false, { _ in }, content)
}

/// With updates that can skip, run after `update`.
public func ComposeNode<N: AnyObject>(factory: @escaping () -> N, update: (Updater<N>) -> Void,
                                      skippableUpdate: (SkippableUpdater<N>) -> Void,
                                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                      content: () -> Void = {}) {
    emitNode(siteKey(file, line, column), false, factory, update, true, skippableUpdate, content)
}

/// For a composition whose applier is an `E`: fails in any other (Compose's `ComposeNode<T, E>`).
public func ComposeNode<N: AnyObject, E: Applier>(applier: E.Type, factory: @escaping () -> N, update: (Updater<N>) -> Void,
                                                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                                  content: () -> Void = {}) {
    requireApplier(applier)
    emitNode(siteKey(file, line, column), false, factory, update, false, { _ in }, content)
}

/// A node that is kept when its content is reused. It hears of it through `ComposeNodeLifecycleCallback`.
public func ReusableComposeNode<N: AnyObject>(factory: @escaping () -> N, update: (Updater<N>) -> Void,
                                              file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                              content: () -> Void = {}) {
    emitNode(siteKey(file, line, column), true, factory, update, false, { _ in }, content)
}

public func ReusableComposeNode<N: AnyObject>(factory: @escaping () -> N, update: (Updater<N>) -> Void,
                                              skippableUpdate: (SkippableUpdater<N>) -> Void,
                                              file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                              content: () -> Void = {}) {
    emitNode(siteKey(file, line, column), true, factory, update, true, skippableUpdate, content)
}

public func ReusableComposeNode<N: AnyObject, E: Applier>(applier: E.Type, factory: @escaping () -> N, update: (Updater<N>) -> Void,
                                                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                                          content: () -> Void = {}) {
    requireApplier(applier)
    emitNode(siteKey(file, line, column), true, factory, update, false, { _ in }, content)
}

private func requireApplier<E: Applier>(_: E.Type) {
    precondition(composer().composition.applier is E, "Invalid applier")
}

private func emitNode<N: AnyObject>(_ key: Int, _ reusable: Bool, _ factory: () -> N, _ update: (Updater<N>) -> Void,
                                    _ skippable: Bool,
                                    _ skippableUpdate: (SkippableUpdater<N>) -> Void, _ content: () -> Void) {
    let c = composer()
    var created = false
    let node = c.startNode(key, reusable: reusable) { created = true; return factory() } as! N
    update(Updater(composer: c, node: node, inserted: created))
    if skippable {
        skippableUpdate(SkippableUpdater(composer: c, node: node, inserted: created))
        c.startGroup(0x7ab4aae9)         // what `skippableUpdate` leaves out does not move the content
        content()
        c.endGroup()
    } else {
        content()
    }
    c.endNode()
}

// MARK: - Infinite animations

/// Lets tests (or a host) decide what happens to infinite animations, e.g. cancel them so the UI
/// can become idle (Compose's InfiniteAnimationPolicy).
public protocol InfiniteAnimationPolicy: Sendable {
    func onInfiniteOperation<R>(_ block: @MainActor () async -> R) async -> R
}

public enum InfiniteAnimation {
    @TaskLocal public static var policy: (any InfiniteAnimationPolicy)?
}

/// The same with a block, and in milliseconds.
@MainActor
public func withInfiniteAnimationFrameNanos<R>(_ onFrame: (Int64) -> R) async -> R { onFrame(await withInfiniteAnimationFrameNanos()) }
@MainActor
public func withInfiniteAnimationFrameMillis<R>(_ onFrame: (Int64) -> R) async -> R { onFrame(await withInfiniteAnimationFrameNanos() / 1_000_000) }

/// `withFrameNanos` for animations that never end (spinners, shimmer): routed through the
/// InfiniteAnimationPolicy if one is installed.
@MainActor
public func withInfiniteAnimationFrameNanos() async -> Int64 {
    if let p = InfiniteAnimation.policy { return await p.onInfiniteOperation { await withFrameNanos() } }
    if FrameClock.current?.stopsInfiniteAnimations?() == true { await FrameClock.current?.awaitCancellation() }
    return await withFrameNanos()
}

// MARK: - CompositionContext

/// What a subcomposition inherits from its parent: locals and recomposer (Compose's CompositionContext).
public struct CompositionContext {
    public let locals: LocalMap
    public weak var recomposer: Recomposer?
    /// Compose's compositeKeyHashCode: where the context was taken. A subcomposition's key hashes go on from it.
    public var compositeKeyHash = 0
    /// What the place it was taken at provides now; nil for a context that was made otherwise.
    package var live: CompositionContextValues?

    /// Runs `action` once, when the next frame is over; nil without a recomposer, which has no frames.
    @discardableResult
    public func scheduleFrameEndCallback(_ action: @escaping () -> Void) -> CancellationHandle? {
        recomposer?.scheduleFrameEndCallback(action)
    }
}

/// What a remembered `CompositionContext` provides now, and who is composed from it. A change of a `compositionLocalOf`
/// value reaches its readers by itself; another map (a `staticCompositionLocalOf` or computed value) is told to them.
package final class CompositionContextValues: ReusableRememberObserver {
    /// The compositions made with this context, whose movable content is free for others once the place leaves the content.
    private var children: [WeakComposition] = []
    /// The composition the context was remembered in.
    fileprivate weak var owner: Composition?
    func adopt(_ child: Composition) {
        child.parentComposition = owner
        child.parentContextValues = self
        children.removeAll { $0.value == nil }
        children.append(WeakComposition(value: child))
    }
    /// Compose's reportAllMovableContent for the compositions of a context that is removed.
    func releaseMovableContent() {
        for child in children.compactMap(\.value) where !child.isDisposed {
            child.releaseMovableContent()
            for v in child.table.slots {
                (rememberedHolder(v)?.observer as? CompositionContextValues)?.releaseMovableContent()
            }
        }
    }
    package func onRemembered() {}
    package func onForgotten() {}
    package func onAbandoned() {}
    package fileprivate(set) var locals: LocalMap = [:]
    private var listeners: [Int: () -> Void] = [:]
    private var last = 0

    /// `onChange` runs after the composition that provides other static values; returns what `remove` takes.
    package func add(_ onChange: @escaping () -> Void) -> Int { last += 1; listeners[last] = onChange; return last }
    package func remove(_ id: Int) { listeners[id] = nil }
    fileprivate var hasListeners: Bool { !listeners.isEmpty }
    fileprivate func changed() { for id in listeners.keys.sorted() { listeners[id]?() } }
}

/// What `context` provides, as state, for a composition made apart from it: it follows the place the context was taken at.
package final class FollowedCompositionContext {
    package let context: CompositionContext
    package let values: MutableState<CompositionLocalContext>
    private var listener = 0

    package init(_ context: CompositionContext) {
        self.context = context
        let values = mutableStateOf(CompositionLocalContext(map: context.live?.locals ?? context.locals))
        self.values = values
        if let live = context.live {
            listener = live.add { [unowned live] in values.value = CompositionLocalContext(map: live.locals) }
        }
    }
    /// The context of the same place: nothing to compose again.
    package func isFor(_ other: CompositionContext) -> Bool { context.live != nil && context.live === other.live }
    deinit { context.live?.remove(listener) }
}

/// The context at this point of the composition, for creating subcompositions.
public func rememberCompositionContext() -> CompositionContext {
    let c = composer()
    let live = remember { CompositionContextValues() }
    let locals = c.currentLocals
    let changed = live.hasListeners && staticLocalsStamp(live.locals) !== staticLocalsStamp(locals)
    live.locals = locals
    live.owner = c.composition
    if changed { SideEffect { live.changed() } }
    var context = CompositionContext(locals: locals, recomposer: c.composition.recomposer, compositeKeyHash: c.currentCompositeKeyHash)
    context.live = live
    return context
}

public extension Composition {
    /// A composition whose content inherits `parent`'s locals and recomposer, also what that place provides later.
    convenience init(rootNode: AnyObject, applier: Applier, parent: CompositionContext) {
        self.init(rootNode: rootNode, applier: applier, recomposer: parent.recomposer, parentLocals: parent.locals)
        parentKeyHash = parent.compositeKeyHash
        if let live = parent.live { follow(live); live.adopt(self) }
    }
}
