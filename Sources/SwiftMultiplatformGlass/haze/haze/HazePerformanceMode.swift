// Copyright 2026, Christopher Banes and the Haze project contributors
// SPDX-License-Identifier: Apache-2.0

// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// How finely an effect is computed, 0...1. Less is faster.
public struct HazePerformanceMode: Equatable {
    public let qualityFraction: CGFloat
    public init(fixed qualityFraction: CGFloat) {
        precondition(qualityFraction >= 0 && qualityFraction <= 1, "qualityFraction needs to be in the range 0 <= x <= 1")
        self.qualityFraction = qualityFraction
    }
    public static let Balanced = HazePerformanceMode(fixed: 0.5)
    public static let Default = Balanced
    public static let Quality = HazePerformanceMode(fixed: 1)
    public static let Performance = HazePerformanceMode(fixed: 0)

    /// From a share of the pixels to a scale for both directions.
    func resolveBlurInputScale() -> CGFloat { (0.25 + (1 - 0.25) * qualityFraction).squareRoot() }
}

public let LocalHazePerformanceMode = compositionLocalOf { HazePerformanceMode.Default }
#endif
