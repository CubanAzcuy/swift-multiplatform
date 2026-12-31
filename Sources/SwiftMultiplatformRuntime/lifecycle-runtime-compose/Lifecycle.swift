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

/// androidx.lifecycle equivalent. The host (ComposeView / ComposeViewController) drives it from
/// window attachment and UIApplication state; composables read it through `LocalLifecycle`.
public final class Lifecycle: StateObject {
    public enum State: Int, Comparable {
        case destroyed, initialized, created, started, resumed
        public static func < (a: State, b: State) -> Bool { a.rawValue < b.rawValue }
    }

    public enum Event {
        case onCreate, onStart, onResume, onPause, onStop, onDestroy
    }

    private var _state: State
    private var observers: [Int: (Event) -> Void] = [:]
    private var nextID = 0

    public init(initial: State = .initialized) { _state = initial }

    /// Observable: a composable reading this recomposes on lifecycle changes.
    public var currentState: State {
        Snapshot.recordRead(self)
        return _state
    }

    /// Current state without subscribing the calling scope.
    public var currentStateUntracked: State { _state }

    /// For hosts that are always active (previews, Molecule presenters, tests).
    public static let alwaysResumed = Lifecycle(initial: .resumed)

    /// Moves state one step at a time, emitting the events in Android's order.
    public func moveTo(_ target: State) {
        while _state != target {
            let event: Event
            let next: State
            if _state < target {
                switch _state {
                case .initialized: (event, next) = (.onCreate, .created)
                case .created: (event, next) = (.onStart, .started)
                case .started: (event, next) = (.onResume, .resumed)
                case .destroyed, .resumed: return     // destroyed is terminal
                }
            } else {
                switch _state {
                case .resumed: (event, next) = (.onPause, .started)
                case .started: (event, next) = (.onStop, .created)
                case .created, .initialized: (event, next) = (.onDestroy, .destroyed)
                case .destroyed: return
                }
            }
            _state = next
            Snapshot.recordWrite(self)
            // In the order added, in reverse on the way down (LifecycleRegistry); one that an earlier one removed is not called.
            let ids = observers.keys.sorted()
            if event == .onPause || event == .onStop || event == .onDestroy { for id in ids.reversed() { observers[id]?(event) } } else { for id in ids { observers[id]?(event) } }
        }
    }

    /// Adds an observer and replays the "up" events to the current state, like LifecycleRegistry.
    /// The token removes the observer when cancelled or deallocated.
    public func addObserver(_ f: @escaping (Event) -> Void) -> LifecycleObservation {
        nextID += 1
        let id = nextID
        observers[id] = f
        if _state >= .created { f(.onCreate) }
        if _state >= .started { f(.onStart) }
        if _state >= .resumed { f(.onResume) }
        return LifecycleObservation { [weak self] in self?.observers[id] = nil }
    }
}

public final class LifecycleObservation {
    private var remove: (() -> Void)?
    init(_ remove: @escaping () -> Void) { self.remove = remove }
    public func cancel() { remove?(); remove = nil }
    deinit { cancel() }
}

/// The lifecycle of the hosting view (Compose's LocalLifecycleOwner).
public let LocalLifecycle = staticCompositionLocalOf { Lifecycle.alwaysResumed }

/// Runs `onEvent` (always the latest closure) each time `event` happens.
public func LifecycleEventEffect(_ event: Lifecycle.Event, lifecycle: Lifecycle? = nil,
                                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                 onEvent: @escaping () -> Void) {
    let lc = lifecycle ?? LocalLifecycle.current
    let latest = rememberUpdatedState(onEvent, file: file, line: line, column: column)
    DisposableEffect(ObjectIdentifier(lc), file: file, line: line, column: column &+ 1) {
        let token = lc.addObserver { e in if e == event { latest.value() } }
        return { token.cancel() }
    }
}

/// `effect` runs on start (or immediately if already started); the returned closure runs on stop or
/// when the call leaves the composition.
public func LifecycleStartEffect(_ key: AnyHashable, lifecycle: Lifecycle? = nil,
                                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                 effect: @escaping () -> (() -> Void)) {
    lifecyclePairEffect(key, lifecycle, up: .onStart, down: .onStop, file, line, column, effect)
}

