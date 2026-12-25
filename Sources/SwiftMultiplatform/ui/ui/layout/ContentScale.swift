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

// androidx.compose.ui.layout.ContentScale.

/// Compose's ContentScale: how a source size is scaled into a destination size.
public struct ContentScale: Equatable {
    /// Ours are equal by name, `FixedScale` by its value, and one of your own only to itself, as objects are in Kotlin.
    private enum Identity: Equatable { case named(String), fixed(CGFloat), own(ObjectIdentifier) }
    private final class Own {}
    private let identity: Identity
    private let own: Own?
    let name: String
    let compute: (CGSize, CGSize) -> ScaleFactor

    public init(name: String, computeScaleFactor: @escaping (_ srcSize: CGSize, _ dstSize: CGSize) -> ScaleFactor) {
        let own = Own()
        self.name = name; self.compute = computeScaleFactor; self.own = own; identity = .own(ObjectIdentifier(own))
    }
    private init(_ name: String, _ identity: Identity? = nil, _ compute: @escaping (CGSize, CGSize) -> ScaleFactor) {
        self.name = name; self.compute = compute; own = nil; self.identity = identity ?? .named(name)
    }

    public func computeScaleFactor(_ srcSize: CGSize, _ dstSize: CGSize) -> ScaleFactor { compute(srcSize, dstSize) }

    private static func fillW(_ s: CGSize, _ d: CGSize) -> CGFloat { d.width / s.width }
    private static func fillH(_ s: CGSize, _ d: CGSize) -> CGFloat { d.height / s.height }

    /// Uniform scale to cover the destination (may crop).
    public static let crop = ContentScale("Crop") { s, d in
        let k = max(fillW(s, d), fillH(s, d)); return ScaleFactor(k, k)
    }
    /// Uniform scale to fit inside the destination.
    public static let fit = ContentScale("Fit") { s, d in
        let k = min(fillW(s, d), fillH(s, d)); return ScaleFactor(k, k)
    }
    public static let fillHeight = ContentScale("FillHeight") { s, d in let k = fillH(s, d); return ScaleFactor(k, k) }
    public static let fillWidth = ContentScale("FillWidth") { s, d in let k = fillW(s, d); return ScaleFactor(k, k) }
    /// Like fit, but never scales up.
    public static let inside = ContentScale("Inside") { s, d in
        if s.width <= d.width, s.height <= d.height { return ScaleFactor(1, 1) }
        let k = min(fillW(s, d), fillH(s, d)); return ScaleFactor(k, k)
    }
    public static let none = ContentScale("None", .fixed(1)) { _, _ in ScaleFactor(1, 1) }
    /// Non-uniform scale to exactly the destination.
    public static let fillBounds = ContentScale("FillBounds") { s, d in ScaleFactor(fillW(s, d), fillH(s, d)) }
    /// Compose's `FixedScale(value)`.
    public static func fixedScale(_ value: CGFloat) -> ContentScale {
        ContentScale("FixedScale(\(value))", .fixed(value)) { _, _ in ScaleFactor(value, value) }
    }

    public static let Crop = crop, Fit = fit, FillHeight = fillHeight, FillWidth = fillWidth, Inside = inside,
                      None = none, FillBounds = fillBounds

    public static func == (a: ContentScale, b: ContentScale) -> Bool { a.identity == b.identity }
}
#endif
