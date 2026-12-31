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
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

#if os(Android) || os(Linux)
// Kotlin animates an IntRect of pixels: a pixel's threshold, and whole pixels on the way.
private var ltrbThreshold: Float { Float(1 / PixelGrid.scale) }
private func wholePixels(_ r: CGRect) -> CGRect {
    let l = PixelGrid.round(r.minX), t = PixelGrid.round(r.minY)
    return CGRect(x: l, y: t, width: PixelGrid.round(r.maxX) - l, height: PixelGrid.round(r.maxY) - t)
}
#else
private let ltrbThreshold: Float = 0.5
private func wholePixels(_ r: CGRect) -> CGRect { r }
#endif
private var ltrbConverter: TwoWayConverter<CGRect> { TwoWayConverter<CGRect>(visibilityThreshold: ltrbThreshold,
    toVector: { [Float($0.minX), Float($0.minY), Float($0.maxX), Float($0.maxY)] },
    fromVector: { CGRect(x: CGFloat($0[0]), y: CGFloat($0[1]), width: CGFloat($0[2] - $0[0]), height: CGFloat($0[3] - $0[1])) }) }

/// Where a pane was, where it goes, and where it is at a fraction of the way.
struct BoundsTracker {
    var animationSpec = PaneMotionDefaults.AnimationSpec
    private var origin: CGRect?, target: CGRect?, current: CGRect?
    private var kept: (from: CGRect, to: CGRect, spec: AnimationSpec, animation: TargetBasedAnimation<CGRect>)?

    mutating func updateTarget(_ bounds: CGRect) {
        if target == bounds { return }
        // Position and size apart, as Compose: one that keeps its target keeps where it started from.
        let from = current ?? bounds
        let point = target?.origin == bounds.origin ? origin!.origin : from.origin, size = target?.size == bounds.size ? origin!.size : from.size
        origin = CGRect(origin: point, size: size)
        target = bounds
    }

    mutating func updateAndGetCurrentBounds(_ fraction: Float) -> CGRect {
        guard let origin, let target else { return .zero }
        if fraction >= 1 { current = target }
        else if fraction <= 0 { current = origin }
        else {
            // Kept while nothing of it changes: a spring's duration is worked out numerically.
            if kept?.from != origin || kept?.to != target || kept?.spec != animationSpec {
                kept = (origin, target, animationSpec, TargetBasedAnimation(animationSpec: animationSpec, typeConverter: ltrbConverter, initialValue: origin, targetValue: target))
            }
            let animation = kept!.animation
            current = wholePixels(animation.getValueFromNanos(Int64(Double(animation.durationNanos) * Double(fraction))))
        }
        return current!
    }
}
#endif
