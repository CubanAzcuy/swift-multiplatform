/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. The frames come from the caller; `afterFrame` runs at the start of the next one, when the scroll is laid out.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Animates `value`, a distance that may change while it runs, to zero.
@MainActor
final class UpdatableAnimationState {
    private let vectorizedSpec: VectorizedAnimationSpec
    private var lastFrameTime = Int64.min
    private var lastVelocity: Float = 0
    private var isRunning = false
    var value: Float = 0

    init(_ animationSpec: AnimationSpec) { vectorizedSpec = animationSpec.vectorize(visibilityThreshold: Self.visibilityThreshold) }

    private static let visibilityThreshold: Float = 0.01
    private var isZeroish: Bool { abs(value) < Self.visibilityThreshold }

    /// `beforeFrame` gets how far to move; `afterFrame` may set `value` anew, and the velocity is kept. Ends when the task is cancelled.
    func animateToZero(_ awaitFrame: () async -> Int64, beforeFrame: (Float) -> Void, afterFrame: () -> Void) async {
        precondition(!isRunning, "animateToZero called while previous animation is running")
        let durationScale = MotionDurationScale.scaleFactor
        isRunning = true
        defer { lastFrameTime = .min; lastVelocity = 0; isRunning = false }
        var moved = false
        while true {
            let frameTime = await awaitFrame()
            if Task.isCancelled { return }
            if moved {
                afterFrame()
                if Task.isCancelled || durationScale == 0 { break }
            }
            if isZeroish { break }
            if lastFrameTime == .min { lastFrameTime = frameTime }
            let playTime = durationScale == 0
                ? vectorizedSpec.getDurationNanos(initialValue: [value], targetValue: [0], initialVelocity: [lastVelocity])
                : Int64((Double(frameTime - lastFrameTime) / Double(durationScale)).rounded())
            let newValue = vectorizedSpec.getValueFromNanos(playTime, initialValue: [value], targetValue: [0], initialVelocity: [lastVelocity])[0]
            lastVelocity = vectorizedSpec.getVelocityFromNanos(playTime, initialValue: [value], targetValue: [0], initialVelocity: [lastVelocity])[0]
            lastFrameTime = frameTime
            let delta = value - newValue
            value = newValue
            beforeFrame(delta)
            moved = true
        }
        if !Task.isCancelled, value != 0 {
            let delta = value
            value = 0
            beforeFrame(delta)
            _ = await awaitFrame()
            if !Task.isCancelled { afterFrame() }
        }
    }
}
#endif
