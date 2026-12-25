/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. The session is a Swift task, ended by cancelling it.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A modifier node that can ask for the keyboard: `establishTextInputSession` is open to it.
public protocol PlatformTextInputModifierNode: ModifierNode {}

/// Starts the keyboard for a `PlatformTextInputMethodRequest`.
public protocol PlatformTextInputSession: AnyObject {
    /// The view the session belongs to.
    var view: ComposeView { get }
    /// Shows the keyboard for `request` and keeps it until the task is cancelled or another request takes its place.
    /// It never returns: it throws `CancellationError`.
    @MainActor func startInputMethod(_ request: any PlatformTextInputMethodRequest) async throws -> Never
}

/// The receiver of `establishTextInputSession`. (Kotlin's is also a CoroutineScope: here use `async let` or a task group.)
public protocol PlatformTextInputSessionScope: PlatformTextInputSession {}

/// Sees every text input session below `InterceptPlatformTextInput`, and may change its request, pass it on to
/// `nextHandler`, or keep it (the keyboard then does not come up).
public protocol PlatformTextInputInterceptor: AnyObject {
    @MainActor func interceptStartInputMethod(_ request: any PlatformTextInputMethodRequest,
                                              nextHandler: any PlatformTextInputSession) async throws -> Never
}

public extension PlatformTextInputModifierNode {
    /// Starts a text input session for this node, through the interceptors around it.
    @MainActor func establishTextInputSession(_ block: @escaping @MainActor (any PlatformTextInputSessionScope) async throws -> Never) async throws -> Never {
        precondition(isAttached, "establishTextInputSession called from an unattached node")
        guard let node = owner, let view = node.rootOwner as? ComposeView else { throw CancellationError() }
        let chain = LocalChainedPlatformTextInputInterceptor.value(in: node.compositionLocals)
        try await interceptedTextInputSession(view, chain, block)
    }
}

/// Keeps `content`'s keyboard requests in `interceptor`'s hands (Compose's InterceptPlatformTextInput).
public func InterceptPlatformTextInput(_ interceptor: any PlatformTextInputInterceptor, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                       content: () -> Void) {
    let parent = LocalChainedPlatformTextInputInterceptor.current
    let chain = remember(parent.map(ObjectIdentifier.init), file: file, line: line, column: column) { ChainedPlatformTextInputInterceptor(interceptor, parent) }
    chain.updateInterceptor(interceptor)
    CompositionLocalProvider(LocalChainedPlatformTextInputInterceptor.provides(chain), content: content)
}

/// The same with a closure, for Kotlin's lambda. A new closure takes the old one's place without starting the session again.
public func InterceptPlatformTextInput(_ interceptor: @escaping @MainActor (any PlatformTextInputMethodRequest, any PlatformTextInputSession) async throws -> Never,
                                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                       content: () -> Void) {
    let box = remember(file: file, line: line, column: column) { ClosureTextInputInterceptor(interceptor) }
    box.block = interceptor
    InterceptPlatformTextInput(box, file: file, line: line, column: column &+ 1, content: content)
}

private final class ClosureTextInputInterceptor: PlatformTextInputInterceptor {
    var block: @MainActor (any PlatformTextInputMethodRequest, any PlatformTextInputSession) async throws -> Never
    init(_ block: @escaping @MainActor (any PlatformTextInputMethodRequest, any PlatformTextInputSession) async throws -> Never) { self.block = block }
    @MainActor func interceptStartInputMethod(_ request: any PlatformTextInputMethodRequest, nextHandler: any PlatformTextInputSession) async throws -> Never {
        try await block(request, nextHandler)
    }
}

let LocalChainedPlatformTextInputInterceptor = staticCompositionLocalOf { nil as ChainedPlatformTextInputInterceptor? }

@MainActor private func interceptedTextInputSession(_ view: ComposeView, _ chain: ChainedPlatformTextInputInterceptor?,
                                                    _ session: @escaping @MainActor (any PlatformTextInputSessionScope) async throws -> Never) async throws -> Never {
    if let chain { try await chain.textInputSession(view, session) }
    else { try await session(view.textInputSessions) }
}

private struct InterceptorReference: Equatable {
    let interceptor: any PlatformTextInputInterceptor
    static func == (a: Self, b: Self) -> Bool { a.interceptor === b.interceptor }
}

final class ChainedPlatformTextInputInterceptor {
    private let interceptor: MutableState<InterceptorReference>
    private let parent: ChainedPlatformTextInputInterceptor?
    init(_ initial: any PlatformTextInputInterceptor, _ parent: ChainedPlatformTextInputInterceptor?) {
        interceptor = mutableStateOf(InterceptorReference(interceptor: initial)); self.parent = parent
    }
    func updateInterceptor(_ new: any PlatformTextInputInterceptor) {
        if interceptor.untrackedValue.interceptor !== new { interceptor.value = InterceptorReference(interceptor: new) }
    }
    @MainActor func textInputSession(_ view: ComposeView, _ session: @escaping @MainActor (any PlatformTextInputSessionScope) async throws -> Never) async throws -> Never {
        try await interceptedTextInputSession(view, parent) { parentSession in
            try await session(InterceptingSession(parentSession, self))
        }
    }

    private final class InterceptingSession: PlatformTextInputSessionScope {
        let parent: any PlatformTextInputSessionScope
        let chain: ChainedPlatformTextInputInterceptor
        private var current: Task<Void, Never>?
        init(_ parent: any PlatformTextInputSessionScope, _ chain: ChainedPlatformTextInputInterceptor) { self.parent = parent; self.chain = chain }
        var view: ComposeView { parent.view }
        @MainActor func startInputMethod(_ request: any PlatformTextInputMethodRequest) async throws -> Never {
            current?.cancel()
            try Task.checkCancellation()
            let chain = chain, parent = parent
            // Restarts when the interceptor changes.
            let run = Task { @MainActor in
                var child: Task<Void, Never>?
                for await reference in snapshotFlow({ chain.interceptor.value }) {
                    child?.cancel()
                    child = Task { @MainActor in do { try await reference.interceptor.interceptStartInputMethod(request, nextHandler: parent) } catch {} }
                }
                child?.cancel()
            }
            current = run
            await withTaskCancellationHandler { await run.value } onCancel: { run.cancel() }
            throw CancellationError()
        }
    }
}
#endif
