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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit) || os(Android) || os(Linux)
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif

public extension Set where Element == WindowSizeClass {
    func computeWindowSizeClass(widthDp: CGFloat, heightDp: CGFloat) -> WindowSizeClass {
        computeWindowSizeClass(widthDp: Int(widthDp), heightDp: Int(heightDp))
    }

    /// The breakpoint with the widest width that fits, then the tallest of that width.
    func computeWindowSizeClass(widthDp: Int, heightDp: Int) -> WindowSizeClass {
        var maxWidth = 0
        for bucket in self where bucket.minWidthDp <= widthDp && bucket.minWidthDp > maxWidth { maxWidth = bucket.minWidthDp }
        var match = WindowSizeClass(minWidthDp: 0, minHeightDp: 0)
        for bucket in self where bucket.minWidthDp == maxWidth && bucket.minHeightDp <= heightDp && match.minHeightDp <= bucket.minHeightDp {
            match = bucket
        }
        return match
    }

    func computeWindowSizeClassPreferHeight(widthDp: Int, heightDp: Int) -> WindowSizeClass {
        var maxHeight = 0
        for bucket in self where bucket.minHeightDp <= heightDp && bucket.minHeightDp > maxHeight { maxHeight = bucket.minHeightDp }
        var match = WindowSizeClass(minWidthDp: 0, minHeightDp: 0)
        for bucket in self where bucket.minHeightDp == maxHeight && bucket.minWidthDp <= widthDp && match.minWidthDp <= bucket.minWidthDp {
            match = bucket
        }
        return match
    }
}
#endif
