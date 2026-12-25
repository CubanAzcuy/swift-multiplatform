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
// Modified for SwiftMultiplatform: translated to Swift: a Shader is a Brush whose places are those of the drawing. a transform is the brush's own `transform`.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's `Shader`: here the Brush itself, so one goes wherever a brush or `Paint.shader` does.
public typealias Shader = Brush

private func shaderStops(_ colors: [Color], _ colorStops: [Float]?) -> [ColorStop] {
    if let colorStops {
        precondition(colors.count == colorStops.count, "colors and colorStops arguments must have equal length.")
        return zip(colorStops, colors).map { ColorStop($0.0, $0.1) }
    }
    precondition(colors.count >= 2, "colors must have length of at least 2 if colorStops is omitted.")
    return colors.enumerated().map { ColorStop(Float($0.offset) / Float(colors.count - 1), $0.element) }
}
private func gradientShader(_ kind: Brush.Kind, _ stops: [ColorStop], _ from: CGPoint, _ to: SIMD2<Float>, _ tileMode: TileMode) -> Shader {
    var b = Brush(kind: kind, start: stops.first!.color, end: stops.last!.color, from: SIMD2(Float(from.x), Float(from.y)), to: to,
                  stops: stops, tileMode: tileMode)
    b.absolute = true; b.open = true      // places of the drawing, so they move with its insets
    return b
}

public func LinearGradientShader(from: CGPoint, to: CGPoint, colors: [Color], colorStops: [Float]? = nil, tileMode: TileMode = .clamp) -> Shader {
    gradientShader(.linear, shaderStops(colors, colorStops), from, SIMD2(Float(to.x), Float(to.y)), tileMode)
}
public func RadialGradientShader(center: CGPoint, radius: CGFloat, colors: [Color], colorStops: [Float]? = nil,
                                 tileMode: TileMode = .clamp) -> Shader {
    gradientShader(.radial, shaderStops(colors, colorStops), center, SIMD2(Float(radius), 0), tileMode)
}
public func SweepGradientShader(center: CGPoint, colors: [Color], colorStops: [Float]? = nil) -> Shader {
    gradientShader(.sweep, shaderStops(colors, colorStops), center, .zero, .clamp)
}
/// Compose's `CompositeShader(dst, src, blendMode)`.
public func CompositeShader(_ dst: Shader, _ src: Shader, _ blendMode: BlendMode) -> Shader { Brush.composite(dst, src, blendMode) }

/// Compose's ImageShader: `ShaderBrush(ImageShader(image, .repeated, .repeated))`. The picture starts at the top left of the
/// drawing; a pixel of it covers 1 / `density` points.
public func ImageShader(_ image: ImageBitmap, _ tileModeX: TileMode = .clamp, _ tileModeY: TileMode = .clamp) -> Shader {
    var b = Brush(kind: .image, start: Color(1, 1, 1), end: Color(1, 1, 1), from: .zero, to: .zero, tileMode: tileModeX)
    b.image = image
    b.tileModeY = tileModeY
    b.open = true
    return b
}

/// Compose's `ShaderBrush(shader)`.
public func ShaderBrush(_ shader: Shader) -> Brush { shader }
#endif
