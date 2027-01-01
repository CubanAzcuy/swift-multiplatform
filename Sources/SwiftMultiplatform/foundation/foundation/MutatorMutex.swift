/*
 * Copyright 2020 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift. Main actor instead of locks; a mutation that isn't let in, or is interrupted,
// gives nil instead of throwing.
#if canImport(UIKit) || os(Android) || os(Linux)
#if canImport(UIKit)
import Foundation
#else
import SwiftMultiplatformFoundation
#endif

/// Priorities for `MutatorMutex.mutate`: one interrupts those of the same or a lower priority.
public enum MutatePriority: Int, Comparable {
    /// For programmatic animations and scrolls.
    case `default`
    /// For what the user does.
    case userInput
    /// For what the user must not interrupt.
    case preventUserInput
    public static func < (a: MutatePriority, b: MutatePriority) -> Bool { a.rawValue < b.rawValue }
}

/// Lets one mutation of shared state run at a time: a new one cancels the one that runs, unless that has a higher priority.
public final class MutatorMutex {
    /// One mutation's time with the state.
    package final class Turn {
        let priority: MutatePriority
        private let cancel: () -> Void
        package fileprivate(set) var isOver = false
        package init(_ priority: MutatePriority, _ cancel: @escaping () -> Void) { self.priority = priority; self.cancel = cancel }
        fileprivate func interrupt() { isOver = true; cancel() }
    }
    private var current: Turn?
    /// Waits for the latest `mutate`'s block, which may still be unwinding after it was interrupted.
    private var unwinding: (() async -> Void)?
    /// The mutexes whose `mutate` blocks the running task is inside of.
    @TaskLocal private static var held: Set<ObjectIdentifier> = []

    public init() {}

    /// For what isn't one async function (a finger): interrupts the one that runs; nil when that one goes first.
    package func take(_ priority: MutatePriority, cancel: @escaping () -> Void = {}) -> Turn? {
        if let current, current.priority > priority { return nil }
        let old = current, turn = Turn(priority, cancel)
        current = turn
        old?.interrupt()
        return turn
    }

    package func end(_ turn: Turn?) {
        guard let turn else { return }
        turn.isOver = true
        if current === turn { current = nil }
    }

    @MainActor @discardableResult
    public func mutate<R>(_ priority: MutatePriority = .default, _ block: @escaping @MainActor () async -> R) async -> R? {
        var task: Task<R?, Never>?
        guard let turn = take(priority, cancel: { task?.cancel() }) else { return nil }
        defer {
            if current === turn { unwinding = nil }
            end(turn)
        }
        // As under Compose's lock: an interrupted block has ended before the new one starts. Nothing to wait for from inside one.
        let id = ObjectIdentifier(self)
        let previous = MutatorMutex.held.contains(id) ? nil : unwinding
        let running = Task { @MainActor () -> R? in
            if let previous {
                await previous()
                if Task.isCancelled { return nil }          // interrupted while it waited
            }
            return await MutatorMutex.$held.withValue(MutatorMutex.held.union([id])) { await block() }
        }
        task = running
        unwinding = { _ = await running.value }
        let result = await withTaskCancellationHandler { await running.value } onCancel: { running.cancel() }
        return turn.isOver ? nil : result
    }

    @MainActor @discardableResult
    public func mutateWith<T, R>(_ receiver: T, _ priority: MutatePriority = .default, _ block: @escaping @MainActor (T) async -> R) async -> R? {
        await mutate(priority) { await block(receiver) }
    }

    /// Runs `block` when nothing else has the state.
    @discardableResult
    public func tryMutate(_ block: () -> Void) -> Bool {
        guard current == nil else { return false }
        let turn = take(.default)
        defer { end(turn) }
        block()
        return true
    }
}
#endif
