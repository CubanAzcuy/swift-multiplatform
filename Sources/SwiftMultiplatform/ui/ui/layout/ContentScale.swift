/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// androidx.compose.ui.layout.ContentScale / ScaleFactor.

public struct ScaleFactor: Equatable {
    public var scaleX: CGFloat
    public var scaleY: CGFloat
    public init(_ scaleX: CGFloat, _ scaleY: CGFloat) { self.scaleX = scaleX; self.scaleY = scaleY }
}

public extension CGSize {
    static func * (s: CGSize, f: ScaleFactor) -> CGSize { CGSize(width: s.width * f.scaleX, height: s.height * f.scaleY) }
}

/// Compose's ContentScale: how a source size is scaled into a destination size.
public struct ContentScale: Equatable {
    let name: String
    let compute: (CGSize, CGSize) -> ScaleFactor

    public init(name: String, computeScaleFactor: @escaping (_ srcSize: CGSize, _ dstSize: CGSize) -> ScaleFactor) {
        self.name = name; self.compute = computeScaleFactor
    }

    public func computeScaleFactor(_ srcSize: CGSize, _ dstSize: CGSize) -> ScaleFactor { compute(srcSize, dstSize) }

    private static func fillW(_ s: CGSize, _ d: CGSize) -> CGFloat { d.width / s.width }
    private static func fillH(_ s: CGSize, _ d: CGSize) -> CGFloat { d.height / s.height }

    /// Uniform scale to cover the destination (may crop).
    public static let crop = ContentScale(name: "Crop") { s, d in
        let k = max(fillW(s, d), fillH(s, d)); return ScaleFactor(k, k)
    }
    /// Uniform scale to fit inside the destination.
    public static let fit = ContentScale(name: "Fit") { s, d in
        let k = min(fillW(s, d), fillH(s, d)); return ScaleFactor(k, k)
    }
    public static let fillHeight = ContentScale(name: "FillHeight") { s, d in let k = fillH(s, d); return ScaleFactor(k, k) }
    public static let fillWidth = ContentScale(name: "FillWidth") { s, d in let k = fillW(s, d); return ScaleFactor(k, k) }
    /// Like fit, but never scales up.
    public static let inside = ContentScale(name: "Inside") { s, d in
        if s.width <= d.width, s.height <= d.height { return ScaleFactor(1, 1) }
        let k = min(fillW(s, d), fillH(s, d)); return ScaleFactor(k, k)
    }
    public static let none = ContentScale(name: "None") { _, _ in ScaleFactor(1, 1) }
    /// Non-uniform scale to exactly the destination.
    public static let fillBounds = ContentScale(name: "FillBounds") { s, d in ScaleFactor(fillW(s, d), fillH(s, d)) }
    /// Compose's `FixedScale(value)`.
    public static func fixedScale(_ value: CGFloat) -> ContentScale {
        ContentScale(name: "FixedScale(\(value))") { _, _ in ScaleFactor(value, value) }
    }

    public static let Crop = crop, Fit = fit, FillHeight = fillHeight, FillWidth = fillWidth, Inside = inside,
                      None = none, FillBounds = fillBounds

    public static func == (a: ContentScale, b: ContentScale) -> Bool { a.name == b.name }
}
#endif
