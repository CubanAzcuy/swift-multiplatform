/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: Android's interpolators as easings, on every platform; Kotlin reads the resources.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public let AccelerateDecelerateEasing = Easing { (cos(($0 + 1) * .pi) / 2) + 0.5 }
public let AccelerateEasing = Easing { $0 * $0 }
public let DecelerateEasing = Easing { 1 - (1 - $0) * (1 - $0) }
public let BounceEasing = Easing { x in
    // android.view.animation.BounceInterpolator
    let t = x * 1.1226
    func bounce(_ t: Float) -> Float { t * t * 8 }
    if t < 0.3535 { return bounce(t) }
    if t < 0.7408 { return bounce(t - 0.54719) + 0.7 }
    if t < 0.9644 { return bounce(t - 0.8526) + 0.9 }
    return bounce(t - 1.0435) + 0.95
}
func accelerateEasing(_ factor: Float) -> Easing { Easing { pow($0, factor * 2) } }
func decelerateEasing(_ factor: Float) -> Easing { Easing { 1 - pow(1 - $0, 2 * factor) } }
func anticipateEasing(_ tension: Float) -> Easing { Easing { $0 * $0 * ((tension + 1) * $0 - tension) } }
func overshootEasing(_ tension: Float) -> Easing { Easing { let t = $0 - 1; return t * t * ((tension + 1) * t + tension) + 1 } }
/// android.view.animation.AnticipateOvershootInterpolator
func anticipateOvershootEasing(_ tension: Float, _ extraTension: Float) -> Easing {
    let s = tension * extraTension
    return Easing { x in
        if x < 0.5 { let t = x * 2; return 0.5 * (t * t * ((s + 1) * t - s)) }
        let t = x * 2 - 2
        return 0.5 * (t * t * ((s + 1) * t + s) + 2)
    }
}
func cycleEasing(_ cycles: Float) -> Easing { Easing { sin(2 * cycles * .pi * $0) } }
#endif
