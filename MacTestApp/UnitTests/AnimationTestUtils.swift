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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's AnimationTestUtils.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

// Google's vectors (AnimationVector1D and so on) are `[Float]` here.

extension VectorizedAnimationSpec {
    func at(_ time: Int) -> Float { getValue(time, start: 0, end: 1, startVelocity: 0) }

    func getValue(_ playTime: Int, start: Float, end: Float, startVelocity: Float) -> Float {
        getValueFromNanos(Int64(playTime) * 1_000_000, initialValue: [start], targetValue: [end], initialVelocity: [startVelocity])[0]
    }

    func getVelocity(_ playTime: Int, start: Float, end: Float, startVelocity: Float) -> Float {
        getVelocityFromNanos(Int64(playTime) * 1_000_000, initialValue: [start], targetValue: [end], initialVelocity: [startVelocity])[0]
    }
}

extension AnimationProtocol {
    var durationMillis: Int64 { durationNanos / 1_000_000 }
    func getValueFromMillis(_ playTimeMillis: Int64) -> Value { getValueFromNanos(playTimeMillis * 1_000_000) }
    func getVelocityVectorFromMillis(_ playTimeMillis: Int64) -> [Float] { getVelocityVectorFromNanos(playTimeMillis * 1_000_000) }
    func isFinishedFromMillis(_ playTimeMillis: Int64) -> Bool { playTimeMillis >= durationMillis }
    func getVelocityFromMillis(_ playTimeMillis: Int64) -> Value { typeConverter.fromVector(getVelocityVectorFromMillis(playTimeMillis)) }
}

extension FloatAnimationSpec {
    func getDurationMillis(_ start: Float, _ end: Float, _ startVelocity: Float) -> Int64 {
        getDurationNanos(initialValue: start, targetValue: end, initialVelocity: startVelocity) / 1_000_000
    }

    func getValueFromMillis(_ playTimeMillis: Int64, _ start: Float, _ end: Float, _ startVelocity: Float) -> Float {
        getValueFromNanos(playTimeMillis * 1_000_000, initialValue: start, targetValue: end, initialVelocity: startVelocity)
    }

    func getVelocityFromMillis(_ playTimeMillis: Int64, _ start: Float, _ end: Float, _ startVelocity: Float) -> Float {
        getVelocityFromNanos(playTimeMillis * 1_000_000, initialValue: start, targetValue: end, initialVelocity: startVelocity)
    }
}

/// The frames put into Google's test clocks, taken one for each wait.
@MainActor
final class TestFrames {
    private(set) var queue: [Int]
    init(_ milliseconds: [Int] = []) { queue = milliseconds }
    func trySendFrame(_ milliseconds: Int) { queue.append(milliseconds) }
    func next() -> Int? { queue.isEmpty ? nil : queue.removeFirst() }
}

/// Runs `block` on a clock that answers each wait for a frame with the next of `frameTimes` (milliseconds), as Google's TestFrameClock
/// does with the frames put into it.
@MainActor
func runWithFrames(_ frameTimes: [Int], _ block: @MainActor () async throws -> Void) async rethrows {
    try await runWithFrames(TestFrames(frameTimes), block)
}

@MainActor
func runWithFrames(_ source: TestFrames, _ block: @MainActor () async throws -> Void) async rethrows {
    let clock = FrameClock()
    // The frames are sent from a task that has the clock too: a task started in an animation's block takes it from there.
    try await FrameClock.$current.withValue(clock) {
        let frames = Task { @MainActor in
            var starved = 0      // milliseconds an animation has waited with no frame left
            while !Task.isCancelled {
                if clock.hasAwaiters, let millis = source.next() {
                    starved = 0
                    clock.sendFrame(Int64(millis) * 1_000_000)
                    await Task.yield()
                } else {
                    starved = clock.hasAwaiters ? starved + 1 : 0
                    if starved == 5000 {      // fail and finish it, rather than hang the run
                        XCTFail("an animation asks for more frames than the test has")
                        clock.sendFrame(Int64.max / 4)
                    }
                    try? await Task.sleep(nanoseconds: 1_000_000)
                }
            }
        }
        defer { frames.cancel() }
        try await block()
    }
}

func drawTextGraph(_ dimx: Int, _ dimy: Int, _ x: [Float], _ y: [Float], _ flip: Bool) -> String {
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
