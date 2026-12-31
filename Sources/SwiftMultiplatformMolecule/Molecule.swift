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
import SwiftMultiplatformRuntime
#if canImport(Combine)
import Combine
#endif
#if canImport(Observation)
import Observation
#endif

final class MoleculeSink<Model> {
    var latest: Model?
    var onEmit: ((Model) -> Void)?
}

/// Cash App Molecule on this runtime: run a value-returning composable (a presenter) as a
/// standalone composition and observe its output.
///
/// ```swift
/// @Composable func CounterPresenter(events: AsyncStream<Event>) -> CounterModel { ... }
/// let molecule = launchMolecule { CounterPresenter(events: events) }
/// molecule.value                 // read from UIKit, SwiftUI (Observable), or another composition
/// for await m in molecule.values { ... }
/// ```
///
/// `value` is three things at once: a StateObject (composables reading it recompose), Swift
/// Observation-tracked (SwiftUI views update), and published through `values` / `publisher`.
/// The composition lives exactly as long as the Molecule: `dispose()` or deinit forgets everything
/// the presenter remembered (effects cancelled, collections stopped).
public final class Molecule<Model>: StateObject {
    public enum RecompositionMode {
        /// Recompose on the main queue as soon as state changes; frames for animations at 60 Hz.
        case immediate
        /// Recompose only when the given frame clock ticks (e.g. a host's display link).
        case frameClock
    }

    private let recomposer: Recomposer
    private let composition: Composition
    private let sink: MoleculeSink<Model>
    private let mode: RecompositionMode
    private var disposed = false
    private var scheduled = false
    private var continuations: [UUID: AsyncStream<Model>.Continuation] = [:]
    private var _value: Model
    #if canImport(Observation)
    private let registrar = ObservationRegistrar()
    #endif
    #if canImport(Combine)
    private let subject: CurrentValueSubject<Model, Never>
    public var publisher: AnyPublisher<Model, Never> { subject.eraseToAnyPublisher() }
    #endif

    public init(mode: RecompositionMode = .immediate, lifecycle: Lifecycle = .alwaysResumed,
                _ presenter: @escaping () -> Model) {
        self.mode = mode
        let sink = MoleculeSink<Model>()
        self.sink = sink
        let recomposer = Recomposer()
        self.recomposer = recomposer
        let comp = Composition(rootNode: NSObject(), applier: NoOpApplier(), recomposer: recomposer)
        comp.setContent {
            CompositionLocalProvider(LocalLifecycle.provides(lifecycle)) {
                let model = presenter()
                SideEffect {
                    sink.latest = model
                    sink.onEmit?(model)
                }
            }
        }
        guard let first = sink.latest else { preconditionFailure("presenter produced no value") }
        composition = comp
        _value = first
        #if canImport(Combine)
        subject = CurrentValueSubject(first)
        #endif
        sink.onEmit = { [weak self] m in self?.emit(m) }
        recomposer.onFrameRequested = { [weak self] in self?.schedule() }
        // What the first composition invalidated asked while nobody listened, and won't ask again.
        if recomposer.hasPendingWork || recomposer.frameClock.hasAwaiters { schedule() }
    }

    deinit { dispose() }

    public var value: Model {
        Snapshot.recordRead(self)
        #if canImport(Observation)
        registrar.access(self, keyPath: \.value)
        #endif
        return _value
    }

    /// A new stream that starts with the current value. A slow reader gets the newest one, as from Molecule's `StateFlow`.
    /// Take it on the main thread.
    public var values: AsyncStream<Model> {
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let id = UUID()
            continuation.yield(_value)
            if disposed { continuation.finish(); return }
            continuations[id] = continuation
            nonisolated(unsafe) weak var molecule = self        // only used on the main thread
            continuation.onTermination = { _ in
                DispatchQueue.main.async { molecule?.continuations[id] = nil }
            }
        }
    }

    /// For `.frameClock` mode: call from the host's frame callback.
    public func sendFrame(_ nanos: Int64) {
        recomposer.frameClock.sendFrame(nanos)
        recomposer.performRecompose()
    }

    public func dispose() {
        guard !disposed else { return }
        disposed = true
        recomposer.onFrameRequested = nil
        composition.dispose()
        recomposer.close()
        for c in continuations.values { c.finish() }
        continuations.removeAll()
    }

    private func emit(_ m: Model) {
        if areEqual(_value, m) { return }
        #if canImport(Observation)
        registrar.withMutation(of: self, keyPath: \.value) { _value = m }
        #else
        _value = m
        #endif
        Snapshot.recordWrite(self)
        #if canImport(Combine)
        subject.send(m)
        #endif
        for c in continuations.values { c.yield(m) }
    }

    private func schedule() {
        guard mode == .immediate, !scheduled else { return }
        scheduled = true
        let delay: TimeInterval = recomposer.frameClock.hasAwaiters ? 1.0 / 60 : 0
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self else { return }
            self.scheduled = false
            self.recomposer.frameClock.sendFrame(Int64(ProcessInfo.processInfo.systemUptime * 1e9))
            self.recomposer.performRecompose()
            if self.recomposer.frameClock.hasAwaiters { self.schedule() }
        }
    }
}

