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
#if canImport(Combine)
import Combine
#endif
#if canImport(Observation)
import Observation
#endif

// Everything here is remembered at its call site and implements RememberObserver, so the
// subscription starts when the call enters the composition and is cancelled when it leaves
// (or when the composition is deactivated/disposed). Nothing outlives the composition.

private func currentComposer(_ function: StaticString = #function) -> Composer {
    guard let c = Composer.current else { preconditionFailure("\(function) must be called during composition") }
    return c
}

/// Stable key for "restart collecting when this source changes": object identity, else Hashable value.
private func sourceKey(_ v: Any, _ key: AnyHashable?) -> [AnyHashable] {
    if let key { return [key] }
    if type(of: v) is AnyClass { return [ObjectIdentifier(v as AnyObject)] }
    if let h = v as? AnyHashable { return [h] }
    return []
}

private func onMain(_ f: @escaping () -> Void) {
    if Thread.isMainThread { f() } else { DispatchQueue.main.async(execute: f) }
}

// MARK: - AsyncSequence -> State

/// Shut while the app is in the background: what collects asks for no more elements then. Compose cancels and collects the flow afresh; an
/// `AsyncStream` whose reader was cancelled has ended for good.
final class CollectorGate {
    var isOpen = true { didSet { if isOpen { resume() } } }
    private var waiting: CheckedContinuation<Void, Never>?
    private func resume() { let w = waiting; waiting = nil; w?.resume() }

    @MainActor func passed() async {
        while !isOpen, !Task.isCancelled {
            await withTaskCancellationHandler {
                await withCheckedContinuation { c in if Task.isCancelled { c.resume() } else { waiting = c } }
            } onCancel: { DispatchQueue.main.async { self.resume() } }
        }
    }
}

final class SequenceCollector<S: AsyncSequence>: RememberObserver {
    let state: MutableState<S.Element>
    let sequence: S
    let lifecycle: Lifecycle?
    let minActive: Lifecycle.State
    private var task: Task<Void, Never>?
    private var observation: LifecycleObservation?
    private let gate = CollectorGate()

    init(_ sequence: S, initial: S.Element, lifecycle: Lifecycle?, minActive: Lifecycle.State,
         equivalent: @escaping (S.Element, S.Element) -> Bool = { areEqual($0, $1) }) {
        self.sequence = sequence
        self.state = MutableState(initial, policy: equivalent)
        self.lifecycle = lifecycle
        self.minActive = minActive
    }

    func onRemembered() {
        guard let lifecycle else { start(); return }
        observation = lifecycle.addObserver { [weak self] _ in self?.sync() }
    }

    private func sync() {
        guard let lifecycle else { return }
        let active = Snapshot.withoutReadObservation { lifecycle.currentState } >= minActive
        gate.isOpen = active
        if active && task == nil { start() }
    }

    private func start() {
        let seq = sequence
        let state = self.state, gate = self.gate
        task = Task { @MainActor in
            do {
                for try await v in seq {
                    await gate.passed()
                    if Task.isCancelled { break }
                    state.value = v
                }
            } catch is CancellationError {} catch { NSLog("collectAsState: %@", "\(error)") }
        }
    }

    func onForgotten() {
        observation?.cancel()
        task?.cancel()
        task = nil
    }
}

/// `collectAsState`: the latest element of `sequence` (starts with `initial`).
/// Collection restarts when the sequence identity (object) or value (Hashable) changes. An `AsyncStream` and most sequences made with `map` have
/// neither: give `key` what they depend on, as for `remember`, or the first one goes on being collected.
public func collectAsState<S: AsyncSequence>(_ sequence: S, initial: S.Element, key: AnyHashable? = nil,
                                             file: StaticString = #fileID, line: UInt = #line,
                                             column: UInt = #column) -> S.Element {
    let collector = currentComposer().rememberImpl(siteKey(file, line, column), keys: sourceKey(sequence, key)) {
        SequenceCollector(sequence, initial: initial, lifecycle: nil, minActive: .initialized)
    }
    return collector.state.value
}

/// With a policy that says when an element counts as a change (Compose's `mutationPolicy`).
public func collectAsState<S: AsyncSequence>(_ sequence: S, initial: S.Element, policy: SnapshotMutationPolicy<S.Element>, key: AnyHashable? = nil,
                                             file: StaticString = #fileID, line: UInt = #line,
                                             column: UInt = #column) -> S.Element {
    let collector = currentComposer().rememberImpl(siteKey(file, line, column), keys: sourceKey(sequence, key)) {
        SequenceCollector(sequence, initial: initial, lifecycle: nil, minActive: .initialized, equivalent: policy.equivalent)
    }
    return collector.state.value
}

