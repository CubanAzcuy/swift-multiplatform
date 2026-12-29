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

// Compose's property delegation for State (`val x by state`, `var x by remember { mutableStateOf(0) }`),
// as Swift property wrappers. They work on locals inside composable bodies.

/// `var count by state` / `val total by derivedState`: reads (and, for a MutableState, writes) go
/// straight to the state, so reads are tracked by the current scope as usual.
///
/// ```swift
/// @By(viewModel.count) var count        // MutableState: read and write
/// @By(total) var sum                    // any ComposeState: read only (assigning traps)
/// count += 1
/// ```
@propertyWrapper
public struct By<T> {
    private let read: () -> T
    private let write: ((T) -> Void)?

    public init(_ state: MutableState<T>) {
        read = { state.value }
        write = { state.value = $0 }
    }

    public init<S: ComposeState>(_ state: S) where S.Value == T {
        read = { state.value }
        write = nil
    }

    public var wrappedValue: T {
        get { read() }
        nonmutating set {
            guard let write else { preconditionFailure("@By wraps a read-only State; it can't be assigned") }
            write(newValue)
        }
    }
}

/// `var count by remember { mutableStateOf(initial) }` in one line:
///
/// ```swift
/// @Remembered var count = 0
/// Button("\(count)") { count += 1 }
/// SomeChild(state: $count)              // the MutableState itself
/// ```
/// The initial value is evaluated once, when the call site enters the composition.
@propertyWrapper
public struct Remembered<T> {
    public let state: MutableState<T>

    public init(wrappedValue: @autoclosure () -> T, file: StaticString = #fileID, line: UInt = #line,
                column: UInt = #column) {
        state = composer().rememberImpl(siteKey(file, line, column), keys: []) {
            MutableState(wrappedValue(), policy: { areEqual($0, $1) })
        }
    }

    /// A value with `==` is compared by it, with no asking at every write whether it has one.
    public init(wrappedValue: @autoclosure () -> T, file: StaticString = #fileID, line: UInt = #line,
                column: UInt = #column) where T: Equatable {
        state = composer().rememberImpl(siteKey(file, line, column), keys: []) { mutableStateOf(wrappedValue()) }
    }

    public var wrappedValue: T {
        get { state.value }
        nonmutating set { state.value = newValue }
    }

    public var projectedValue: MutableState<T> { state }
}
