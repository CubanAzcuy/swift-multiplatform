/*
 * Copyright 2021 The Android Open Source Project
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

// Modified for SwiftMultiplatform: translated to Swift, with its own dispatcher. Apple: the bar's back button, the swipes and Escape. Android: the system's Back.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime

/// Where a back came from.
public enum BackSource: Hashable {
    case backButton, swipe
    /// The menu of earlier pages, a long press on the back button.
    case backMenu
    /// Android's back gesture or button, or a host's own.
    case systemBack
    case escapeKey, remote
    /// The app changed its back stack.
    case code
}

/// Compose's `OnBackPressedDispatcher`: the enabled handlers, the innermost last.
public final class BackDispatcher {
    package init() {}
    final class Handler {
        var isEnabled: () -> Bool = { false }; var action: () -> Void = {}
        /// The pages it is in.
        var pages: BackScope?
        func isInside(_ s: BackScope) -> Bool { sequence(first: pages, next: { $0?.parent }).contains { $0 === s } }
        /// PredictiveBackHandler's side of a gesture; nil for a BackHandler.
        var onBack: (@MainActor (AsyncStream<BackEventCompat>) async -> Void)?, scope: TaskScope?
        var events: AsyncStream<BackEventCompat>.Continuation?, task: Task<Void, Never>?
    }
    /// The handler a running gesture started with: it gets the rest of it, whatever is added meanwhile.
    var active: Handler?
    private(set) var handlers: [Handler] = []
    /// Of the latest back.
    public package(set) var lastSource = BackSource.systemBack
    /// Someone inside would take a back action (so a host's own back gesture should stand down).
    public var canGoBack: Bool {
        if active != nil { return true }
        return handlers.contains { $0.isEnabled() }
    }
    /// Runs the innermost enabled handler; false when there is none.
    @discardableResult public func goBack(from source: BackSource = .systemBack) -> Bool {
        if let h = active { active = nil; run(h, source); return true }
        guard let h = handlers.last(where: { $0.isEnabled() }) else { return false }
        run(h, source)
        return true
    }
    /// Runs the innermost enabled handler inside `scope`; false when there is none.
    func goBack(inside scope: BackScope, from source: BackSource) -> Bool {
        guard let h = handlers.last(where: { $0.isEnabled() && $0.isInside(scope) }) else { return false }
        run(h, source)
        return true
    }
    private func run(_ h: Handler, _ source: BackSource) {
        lastSource = source
        var heard: [(BackSource) -> Void] = [], scope = h.pages
        while let s = scope { s.onBack.map { heard.append($0) }; scope = s.parent }
        h.action()
        for hear in heard { hear(source) }
    }
    func add(_ h: Handler) { handlers.append(h) }
    func remove(_ h: Handler) {
        handlers.removeAll { $0 === h }
        if active === h { h.cancel(); active = nil }   // gone in the middle of its gesture: it takes no end of it
    }
}
public let LocalBackDispatcher = staticCompositionLocalOf { Optional<BackDispatcher>.none }

/// The pages of one display. Several may stand beside each other under one dispatcher: a back that belongs to one asks only the
/// handlers inside it.
public final class BackScope {
    package weak var dispatcher: BackDispatcher?
    let parent: BackScope?
    /// Hears of each back that a handler inside takes.
    var onBack: ((BackSource) -> Void)?
    init(parent: BackScope?) { self.parent = parent }

    /// Offers a back to the handlers inside; false when none took it.
    public func goBack(from source: BackSource) -> Bool { dispatcher?.goBack(inside: self, from: source) ?? false }
}
public let LocalBackScope = staticCompositionLocalOf { Optional<BackScope>.none }

/// Provide it as `LocalBackScope` around the pages. `onBack` hears of each back that a handler inside takes.
public func rememberBackScope(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                              onBack: @escaping (BackSource) -> Void) -> BackScope {
    let parent = LocalBackScope.current
    let scope = remember(parent.map { ObjectIdentifier($0) }, file: file, line: line, column: column) { BackScope(parent: parent) }
    scope.dispatcher = LocalBackDispatcher.current
    scope.onBack = onBack
    return scope
}

/// Compose's `BackHandler(enabled) { … }`: while it is composed and enabled, the back button, the back swipe and
/// `LocalDismiss` run `onBack` instead of leaving the page ("Discard changes?").
public func BackHandler(enabled: Bool = true, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                        onBack: @escaping () -> Void) {
    backHandler(isEnabled: { enabled }, file: file, line: line, column: column, onBack: onBack)
}

/// `isEnabled` is asked when a back action arrives, so it needs no recomposition to change.
package func backHandler(isEnabled: @escaping () -> Bool, file: StaticString, line: UInt, column: UInt, onBack: @escaping () -> Void) {
    guard let dispatcher = LocalBackDispatcher.current else { return }
    let handler = remember(file: file, line: line, column: column) { BackDispatcher.Handler() }
    handler.pages = LocalBackScope.current
    SideEffect { handler.isEnabled = isEnabled; handler.action = onBack }
    DisposableEffect(ObjectIdentifier(dispatcher), file: file, line: line, column: column) {
        dispatcher.add(handler)
        return { dispatcher.remove(handler) }
    }
}
#endif