/// `collectAsStateWithLifecycle`: collects only while the host lifecycle is at least `minActiveState`
/// (default: started, i.e. visible). In the background it waits: the next element is taken from the sequence when the app is back.
public func collectAsStateWithLifecycle<S: AsyncSequence>(_ sequence: S, initial: S.Element, key: AnyHashable? = nil,
                                                          minActiveState: Lifecycle.State = .started,
                                                          file: StaticString = #fileID, line: UInt = #line,
                                                          column: UInt = #column) -> S.Element {
    let lifecycle = LocalLifecycle.current
    let collector = currentComposer().rememberImpl(siteKey(file, line, column),
                                                   keys: sourceKey(sequence, key) + [ObjectIdentifier(lifecycle)]) {
        SequenceCollector(sequence, initial: initial, lifecycle: lifecycle, minActive: minActiveState)
    }
    return collector.state.value
}

// MARK: - Combine -> State

#if canImport(Combine)
final class PublisherCollector<P: Publisher>: RememberObserver where P.Failure == Never {
    let state: MutableState<P.Output>
    let publisher: P
    private var cancellable: AnyCancellable?

    init(_ publisher: P, initial: P.Output, equivalent: @escaping (P.Output, P.Output) -> Bool = { areEqual($0, $1) }) {
        self.publisher = publisher
        state = MutableState(initial, policy: equivalent)
    }

    func onRemembered() {
        cancellable = publisher.sink { [weak self] v in
            onMain { self?.state.value = v }
        }
    }

    func onForgotten() { cancellable?.cancel(); cancellable = nil }
}

public func collectAsState<P: Publisher>(_ publisher: P, initial: P.Output, key: AnyHashable? = nil,
                                         file: StaticString = #fileID, line: UInt = #line,
                                         column: UInt = #column) -> P.Output where P.Failure == Never {
    let collector = currentComposer().rememberImpl(siteKey(file, line, column), keys: sourceKey(publisher, key)) {
        PublisherCollector(publisher, initial: initial)
    }
    return collector.state.value
}

public func collectAsState<P: Publisher>(_ publisher: P, initial: P.Output, policy: SnapshotMutationPolicy<P.Output>, key: AnyHashable? = nil,
                                         file: StaticString = #fileID, line: UInt = #line,
                                         column: UInt = #column) -> P.Output where P.Failure == Never {
    let collector = currentComposer().rememberImpl(siteKey(file, line, column), keys: sourceKey(publisher, key)) {
        PublisherCollector(publisher, initial: initial, equivalent: policy.equivalent)
    }
    return collector.state.value
}

/// One `@Published` property as State: only this property's changes recompose the reader, unlike
/// `observedObject`, which recomposes on any objectWillChange.
///
/// ```swift
/// let name = collectAsState(model, \.$name)
/// ```
public func collectAsState<O: AnyObject, V>(_ object: O, _ keyPath: KeyPath<O, Published<V>.Publisher>,
                                            file: StaticString = #fileID, line: UInt = #line,
                                            column: UInt = #column) -> V {
    let publisher = object[keyPath: keyPath]
    let collector = currentComposer().rememberImpl(siteKey(file, line, column),
                                                   keys: [ObjectIdentifier(object), AnyHashable(keyPath)]) {
        // A Published publisher emits the current value on subscription: read it synchronously.
        var initial: V?
        let c = publisher.first().sink { initial = $0 }
        c.cancel()
        return PublisherCollector(publisher, initial: initial!)
    }
    return collector.state.value
}

/// CurrentValueSubject (the StateFlow analogue): no initial value needed.
public func collectAsState<T>(_ subject: CurrentValueSubject<T, Never>, file: StaticString = #fileID,
                              line: UInt = #line, column: UInt = #column) -> T {
    collectAsState(subject, initial: subject.value, file: file, line: line, column: column)
}

