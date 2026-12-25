/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; vectors are [Float].
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A decay of a whole vector (Compose's VectorizedDecayAnimationSpec).
public protocol VectorizedDecayAnimationSpec {
    var absVelocityThreshold: Float { get }
    func getValueFromNanos(_ playTimeNanos: Int64, initialValue: [Float], initialVelocity: [Float]) -> [Float]
    func getDurationNanos(initialValue: [Float], initialVelocity: [Float]) -> Int64
    func getVelocityFromNanos(_ playTimeNanos: Int64, initialValue: [Float], initialVelocity: [Float]) -> [Float]
    func getTargetValue(initialValue: [Float], initialVelocity: [Float]) -> [Float]
}

/// A FloatDecayAnimationSpec applied to each dimension.
struct VectorizedFloatDecaySpec: VectorizedDecayAnimationSpec {
    let floatDecaySpec: FloatDecayAnimationSpec
    var absVelocityThreshold: Float { floatDecaySpec.absVelocityThreshold }
    func getValueFromNanos(_ p: Int64, initialValue x: [Float], initialVelocity v: [Float]) -> [Float] {
        x.indices.map { floatDecaySpec.getValueFromNanos(p, initialValue: x[$0], initialVelocity: v[$0]) }
    }
    func getVelocityFromNanos(_ p: Int64, initialValue x: [Float], initialVelocity v: [Float]) -> [Float] {
        x.indices.map { floatDecaySpec.getVelocityFromNanos(p, initialValue: x[$0], initialVelocity: v[$0]) }
    }
    func getDurationNanos(initialValue x: [Float], initialVelocity v: [Float]) -> Int64 {
        x.indices.map { floatDecaySpec.getDurationNanos(initialValue: x[$0], initialVelocity: v[$0]) }.max() ?? 0
    }
    func getTargetValue(initialValue x: [Float], initialVelocity v: [Float]) -> [Float] {
        x.indices.map { floatDecaySpec.getTargetValue(initialValue: x[$0], initialVelocity: v[$0]) }
    }
}

public extension DecayAnimationSpec {
    /// Compose's `DecayAnimationSpec.vectorize(typeConverter)`.
    func vectorize<T>(_ typeConverter: TwoWayConverter<T>) -> VectorizedDecayAnimationSpec { VectorizedFloatDecaySpec(floatDecaySpec: floatDecaySpec) }
}
#endif
