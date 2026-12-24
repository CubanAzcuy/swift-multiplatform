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
// Modified for SwiftMultiplatform: translated to Swift, in points.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Where an item that snapped lies in the layout.
public protocol SnapPosition {
    /// The item's place from the start of the content, after the padding.
    func position(layoutSize: CGFloat, itemSize: CGFloat, beforeContentPadding: CGFloat, afterContentPadding: CGFloat, itemIndex: Int, itemCount: Int) -> CGFloat
}

public struct SnapPositionCenter: SnapPosition {
    public init() {}
    public func position(layoutSize: CGFloat, itemSize: CGFloat, beforeContentPadding: CGFloat, afterContentPadding: CGFloat, itemIndex: Int, itemCount: Int) -> CGFloat {
        (layoutSize - beforeContentPadding - afterContentPadding) / 2 - itemSize / 2
    }
}
public struct SnapPositionStart: SnapPosition {
    public init() {}
    public func position(layoutSize: CGFloat, itemSize: CGFloat, beforeContentPadding: CGFloat, afterContentPadding: CGFloat, itemIndex: Int, itemCount: Int) -> CGFloat { 0 }
}
public struct SnapPositionEnd: SnapPosition {
    public init() {}
    public func position(layoutSize: CGFloat, itemSize: CGFloat, beforeContentPadding: CGFloat, afterContentPadding: CGFloat, itemIndex: Int, itemCount: Int) -> CGFloat {
        layoutSize - beforeContentPadding - afterContentPadding - itemSize
    }
}
public extension SnapPosition where Self == SnapPositionCenter { static var center: Self { Self() }; static var Center: Self { Self() } }
public extension SnapPosition where Self == SnapPositionStart { static var start: Self { Self() }; static var Start: Self { Self() } }
public extension SnapPosition where Self == SnapPositionEnd { static var end: Self { Self() }; static var End: Self { Self() } }

/// How far to scroll for the item to be at its snap position.
func calculateDistanceToDesiredSnapPosition(mainAxisViewPortSize: CGFloat, beforeContentPadding: CGFloat, afterContentPadding: CGFloat, itemSize: CGFloat,
                                            itemOffset: CGFloat, itemIndex: Int, snapPosition: SnapPosition, itemCount: Int) -> CGFloat {
    itemOffset - snapPosition.position(layoutSize: mainAxisViewPortSize, itemSize: itemSize, beforeContentPadding: beforeContentPadding,
                                       afterContentPadding: afterContentPadding, itemIndex: itemIndex, itemCount: itemCount)
}
#endif
