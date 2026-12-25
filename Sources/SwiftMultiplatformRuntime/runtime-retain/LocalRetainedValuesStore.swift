/*
 * Copyright 2025 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; with UIKit the end of the frame is the start of the next one.

/// The store `retain` uses. Keeps nothing unless another one is provided, with `LocalRetainedValuesStoreProvider`.
public let LocalRetainedValuesStore = staticCompositionLocalOf { ForgetfulRetainedValuesStore.shared as RetainedValuesStore }

/// Provides `store` to `retain` in `content`, and tells it when the content comes and goes.
public func LocalRetainedValuesStoreProvider(_ store: RetainedValuesStore, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: () -> Void) {
    withLocalRetainedValuesStore(store, file: file, line: line, column: column, content)
}

/// The same for content that returns something.
@discardableResult
public func withLocalRetainedValuesStore<R>(_ store: RetainedValuesStore, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, _ content: () -> R) -> R {
    var result: R?
    CompositionLocalProvider(LocalRetainedValuesStore.provides(store), file: file, line: line, column: column) { result = content() }
    // After the content on purpose: what is remembered last is forgotten first, so the store hears of it before the values come.
    let recomposer = composer().composition.recomposer
    _ = remember(ObjectIdentifier(store), file: file, line: line, column: column &+ 1) { RetainContentPresenceIndicator(store, recomposer) }
    return result!
}

private final class RetainContentPresenceIndicator: RememberObserver {
    private let store: RetainedValuesStore
    private weak var recomposer: Recomposer?
    private var didEnterComposition = false, turn = 0
    private var frameEnd: CancellationHandle?
    init(_ store: RetainedValuesStore, _ recomposer: Recomposer?) { self.store = store; self.recomposer = recomposer }

    func onRemembered() {
        turn += 1
        let mine = turn, entered = { [weak self] in
            guard let self, mine == self.turn else { return }
            self.didEnterComposition = true
            self.store.onContentEnteredComposition()
        }
        guard let recomposer else { return entered() }
        #if canImport(UIKit)
        // At the next frame: lists and other content composed during this one's layout have taken their values by then.
        recomposer.frameClock.withFrameNanos { _ in entered() }
        #else
        // Compose's: once this frame's recomposition is applied.
        frameEnd = recomposer.scheduleFrameEndCallback(entered)
        #endif
    }
    func onForgotten() {
        turn += 1
        frameEnd?.cancel()
        if didEnterComposition { store.onContentExitComposition(); didEnterComposition = false }
    }
    func onAbandoned() {
        turn += 1
        frameEnd?.cancel()
    }
}
