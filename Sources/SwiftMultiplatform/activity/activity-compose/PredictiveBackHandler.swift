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
// Modified for SwiftMultiplatform: translated to Swift on SwiftMultiplatform's own dispatcher, with BackEventCompat from androidx.activity. The flow is an AsyncStream.
#if canImport(UIKit) || os(Android) || os(Linux)
/// One step of the back gesture. `touchX` and `touchY` are in pixels, `progress` goes from 0 to 1.
public struct BackEventCompat: Equatable {
    public static let EDGE_LEFT = 0, EDGE_RIGHT = 1, EDGE_NONE = 2
    public let touchX, touchY, progress: Float
    public let swipeEdge: Int
    public init(touchX: Float, touchY: Float, progress: Float, swipeEdge: Int) {
        self.touchX = touchX; self.touchY = touchY; self.progress = progress; self.swipeEdge = swipeEdge
    }
}

#endif
#if canImport(UIKit) || os(Android) || os(Linux)
#if canImport(UIKit)
import Foundation
#else
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

/// Compose's `PredictiveBackHandler`: `onBack` runs when a back gesture starts. The stream ends when the back is done;
/// when the finger lets go instead, the task is cancelled (look at `Task.isCancelled` after the loop). A back without a
/// gesture gives an empty stream. What should still run after a cancellation needs a task of its own (rememberCoroutineScope).
public func PredictiveBackHandler(enabled: Bool = true, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                  onBack: @escaping @MainActor (AsyncStream<BackEventCompat>) async -> Void) {
    guard let dispatcher = LocalBackDispatcher.current else { return }
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    let handler = remember(file: file, line: line, column: column &+ 1) { BackDispatcher.Handler() }
    handler.pages = LocalBackScope.current
    SideEffect {
        handler.isEnabled = { enabled }; handler.onBack = onBack; handler.scope = scope
        handler.action = { [unowned handler] in handler.complete() }
    }
    DisposableEffect(ObjectIdentifier(dispatcher), file: file, line: line, column: column) {
        dispatcher.add(handler)
        return { dispatcher.remove(handler) }
    }
}

extension BackDispatcher.Handler {
    func start() {
        cancel()
        guard let onBack, let scope else { return }
        let (stream, events) = AsyncStream.makeStream(of: BackEventCompat.self)
        self.events = events
        task = scope.launch { await onBack(stream) }
    }
    func complete() {
        if events == nil { start() }
        events?.finish(); events = nil; task = nil
    }
    func cancel() {
        task?.cancel(); events?.finish(); events = nil; task = nil
    }
}

extension BackDispatcher: Equatable {
    public static func == (a: BackDispatcher, b: BackDispatcher) -> Bool { a === b }

    /// Starts a gesture on the innermost enabled handler; false when there is none.
    func startBack(_ e: BackEventCompat) -> Bool {
        cancelBack()
        guard let h = handlers.last(where: { $0.isEnabled() }) else { return false }
        begin(h, e)
        return true
    }
    /// For a swipe that moves pages itself: starts only when a PredictiveBackHandler (inside `scope`) would take the back.
    package func startPredictiveBack(_ e: BackEventCompat, inside scope: BackScope?) -> Bool {
        let inner = handlers.last { h in h.isEnabled() && (scope.map { h.isInside($0) } ?? true) }
        guard let h = inner, h.onBack != nil else { return false }
        cancelBack()
        begin(h, e)
        return true
    }
    private func begin(_ h: Handler, _ e: BackEventCompat) {
        active = h
        h.start(); h.events?.yield(e)
    }
    package func progressBack(_ e: BackEventCompat) { active?.events?.yield(e) }
    package func cancelBack() { active?.cancel(); active = nil }
}
#endif
