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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit) || os(Android) || os(Linux)

/// The intervals of items a lazy layout is asked to keep composed beyond its bounds.
final class LazyLayoutBeyondBoundsInfo {
    final class Interval {
        let start: Int, end: Int
        init(_ start: Int, _ end: Int) {
            precondition(start >= 0, "negative start index")
            precondition(end >= start, "end index greater than start")
            self.start = start; self.end = end
        }
    }
    private var beyondBoundsItems: [Interval] = []

    func addInterval(_ start: Int, _ end: Int) -> Interval {
        let i = Interval(start, end)
        beyondBoundsItems.append(i)
        return i
    }
    func removeInterval(_ interval: Interval) { beyondBoundsItems.removeAll { $0 === interval } }
    func hasIntervals() -> Bool { !beyondBoundsItems.isEmpty }
    var start: Int { beyondBoundsItems.map(\.start).min()! }
    var end: Int { beyondBoundsItems.map(\.end).max()! }
}
#endif
