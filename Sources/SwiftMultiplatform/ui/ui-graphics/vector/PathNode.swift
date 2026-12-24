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
// Modified for SwiftMultiplatform: one enum in Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's PathNode (SVG path commands; `Relative*` variants are relative to the current point).
public enum PathNode: Equatable {
    case close
    case moveTo(CGFloat, CGFloat), relativeMoveTo(CGFloat, CGFloat)
    case lineTo(CGFloat, CGFloat), relativeLineTo(CGFloat, CGFloat)
    case horizontalTo(CGFloat), relativeHorizontalTo(CGFloat)
    case verticalTo(CGFloat), relativeVerticalTo(CGFloat)
    case curveTo(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)
    case relativeCurveTo(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)
    case reflectiveCurveTo(CGFloat, CGFloat, CGFloat, CGFloat)
    case relativeReflectiveCurveTo(CGFloat, CGFloat, CGFloat, CGFloat)
    case quadTo(CGFloat, CGFloat, CGFloat, CGFloat)
    case relativeQuadTo(CGFloat, CGFloat, CGFloat, CGFloat)
    case reflectiveQuadTo(CGFloat, CGFloat), relativeReflectiveQuadTo(CGFloat, CGFloat)
    case arcTo(horizontalEllipseRadius: CGFloat, verticalEllipseRadius: CGFloat, theta: CGFloat,
               isMoreThanHalf: Bool, isPositiveArc: Bool, arcStartX: CGFloat, arcStartY: CGFloat)
    case relativeArcTo(horizontalEllipseRadius: CGFloat, verticalEllipseRadius: CGFloat, theta: CGFloat,
                       isMoreThanHalf: Bool, isPositiveArc: Bool, arcStartDx: CGFloat, arcStartDy: CGFloat)
}
#endif
