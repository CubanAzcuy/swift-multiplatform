/*
 * Copyright 2024 The Android Open Source Project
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
import SwiftMultiplatform

extension RoundedPolygon {
    /// `repeatPath` goes round twice, so that a piece of it can start anywhere.
    func toPath(_ path: Path, startAngle: Float = 270, repeatPath: Bool = false, closePath: Bool = true) {
        pathFromCubics(path, startAngle, repeatPath, closePath, cubics, centerX, centerY)
    }
}
extension Morph {
    func toPath(_ progress: Float, _ path: Path, startAngle: Float = 270, repeatPath: Bool = false, closePath: Bool = true, pivotX: Float = 0, pivotY: Float = 0) {
        pathFromCubics(path, startAngle, repeatPath, closePath, asCubics(progress), pivotX, pivotY)
    }
}

private func pathFromCubics(_ path: Path, _ startAngle: Float, _ repeatPath: Bool, _ closePath: Bool, _ cubics: [Cubic], _ pivotX: Float, _ pivotY: Float) {
    path.rewind()
    guard let first = cubics.first else { return }
    // Turned while adding, so that it starts at the given angle.
    let turn = CGFloat(startAngle == 0 ? 0 : startAngle - atan2(first.anchor0Y - pivotY, first.anchor0X - pivotX) * 180 / .pi) * .pi / 180
    let c = cos(turn), s = sin(turn)
    func p(_ x: Float, _ y: Float) -> CGPoint { CGPoint(x: CGFloat(x) * c - CGFloat(y) * s, y: CGFloat(x) * s + CGFloat(y) * c) }
    let start = p(first.anchor0X, first.anchor0Y)
    path.moveTo(start.x, start.y)
    for round in 0..<(repeatPath ? 2 : 1) {
        if round == 1 { path.lineTo(start.x, start.y) }
        for q in cubics {
            let a = p(q.control0X, q.control0Y), b = p(q.control1X, q.control1Y), e = p(q.anchor1X, q.anchor1Y)
            path.cubicTo(a.x, a.y, b.x, b.y, e.x, e.y)
        }
    }
    if closePath { path.close() }
}
#endif
