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
// Modified for SwiftMultiplatform: translated to Swift, all values.
#if os(Android) || os(Linux)
import SwiftMultiplatform
enum ExpressiveMotionTokens {
    static let springDefaultSpatialDamping: Float = 0.8
    static let springDefaultSpatialStiffness: Float = 380.0
    static let springDefaultEffectsDamping: Float = 1.0
    static let springDefaultEffectsStiffness: Float = 1600.0
    static let springFastSpatialDamping: Float = 0.6
    static let springFastSpatialStiffness: Float = 800.0
    static let springFastEffectsDamping: Float = 1.0
    static let springFastEffectsStiffness: Float = 3800.0
    static let springSlowSpatialDamping: Float = 0.8
    static let springSlowSpatialStiffness: Float = 200.0
    static let springSlowEffectsDamping: Float = 1.0
    static let springSlowEffectsStiffness: Float = 800.0
}
#endif
