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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// How much a width and a height are scaled.
public struct ScaleFactor: Equatable, CustomStringConvertible {
    public var scaleX: CGFloat
    public var scaleY: CGFloat
    public init(_ scaleX: CGFloat, _ scaleY: CGFloat) { self.scaleX = scaleX; self.scaleY = scaleY }

    public func copy(scaleX: CGFloat? = nil, scaleY: CGFloat? = nil) -> ScaleFactor { ScaleFactor(scaleX ?? self.scaleX, scaleY ?? self.scaleY) }
    public static func * (f: ScaleFactor, k: CGFloat) -> ScaleFactor { ScaleFactor(f.scaleX * k, f.scaleY * k) }
    public static func / (f: ScaleFactor, k: CGFloat) -> ScaleFactor { ScaleFactor(f.scaleX / k, f.scaleY / k) }
    /// Two unspecified factors are equal, as their packed values are in Compose.
    public static func == (a: ScaleFactor, b: ScaleFactor) -> Bool {
        (a.scaleX == b.scaleX || a.scaleX.isNaN && b.scaleX.isNaN) && (a.scaleY == b.scaleY || a.scaleY.isNaN && b.scaleY.isNaN)
    }
    public var description: String { "ScaleFactor(\(scaleX), \(scaleY))" }

    public static let Unspecified = ScaleFactor(.nan, .nan)
    public var isSpecified: Bool { !isUnspecified }
    public var isUnspecified: Bool { scaleX.isNaN && scaleY.isNaN }
    public func takeOrElse(_ block: () -> ScaleFactor) -> ScaleFactor { isSpecified ? self : block() }
}

public extension CGSize {
    static func * (s: CGSize, f: ScaleFactor) -> CGSize { CGSize(width: s.width * f.scaleX, height: s.height * f.scaleY) }
    static func * (f: ScaleFactor, s: CGSize) -> CGSize { s * f }
    static func / (s: CGSize, f: ScaleFactor) -> CGSize { CGSize(width: s.width / f.scaleX, height: s.height / f.scaleY) }
}

public func lerp(_ start: ScaleFactor, _ stop: ScaleFactor, _ fraction: CGFloat) -> ScaleFactor {
    ScaleFactor((1 - fraction) * start.scaleX + fraction * stop.scaleX, (1 - fraction) * start.scaleY + fraction * stop.scaleY)
}
#endif
