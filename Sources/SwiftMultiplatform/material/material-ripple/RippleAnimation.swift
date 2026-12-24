/*
 * Copyright 2019 The Android Open Source Project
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
#if canImport(UIKit) || os(Android) || os(Linux)
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

/// The growing circle of a press, drawn by hand where there is no RippleDrawable.
final class RippleAnimation {
    private var origin: CGPoint?
    private let radius: CGFloat
    private let bounded: Bool
    private var startRadius: CGFloat?
    private var targetCenter: CGPoint?
    private let animatedAlpha = Animatable(Float(0), converter: .float)
    private let animatedRadiusPercent = Animatable(Float(0), converter: .float)
    private let animatedCenterPercent = Animatable(Float(0), converter: .float)
    private var finishSignal: CheckedContinuation<Void, Never>?
    private var finishedFadingIn = false
    private(set) var finishRequested = false

    init(origin: CGPoint?, radius: CGFloat, bounded: Bool) { self.origin = origin; self.radius = radius; self.bounded = bounded }

    @MainActor func animate() async {
        await fadeIn()
        finishedFadingIn = true
        if !finishRequested { await withCheckedContinuation { finishSignal = $0 } }
        _ = await animatedAlpha.animateTo(0, animationSpec: tween(durationMillis: 150, easing: LinearEasing))
    }
    @MainActor private func fadeIn() async {
        let alpha = Task { @MainActor in _ = await animatedAlpha.animateTo(1, animationSpec: tween(durationMillis: 75, easing: LinearEasing)) }
        let size = Task { @MainActor in _ = await animatedRadiusPercent.animateTo(1, animationSpec: tween(durationMillis: 225, easing: FastOutSlowInEasing)) }
        let center = Task { @MainActor in _ = await animatedCenterPercent.animateTo(1, animationSpec: tween(durationMillis: 225, easing: LinearEasing)) }
        await alpha.value; await size.value; await center.value
    }
    func finish() {
        finishRequested = true
        finishSignal?.resume(); finishSignal = nil
    }

    /// The circle now, in an area of this size.
    func frame(_ size: CGSize) -> (center: CGPoint, radius: CGFloat, alpha: CGFloat) {
        let start = startRadius ?? getRippleStartRadius(size); startRadius = start
        let from = origin ?? CGPoint(x: size.width / 2, y: size.height / 2); origin = from
        let to = targetCenter ?? CGPoint(x: size.width / 2, y: size.height / 2); targetCenter = to
        let alpha = finishRequested && !finishedFadingIn ? 1 : CGFloat(animatedAlpha.value)
        let p = CGFloat(animatedCenterPercent.value)
        return (CGPoint(x: from.x + (to.x - from.x) * p, y: from.y + (to.y - from.y) * p),
                start + (radius - start) * CGFloat(animatedRadiusPercent.value), alpha)
    }
    func draw(_ scope: DrawScope, color: Color) {
        let f = frame(scope.size)
        let c = color.copy(alpha: color.alpha * Float(f.alpha))
        if bounded { scope.clipRect { scope.drawCircle(c, radius: f.radius, center: f.center) } } else { scope.drawCircle(c, radius: f.radius, center: f.center) }
    }
}

func getRippleStartRadius(_ size: CGSize) -> CGFloat { max(size.width, size.height) * 0.3 }
/// Half the diagonal, and 10 more for a bounded one.
func getRippleEndRadius(bounded: Bool, _ size: CGSize) -> CGFloat {
    (size.width * size.width + size.height * size.height).squareRoot() / 2 + (bounded ? 10 : 0)
}
#endif
