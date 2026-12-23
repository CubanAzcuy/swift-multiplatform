/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android) || os(Linux)
import ComposeFoundation
#else
import Foundation
#endif
#if canImport(Combine)
import Combine
#endif
#if canImport(Observation)
import Observation
#endif

/// Applier for compositions that produce values instead of UI.
final class NoNodeApplier: Applier {
    func insert(parent: AnyObject, index: Int, node: AnyObject) {}
    func remove(parent: AnyObject, index: Int, count: Int) {}
    func move(parent: AnyObject, from: Int, to: Int, count: Int) {}
    func clear() {}
}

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
        let comp = Composition(rootNode: NSObject(), applier: NoNodeApplier(), recomposer: recomposer)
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
    }

    deinit {
        composition.dispose()
        for c in continuations.values { c.finish() }
    }

    public var value: Model {
        Snapshot.recordRead(self)
        #if canImport(Observation)
        registrar.access(self, keyPath: \.value)
        #endif
        return _value
    }

    /// A new stream that starts with the current value.
    public var values: AsyncStream<Model> {
        AsyncStream { continuation in
            let id = UUID()
            continuation.yield(_value)
            continuations[id] = continuation
            let molecule = WeakMainRef(self)
            continuation.onTermination = { _ in
                DispatchQueue.main.async { molecule.value?.continuations[id] = nil }
            }
        }
    }

    /// For `.frameClock` mode: call from the host's frame callback.
    public func sendFrame(_ nanos: Int64) {
        recomposer.frameClock.sendFrame(nanos)
        recomposer.performRecompose()
    }

    public func dispose() {
        composition.dispose()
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
