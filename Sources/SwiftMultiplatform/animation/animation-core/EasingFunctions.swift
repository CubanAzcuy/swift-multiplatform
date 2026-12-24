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
// Modified for SwiftMultiplatform: translated to Swift; EaseDefault added.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif

public let Ease = Easing(0.25, 0.1, 0.25, 1.0)
/// CAMediaTimingFunctionName.default, what UIKit uses for implicit animations: the same curve.
public let EaseDefault = Ease
public let EaseOut = Easing(0, 0, 0.58, 1)
public let EaseIn = Easing(0.42, 0, 1, 1)
public let EaseInOut = Easing(0.42, 0.0, 0.58, 1.0)
public let EaseInSine = Easing(0.12, 0, 0.39, 0)
public let EaseOutSine = Easing(0.61, 1, 0.88, 1)
public let EaseInOutSine = Easing(0.37, 0, 0.63, 1)
public let EaseInCubic = Easing(0.32, 0, 0.67, 0)
public let EaseOutCubic = Easing(0.33, 1, 0.68, 1)
public let EaseInOutCubic = Easing(0.65, 0, 0.35, 1)
public let EaseInQuint = Easing(0.64, 0, 0.78, 0)
public let EaseOutQuint = Easing(0.22, 1, 0.36, 1)
public let EaseInOutQuint = Easing(0.83, 0, 0.17, 1)
public let EaseInCirc = Easing(0.55, 0, 1, 0.45)
public let EaseOutCirc = Easing(0, 0.55, 0.45, 1)
public let EaseInOutCirc = Easing(0.85, 0, 0.15, 1)
public let EaseInQuad = Easing(0.11, 0, 0.5, 0)
public let EaseOutQuad = Easing(0.5, 1, 0.89, 1)
public let EaseInOutQuad = Easing(0.45, 0, 0.55, 1)
public let EaseInQuart = Easing(0.5, 0, 0.75, 0)
public let EaseOutQuart = Easing(0.25, 1, 0.5, 1)
public let EaseInOutQuart = Easing(0.76, 0, 0.24, 1)
public let EaseInExpo = Easing(0.7, 0, 0.84, 0)
public let EaseOutExpo = Easing(0.16, 1, 0.3, 1)
public let EaseInOutExpo = Easing(0.87, 0, 0.13, 1)
public let EaseInBack = Easing(0.36, 0, 0.66, -0.56)
public let EaseOutBack = Easing(0.34, 1.56, 0.64, 1)
public let EaseInOutBack = Easing(0.68, -0.6, 0.32, 1.6)

public let EaseInElastic = Easing { f in
    let c4 = 2 * Float.pi / 3
    return f == 0 || f == 1 ? f : -pow(2, 10 * f - 10) * sin((f * 10 - 10.75) * c4)
}
public let EaseOutElastic = Easing { f in
    let c4 = 2 * Float.pi / 3
    return f == 0 || f == 1 ? f : pow(2, -10 * f) * sin((f * 10 - 0.75) * c4) + 1
}
public let EaseInOutElastic = Easing { f in
    let c5 = 2 * Float.pi / 4.5
    if f == 0 || f == 1 { return f }
    return (0...0.5).contains(f) ? -(pow(2, 20 * f - 10) * sin((20 * f - 11.125) * c5)) / 2 : pow(2, -20 * f + 10) * sin((20 * f - 11.125) * c5) / 2 + 1
}
public let EaseOutBounce = Easing { f in
    let n1: Float = 7.5625, d1: Float = 2.75
    if f < 1 / d1 { return n1 * f * f }
    if f < 2 / d1 { let g = f - 1.5 / d1; return n1 * g * g + 0.75 }
    if f < 2.5 / d1 { let g = f - 2.25 / d1; return n1 * g * g + 0.9375 }
    let g = f - 2.625 / d1
    return n1 * g * g + 0.984375
}
public let EaseInBounce = Easing { f in 1 - EaseOutBounce.transform(1 - f) }
public let EaseInOutBounce = Easing { f in
    f < 0.5 ? (1 - EaseOutBounce.transform(1 - 2 * f)) / 2 : (1 + EaseOutBounce.transform(2 * f - 1)) / 2
}