public func collectAsState<T>(_ subject: CurrentValueSubject<T, Never>, policy: SnapshotMutationPolicy<T>,
                              file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> T {
    collectAsState(subject, initial: subject.value, policy: policy, file: file, line: line, column: column)
}

final class ObjectWillChangeObserver: RememberObserver {
    weak var scope: RecomposeScope?
    private var cancellable: AnyCancellable?
    private let subscribe: (@escaping () -> Void) -> AnyCancellable
    init(scope: RecomposeScope?, subscribe: @escaping (@escaping () -> Void) -> AnyCancellable) {
        self.scope = scope
        self.subscribe = subscribe
    }
    func onRemembered() {
        cancellable = subscribe { [weak self] in
            // objectWillChange fires before the mutation: recompose on the next main-queue turn.
            DispatchQueue.main.async {
                // What keeps the result of a block that may have read the object (a lazy list's items) runs it again.
                NotificationCenter.default.post(name: Notification.Name("SwiftMultiplatform.observedObjectChanged"), object: nil)
                self?.scope?.invalidate()
            }
        }
    }
    func onForgotten() { cancellable?.cancel(); cancellable = nil }
}

/// `@ObservedObject` for Combine ObservableObjects: the calling scope recomposes when the object
/// publishes objectWillChange.
@discardableResult
public func observedObject<O: ObservableObject>(_ object: O, file: StaticString = #fileID, line: UInt = #line,
                                                column: UInt = #column) -> O {
    let c = currentComposer()
    let scope = c.currentRecomposeScope
    let publisher = object.objectWillChange
    _ = c.rememberImpl(siteKey(file, line, column), keys: [ObjectIdentifier(object)]) {
        ObjectWillChangeObserver(scope: scope) { fire in publisher.sink { _ in fire() } }
    }
    return object
}
#endif

// MARK: - Swift Observation (@Observable) -> recomposition

#if canImport(Observation)
final class ObservationInvalidator: @unchecked Sendable {
    weak var scope: RecomposeScope?
    /// The property is written on any thread. One lock for all: an invalidator is made on every run of a body.
    private static let lock = NSLock()
    private var hasFired = false
    var fired: Bool { Self.lock.lock(); defer { Self.lock.unlock() }; return hasFired }
    init(_ scope: RecomposeScope?) { self.scope = scope }
    func fire() {
        Self.lock.lock(); hasFired = true; Self.lock.unlock()
        DispatchQueue.main.async { [self] in scope?.invalidate() }
    }
}

/// Automatic `@Observable` tracking (the Observation counterpart of State read tracking).
///
/// Every composable body runs inside `withObservationTracking`, so reading an `@Observable` property
/// recomposes the scope that read it, with no wrapper needed. Cost to know: Observation merges a nested
/// tracker's accesses into the enclosing one, so a change also re-runs the ancestors of the reading
/// scope (their children skip when their parameters are unchanged). Turn it off to scope reads by hand
/// with `observed { }`.
public enum ComposeObservation {
    public static var isAutomaticTrackingEnabled = true
}

/// Reads `@Observable` properties inside `read` and recomposes the calling scope when any of them
/// change, e.g. `Text("\(observed { model.count })")`. Needed only when automatic tracking is off.
/// The tracking registration is one-shot and holds the scope weakly, so it dies with the composition.
public func observed<T>(_ read: () -> T) -> T {
    guard let scope = Composer.current?.currentRecomposeScope else { return read() }
    let invalidator = ObservationInvalidator(scope)
    return withObservationTracking(read, onChange: { invalidator.fire() })
}
#endif

/// Runs a composable body with automatic Observation tracking for its scope.
@inline(__always)
func trackingObservation(_ scope: RecomposeScope, _ content: () -> Void) {
    #if canImport(Observation)
    if ComposeObservation.isAutomaticTrackingEnabled {
        var invalidator = ObservationInvalidator(scope)
        withObservationTracking(content, onChange: { [invalidator] in invalidator.fire() })
        // Observation keeps the closure only if something observable was read: then the scope is one to run again.
        if !isKnownUniquelyReferenced(&invalidator) || invalidator.fired { scope.used = true }
        return
    }
    #endif
    content()
}

// MARK: - Objective-C KVO -> State

#if canImport(ObjectiveC)
final class KVOState<Root: NSObject, Value>: RememberObserver {
    let state: MutableState<Value>
    private var observation: NSKeyValueObservation?
    private let object: Root
    private let keyPath: KeyPath<Root, Value>

    init(_ object: Root, _ keyPath: KeyPath<Root, Value>) {
        self.object = object
        self.keyPath = keyPath
        state = MutableState(object[keyPath: keyPath], policy: { areEqual($0, $1) })
    }

    func onRemembered() {
        let keyPath = self.keyPath
        let state = self.state
        observation = object.observe(keyPath, options: [.new]) { obj, _ in
            let v = obj[keyPath: keyPath]
            onMain { state.value = v }
        }
        state.value = object[keyPath: keyPath]   // catch changes between composition and apply
    }

    func onForgotten() { observation?.invalidate(); observation = nil }
}

/// State backed by a KVO-observable property (`@objc dynamic var`), e.g. AVPlayer.rate,
/// UIScrollView.contentOffset, NSOperation.isFinished. Invalidated when it leaves the composition.
public func observeAsState<Root: NSObject, Value>(_ object: Root, _ keyPath: KeyPath<Root, Value>,
                                                  file: StaticString = #fileID, line: UInt = #line,
                                                  column: UInt = #column) -> Value {
    let kvo = currentComposer().rememberImpl(siteKey(file, line, column),
                                             keys: [ObjectIdentifier(object), AnyHashable(keyPath)]) {
        KVOState(object, keyPath)
    }
    return kvo.state.value
}
#endif
