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
// Modified for SwiftMultiplatform: translated to Swift; the values on iPhone, iPad, Mac and Apple TV are the ones tuned there.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif

#if os(Android) || os(Linux)
private let DpVisibilityThreshold: CGFloat = 0.4
let colorVisibilityThreshold: Float = 0.01
#else
private let DpVisibilityThreshold: CGFloat = 0.1
let colorVisibilityThreshold: Float = 0.001
#endif
/// Offsets, sizes and rectangles are in points here, so half a point, about a pixel.
private let PointVisibilityThreshold: CGFloat = 0.5

public extension IntOffset { static let VisibilityThreshold = IntOffset(1, 1) }
public extension IntSize { static let VisibilityThreshold = IntSize(1, 1) }
public extension Int { static let VisibilityThreshold = 1 }

#if canImport(UIKit) || os(Android) || os(Linux)
/// Compose's Dp.
public extension CGFloat { static let VisibilityThreshold = DpVisibilityThreshold }
/// Compose's Offset and DpOffset.
public extension CGPoint { static let VisibilityThreshold = CGPoint(x: PointVisibilityThreshold, y: PointVisibilityThreshold) }
public extension CGSize { static let VisibilityThreshold = CGSize(width: PointVisibilityThreshold, height: PointVisibilityThreshold) }
public extension CGRect {
    static let VisibilityThreshold = CGRect(x: PointVisibilityThreshold, y: PointVisibilityThreshold,
                                            width: PointVisibilityThreshold, height: PointVisibilityThreshold)
}
#endif

public extension TwoWayConverter where T == IntOffset {
    static var intOffset: TwoWayConverter<T> {
        TwoWayConverter(visibilityThreshold: 1, toVector: { [Float($0.x), Float($0.y)] },
                        fromVector: { IntOffset(Int($0[0].rounded()), Int($0[1].rounded())) })
    }
}
public extension TwoWayConverter where T == IntSize {
    static var intSize: TwoWayConverter<T> {
        TwoWayConverter(visibilityThreshold: 1, toVector: { [Float($0.width), Float($0.height)] },
                        fromVector: { IntSize(max(Int($0[0].rounded()), 0), max(Int($0[1].rounded()), 0)) })
    }
}
