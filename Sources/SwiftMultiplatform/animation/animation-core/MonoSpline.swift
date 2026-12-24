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

/// A smooth curve through points in time that keeps from swinging far past them (a monotonic cubic spline).
struct MonoSpline {
    private let timePoints: [Float]
    private let values: [[Float]]
    private var tangents: [[Float]]

    /// `periodicBias`: how much the slopes at the start and the end are each other's, for one that repeats (nil: not at all).
    init(time: [Float], y: [[Float]], periodicBias: Float?) {
        let n = time.count, dim = y[0].count
        var slope = [[Float]](repeating: [Float](repeating: 0, count: dim), count: n - 1)
        var tangent = [[Float]](repeating: [Float](repeating: 0, count: dim), count: n)
        for j in 0..<dim {
            for i in 0..<(n - 1) {
                slope[i][j] = (y[i + 1][j] - y[i][j]) / (time[i + 1] - time[i])
                tangent[i][j] = i == 0 ? slope[i][j] : (slope[i - 1][j] + slope[i][j]) * 0.5
            }
            tangent[n - 1][j] = slope[n - 2][j]
        }
        if let periodicBias, !periodicBias.isNaN {
            for j in 0..<dim {
                let adjusted = slope[n - 2][j] * (1 - periodicBias) + slope[0][j] * periodicBias
                slope[0][j] = adjusted; slope[n - 2][j] = adjusted
                tangent[n - 1][j] = adjusted; tangent[0][j] = adjusted
            }
        }
        for i in 0..<(n - 1) {
            for j in 0..<dim {
                if slope[i][j] == 0 {
                    tangent[i][j] = 0; tangent[i + 1][j] = 0
                } else {
                    let a = tangent[i][j] / slope[i][j], b = tangent[i + 1][j] / slope[i][j]
                    let h = (a * a + b * b).squareRoot()
                    if h > 9 {
                        let t = 3 / h
                        tangent[i][j] = t * a * slope[i][j]
                        tangent[i + 1][j] = t * b * slope[i][j]
                    }
                }
            }
        }
        timePoints = time; values = y; tangents = tangent
    }

    /// The values at `time`; before the first and after the last point they go on straight. `index`: the piece to look from, so that an
    /// easing that swings back stays on the curve of its own piece.
    func getPos(_ time: Float, index: Int = 0) -> [Float] {
        let n = timePoints.count
        if time <= timePoints[0] || time >= timePoints[n - 1] {
            let k = time <= timePoints[0] ? 0 : n - 1
            return values[k].indices.map { values[k][$0] + (time - timePoints[k]) * tangents[k][$0] }
        }
        return at(time, index) { h, x, i, j in hermiteInterpolate(h, x, values[i][j], values[i + 1][j], tangents[i][j], tangents[i + 1][j]) }
    }
    /// How fast the values change at `time`, per second.
    func getSlope(_ time: Float, index: Int = 0) -> [Float] {
        let n = timePoints.count
        if time <= timePoints[0] { return tangents[0] }
        if time >= timePoints[n - 1] { return tangents[n - 1] }
        return at(time, index) { h, x, i, j in hermiteDifferential(h, x, values[i][j], values[i + 1][j], tangents[i][j], tangents[i + 1][j]) / h }
    }
    private func at(_ time: Float, _ index: Int, _ f: (Float, Float, Int, Int) -> Float) -> [Float] {
        var i = min(max(index, 0), timePoints.count - 2)
        while i < timePoints.count - 2, time >= timePoints[i + 1] { i += 1 }
        let h = timePoints[i + 1] - timePoints[i], x = (time - timePoints[i]) / h
        return values[i].indices.map { f(h, x, i, $0) }
    }
}

func hermiteInterpolate(_ h: Float, _ x: Float, _ y1: Float, _ y2: Float, _ t1: Float, _ t2: Float) -> Float {
    let x2 = x * x, x3 = x2 * x
    let a = h * t1 * (x - 2 * x2 + x3), b = h * t2 * (x3 - x2)
    return a + b + y1 - (3 * x2 - 2 * x3) * (y1 - y2)
}
func hermiteDifferential(_ h: Float, _ x: Float, _ y1: Float, _ y2: Float, _ t1: Float, _ t2: Float) -> Float {
    let x2 = x * x
    let a = t1 - 2 * x * (2 * t1 + t2) + 3 * (t1 + t2) * x2
    return h * a - 6 * (x - x2) * (y1 - y2)
}
