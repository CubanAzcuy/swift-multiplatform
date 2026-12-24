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
// Modified for SwiftMultiplatform: translated to Swift.

public struct RetainedEffectScope {
    init() {}
    /// What to do when the effect is retired. Has to be the last thing in the effect.
    public func onRetire(_ onRetiredEffect: @escaping () -> Void) -> RetainedEffectResult { RetainedEffectResult(retire: onRetiredEffect) }
}
public struct RetainedEffectResult { let retire: () -> Void }

/// Starts something when it enters the composition, or when a key changes, and ends it when it is retired: not while a store keeps it.
///
/// ```swift
/// RetainedEffect(player) { scope in
///     player.start()
///     return scope.onRetire { player.stop() }
/// }
/// ```
public func RetainedEffect(_ key1: AnyHashable, _ keys: AnyHashable..., file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                           effect: @escaping (RetainedEffectScope) -> RetainedEffectResult) {
    _ = retainImpl([key1] + keys, file, line, column) { RetainedEffectImpl(effect) }
}

private final class RetainedEffectImpl: RetainObserver {
    private let effect: (RetainedEffectScope) -> RetainedEffectResult
    private var onRetire: RetainedEffectResult?
    init(_ effect: @escaping (RetainedEffectScope) -> RetainedEffectResult) { self.effect = effect }
    func onRetained() { onRetire = effect(RetainedEffectScope()) }
    func onRetired() { onRetire?.retire(); onRetire = nil }
}
