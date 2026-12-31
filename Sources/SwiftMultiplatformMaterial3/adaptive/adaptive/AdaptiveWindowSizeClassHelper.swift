/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: WindowSizeClassHelper.kt, renamed since the module has another file of that name.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif

enum DpWidthSizeClasses {
    static let Compact: Dp = 0
    static let Medium = Dp(WindowSizeClass.WIDTH_DP_MEDIUM_LOWER_BOUND)
    static let Expanded = Dp(WindowSizeClass.WIDTH_DP_EXPANDED_LOWER_BOUND)
    static let Large = Dp(WindowSizeClass.WIDTH_DP_LARGE_LOWER_BOUND)
    static let ExtraLarge = Dp(WindowSizeClass.WIDTH_DP_EXTRA_LARGE_LOWER_BOUND)
    static let Default: [Dp] = [Compact, Medium, Expanded]
    static let DefaultV2: [Dp] = [Compact, Medium, Expanded, Large, ExtraLarge]
}

enum DpHeightSizeClasses {
    static let Compact: Dp = 0
    static let Medium = Dp(WindowSizeClass.HEIGHT_DP_MEDIUM_LOWER_BOUND)
    static let Expanded = Dp(WindowSizeClass.HEIGHT_DP_EXPANDED_LOWER_BOUND)
    static let Default: [Dp] = [Compact, Medium, Expanded]
}

extension WindowSizeClass {
    static func computeFromDpSize(_ windowSize: DpSize, supportedWidthSizeClasses: [Dp] = DpWidthSizeClasses.Default,
                                  supportedHeightSizeClasses: [Dp] = DpHeightSizeClasses.Default) -> WindowSizeClass {
        WindowSizeClass(minWidthDp: Int(supportedWidthSizeClasses.filter { windowSize.width >= $0 }.max() ?? 0),
                        minHeightDp: Int(supportedHeightSizeClasses.filter { windowSize.height >= $0 }.max() ?? 0))
    }
    static func computeFromDpSizeV2(_ windowSize: DpSize) -> WindowSizeClass {
        computeFromDpSize(windowSize, supportedWidthSizeClasses: DpWidthSizeClasses.DefaultV2)
    }
    var minWidth: Dp { Dp(minWidthDp) }
    var minHeight: Dp { Dp(minHeightDp) }
}
#endif
