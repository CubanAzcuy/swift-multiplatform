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
// Modified for SwiftMultiplatform: translated to Swift; each value comes from the theme's motion scheme.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatform

/// The theme's springs, read while composing.
enum MotionSchemeKeyTokens {
    static var defaultSpatial: AnimationSpec { LocalMotionScheme.current.defaultSpatialSpec }
    static var fastSpatial: AnimationSpec { LocalMotionScheme.current.fastSpatialSpec }
    static var slowSpatial: AnimationSpec { LocalMotionScheme.current.slowSpatialSpec }
    static var defaultEffects: AnimationSpec { LocalMotionScheme.current.defaultEffectsSpec }
    static var fastEffects: AnimationSpec { LocalMotionScheme.current.fastEffectsSpec }
    static var slowEffects: AnimationSpec { LocalMotionScheme.current.slowEffectsSpec }
}
#endif
