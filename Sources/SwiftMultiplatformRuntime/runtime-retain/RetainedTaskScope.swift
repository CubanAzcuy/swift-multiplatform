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

// Ours, not in Compose: tasks and content that go with `retain`.

/// A scope whose child tasks live as long as the retained value (not in Compose): tasks keep running while their call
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

/// A `RetainedTaskScope` remembered (and retained) at this call site .
public func rememberRetainedTaskScope(file: StaticString = #fileID, line: UInt = #line,
                                      column: UInt = #column) -> RetainedTaskScope {
    retain(file: file, line: line, column: column) { RetainedTaskScope() }
}

/// Content that leaves the composition while `active` is false; what it retained is there again when it comes back.
public func RetainedContentHost(_ active: Bool, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: () -> Void) {
    let c = composer()
    c.startGroup(siteKey(file, line, column))
    let store = withCallSite(1) { retainManagedRetainedValuesStore(file: file, line: line, column: column) }
    if active { withCallSite(2) { LocalRetainedValuesStoreProvider(store, file: file, line: line, column: column, content: content) } }
    c.endGroup()
}
