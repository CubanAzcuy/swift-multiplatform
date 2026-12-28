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
 *
 * Modified for SwiftMultiplatform: translated to Swift; the path of LegacyVelocityPathFinder, for our velocity tracker.
 */
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif

/// Where a finger is at a time, so that it leaves at `endVelocity`: it waits at the start, then goes faster and faster (or slower and slower) along a parabola.
struct VelocityPathFinder {
    let startPosition: CGPoint, endPosition: CGPoint, endVelocity: CGFloat, durationMillis: Int64
    static let horizonMilliseconds: Int64 = 100

    static func calculateDefaultDuration(_ start: CGPoint, _ end: CGPoint, _ endVelocity: CGFloat) -> Int64 {
        precondition(endVelocity >= 0, "Velocity cannot be \(endVelocity), it must be positive")
        precondition(start != end || endVelocity == 0, "When start == end; velocity cannot be \(endVelocity), it must be 0")
        let distance = hypot(end.x - start.x, end.y - start.y), duration = 2 / endVelocity * distance * 1000
        if duration.isNaN || duration > CGFloat(horizonMilliseconds) { return 200 }
        precondition(duration.rounded(.down) >= 40, "No swipe of \(distance) points ends with \(endVelocity) points/s: a lower velocity or a longer way")
        return Int64(duration)
    }

    func calculateOffsetForTime(_ time: Int64) -> CGPoint {
        let theta = atan2(endPosition.y - startPosition.y, endPosition.x - startPosition.x)
        return CGPoint(x: along(cos(theta) * endVelocity / 1000, startPosition.x, endPosition.x, time),
                       y: along(sin(theta) * endVelocity / 1000, startPosition.y, endPosition.y, time))
    }
    private func along(_ velocity: CGFloat, _ start: CGFloat, _ end: CGFloat, _ time: Int64) -> CGFloat {
        let whole = CGFloat(durationMillis), d = start == end ? whole : min(whole, 2 / velocity * (end - start)), t = CGFloat(time)
        precondition(d >= CGFloat(min(durationMillis, Self.horizonMilliseconds)), "No swipe from \(startPosition) to \(endPosition) in \(durationMillis) ms ends with \(endVelocity) points/s")
        if t < whole - d { return start }
        let a = (start + velocity * d - end) / (d * d)
        return a * (t - whole) * (t - whole) + velocity * (t - whole) + end
    }
}
#endif
