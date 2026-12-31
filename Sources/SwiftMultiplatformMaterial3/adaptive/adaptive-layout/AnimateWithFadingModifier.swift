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
// Modified for SwiftMultiplatform: translated to Swift, as a tracker the scaffold's measure pass uses for the drag handle.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

/// The drag handle jumps to its new place: it fades out at the old one and in at the new one.
struct FadingTracker {
    private var original: CGPoint?, target: CGPoint?

    mutating func place(_ newTarget: CGPoint, fraction: Float) -> (position: CGPoint, alpha: Float) {
        if target != newTarget { original = target; target = newTarget }
        guard let original, fraction < 1 else { return (newTarget, 1) }
        let animation = TargetBasedAnimation(animationSpec: .tween(), typeConverter: .float, initialValue: Float(-1), targetValue: Float(1))
        let value = animation.getValueFromNanos(Int64(Double(animation.durationNanos) * Double(fraction)))
        return (value > 0 ? newTarget : original, abs(value))
    }
}
#endif
