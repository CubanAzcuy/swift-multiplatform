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
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Whether the device has `android.software.leanback`; from the host before the first composition.
var androidIsTelevision = false

struct PivotBringIntoViewSpec: BringIntoViewSpec {
    let parentFraction: CGFloat = 0.3, childFraction: CGFloat = 0
    func calculateScrollDistance(offset: CGFloat, size: CGFloat, containerSize: CGFloat) -> CGFloat {
        let size = abs(size), initial = parentFraction * containerSize - childFraction * size
        // An item that fits in the container, but not below the pivot, ends at the container's end.
        let target = size <= containerSize && containerSize - initial < size ? containerSize - size : initial
        return offset - target
    }
}
#endif
