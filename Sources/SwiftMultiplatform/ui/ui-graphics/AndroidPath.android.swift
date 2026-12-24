/*
 * Copyright 2018 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Only `op`, through android.graphics.Path.op; the result comes back as
// lines (Path.approximate, a quarter of a pixel), since Path's curves can't be read before Android 14.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation

/// Kotlin's Bridge.pathOp: two paths as words (fill type, then verbs and points) and the operation; the result likewise.
var androidPathOp: (([Float], [Float], Int32, Float) -> [Float]?)!

extension Path {
    func androidOp(_ path1: Path, _ path2: Path, _ operation: PathOperation) -> Bool {
        func words(_ p: Path) -> [Float] {
            var w: [Float] = [p.fillType == .evenOdd ? 1 : 0]
            func add(_ verb: Float, _ points: CGPoint...) { w.append(verb); for q in points { w.append(Float(q.x)); w.append(Float(q.y)) } }
            for v in p.cgPath.verbs {
                switch v {
                case .move(let a): add(0, a)
                case .line(let a): add(1, a)
                case let .quad(a, b): add(2, a, b)
                case let .cubic(a, b, c): add(3, a, b, c)
                case .close: add(4)
                }
            }
            return w
        }
        let op: Int32
        switch operation {       // android.graphics.Path.Op's ordinals
        case .difference: op = 0
        case .intersect: op = 1
        case .union: op = 2
        case .xor: op = 3
        case .reverseDifference: op = 4
        }
        guard let r = androidPathOp(words(path1), words(path2), op, Float(0.25 / PixelGrid.scale)), !r.isEmpty else { return false }
        reset()
        fillType = r[0] == 1 ? .evenOdd : .nonZero
        var i = 1
        while i + 2 < r.count {
            if r[i] == 0 { if i > 1 { close() }; moveTo(CGFloat(r[i + 1]), CGFloat(r[i + 2])) } else { lineTo(CGFloat(r[i + 1]), CGFloat(r[i + 2])) }
            i += 3
        }
        if i > 1 { close() }
        return true
    }
}
#endif
