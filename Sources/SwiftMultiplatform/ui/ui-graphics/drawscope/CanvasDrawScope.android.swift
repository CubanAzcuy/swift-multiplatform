/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. `draw` only, and `Canvas(image)`: every command is drawn into the bitmap
// at once, on the main thread. Units are dp at the picture's `density`, as in every DrawScope here.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation

/// Kotlin's Bridge.drawImage: a frame list's commands drawn into a bitmap. Set in ComposeView.jni.android.swift.
var androidDrawIntoBitmap: ((Int32, [Int32]) -> Void)!

/// Compose's `Canvas(image)`: a canvas that draws into `image`.
public func Canvas(_ image: ImageBitmap) -> GraphicsCanvas {
    let r = Recorder(atlas: GlyphAtlas(), scale: PixelGrid.scale), k = image.density / PixelGrid.scale
    r.transform = CGAffineTransform(scaleX: k, y: k)
    r.sink = { [image] words in androidDrawIntoBitmap(image.id, words) }
    return GraphicsCanvas(DrawScope(recorder: r, origin: .zero,
                                    size: CGSize(width: CGFloat(image.width) / image.density, height: CGFloat(image.height) / image.density)))
}

/// Compose's CanvasDrawScope: a DrawScope for any canvas.
public final class CanvasDrawScope {
    public init() {}
    public func draw(_ density: Density, _ layoutDirection: LayoutDirection, _ canvas: GraphicsCanvas, _ size: CGSize,
                     _ block: (DrawScope) -> Void) {
        let r = canvas.scope.recorder, before = r.transform
        // The canvas draws `canvas.density` pixels a dp; the caller wants `density.density`.
        let k = density.density / (PixelGrid.scale * canvas.baseScale)
        r.transform = CGAffineTransform(scaleX: k, y: k).concatenating(before)
        let given = (r.givenDensity, r.givenDirection)
        r.givenDensity = density.density; r.givenDirection = layoutDirection
        block(DrawScope(recorder: r, origin: .zero, size: size))
        r.transform = before
        (r.givenDensity, r.givenDirection) = given
    }
}
#endif
