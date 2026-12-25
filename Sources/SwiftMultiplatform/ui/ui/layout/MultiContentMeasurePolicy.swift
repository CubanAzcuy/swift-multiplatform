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
// Modified for SwiftMultiplatform: translated to Swift. An intrinsic that isn't written is nil: the policy is then measured with stand-ins, as in Compose.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's MultiContentMeasurePolicy: gets one list of measurables for each content of `Layout(contents:)`.
public protocol MultiContentMeasurePolicy {
    func measure(_ scope: MeasureScope, _ measurables: [[Measurable]], _ constraints: Constraints) -> MeasureResult
    func minIntrinsicWidth(_ scope: IntrinsicMeasureScope, _ measurables: [[Measurable]], _ height: CGFloat) -> CGFloat?
    func minIntrinsicHeight(_ scope: IntrinsicMeasureScope, _ measurables: [[Measurable]], _ width: CGFloat) -> CGFloat?
    func maxIntrinsicWidth(_ scope: IntrinsicMeasureScope, _ measurables: [[Measurable]], _ height: CGFloat) -> CGFloat?
    func maxIntrinsicHeight(_ scope: IntrinsicMeasureScope, _ measurables: [[Measurable]], _ width: CGFloat) -> CGFloat?
}

public extension MultiContentMeasurePolicy {
    func minIntrinsicWidth(_ scope: IntrinsicMeasureScope, _ measurables: [[Measurable]], _ height: CGFloat) -> CGFloat? { nil }
    func minIntrinsicHeight(_ scope: IntrinsicMeasureScope, _ measurables: [[Measurable]], _ width: CGFloat) -> CGFloat? { nil }
    func maxIntrinsicWidth(_ scope: IntrinsicMeasureScope, _ measurables: [[Measurable]], _ height: CGFloat) -> CGFloat? { nil }
    func maxIntrinsicHeight(_ scope: IntrinsicMeasureScope, _ measurables: [[Measurable]], _ width: CGFloat) -> CGFloat? { nil }
}

struct ClosureMultiContentMeasurePolicy: MultiContentMeasurePolicy {
    let block: (MeasureScope, [[Measurable]], Constraints) -> MeasureResult
    func measure(_ scope: MeasureScope, _ measurables: [[Measurable]], _ constraints: Constraints) -> MeasureResult { block(scope, measurables, constraints) }
}
#endif
