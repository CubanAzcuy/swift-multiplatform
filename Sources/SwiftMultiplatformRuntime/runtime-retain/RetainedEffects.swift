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

// compose/runtime/runtime-retain effects: `RetainedEffect` is Compose's `RetainedEffect(key) { }` —
// like `SideEffect` but with a cleanup that runs when the effect is retired (discarded for good),
// not when its call site merely leaves the composition while a store keeps it.

/// The cleanup handle a `RetainedEffect` returns (Compose's `RetainedEffectHandle`).
public struct RetainedEffectDisposable {
    /// Runs once when the effect is retired (or never used because its pass was abandoned).
    public let onRetired: () -> Void

    public init(onRetired: @escaping () -> Void) {
        self.onRetired = onRetired
    }
}

/// Passed to a `RetainedEffect`'s body to register cleanup (Compose's `RetainedEffectScope`).
public struct RetainedEffectScope {
    fileprivate let box: RetainedEffectBox

    /// Registers cleanup that runs when the effect is retired. Calling it again replaces the
    /// previous cleanup. Returns the same cleanup as a disposable handle.
    public func onRetired(_ action: @escaping () -> Void) -> RetainedEffectDisposable {
        let disposable = RetainedEffectDisposable(onRetired: action)
        box.setDisposable(disposable)
        return disposable
    }
}

final class RetainedEffectBox: RetainObserver {
    private let effect: (RetainedEffectScope) -> RetainedEffectDisposable
    private var disposable: RetainedEffectDisposable?
    private var didRetire = false

    init(effect: @escaping (RetainedEffectScope) -> RetainedEffectDisposable) {
        self.effect = effect
    }

    func onRetained() {
        let disposable = effect(RetainedEffectScope(box: self))
        if self.disposable == nil { self.disposable = disposable }
    }

    // Leaving the composition while retained is not retiring: cleanup must not run.
    func onExitedComposition() {}

    func onRetired() { retire() }

    func onUnused() { retire() }

    private func retire() {
        guard !didRetire else { return }
        didRetire = true
        disposable?.onRetired()
        disposable = nil
    }

    fileprivate func setDisposable(_ disposable: RetainedEffectDisposable) {
        guard !didRetire else { return }
        self.disposable = disposable
    }
}

/// Runs `effect` once (per `keys` change) and runs its cleanup when the effect is retired:
/// its call site left the composition and nobody took the value back, or the composition was
/// disposed, or the pass that created it was abandoned (Compose's `RetainedEffect`).
///
/// Nothing runs when the call site merely leaves the composition while the current
/// `LocalRetainedValuesStore` is retaining: the effect is kept and resumes on return.
public func RetainedEffect(_ keys: AnyHashable..., file: StaticString = #fileID, line: UInt = #line,
                           column: UInt = #column,
                           effect: @escaping (RetainedEffectScope) -> RetainedEffectDisposable) {
    _ = retain(file: file, line: line, column: column) {
        RetainedEffectBox(effect: effect)
    }
}

// MARK: - Retained tasks

/// A scope whose child tasks live as long as the retained value (Compose's
/// `RetainedTaskScope` over `rememberRetainedTaskScope`): tasks keep running while their call
/// site is merely hidden by a retaining store, and are cancelled when the scope is retired.
public final class RetainedTaskScope: RetainObserver {
    private var tasks: [UUID: Task<Void, Never>] = [:]
    /// True once the scope was retired (or discarded unused): `launch` then returns cancelled tasks.
    public private(set) var isRetired = false

    public init() {}

    /// Launches a child task tracked until completion; cancelled when the scope is retired.
    /// Returns an already-cancelled task if the scope is retired.
    @discardableResult
    public func launch(_ operation: @escaping @MainActor @Sendable () async -> Void) -> Task<Void, Never> {
        guard !isRetired else {
            let cancelled = Task<Void, Never> {}
            cancelled.cancel()
            return cancelled
        }
        let id = UUID()
        let task = Task { @MainActor [weak self] in
            await operation()
            self?.tasks[id] = nil
        }
        tasks[id] = task
        return task
    }

    /// Cancels every running child task.
    public func cancelAll() {
        for task in tasks.values { task.cancel() }
        tasks.removeAll()
    }

    // Leaving the composition while retained is not retiring: tasks keep running.
    public func onExitedComposition() {}

    public func onRetired() {
        isRetired = true
        cancelAll()
    }

    public func onUnused() { cancelAll() }
}

/// A `RetainedTaskScope` remembered (and retained) at this call site (Compose's
/// `rememberRetainedTaskScope`).
public func rememberRetainedTaskScope(file: StaticString = #fileID, line: UInt = #line,
                                      column: UInt = #column) -> RetainedTaskScope {
    retain(file: file, line: line, column: column) { RetainedTaskScope() }
}
