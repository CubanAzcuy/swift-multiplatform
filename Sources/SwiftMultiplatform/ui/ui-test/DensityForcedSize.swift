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
// Modified for SwiftMultiplatform: translated to Swift; layout is in points here, so a size that does not fit is drawn scaled down (a layer), where Compose lowers the density.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif
import SwiftMultiplatformRuntime

/// How much the content of a `DensityForcedSize` is scaled down; a test's sizes and positions are divided by it.
final class ForcedSizeScale { var value: CGFloat = 1 }
let LocalForcedSizeScale = staticCompositionLocalOf { ForcedSizeScale() }

/// Lays `content` out at `size`, also where there is less room: then all of it is drawn smaller.
func DensityForcedSize(_ size: CGSize, modifier: Modifier = .empty, content: @escaping () -> Void) {
    let scale = remember { ForcedSizeScale() }
    Layout(modifier, content: {
        CompositionLocalProvider(LocalForcedSizeScale.provides(scale)) { content() }
    }) { measurables, constraints in
        let requiredWidth = max(constraints.maxWidth, size.width), requiredHeight = max(constraints.maxHeight, size.height)
        func fit(_ available: CGFloat, _ required: CGFloat) -> CGFloat { available.isFinite && required > 0 ? available / required : 1 }
        let factor = min(fit(constraints.maxWidth, requiredWidth), fit(constraints.maxHeight, requiredHeight))
        scale.value = factor
        let placeables = measurables.map { $0.measure(.fixed(width: size.width, height: size.height)) }
        return layout(size.width * factor, size.height * factor) { _ in
            for p in placeables {
                if factor == 1 {
                    p.place(x: 0, y: 0)
                } else {
                    p.placeWithLayer(x: 0, y: 0) { $0.scaleX = factor; $0.scaleY = factor; $0.transformOrigin = TransformOrigin(0, 0) }
                }
            }
        }
    }
}
#endif
