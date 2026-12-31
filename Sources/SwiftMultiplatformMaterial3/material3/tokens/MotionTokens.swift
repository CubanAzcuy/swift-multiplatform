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
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatform

enum MotionTokens {
    static let DurationExtraLong1: Double = 700
    static let DurationExtraLong2: Double = 800
    static let DurationExtraLong3: Double = 900
    static let DurationExtraLong4: Double = 1000
    static let DurationLong1: Double = 450
    static let DurationLong2: Double = 500
    static let DurationLong3: Double = 550
    static let DurationLong4: Double = 600
    static let DurationMedium1: Double = 250
    static let DurationMedium2: Double = 300
    static let DurationMedium3: Double = 350
    static let DurationMedium4: Double = 400
    static let DurationShort1: Double = 50
    static let DurationShort2: Double = 100
    static let DurationShort3: Double = 150
    static let DurationShort4: Double = 200
    static var EasingEmphasizedCubicBezier: Easing { CubicBezierEasing(0.2, 0, 0, 1) }
    static var EasingEmphasizedAccelerateCubicBezier: Easing { CubicBezierEasing(0.3, 0, 0.8, 0.15) }
    static var EasingEmphasizedDecelerateCubicBezier: Easing { CubicBezierEasing(0.05, 0.7, 0.1, 1) }
    static var EasingLegacyCubicBezier: Easing { CubicBezierEasing(0.4, 0, 0.2, 1) }
    static var EasingLegacyAccelerateCubicBezier: Easing { CubicBezierEasing(0.4, 0, 1, 1) }
    static var EasingLegacyDecelerateCubicBezier: Easing { CubicBezierEasing(0, 0, 0.2, 1) }
    static var EasingLinearCubicBezier: Easing { CubicBezierEasing(0, 0, 1, 1) }
    static var EasingStandardCubicBezier: Easing { CubicBezierEasing(0.2, 0, 0, 1) }
    static var EasingStandardAccelerateCubicBezier: Easing { CubicBezierEasing(0.3, 0, 1, 1) }
    static var EasingStandardDecelerateCubicBezier: Easing { CubicBezierEasing(0, 0, 0, 1) }
}
#endif
