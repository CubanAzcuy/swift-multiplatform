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
// Modified for SwiftMultiplatform: translated to Swift: a value instead of two classes.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A part of a polygon's outline: a corner with its rounding, or the edge between two.
struct PolygonFeature: Equatable {
    struct Corner: Equatable { var vertex, roundedCenter: PolygonPoint, convex: Bool }
    var cubics: [Cubic]
    /// nil for an edge.
    var corner: Corner?
    func transformed(_ f: (Float, Float) -> (Float, Float)) -> PolygonFeature {
        func at(_ p: PolygonPoint) -> PolygonPoint { let r = f(p.x, p.y); return PolygonPoint(r.0, r.1) }
        return PolygonFeature(cubics: cubics.map { $0.transformed(f) }, corner: corner.map { Corner(vertex: at($0.vertex), roundedCenter: at($0.roundedCenter), convex: $0.convex) })
    }
}
#endif