#if canImport(Observation)
extension Molecule: Observable {}
#endif

public func launchMolecule<Model>(mode: Molecule<Model>.RecompositionMode = .immediate,
                                  _ presenter: @escaping () -> Model) -> Molecule<Model> {
    Molecule(mode: mode, presenter)
}

// MARK: - Headless presenters (Molecule's launchMolecule with a no-op applier)

/// Applier for a composition with no node tree at all (headless presenters, retention tests).
public final class NoOpApplier: Applier {
    public init() {}

    public func insert(parent: AnyObject, index: Int, node: AnyObject) {}
    public func remove(parent: AnyObject, index: Int, count: Int) {}
    public func move(parent: AnyObject, from: Int, to: Int, count: Int) {}
    public func clear() {}
}

/// How a `MoleculePresenter` schedules recomposition (Molecule's `RecompositionMode`).
public enum RecompositionMode: Sendable {
    /// Recompose as soon as snapshot state changes (synchronously on apply notifications).
    case immediate
    /// Recompose only when the host ticks the frame clock (`MoleculePresenter.advanceFrame`).
    case contextClock
}

final class MoleculePresenterSink<T> {
    var value: T?
    var onEmit: ((T) -> Void)?
}

/// Runs a value-returning presenter in a headless composition (no node tree) — Cash App
/// Molecule's `launchMolecule` over this runtime's `Composition` + `Recomposer`.
///
/// ```swift
/// let presenter = launchMolecule(mode: .immediate) { CounterModel(count.value) }
/// presenter.currentValue        // latest recomposed value
/// presenter.recompositionCount  // how many recompositions emitted
/// for await value in presenter.values { ... }
/// ```
///
/// Optional `retainedStore` and `saveableRegistry` are provided to the presenter through
/// composition locals, so `retain` / `rememberSaveableCodable` work inside it.
public final class MoleculePresenter<T> {
    private let recomposer: Recomposer
    private let composition: Composition
    private let sink: MoleculePresenterSink<T>
    private let mode: RecompositionMode
    private var continuations: [UUID: AsyncStream<T>.Continuation] = [:]
    private var recomposing = false
    private var requestedAgain = false
    private var disposed = false
    private var frameScheduled = false

    /// The latest recomposed value.
    public private(set) var currentValue: T
    /// Recompositions that emitted a value, excluding the initial composition.
    public private(set) var recompositionCount = 0

    init(mode: RecompositionMode = .immediate, retainedStore: RetainedValuesStore? = nil,
         saveableRegistry: CodableSaveableStateRegistry? = nil, body: @escaping () -> T) {
        self.mode = mode
        let sink = MoleculePresenterSink<T>()
        self.sink = sink
        let recomposer = Recomposer()
        self.recomposer = recomposer
        let composition = Composition(rootNode: NSObject(), applier: NoOpApplier(), recomposer: recomposer)

        // Wrap so the innermost body runs under both provided locals.
        var content: () -> Void = { [sink] in
            let value = body()
            SideEffect {
                sink.value = value
                sink.onEmit?(value)
            }
        }
        if let saveableRegistry {
            let inner = content
            content = { CompositionLocalProvider(LocalCodableSaveableStateRegistry.provides(saveableRegistry), content: inner) }
        }
        if let retainedStore {
            let inner = content
            content = { CompositionLocalProvider(LocalRetainedValuesStore.provides(retainedStore), content: inner) }
        }
        composition.setContent(content)

        guard let first = sink.value else { preconditionFailure("presenter produced no value") }
        self.composition = composition
        currentValue = first
        sink.onEmit = { [weak self] value in self?.emit(value) }
        if mode == .immediate {
            // Snapshot applies call requestFrame; recompute synchronously (guarded against
            // re-entrancy from frames requested during the pass itself).
            recomposer.onFrameRequested = { [weak self] in self?.recomposeIfNeeded(); self?.scheduleFrame() }
            // What the first composition invalidated asked while nobody listened, and won't ask again.
            if recomposer.hasPendingWork || recomposer.frameClock.hasAwaiters {
                recomposeIfNeeded()
                scheduleFrame()
            }
        }
    }

