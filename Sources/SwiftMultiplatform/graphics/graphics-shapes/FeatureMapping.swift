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
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A feature and how far around the outline it is.
struct ProgressableFeature { let progress: Float, feature: PolygonFeature }

/// Which corner of one shape becomes which corner of the other.
func featureMapper(_ features1: [ProgressableFeature], _ features2: [ProgressableFeature]) -> DoubleMapper {
    let f1 = features1.filter { $0.feature.corner != nil }, f2 = features2.filter { $0.feature.corner != nil }
    let (m1, m2) = f1.count > f2.count ? (doMapping(f2, f1), f2) : (f1, doMapping(f1, f2))
    return DoubleMapper(zip(m1, m2).map { ($0.progress, $1.progress) })
}

private func featureDistSquared(_ a: PolygonFeature, _ b: PolygonFeature) -> Float {
    if let c = a.corner, let d = b.corner, c.convex != d.convex { return .greatestFiniteMagnitude }
    let dx = (a.cubics.first!.anchor0X + a.cubics.last!.anchor1X) / 2 - (b.cubics.first!.anchor0X + b.cubics.last!.anchor1X) / 2
    let dy = (a.cubics.first!.anchor0Y + a.cubics.last!.anchor1Y) / 2 - (b.cubics.first!.anchor0Y + b.cubics.last!.anchor1Y) / 2
    return dx * dx + dy * dy
}

/// For each of `f1` the closest of `f2`, going around once in order and leaving enough for the rest.
private func doMapping(_ f1: [ProgressableFeature], _ f2: [ProgressableFeature]) -> [ProgressableFeature] {
    /// The first of the smallest.
    func closest(_ r: ClosedRange<Int>, _ f: PolygonFeature) -> Int {
        var best = r.lowerBound, least = Float.infinity
        for i in r { let d = featureDistSquared(f, f2[i % f2.count].feature); if d < least { least = d; best = i } }
        return best
    }
    let m = f1.count, n = f2.count, ix = closest(0...(n - 1), f1[0].feature)
    var ret = [f2[ix]], lastPicked = ix
    for i in 1..<max(m, 1) {
        let end = ix - (m - i), last = end > lastPicked ? end : end + n
        let best = closest(lastPicked + 1...last, f1[i].feature)
        ret.append(f2[best % n]); lastPicked = best
    }
    return ret
}
#endif
