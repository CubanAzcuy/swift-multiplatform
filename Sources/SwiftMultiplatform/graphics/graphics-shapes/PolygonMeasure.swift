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
// Modified for SwiftMultiplatform: translated to Swift; the angle around the centre is the only measure, as in the original.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A polygon whose curves know how far around the outline they start and end (0 to 1).
struct MeasuredPolygon {
    struct MeasuredCubic {
        let cubic: Cubic, measurer: AngleMeasurer
        var startOutlineProgress, endOutlineProgress: Float
        let measuredSize: Float
        init(_ c: Cubic, _ m: AngleMeasurer, _ start: Float, _ end: Float) {
            precondition(end >= start, "endOutlineProgress is expected to be equal or greater than startOutlineProgress")
            cubic = c; measurer = m; startOutlineProgress = start; endOutlineProgress = end; measuredSize = m.measureCubic(c)
        }
        func cutAtProgress(_ cut: Float) -> (MeasuredCubic, MeasuredCubic) {
            let bounded = min(max(cut, startOutlineProgress), endOutlineProgress)
            let relative = (bounded - startOutlineProgress) / (endOutlineProgress - startOutlineProgress)
            let t = measurer.findCubicCutPoint(cubic, relative * measuredSize)
            precondition(t >= 0 && t <= 1, "Cubic cut point is expected to be between 0 and 1")
            let (a, b) = cubic.split(t)
            return (MeasuredCubic(a, measurer, startOutlineProgress, bounded), MeasuredCubic(b, measurer, bounded, endOutlineProgress))
        }
    }
    let measurer: AngleMeasurer, features: [ProgressableFeature]
    private(set) var cubics: [MeasuredCubic]

    private init(_ measurer: AngleMeasurer, _ features: [ProgressableFeature], _ cubics: [Cubic], _ progress: [Float]) {
        precondition(progress.count == cubics.count + 1 && progress.first == 0 && progress.last == 1, "Outline progress runs from 0 to 1, one more than the cubics")
        self.measurer = measurer; self.features = features
        var measured: [MeasuredCubic] = [], start: Float = 0
        // Curves that take no room are left out.
        for i in cubics.indices where progress[i + 1] - progress[i] > PolygonDistanceEpsilon {
            measured.append(MeasuredCubic(cubics[i], measurer, start, progress[i + 1])); start = progress[i + 1]
        }
        measured[measured.count - 1].endOutlineProgress = 1
        self.cubics = measured
    }
    init(_ polygon: RoundedPolygon) {
        let measurer = AngleMeasurer(centerX: polygon.centerX, centerY: polygon.centerY)
        var cubics: [Cubic] = [], corners: [(PolygonFeature, Int)] = []
        for f in polygon.features {
            for (i, c) in f.cubics.enumerated() {
                if f.corner != nil, i == f.cubics.count / 2 { corners.append((f, cubics.count)) }
                cubics.append(c)
            }
        }
        var measures: [Float] = [0]
        for c in cubics { measures.append(measures.last! + measurer.measureCubic(c)) }
        let total = measures.last!, progress = measures.map { $0 / total }
        self.init(measurer, corners.map { ProgressableFeature(progress: (progress[$0.1] + progress[$0.1 + 1]) / 2, feature: $0.0) }, cubics, progress)
    }

    /// The same outline, starting at another point.
    func cutAndShift(_ point: Float) -> MeasuredPolygon {
        precondition(point >= 0 && point <= 1, "Cutting point is expected to be between 0 and 1")
        if point < PolygonDistanceEpsilon { return self }
        let n = cubics.count, target = cubics.firstIndex { point >= $0.startOutlineProgress && point <= $0.endOutlineProgress }!
        let (b1, b2) = cubics[target].cutAtProgress(point)
        let ret = [b2.cubic] + (1..<max(n, 1)).map { cubics[($0 + target) % n].cubic } + [b1.cubic]
        let progress: [Float] = (0..<n + 2).map { $0 == 0 ? 0 : $0 == n + 1 ? 1 : positiveModulo(cubics[(target + $0 - 1) % n].endOutlineProgress - point, 1) }
        return MeasuredPolygon(measurer, features.map { ProgressableFeature(progress: positiveModulo($0.progress - point, 1), feature: $0.feature) }, ret, progress)
    }
}

struct AngleMeasurer {
    let centerX, centerY: Float
    func measureCubic(_ c: Cubic) -> Float {
        let a = positiveModulo(polygonAngle(c.anchor1X - centerX, c.anchor1Y - centerY) - polygonAngle(c.anchor0X - centerX, c.anchor0Y - centerY), PolygonTwoPi)
        return a > PolygonTwoPi - PolygonDistanceEpsilon ? 0 : a      // a hair under a full turn is a tiny step back
    }
    func findCubicCutPoint(_ c: Cubic, _ m: Float) -> Float {
        let angle0 = polygonAngle(c.anchor0X - centerX, c.anchor0Y - centerY)
        return findMinimum(0, 1, tolerance: 1e-5) { t in
            let p = c.pointOnCurve(t)
            return abs(positiveModulo(polygonAngle(p.x - centerX, p.y - centerY) - angle0, PolygonTwoPi) - m)
        }
    }
}
#endif