    deinit { dispose() }

    /// A stream that starts with the current value, then yields every newly recomposed value.
    /// A slow reader gets the newest value, as from Molecule's `StateFlow`. Take it on the main thread.
    public var values: AsyncStream<T> {
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let id = UUID()
            continuation.yield(currentValue)
            if disposed { continuation.finish(); return }
            continuations[id] = continuation
            nonisolated(unsafe) weak var presenter = self        // only used on the main thread
            continuation.onTermination = { _ in
                DispatchQueue.main.async { presenter?.continuations[id] = nil }
            }
        }
    }

    /// Recomposes now if any snapshot state the presenter reads has changed.
    public func recomposeIfNeeded() {
        guard !disposed else { return }
        // Asked during a pass (on Android and Linux what the pass invalidates waits for the next frame): run it afterwards.
        guard !recomposing else { requestedAgain = true; return }
        recomposing = true
        _ = recomposer.performRecompose()
        recomposing = false
        guard requestedAgain else { return }
        requestedAgain = false
        if mode == .immediate, recomposer.hasPendingWork { DispatchQueue.main.async { [weak self] in self?.recomposeIfNeeded() } }
    }

    /// `.immediate` mode: a frame for whatever waits on the clock (`withFrameNanos`), as `Molecule` sends one.
    private func scheduleFrame() {
        guard !disposed, !frameScheduled, recomposer.frameClock.hasAwaiters else { return }
        frameScheduled = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0 / 60) { [weak self] in
            guard let self else { return }
            self.frameScheduled = false
            guard self.recomposer.frameClock.hasAwaiters else { return }
            self.advanceFrame()
            self.scheduleFrame()
        }
    }

    /// `.contextClock` mode: tick the frame clock and recompose.
    public func advanceFrame(_ nanos: Int64? = nil) {
        guard !disposed else { return }
        recomposer.frameClock.sendFrame(nanos ?? Int64(ProcessInfo.processInfo.systemUptime * 1e9))
        recomposeIfNeeded()
    }

    /// Tears the presenter down: forgets everything the composition remembered, closes the
    /// recomposer and finishes `values`.
    public func dispose() {
        guard !disposed else { return }
        disposed = true
        recomposer.onFrameRequested = nil
        composition.dispose()
        recomposer.close()
        for continuation in continuations.values { continuation.finish() }
        continuations.removeAll()
    }

    private func emit(_ value: T) {
        guard !disposed, !areEqual(currentValue, value) else { return }
        currentValue = value
        recompositionCount += 1
        for continuation in continuations.values { continuation.yield(value) }
    }
}

/// Runs a headless presenter that recomposes on snapshot state changes (Molecule's
/// `launchMolecule(mode: .Immediate)`). The store and registry arguments are explicit (no
/// defaults) so this overload never competes with the UI-tracked `launchMolecule(mode:_:)`
/// above at call sites.
public func launchMolecule<T>(mode: RecompositionMode,
                              retainedStore: RetainedValuesStore?,
                              saveableRegistry: CodableSaveableStateRegistry?,
                              body: @escaping () -> T) -> MoleculePresenter<T> {
    MoleculePresenter(mode: mode, retainedStore: retainedStore,
                      saveableRegistry: saveableRegistry, body: body)
}

/// Same as `launchMolecule`, named for the headless (no-node) composition it runs.
public func presentHeadless<T>(mode: RecompositionMode = .immediate,
                               retainedStore: RetainedValuesStore? = nil,
                               saveableRegistry: CodableSaveableStateRegistry? = nil,
                               body: @escaping () -> T) -> MoleculePresenter<T> {
    MoleculePresenter(mode: mode, retainedStore: retainedStore,
                      saveableRegistry: saveableRegistry, body: body)
}
