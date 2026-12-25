/*
 * Copyright 2022 The Android Open Source Project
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

/// Turns one polygon into another: the outlines are cut into matching curves once, after that any point in between is cheap.
public final class Morph {
    private let start, end: RoundedPolygon
    let morphMatch: [(Cubic, Cubic)]
    public init(_ start: RoundedPolygon, _ end: RoundedPolygon) { self.start = start; self.end = end; morphMatch = Morph.match(start, end) }

    /// The outline at `progress`: 0 is the start shape, 1 the end shape, and beyond both for springs.
    public func asCubics(_ progress: Float) -> [Cubic] {
        var out = morphMatch.map { Cubic.interpolate($0.0, $0.1, progress) }
        if let first = out.first { out[out.count - 1].points[6] = first.anchor0X; out[out.count - 1].points[7] = first.anchor0Y }     // closes exactly
        return out
    }

    static func match(_ p1: RoundedPolygon, _ p2: RoundedPolygon) -> [(Cubic, Cubic)] {
        let m1 = MeasuredPolygon(p1), m2 = MeasuredPolygon(p2), mapper = featureMapper(m1.features, m2.features), cut = mapper.map(0)
        let bs1 = m1.cubics, bs2 = m2.cutAndShift(cut).cubics
        var ret: [(Cubic, Cubic)] = [], i1 = 1, i2 = 1
        func get(_ a: [MeasuredPolygon.MeasuredCubic], _ i: Int) -> MeasuredPolygon.MeasuredCubic? { i < a.count ? a[i] : nil }
        var b1 = get(bs1, 0), b2 = get(bs2, 0)
        while let c1 = b1, let c2 = b2 {
            // Cut whichever goes further where the other one ends.
            let e1 = i1 == bs1.count ? 1 : c1.endOutlineProgress
            let e2 = i2 == bs2.count ? 1 : mapper.mapBack(positiveModulo(c2.endOutlineProgress + cut, 1))
            let e = min(e1, e2), seg1, seg2: MeasuredPolygon.MeasuredCubic
            if e1 > e + PolygonAngleEpsilon { let r = c1.cutAtProgress(e); seg1 = r.0; b1 = r.1 } else { seg1 = c1; b1 = get(bs1, i1); i1 += 1 }
            if e2 > e + PolygonAngleEpsilon { let r = c2.cutAtProgress(positiveModulo(mapper.map(e) - cut, 1)); seg2 = r.0; b2 = r.1 } else { seg2 = c2; b2 = get(bs2, i2); i2 += 1 }
            ret.append((seg1.cubic, seg2.cubic))
        }
        precondition(b1 == nil && b2 == nil, "Expected both Polygon's Cubic to be fully matched")
        return ret
    }
}

extension Morph {
    /// The shape on its way from one to the other, as graphics-shapes' `toPath` on Android.
    public func toPath(progress: Float, path: Path = Path()) -> Path {
        path.rewind()
        let cubics = asCubics(progress)
        guard let first = cubics.first else { return path }
        path.moveTo(CGFloat(first.anchor0X), CGFloat(first.anchor0Y))
        for c in cubics { path.cubicTo(CGFloat(c.control0X), CGFloat(c.control0Y), CGFloat(c.control1X), CGFloat(c.control1Y), CGFloat(c.anchor1X), CGFloat(c.anchor1Y)) }
        path.close()
        return path
    }
}
#endif
