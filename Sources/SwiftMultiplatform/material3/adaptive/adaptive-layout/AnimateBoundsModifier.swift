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
// Modified for SwiftMultiplatform: translated to Swift. Compose's lookahead modifier is a tracker the scaffold's measure pass uses: it already knows each pane's target bounds.
#if canImport(UIKit) || os(Android) || os(Linux)
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

private let ltrbConverter = TwoWayConverter<CGRect>(visibilityThreshold: 0.5,
    toVector: { [Float($0.minX), Float($0.minY), Float($0.maxX), Float($0.maxY)] },
    fromVector: { CGRect(x: CGFloat($0[0]), y: CGFloat($0[1]), width: CGFloat($0[2] - $0[0]), height: CGFloat($0[3] - $0[1])) })

/// Where a pane was, where it goes, and where it is at a fraction of the way.
struct BoundsTracker {
    var animationSpec = PaneMotionDefaults.AnimationSpec
    private var origin: CGRect?, target: CGRect?, current: CGRect?

    mutating func updateTarget(_ bounds: CGRect) {
        if target == bounds { return }
        origin = current ?? bounds
        target = bounds
    }

    mutating func updateAndGetCurrentBounds(_ fraction: Float) -> CGRect {
        guard let origin, let target else { return .zero }
        if fraction >= 1 { current = target }
        else if fraction <= 0 { current = origin }
        else {
            let animation = TargetBasedAnimation(animationSpec: animationSpec, typeConverter: ltrbConverter, initialValue: origin, targetValue: target)
            current = animation.getValueFromNanos(Int64(Double(animation.durationNanos) * Double(fraction)))
        }
        return current!
    }
}
#endif
