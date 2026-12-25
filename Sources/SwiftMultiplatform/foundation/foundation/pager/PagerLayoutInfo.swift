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
// Modified for SwiftMultiplatform: translated to Swift, in points, made from the layout info of the list a pager is.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// The pager's last layout.
public struct PagerLayoutInfo: Equatable {
    public let visiblePagesInfo: [PageInfo]
    public let pageSize: CGFloat, pageSpacing: CGFloat
    public let viewportStartOffset: CGFloat, viewportEndOffset: CGFloat
    public let beforeContentPadding: CGFloat, afterContentPadding: CGFloat
    public let viewportSize: CGSize
    public let orientation: Orientation
    public let reverseLayout: Bool
    public let beyondViewportPageCount: Int
    public let snapPosition: SnapPosition

    public static func == (a: Self, b: Self) -> Bool {
        a.visiblePagesInfo == b.visiblePagesInfo && a.pageSize == b.pageSize && a.pageSpacing == b.pageSpacing
            && a.viewportStartOffset == b.viewportStartOffset && a.viewportEndOffset == b.viewportEndOffset
            && a.beforeContentPadding == b.beforeContentPadding && a.afterContentPadding == b.afterContentPadding
            && a.viewportSize == b.viewportSize && a.orientation == b.orientation && a.reverseLayout == b.reverseLayout
            && a.beyondViewportPageCount == b.beyondViewportPageCount && type(of: a.snapPosition) == type(of: b.snapPosition)
    }
}

public extension PagerState {
    /// Changes with every scrolled frame: read it where you lay out or draw, not while composing.
    var layoutInfo: PagerLayoutInfo {
        let i = listState.layoutInfo
        return PagerLayoutInfo(visiblePagesInfo: i.visibleItemsInfo.map { PageInfo(index: $0.index, key: $0.key, offset: $0.offset) },
                               pageSize: i.visibleItemsInfo.first?.size ?? 0, pageSpacing: i.mainAxisItemSpacing,
                               viewportStartOffset: i.viewportStartOffset, viewportEndOffset: i.viewportEndOffset,
                               beforeContentPadding: i.beforeContentPadding, afterContentPadding: i.afterContentPadding,
                               viewportSize: i.viewportSize, orientation: i.orientation, reverseLayout: i.reverseLayout,
                               beyondViewportPageCount: listState.beyondBoundsPages, snapPosition: snapPosition)
    }
}
#endif
