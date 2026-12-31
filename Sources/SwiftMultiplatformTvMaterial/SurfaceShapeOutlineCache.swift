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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// The outline of a shape, made again when what it depends on changes.
final class SurfaceShapeOutlineCache {
    private var shape = Shape.rectangle, size = CGSize.zero, layoutDirection = LayoutDirection.ltr
    private var outline: Outline?
    func updatedOutline(shape: Shape, size: CGSize, layoutDirection: LayoutDirection) -> Outline {
        if let outline, shape == self.shape, size == self.size, layoutDirection == self.layoutDirection { return outline }
        self.shape = shape; self.size = size; self.layoutDirection = layoutDirection
        let o = shape.createOutline(size: size, layoutDirection: layoutDirection)
        outline = o
        return o
    }
}
#endif
