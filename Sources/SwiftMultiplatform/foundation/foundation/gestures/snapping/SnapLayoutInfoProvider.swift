/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift, in points.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Tells a snap fling about a layout: how far to coast, and where to stop.
public protocol SnapLayoutInfoProvider {
    /// How far to go before the snapping starts, in the direction of `velocity`. `decayOffset` is where the fling would end by itself; 0 snaps at once.
    func calculateApproachOffset(velocity: CGFloat, decayOffset: CGFloat) -> CGFloat
    /// How far from here to the place to stop at, for the velocity left. Positive is toward the end.
    func calculateSnapOffset(velocity: CGFloat) -> CGFloat
}
public extension SnapLayoutInfoProvider {
    func calculateApproachOffset(velocity: CGFloat, decayOffset: CGFloat) -> CGFloat { decayOffset }
}
#endif
