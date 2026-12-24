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
// Modified for SwiftMultiplatform: androidx.window.core.layout from window-core 1.5.1 in Swift. The deprecated width and height classes are left
// out: material3-window-size-class has the types of those names.
#if canImport(UIKit) || os(Android) || os(Linux)
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif

/// The breakpoints a window falls into, in dp.
public struct WindowSizeClass: Hashable, CustomStringConvertible {
    public let minWidthDp: Int
    public let minHeightDp: Int

    public init(minWidthDp: Int, minHeightDp: Int) {
        precondition(minWidthDp >= 0, "Expected minWidthDp to be at least 0, minWidthDp: \(minWidthDp).")
        precondition(minHeightDp >= 0, "Expected minHeightDp to be at least 0, minHeightDp: \(minHeightDp).")
        self.minWidthDp = minWidthDp; self.minHeightDp = minHeightDp
    }
    public init(widthDp: CGFloat, heightDp: CGFloat) { self.init(minWidthDp: Int(widthDp), minHeightDp: Int(heightDp)) }

    public func isWidthAtLeastBreakpoint(_ widthDpBreakpoint: Int) -> Bool { minWidthDp >= widthDpBreakpoint }
    public func isHeightAtLeastBreakpoint(_ heightDpBreakpoint: Int) -> Bool { minHeightDp >= heightDpBreakpoint }
    public func isAtLeastBreakpoint(widthDpBreakpoint: Int, heightDpBreakpoint: Int) -> Bool {
        isWidthAtLeastBreakpoint(widthDpBreakpoint) && isHeightAtLeastBreakpoint(heightDpBreakpoint)
    }

    public var description: String { "WindowSizeClass(minWidthDp=\(minWidthDp), minHeightDp=\(minHeightDp))" }

    public static let WIDTH_DP_MEDIUM_LOWER_BOUND = 600
    public static let WIDTH_DP_EXPANDED_LOWER_BOUND = 840
    public static let WIDTH_DP_LARGE_LOWER_BOUND = 1200
    public static let WIDTH_DP_EXTRA_LARGE_LOWER_BOUND = 1600
    public static let HEIGHT_DP_MEDIUM_LOWER_BOUND = 480
    public static let HEIGHT_DP_EXPANDED_LOWER_BOUND = 900

    private static let widthBreakpointsV1 = [0, WIDTH_DP_MEDIUM_LOWER_BOUND, WIDTH_DP_EXPANDED_LOWER_BOUND]
    private static let widthBreakpointsV2 = widthBreakpointsV1 + [WIDTH_DP_LARGE_LOWER_BOUND, WIDTH_DP_EXTRA_LARGE_LOWER_BOUND]
    private static let heightBreakpointsV1 = [0, HEIGHT_DP_MEDIUM_LOWER_BOUND, HEIGHT_DP_EXPANDED_LOWER_BOUND]

    private static func createBreakpointSet(_ widths: [Int], _ heights: [Int]) -> Set<WindowSizeClass> {
        Set(widths.flatMap { w in heights.map { h in WindowSizeClass(minWidthDp: w, minHeightDp: h) } })
    }

    public static let BREAKPOINTS_V1 = createBreakpointSet(widthBreakpointsV1, heightBreakpointsV1)
    public static let BREAKPOINTS_V2 = createBreakpointSet(widthBreakpointsV2, heightBreakpointsV1)
}
#endif
