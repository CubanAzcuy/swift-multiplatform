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
// Modified for SwiftMultiplatform: translated to Swift. Units are points at the given `density`, as in every DrawScope here.
// `Canvas(image)` is Android's and Linux's: every command is drawn into the bitmap at once, on the main thread.
#if canImport(UIKit) || os(Android) || os(Linux)
#if canImport(UIKit)
import UIKit
import Metal
#else
import SwiftMultiplatformFoundation
#endif

#if os(Android) || os(Linux)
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

#endif

/// Compose's CanvasDrawScope: a DrawScope for any canvas.
public final class CanvasDrawScope: DrawScope {
    /// What it draws into between two `draw` calls: nothing shows.
    #if os(Android) || os(Linux)
    private static let nowhere = Recorder(atlas: GlyphAtlas(), scale: PixelGrid.scale)
    #else
    private static let nowhere = Recorder(atlas: GlyphAtlas(device: MTLCreateSystemDefaultDevice()!, pageSize: 4), scale: PixelGrid.scale)
    #endif
    public init() { super.init(recorder: CanvasDrawScope.nowhere, origin: .zero, size: .zero) }

    public func draw(_ density: Density, _ layoutDirection: LayoutDirection, _ canvas: GraphicsCanvas, _ size: CGSize,
                     _ block: (DrawScope) -> Void) {
        let r = canvas.scope.recorder, at = canvas.scope.origin, before = r.transform
        let was = (recorder, origin, self.size, ownDensity, ownDirection, canvasState)
        // The canvas draws `canvas.density` pixels a point; the caller wants `density.density`.
        #if os(Android) || os(Linux)
        let k = density.density / (PixelGrid.scale * canvas.baseScale)
        #else
        let k = density.density / r.scale
        #endif
        canvas.save()      // as Compose: a clip or a transform the block leaves does not stay on the canvas
        r.transform = CGAffineTransform(translationX: -at.x, y: -at.y).concatenating(CGAffineTransform(scaleX: k, y: k))
            .concatenating(CGAffineTransform(translationX: at.x, y: at.y)).concatenating(before)
        recorder = r; origin = at; self.size = size; ownDensity = density.density; ownDirection = layoutDirection; canvasState = nil
        block(self)
        if let canvasState { GraphicsCanvas(self, canvasState).finish() }   // saves left open end here
        canvas.restore()
        r.transform = before
        (recorder, origin, self.size, ownDensity, ownDirection, canvasState) = was
    }
}
#endif
