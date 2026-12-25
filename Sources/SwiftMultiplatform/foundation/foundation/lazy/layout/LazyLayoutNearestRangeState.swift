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
// Modified for SwiftMultiplatform: translated to Swift: the calculation alone. Our layouts look keys up while measuring, where there is nothing to recompose.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// The items around the first visible one whose keys are looked at first. It moves in steps, so that scrolling a little keeps it.
func calculateNearestItemsRange(_ firstVisibleItem: Int, slidingWindowSize: Int = 30, extraItemCount: Int = 100) -> Range<Int> {
    let start = slidingWindowSize * (firstVisibleItem / slidingWindowSize)
    return max(start - extraItemCount, 0)..<(start + slidingWindowSize + extraItemCount)
}
#endif
