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
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// The springs the theme's components move with. Spatial ones move and resize things and may overshoot; effects ones
/// are for colours and transparency and never do.
public struct MotionScheme: Equatable {
    public var defaultSpatialSpec, fastSpatialSpec, slowSpatialSpec, defaultEffectsSpec, fastEffectsSpec, slowEffectsSpec: AnimationSpec
    public init(defaultSpatialSpec: AnimationSpec, fastSpatialSpec: AnimationSpec, slowSpatialSpec: AnimationSpec,
                defaultEffectsSpec: AnimationSpec, fastEffectsSpec: AnimationSpec, slowEffectsSpec: AnimationSpec) {
        self.defaultSpatialSpec = defaultSpatialSpec; self.fastSpatialSpec = fastSpatialSpec; self.slowSpatialSpec = slowSpatialSpec
        self.defaultEffectsSpec = defaultEffectsSpec; self.fastEffectsSpec = fastEffectsSpec; self.slowEffectsSpec = slowEffectsSpec
    }

    /// For everyday apps: hardly any bounce.
    public static func standard() -> MotionScheme { standardScheme }
    /// Material's recommendation for what should stand out: things overshoot and settle.
    public static func expressive() -> MotionScheme { expressiveScheme }

    private static let standardScheme = MotionScheme(
        defaultSpatialSpec: .spring(dampingRatio: StandardMotionTokens.springDefaultSpatialDamping, stiffness: StandardMotionTokens.springDefaultSpatialStiffness),
        fastSpatialSpec: .spring(dampingRatio: StandardMotionTokens.springFastSpatialDamping, stiffness: StandardMotionTokens.springFastSpatialStiffness),
        slowSpatialSpec: .spring(dampingRatio: StandardMotionTokens.springSlowSpatialDamping, stiffness: StandardMotionTokens.springSlowSpatialStiffness),
        defaultEffectsSpec: .spring(dampingRatio: StandardMotionTokens.springDefaultEffectsDamping, stiffness: StandardMotionTokens.springDefaultEffectsStiffness),
        fastEffectsSpec: .spring(dampingRatio: StandardMotionTokens.springFastEffectsDamping, stiffness: StandardMotionTokens.springFastEffectsStiffness),
        slowEffectsSpec: .spring(dampingRatio: StandardMotionTokens.springSlowEffectsDamping, stiffness: StandardMotionTokens.springSlowEffectsStiffness))
    private static let expressiveScheme = MotionScheme(
        defaultSpatialSpec: .spring(dampingRatio: ExpressiveMotionTokens.springDefaultSpatialDamping, stiffness: ExpressiveMotionTokens.springDefaultSpatialStiffness),
        fastSpatialSpec: .spring(dampingRatio: ExpressiveMotionTokens.springFastSpatialDamping, stiffness: ExpressiveMotionTokens.springFastSpatialStiffness),
        slowSpatialSpec: .spring(dampingRatio: ExpressiveMotionTokens.springSlowSpatialDamping, stiffness: ExpressiveMotionTokens.springSlowSpatialStiffness),
        defaultEffectsSpec: .spring(dampingRatio: ExpressiveMotionTokens.springDefaultEffectsDamping, stiffness: ExpressiveMotionTokens.springDefaultEffectsStiffness),
        fastEffectsSpec: .spring(dampingRatio: ExpressiveMotionTokens.springFastEffectsDamping, stiffness: ExpressiveMotionTokens.springFastEffectsStiffness),
        slowEffectsSpec: .spring(dampingRatio: ExpressiveMotionTokens.springSlowEffectsDamping, stiffness: ExpressiveMotionTokens.springSlowEffectsStiffness))
}

let LocalMotionScheme = staticCompositionLocalOf { MotionScheme.standard() }
#endif
