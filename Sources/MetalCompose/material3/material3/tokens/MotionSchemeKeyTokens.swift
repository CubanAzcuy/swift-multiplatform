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
// Modified for MetalCompose: translated to Swift; the values are the standard scheme's.
#if os(Android)
import ComposeFoundation

/// The theme's springs. Spatial ones may overshoot a little, effects (colours, transparency) never do.
enum MotionSchemeKeyTokens {
    typealias T = StandardMotionTokens
    static let defaultSpatial = AnimationSpec.spring(dampingRatio: T.springDefaultSpatialDamping, stiffness: T.springDefaultSpatialStiffness)
    static let fastSpatial = AnimationSpec.spring(dampingRatio: T.springFastSpatialDamping, stiffness: T.springFastSpatialStiffness)
    static let slowSpatial = AnimationSpec.spring(dampingRatio: T.springSlowSpatialDamping, stiffness: T.springSlowSpatialStiffness)
    static let defaultEffects = AnimationSpec.spring(dampingRatio: T.springDefaultEffectsDamping, stiffness: T.springDefaultEffectsStiffness)
    static let fastEffects = AnimationSpec.spring(dampingRatio: T.springFastEffectsDamping, stiffness: T.springFastEffectsStiffness)
    static let slowEffects = AnimationSpec.spring(dampingRatio: T.springSlowEffectsDamping, stiffness: T.springSlowEffectsStiffness)
}
#endif
