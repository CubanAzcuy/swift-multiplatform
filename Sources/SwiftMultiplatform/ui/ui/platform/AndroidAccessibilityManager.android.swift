/*
 * Copyright 2021 The Android Open Source Project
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
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Android's `getRecommendedTimeoutMillis(timeout, flags)`; set by the calls between Swift and Kotlin.
nonisolated(unsafe) var askRecommendedTimeout: (Int32, Int32) -> Int32 = { t, _ in t }
private let flagContentIcons: Int32 = 1, flagContentText: Int32 = 2, flagContentControls: Int32 = 4

func recommendedTimeout(_ originalTimeoutMillis: Int64, icons: Bool, text: Bool, controls: Bool) -> Int64 {
    if originalTimeoutMillis >= Int64(Int32.max) { return originalTimeoutMillis }
    var flags: Int32 = 0
    if icons { flags |= flagContentIcons }
    if text { flags |= flagContentText }
    if controls { flags |= flagContentControls }
    let recommended = askRecommendedTimeout(Int32(originalTimeoutMillis), flags)
    return recommended == .max ? .max : Int64(recommended)
}
#endif
