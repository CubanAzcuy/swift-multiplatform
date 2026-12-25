/*
 * Copyright 2019 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's MonoSplineTest.kt.
import XCTest
@testable import SwiftMultiplatform

final class MonoSplineTest: XCTestCase {
    func testCurveFit01() {
        let points: [[Float]] = [[0, 0], [1, 1], [2, 0]]
        let time: [Float] = [0, 5, 10]
        let spline = MonoSpline(time: time, y: points, periodicBias: nil)
        var value = Double(spline.getPos(5)[0])
        XCTAssertEqual(1.0, value, accuracy: 0.001)
        value = Double(spline.getPos(7)[0])
        XCTAssertEqual(1.4, value, accuracy: 0.001)
        value = Double(spline.getPos(7)[1])
        XCTAssertEqual(0.744, value, accuracy: 0.001)
    }

    func testMonoSpline() {
        let points: [[Float]] = [[0, 0], [1, 1], [1, 0], [2, 0], [2, 0], [3, 0]]
        let time: [Float] = [0, 1, 2, 3, 4, 5]
        let mspline = MonoSpline(time: time, y: points, periodicBias: nil)
        for (t, y) in [(Float(1), Float(1)), (1.1, 1), (1.3, 1), (1.6, 1), (1.9, 1), (3.5, 2)] {
            XCTAssertEqual(y, mspline.getPos(t)[0], accuracy: 0.001)
        }
        let s = plotMonoSpline(mspline, 0, 0, 5)

        let expect = """
            |***                                                         | 0.0
            |   **                                                       |
            |     **                                                     |
            |       **                                                   |
            |         ****************                                   |
            |                          **                                | 1.071
            |                            **                              |
            |                              **                            |
            |                                **                          |
            |                                  ****************          |
            |                                                   **       | 2.143
            |                                                     **     |
            |                                                       **   |
            |                                                         ** |
            |                                                           *| 3.0
            0.0                                                        5.0
            """
        XCTAssertEqual(expect, s)
    }
}

private func plotMonoSpline(_ spline: MonoSpline, _ splineNo: Int, _ start: Float, _ end: Float) -> String {
    let count = 60
    let x = (0..<count).map { start + (end - start) * Float($0) / Float(count - 1) }
    let y = x.map { spline.getPos($0)[splineNo] }
    return drawTextGraph(count, count / 4, x, y, false)
}

private func drawTextGraph(_ dimx: Int, _ dimy: Int, _ x: [Float], _ y: [Float], _ flip: Bool) -> String {
    let minX = x.min()!, maxX = x.max()!, minY = y.min()!, maxY = y.max()!
    var ret = ""
    var c = [[Character]](repeating: [Character](repeating: " ", count: dimx), count: dimy)
    let dimx1 = dimx - 1
    let dimy1 = dimy - 1
    for j in x.indices {
        let xp = Int(Float(dimx1) * (x[j] - minX) / (maxX - minX))
        let yp = Int(Float(dimy1) * (y[j] - minY) / (maxY - minY))
        c[flip ? dimy - yp - 1 : yp][xp] = "*"
    }
    func rounded(_ v: Float) -> Float { Float(Int(Double(v * 1000) + 0.5)) / 1000 }
    for i in c.indices {
        var v: Float = flip ? (minY - maxY) * (Float(i) / (Float(c.count) - 1)) + maxY : (maxY - minY) * (Float(i) / (Float(c.count) - 1)) + minY
        v = rounded(v)
        ret += i % 5 == 0 || i == c.count - 1 ? "|" + String(c[i]) + "| \(v)\n" : "|" + String(c[i]) + "|\n"
    }
    let maxStr = "\(rounded(maxX))"
    var s = "\(rounded(minX))" + String(repeating: " ", count: dimx)
    s = String(s.prefix(dimx - maxStr.count + 2)) + maxStr + "\n"
    return (ret + s).trimmingCharacters(in: .newlines)
}
