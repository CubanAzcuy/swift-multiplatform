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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

/// The scaffold shrinks a little while a predictive back gesture runs.
final class PredictiveBackScaleState {
    let scaleAnimatable = Animatable(Float(1), converter: .float, clock: nil)
    var scale: Float { scaleAnimatable.value }
    static let PredictiveBackMinScale: Float = 0.95

    /// Where a point of the scaffold is drawn while a predictive back gesture has it scaled about its centre.
    func convert(_ offset: CGPoint, scaffoldSize: CGSize, isPredictiveBackInProgress: Bool) -> CGPoint {
        if !isPredictiveBackInProgress { return offset }
        let s = CGFloat(scaleAnimatable.value), px = scaffoldSize.width / 2, py = scaffoldSize.height / 2
        return CGPoint(x: PixelGrid.round(px + (offset.x - px) * s), y: PixelGrid.round(py + (offset.y - py) * s))
    }
}

/// A decay curve: 1 at fraction 0, then ever closer to the smallest scale.
func convertStateProgressToPredictiveBackScale(_ fraction: Float) -> Float {
    let delta = 1 - PredictiveBackScaleState.PredictiveBackMinScale
    let shift = delta / 2
    let curveScale = delta * delta / 2
    return curveScale / (fraction + shift) + PredictiveBackScaleState.PredictiveBackMinScale
}
#endif
