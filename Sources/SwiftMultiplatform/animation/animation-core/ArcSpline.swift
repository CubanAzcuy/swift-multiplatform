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

#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif

/// The curve through points in time that goes along quarters of ellipses, two values at a time.
final class ArcSpline {
    private let arcs: [[Arc]]

    /// `y`: the values at each time, an even number of them.
    init(arcModes: [Int], timePoints: [Float], y: [[Float]]) {
        var mode = Mode.startVertical, last = Mode.startVertical
        arcs = (0..<(timePoints.count - 1)).map { i in
            switch arcModes[i] {
            case ArcSpline.arcStartVertical: mode = .startVertical; last = mode
            case ArcSpline.arcStartHorizontal: mode = .startHorizontal; last = mode
            case ArcSpline.arcStartFlip: mode = last == .startVertical ? .startHorizontal : .startVertical; last = mode
            case ArcSpline.arcStartLinear: mode = .startLinear
            case ArcSpline.arcAbove: mode = .upArc
            case ArcSpline.arcBelow: mode = .downArc
            default: break
            }
            let a = y[i], b = y[i + 1]
            return stride(from: 0, to: a.count - 1, by: 2).map { k in
                Arc(mode: mode, time1: timePoints[i], time2: timePoints[i + 1], x1: a[k], y1: a[k + 1], x2: b[k], y2: b[k + 1])
            }
        }
    }

    /// The values at `time`; before the first and after the last point they go on straight.
    func getPos(_ time: Float) -> [Float] {
        let start = arcs[0][0].time1, end = arcs[arcs.count - 1][0].time2
        if time < start || time > end {
            let p = time > end ? arcs.count - 1 : 0, t0 = time > end ? end : start
            let dt = time - t0
            return pairs(arcs[p]) { arc in
                let (x, y) = arc.position(t0), (dx, dy) = arc.slope(t0)
                return (x + dt * dx, y + dt * dy)
            }
        }
        return pairs(arcs.first { time <= $0[0].time2 } ?? arcs[arcs.count - 1]) { $0.position(time) }
    }

    /// How fast the values change at `time`, per second.
    func getSlope(_ time: Float) -> [Float] {
        let t = min(max(time, arcs[0][0].time1), arcs[arcs.count - 1][0].time2)
        return pairs(arcs.first { t <= $0[0].time2 } ?? arcs[arcs.count - 1]) { $0.slope(t) }
    }

    /// Two values of each arc in one array (not one array per arc).
    private func pairs(_ segment: [Arc], _ of: (Arc) -> (Float, Float)) -> [Float] {
        var out: [Float] = []
        out.reserveCapacity(segment.count * 2)
        for arc in segment { let p = of(arc); out.append(p.0); out.append(p.1) }
        return out
    }

    static let arcStartLinear = 0, arcStartVertical = 1, arcStartHorizontal = 2, arcStartFlip = 3, arcBelow = 4, arcAbove = 5

    enum Mode { case startVertical, startHorizontal, startLinear, downArc, upArc }

    struct Arc {
        let time1, time2: Float
        private let x1, y1, x2, y2: Float
        private var arcDistance: Float = 0
        private var lut: [Float] = []
        private let oneOverDeltaTime: Float
        private let arcVelocity: Float
        private let vertical: Float
        private let ellipseA, ellipseB, ellipseCenterX, ellipseCenterY: Float
        private let isLinear: Bool

        init(mode: Mode, time1: Float, time2: Float, x1: Float, y1: Float, x2: Float, y2: Float) {
            self.time1 = time1; self.time2 = time2; self.x1 = x1; self.y1 = y1; self.x2 = x2; self.y2 = y2
            let dx = x2 - x1, dy = y2 - y1
            let isVertical: Bool
            switch mode {
            case .startVertical: isVertical = true
            case .upArc: isVertical = dy < 0
            case .downArc: isVertical = dy > 0
            default: isVertical = false
            }
            vertical = isVertical ? -1 : 1
            oneOverDeltaTime = 1 / (time2 - time1)
            isLinear = mode == .startLinear || abs(dx) < 0.001 || abs(dy) < 0.001
            if isLinear {
                arcDistance = (dx * dx + dy * dy).squareRoot()
                arcVelocity = arcDistance * oneOverDeltaTime
                ellipseCenterX = dx * oneOverDeltaTime      // the slope, for a straight one
                ellipseCenterY = dy * oneOverDeltaTime
                ellipseA = .nan; ellipseB = .nan
            } else {
                ellipseA = dx * vertical
                ellipseB = dy * -vertical
                ellipseCenterX = isVertical ? x2 : x1
                ellipseCenterY = isVertical ? y1 : y2
                (lut, arcDistance) = Arc.buildTable(x1, y1, x2, y2)
                arcVelocity = arcDistance * oneOverDeltaTime
            }
        }

        private func angle(_ time: Float) -> (sin: Float, cos: Float) {
            let percent = (vertical == -1 ? time2 - time : time - time1) * oneOverDeltaTime
            let a = Float.pi / 2 * lookup(percent)
            return (Float(sin(Double(a))), Float(cos(Double(a))))      // as the JVM, which takes these in Double
        }
        func position(_ time: Float) -> (Float, Float) {
            if isLinear {
                let t = (time - time1) * oneOverDeltaTime
                return (x1 + t * (x2 - x1), y1 + t * (y2 - y1))
            }
            let a = angle(time)
            return (ellipseCenterX + ellipseA * a.sin, ellipseCenterY + ellipseB * a.cos)
        }
        func slope(_ time: Float) -> (Float, Float) {
            if isLinear { return (ellipseCenterX, ellipseCenterY) }
            let a = angle(time)
            let vx = ellipseA * a.cos, vy = -ellipseB * a.sin
            let norm = arcVelocity / (vx * vx + vy * vy).squareRoot()
            return (vx * vertical * norm, vy * vertical * norm)
        }

        private func lookup(_ v: Float) -> Float {
            if v <= 0 { return 0 }
            if v >= 1 { return 1 }
            let pos = v * Float(Arc.lutSize - 1), iv = Int(pos), off = pos - Float(iv)
            return lut[iv] + off * (lut[iv + 1] - lut[iv])
        }

        private static let lutSize = 101
        /// The angle at each part of the arc's length, so that the speed along it is even.
        private static func buildTable(_ x1: Float, _ y1: Float, _ x2: Float, _ y2: Float) -> ([Float], Float) {
            let a = x2 - x1, b = y1 - y2
            var lx: Float = 0, ly = b, dist: Float = 0
            var percent = [Float](repeating: 0, count: 91)
            let last = percent.count - 1
            for i in 1...last {
                let angle = Float(Double.pi / 180 * 90 * Double(i) / Double(last))
                let px = a * Float(sin(Double(angle))), py = b * Float(cos(Double(angle)))
                dist += ((px - lx) * (px - lx) + (py - ly) * (py - ly)).squareRoot()
                percent[i] = dist
                lx = px; ly = py
            }
            for i in 1...last { percent[i] /= dist }
            var lut = [Float](repeating: 0, count: lutSize), p = 0
            for i in 1..<lutSize {
                let pos = Float(i) / Float(lutSize - 1)
                while p < last - 1 && percent[p + 1] < pos { p += 1 }
                lut[i] = min(1, (Float(p) + (pos - percent[p]) / (percent[p + 1] - percent[p])) / Float(last))
            }
            return (lut, dist)
        }
    }
}
