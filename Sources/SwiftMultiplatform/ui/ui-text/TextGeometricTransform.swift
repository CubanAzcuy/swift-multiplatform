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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's TextGeometricTransform: letters stretched by `scaleX` and sheared by `skewX` (negative leans to the right, as
/// Android's Paint.textSkewX).
public struct TextGeometricTransform: Hashable, CustomStringConvertible {
    public var scaleX: CGFloat
    public var skewX: CGFloat
    public init(scaleX: CGFloat = 1, skewX: CGFloat = 0) { self.scaleX = scaleX; self.skewX = skewX }
    static let None = TextGeometricTransform()
    public func copy(scaleX: CGFloat? = nil, skewX: CGFloat? = nil) -> TextGeometricTransform {
        TextGeometricTransform(scaleX: scaleX ?? self.scaleX, skewX: skewX ?? self.skewX)
    }
    public var description: String { "TextGeometricTransform(scaleX=\(scaleX), skewX=\(skewX))" }
}

public func lerp(_ start: TextGeometricTransform, _ stop: TextGeometricTransform, _ fraction: Float) -> TextGeometricTransform {
    let f = CGFloat(fraction)
    return TextGeometricTransform(scaleX: start.scaleX + (stop.scaleX - start.scaleX) * f, skewX: start.skewX + (stop.skewX - start.skewX) * f)
}
#endif
