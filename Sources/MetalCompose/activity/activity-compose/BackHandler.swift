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

// Modified for MetalCompose: translated to Swift, with its own dispatcher. Apple: the bar's back button, the swipes and Escape. Android: the system's Back.
#if canImport(UIKit) || os(Android) || os(Linux)
import MetalComposeRuntime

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
    final class Handler {
        var isEnabled: () -> Bool = { false }; var action: () -> Void = {}
        /// Hears of a back that a handler after this one took.
        var onInnerBack: ((BackSource) -> Void)?
        #if os(Android) || os(Linux)
        /// PredictiveBackHandler's side of a gesture; nil for a BackHandler.
        var onBack: (@MainActor (AsyncStream<BackEventCompat>) async -> Void)?, scope: TaskScope?
        var events: AsyncStream<BackEventCompat>.Continuation?, task: Task<Void, Never>?
        #endif
    }
    #if os(Android) || os(Linux)
    /// The handler a running gesture started with: it gets the rest of it, whatever is added meanwhile.
    var active: Handler?
    #endif
    private(set) var handlers: [Handler] = []
    /// Of the latest back.
    public internal(set) var lastSource = BackSource.systemBack
    /// Someone inside would take a back action (so a host's own back gesture should stand down).
    public var canGoBack: Bool {
        #if os(Android) || os(Linux)
        if active != nil { return true }
        #endif
        return handlers.contains { $0.isEnabled() }
    }
    /// Runs the innermost enabled handler; false when there is none.
    @discardableResult public func goBack(from source: BackSource = .systemBack) -> Bool {
        #if os(Android) || os(Linux)
        if let h = active { active = nil; run(h, source); return true }
        #endif
        guard let h = handlers.last(where: { $0.isEnabled() }) else { return false }
        run(h, source)
        return true
    }
    /// Runs the innermost enabled handler that came after `own`; false when there is none.
    func goBack(inside own: Handler, from source: BackSource) -> Bool {
        guard let i = handlers.firstIndex(where: { $0 === own }),
              let h = handlers[(i + 1)...].last(where: { $0.isEnabled() }) else { return false }
        run(h, source)
        return true
    }
    private func run(_ h: Handler, _ source: BackSource) {
        lastSource = source
        let outer = handlers.prefix { $0 !== h }.compactMap(\.onInnerBack)
        h.action()
        for heard in outer { heard(source) }
    }
    func add(_ h: Handler) { handlers.append(h) }
    func remove(_ h: Handler) { handlers.removeAll { $0 === h } }
}
public let LocalBackDispatcher = staticCompositionLocalOf { Optional<BackDispatcher>.none }

/// Hears of each back that a `BackHandler` after this one takes. It takes none itself.
public func InnerBackEffect(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, _ onBack: @escaping (BackSource) -> Void) {
    let handler = remember(file: file, line: line, column: column &+ 1) { BackDispatcher.Handler() }
    handler.onInnerBack = onBack
    backHandler(isEnabled: { false }, handler: handler, file: file, line: line, column: column) {}
}

/// Compose's `BackHandler(enabled) { … }`: while it is composed and enabled, the back button, the back swipe and
/// `LocalDismiss` run `onBack` instead of leaving the page ("Discard changes?").
public func BackHandler(enabled: Bool = true, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                        onBack: @escaping () -> Void) {
    backHandler(isEnabled: { enabled }, file: file, line: line, column: column, onBack: onBack)
}

/// `isEnabled` is asked when a back action arrives, so it needs no recomposition to change.
func backHandler(isEnabled: @escaping () -> Bool, handler own: BackDispatcher.Handler? = nil, file: StaticString, line: UInt, column: UInt, onBack: @escaping () -> Void) {
    guard let dispatcher = LocalBackDispatcher.current else { return }
    let handler = remember(file: file, line: line, column: column) { own ?? BackDispatcher.Handler() }
    SideEffect { handler.isEnabled = isEnabled; handler.action = onBack }
    DisposableEffect(ObjectIdentifier(dispatcher), file: file, line: line, column: column) {
        dispatcher.add(handler)
        return { dispatcher.remove(handler) }
    }
}
#endif
