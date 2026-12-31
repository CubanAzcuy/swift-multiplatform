/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. A new seek or animation cancels the one before and waits for it to end (Compose's MutatorMutex).
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

/// Where the scaffold is between two values.
public protocol ThreePaneScaffoldState: AnyObject {
    var currentState: ThreePaneScaffoldValue { get }
    var targetState: ThreePaneScaffoldValue { get }
    var progressFraction: Float { get }
    var isPredictiveBackInProgress: Bool { get }
    var transitionState: SeekableTransitionState<ThreePaneScaffoldValue> { get }
}

public final class MutableThreePaneScaffoldState: ThreePaneScaffoldState {
    public let transitionState: SeekableTransitionState<ThreePaneScaffoldValue>
    private let predictiveBack = mutableStateOf(false)
    private var running: Task<Void, Never>?

    public init(_ initialScaffoldValue: ThreePaneScaffoldValue) { transitionState = SeekableTransitionState(initialScaffoldValue) }

    public var currentState: ThreePaneScaffoldValue { transitionState.currentState }
    public var targetState: ThreePaneScaffoldValue { transitionState.targetState }
    public var progressFraction: Float { transitionState.fraction }
    public var isPredictiveBackInProgress: Bool { predictiveBack.value }

    @MainActor private func mutate(_ block: @escaping @MainActor () async -> Void) async {
        let before = running
        before?.cancel()
        let task = Task { @MainActor in
            await before?.value
            if !Task.isCancelled { await block() }
        }
        running = task
        await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
    }
    private func setPredictiveBack(_ on: Bool) { if predictiveBack.untrackedValue != on { predictiveBack.value = on } }

    @MainActor public func snapTo(_ targetState: ThreePaneScaffoldValue) async {
        await mutate { [self] in
            setPredictiveBack(false)
            await transitionState.snapTo(targetState)
        }
    }

    @MainActor public func seekTo(fraction: Float, targetState: ThreePaneScaffoldValue? = nil, isPredictiveBackInProgress: Bool = false) async {
        await mutate { [self] in
            setPredictiveBack(isPredictiveBackInProgress)
            await transitionState.seekTo(fraction, targetState: targetState)
        }
    }

    @MainActor public func animateTo(_ targetState: ThreePaneScaffoldValue? = nil, animationSpec: AnimationSpec? = nil,
                                     isPredictiveBackInProgress: Bool = false) async {
        await mutate { [self] in
            setPredictiveBack(isPredictiveBackInProgress)
            await transitionState.animateTo(targetState, animationSpec: animationSpec)
            setPredictiveBack(false)
        }
    }
}
#endif
