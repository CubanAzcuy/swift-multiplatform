/*
 * Copyright 2026 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; a struct, not a packed Long.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Two positions and two flags: a range of the text in the buffer, and whether it expands at its start (`flag1`) and end (`flag2`).
struct Interval: Equatable {
    var start: Int, end: Int
    var flag1: Bool, flag2: Bool
    init(_ start: Int, _ end: Int, _ flag1: Bool = false, _ flag2: Bool = false) {
        self.start = start; self.end = end; self.flag1 = flag1; self.flag2 = flag2
    }
    static let Invalid = Interval(Int.max, 0)

    func overlaps(_ start: Int, _ end: Int) -> Bool { intersect(start, end, self.start, self.end) }
}
#endif
