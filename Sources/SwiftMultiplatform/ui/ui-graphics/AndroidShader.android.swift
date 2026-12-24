/*
 * Copyright 2019 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. ImageShader only, as a Brush. The picture starts at the top left of the
// shape that is filled (Compose: of the drawing's own coordinates); a pixel of it covers 1 / `density` dp.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation

/// Compose's ImageShader, ready to fill with: `ShaderBrush(ImageShader(image, .repeated, .repeated))`.
public func ImageShader(_ image: ImageBitmap, _ tileModeX: TileMode = .clamp, _ tileModeY: TileMode = .clamp) -> Brush {
    var b = Brush(kind: .image, start: Color(1, 1, 1), end: Color(1, 1, 1), from: .zero, to: .zero, tileMode: tileModeX)
    b.image = image
    b.tileModeY = tileModeY
    return b
}
public func ShaderBrush(_ shader: Brush) -> Brush { shader }
#endif
