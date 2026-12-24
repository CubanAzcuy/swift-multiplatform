/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; used by VectorizedSpringSpec on Android and Linux (elsewhere the duration
// tuned on the devices stays).
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif

private let MaxLongMillis = Int64.max / 1_000_000

/// How long a spring takes until it stays within `delta` of its target, from the roots of its equation.
public func estimateAnimationDurationMillis(stiffness: Float, dampingRatio: Float, initialVelocity: Float, initialDisplacement: Float,
                                            delta: Float) -> Int64 {
    if dampingRatio == 0 { return MaxLongMillis }
    return estimateAnimationDurationMillis(stiffness: Double(stiffness), dampingRatio: Double(dampingRatio), initialVelocity: Double(initialVelocity),
                                           initialDisplacement: Double(initialDisplacement), delta: Double(delta))
}

public func estimateAnimationDurationMillis(stiffness: Double, dampingRatio: Double, initialVelocity: Double, initialDisplacement: Double,
                                            delta: Double) -> Int64 {
    let dampingCoefficient = 2.0 * dampingRatio * stiffness.squareRoot()
    let partialRoot = dampingCoefficient * dampingCoefficient - 4.0 * stiffness
    let partialRootReal = partialRoot < 0 ? 0 : partialRoot.squareRoot()
    let partialRootImaginary = partialRoot < 0 ? abs(partialRoot).squareRoot() : 0
    return estimateDurationInternal((-dampingCoefficient + partialRootReal) * 0.5, partialRootImaginary * 0.5,
                                    (-dampingCoefficient - partialRootReal) * 0.5, dampingRatio, initialVelocity, initialDisplacement, delta)
}

public func estimateAnimationDurationMillis(springConstant: Double, dampingCoefficient: Double, mass: Double, initialVelocity: Double,
                                            initialDisplacement: Double, delta: Double) -> Int64 {
    let dampingRatio = dampingCoefficient / (2.0 * (springConstant * mass).squareRoot())
    let partialRoot = dampingCoefficient * dampingCoefficient - 4.0 * mass * springConstant
    let divisor = 1.0 / (2.0 * mass)
    let partialRootReal = partialRoot < 0 ? 0 : partialRoot.squareRoot()
    let partialRootImaginary = partialRoot < 0 ? abs(partialRoot).squareRoot() : 0
    return estimateDurationInternal((-dampingCoefficient + partialRootReal) * divisor, partialRootImaginary * divisor,
                                    (-dampingCoefficient - partialRootReal) * divisor, dampingRatio, initialVelocity, initialDisplacement, delta)
}

private func estimateUnderDamped(_ r: Double, _ imaginary: Double, p0: Double, v0: Double, delta: Double) -> Double {
    let c1 = p0, c2 = (v0 - r * p0) / imaginary
    return log(delta / (c1 * c1 + c2 * c2).squareRoot()) / r
}

private func estimateCriticallyDamped(_ r: Double, p0: Double, v0: Double, delta: Double) -> Double {
    let c1 = p0, c2 = v0 - r * c1
    let t1 = log(abs(delta / c1)) / r
    let guess = log(abs(delta / c2))
    var t = guess
    for _ in 0...5 { t = guess - log(abs(t / r)) }
    let t2 = t / r
    var tCurr = !t1.isFinite ? t2 : !t2.isFinite ? t1 : max(t1, t2)
    let tInflection = -(r * c1 + c2) / (r * c2)
    let xInflection = c1 * exp(r * tInflection) + c2 * tInflection * exp(r * tInflection)
    let signedDelta: Double
    if tInflection.isNaN || tInflection <= 0 {
        signedDelta = -delta
    } else if tInflection > 0 && -xInflection < delta {
        if c2 < 0 && c1 > 0 { tCurr = 0 }
        signedDelta = -delta
    } else {
        tCurr = -(2.0 / r) - (c1 / c2)
        signedDelta = delta
    }
    var tDelta = Double.greatestFiniteMagnitude, iterations = 0
    while tDelta > 0.001 && iterations < 100 {
        iterations += 1
        let last = tCurr
        tCurr -= ((c1 + c2 * tCurr) * exp(r * tCurr) + signedDelta) / ((c2 * (r * tCurr + 1) + c1 * r) * exp(r * tCurr))
        tDelta = abs(last - tCurr)
    }
    return tCurr
}

private func estimateOverDamped(_ r1: Double, _ r2: Double, p0: Double, v0: Double, delta: Double) -> Double {
    let c2 = (r1 * p0 - v0) / (r1 - r2), c1 = p0 - c2
    let t1 = log(abs(delta / c1)) / r1, t2 = log(abs(delta / c2)) / r2
    var tCurr = !t1.isFinite ? t2 : !t2.isFinite ? t1 : max(t1, t2)
    let tInflection = log((c1 * r1) / (-c2 * r2)) / (r2 - r1)
    func xInflection() -> Double { c1 * exp(r1 * tInflection) + c2 * exp(r2 * tInflection) }
    let signedDelta: Double
    if tInflection.isNaN || tInflection <= 0 {
        signedDelta = -delta
    } else if tInflection > 0 && -xInflection() < delta {
        if c2 > 0 && c1 < 0 { tCurr = 0 }
        signedDelta = -delta
    } else {
        tCurr = log(-(c2 * r2 * r2) / (c1 * r1 * r1)) / (r1 - r2)
        signedDelta = delta
    }
    if abs(c1 * r1 * exp(r1 * tCurr) + c2 * r2 * exp(r2 * tCurr)) < 0.0001 { return tCurr }
    var tDelta = Double.greatestFiniteMagnitude, iterations = 0
    while tDelta > 0.001 && iterations < 100 {
        iterations += 1
        let last = tCurr
        tCurr -= (c1 * exp(r1 * tCurr) + c2 * exp(r2 * tCurr) + signedDelta) / (c1 * r1 * exp(r1 * tCurr) + c2 * r2 * exp(r2 * tCurr))
        tDelta = abs(last - tCurr)
    }
    return tCurr
}

private func estimateDurationInternal(_ firstReal: Double, _ firstImaginary: Double, _ secondReal: Double, _ dampingRatio: Double,
                                      _ initialVelocity: Double, _ initialPosition: Double, _ delta: Double) -> Int64 {
    if initialPosition == 0 && initialVelocity == 0 { return 0 }
    let v0 = initialPosition < 0 ? -initialVelocity : initialVelocity
    let p0 = abs(initialPosition)
    let seconds: Double
    if dampingRatio > 1 {
        seconds = estimateOverDamped(firstReal, secondReal, p0: p0, v0: v0, delta: delta)
    } else if dampingRatio < 1 {
        seconds = estimateUnderDamped(firstReal, firstImaginary, p0: p0, v0: v0, delta: delta)
    } else {
        seconds = estimateCriticallyDamped(firstReal, p0: p0, v0: v0, delta: delta)
    }
    // As Kotlin's toLong: nothing for no number, the largest for too large a one.
    let millis = seconds * 1000
    if millis.isNaN { return 0 }
    return millis >= Double(MaxLongMillis) ? MaxLongMillis : Int64(max(millis, -Double(MaxLongMillis)))
}
