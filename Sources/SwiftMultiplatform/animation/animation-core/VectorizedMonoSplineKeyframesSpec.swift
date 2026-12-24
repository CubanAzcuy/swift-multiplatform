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

/// Keyframes joined by one smooth curve.
final class VectorizedMonoSplineKeyframesSpec: VectorizedAnimationSpec {
    private let line: KeyframeLine
    private let periodicBias: Float?
    private var made: (initial: [Float], target: [Float], spline: MonoSpline)?

    init(durationMillis: Int, delayMillis: Int, frames: [AnimationSpec.Keyframe], periodicBias: Float?) {
        line = KeyframeLine(durationMillis: durationMillis, delayMillis: delayMillis, frames: frames)
        self.periodicBias = periodicBias
    }
    private func spline(_ i: [Float], _ t: [Float]) -> MonoSpline {
        if let m = made, m.initial == i, m.target == t { return m.spline }
        let s = MonoSpline(time: line.times, y: line.values(i, t), periodicBias: periodicBias)
        made = (i, t, s)
        return s
    }
    func getValueFromNanos(_ p: Int64, initialValue i: [Float], targetValue t: [Float], initialVelocity: [Float]) -> [Float] {
        line.value(p, i, t) ?? spline(i, t).getPos(line.easedTime(p), index: line.segment(p))
    }
    func getVelocityFromNanos(_ p: Int64, initialValue i: [Float], targetValue t: [Float], initialVelocity: [Float]) -> [Float] {
        line.durationMillis <= 0 ? i.map { _ in 0 } : spline(i, t).getSlope(line.easedTime(p), index: line.segment(p))
    }
    func getDurationNanos(initialValue: [Float], targetValue: [Float], initialVelocity: [Float]) -> Int64 { line.durationNanos }
}
