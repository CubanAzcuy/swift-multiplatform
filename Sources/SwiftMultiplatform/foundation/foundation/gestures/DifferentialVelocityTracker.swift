/*
 * Copyright 2026 The Android Open Source Project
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
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A velocity from how far something moved each time, on both axes, instead of from where it was.
final class DifferentialVelocityTracker {
    private let x = VelocityTracker1D(isDataDifferential: true), y = VelocityTracker1D(isDataDifferential: true)
    func addDelta(_ timeMillis: Int64, _ delta: CGPoint) { x.addDataPoint(timeMillis: Double(timeMillis), dataPoint: delta.x); y.addDataPoint(timeMillis: Double(timeMillis), dataPoint: delta.y) }
    func calculateVelocity() -> Velocity { Velocity(x.calculateVelocity(maximumVelocity: .greatestFiniteMagnitude), y.calculateVelocity(maximumVelocity: .greatestFiniteMagnitude)) }
    func resetTracking() { x.resetTracking(); y.resetTracking() }
}
#endif