/// Same as LifecycleStartEffect for resume/pause.
public func LifecycleResumeEffect(_ key: AnyHashable, lifecycle: Lifecycle? = nil,
                                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                  effect: @escaping () -> (() -> Void)) {
    lifecyclePairEffect(key, lifecycle, up: .onResume, down: .onPause, file, line, column, effect)
}

private func lifecyclePairEffect(_ key: AnyHashable, _ lifecycle: Lifecycle?, up: Lifecycle.Event, down: Lifecycle.Event,
                                 _ file: StaticString, _ line: UInt, _ column: UInt,
                                 _ effect: @escaping () -> (() -> Void)) {
    let lc = lifecycle ?? LocalLifecycle.current
    DisposableEffect(key, ObjectIdentifier(lc), file: file, line: line, column: column &+ 1) {
        var stop: (() -> Void)?
        let token = lc.addObserver { e in
            if e == up, stop == nil { stop = effect() }
            if e == down { stop?(); stop = nil }
        }
        return { token.cancel(); stop?(); stop = nil }
    }
}

// MARK: - Owners and state

/// Anything with a lifecycle (a host view, a navigation entry). Compose's LifecycleOwner.
public protocol LifecycleOwner: AnyObject {
    var lifecycle: Lifecycle { get }
}

/// A standalone owner for nested hosts (navigation entries, pages) whose lifecycle is capped by
/// the parent's: it never goes above `maxState` or above the parent's current state.
public final class LifecycleRegistryOwner: LifecycleOwner {
    public let lifecycle = Lifecycle()
    public var maxState: Lifecycle.State = .resumed { didSet { sync() } }
    private var parentObservation: LifecycleObservation?
    private weak var parent: Lifecycle?

    public init(parent: Lifecycle?, maxState: Lifecycle.State = .resumed) {
        self.parent = parent
        self.maxState = maxState   // the first cap before anything observes: the content's effects see it
        parentObservation = parent?.addObserver { [weak self] _ in self?.sync() }
        sync()
    }

    private func sync() {
        let parentState = parent?.currentStateUntracked ?? .resumed
        lifecycle.moveTo(min(parentState, maxState))
    }

    public func destroy() {
        parentObservation = nil
        lifecycle.moveTo(.destroyed)
    }
}

public let LocalLifecycleOwner = staticCompositionLocalOf { nil as LifecycleOwner? }

extension Lifecycle: ComposeState {
    public var value: Lifecycle.State { currentState }
}

public extension Lifecycle {
    /// Compose's `Lifecycle.currentStateAsState()`: the lifecycle is itself an observable State.
    func currentStateAsState() -> Lifecycle { self }
}

// MARK: - Child lifecycles (navigation entries, pages, tabs)

final class ChildLifecycleOwner: LifecycleOwner, RememberObserver {
    let registry: LifecycleRegistryOwner
    var lifecycle: Lifecycle { registry.lifecycle }
    init(parent: Lifecycle, maxState: Lifecycle.State) { registry = LifecycleRegistryOwner(parent: parent, maxState: maxState) }
    func onRemembered() {}
    func onForgotten() { registry.destroy() }
    func onAbandoned() { registry.destroy() }
}

/// lifecycle-runtime-compose's `LifecycleOwner(maxLifecycle, parentLifecycleOwner) { content }` (renamed: Swift
/// can't give a function the name of the `LifecycleOwner` protocol):
/// `content` sees a child lifecycle that follows the parent's but never goes above `maxLifecycle`,
/// and is destroyed when this call leaves the composition. A navigation host gives each back-stack
/// entry one: the top entry `.resumed`, entries underneath `.created`, a page being swiped in `.started`.
public func LifecycleOwnerScope(maxLifecycle: Lifecycle.State = .resumed, parent: Lifecycle? = nil,
                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                           content: () -> Void) {
    let parentLifecycle = parent ?? LocalLifecycle.current
    let owner = composer().rememberImpl(siteKey(file, line, column), keys: [ObjectIdentifier(parentLifecycle)]) {
        ChildLifecycleOwner(parent: parentLifecycle, maxState: maxLifecycle)
    }
    if owner.registry.maxState != maxLifecycle {
        SideEffect { owner.registry.maxState = maxLifecycle }   // applied with the composition, as in Compose
    }
    CompositionLocalProvider(LocalLifecycle.provides(owner.lifecycle), LocalLifecycleOwner.provides(owner),
                             content: content)
}
