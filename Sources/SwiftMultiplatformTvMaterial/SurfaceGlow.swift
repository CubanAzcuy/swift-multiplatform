/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. A drop shadow of the shape: Android blurs setShadowLayer's shadow and BlurMaskFilter's alike. Without a glow there is nothing to draw, and no node.
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

extension Modifier {
    __consuming func tvSurfaceGlow(shape: Shape, glow: Glow) -> Modifier {
        guard glow.elevation > 0 else { return self }
        return dropShadow(shape, GraphicsShadow(radius: glow.elevation, color: calculateSurfaceColorAtElevation(color: glow.elevationColor, elevation: glow.elevation)))
    }
}
#endif
