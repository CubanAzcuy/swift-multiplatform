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
// Modified for SwiftMultiplatform: translated to Swift; the candidates are plain functions of the positions, and lengths are points on whole pixels.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// What a menu's position may depend on.
public struct MenuPositionScope {
    public let anchorBounds: CGRect, windowSize: CGSize, menuSize: CGSize, layoutDirection: LayoutDirection

    /// An edge of the menu at an edge of the anchor.
    func x(menuEnd: Bool, anchorEnd: Bool) -> CGFloat {
        let rtl = layoutDirection == .rtl
        return anchorBounds.minX + (anchorEnd != rtl ? anchorBounds.width : 0) - (menuEnd != rtl ? menuSize.width : 0)
    }
    var startToAnchorStart: CGFloat { x(menuEnd: false, anchorEnd: false) }
    var startToAnchorEnd: CGFloat { x(menuEnd: false, anchorEnd: true) }
    var endToAnchorEnd: CGFloat { x(menuEnd: true, anchorEnd: true) }
    var endToAnchorStart: CGFloat { x(menuEnd: true, anchorEnd: false) }
    /// The side of the window that is nearer.
    var nearSide: CGFloat { anchorBounds.midX < windowSize.width / 2 ? 0 : windowSize.width - menuSize.width }

    var topToAnchorBottom: CGFloat { anchorBounds.maxY }
    var topToAnchorTop: CGFloat { anchorBounds.minY }
    var bottomToAnchorTop: CGFloat { anchorBounds.minY - menuSize.height }
    var bottomToAnchorBottom: CGFloat { anchorBounds.maxY - menuSize.height }
    var centerToAnchorTop: CGFloat { anchorBounds.minY - PixelGrid.round(menuSize.height / 2) }
    var nearEnd: CGFloat { anchorBounds.midY < windowSize.height / 2 ? 0 : windowSize.height - menuSize.height }
}

/// Takes the first candidate that fits in the window with a margin.
final class DropdownMenuPositionProvider: DropdownMenuPopupPositionProvider {
    let contentOffset: CGPoint, anchorPosition: MenuAnchorPosition, verticalMargin: CGFloat, horizontalMargin: CGFloat
    private let origin = mutableStateOf(TransformOrigin.center)
    var transformOrigin: TransformOrigin { origin.value }

    init(_ contentOffset: CGPoint, _ anchorPosition: MenuAnchorPosition, verticalMargin: CGFloat = MenuVerticalMargin, horizontalMargin: CGFloat = MenuHorizontalMargin) {
        self.contentOffset = contentOffset; self.anchorPosition = anchorPosition
        self.verticalMargin = PixelGrid.round(verticalMargin); self.horizontalMargin = PixelGrid.round(horizontalMargin)
    }
    func calculatePosition(anchorBounds: CGRect, windowSize: CGSize, layoutDirection: LayoutDirection, popupContentSize: CGSize) -> CGPoint {
        let scope = MenuPositionScope(anchorBounds: anchorBounds, windowSize: windowSize, menuSize: popupContentSize, layoutDirection: layoutDirection)
        let x = first(anchorPosition.xCandidates(scope), PixelGrid.round(contentOffset.x) * (layoutDirection == .ltr ? 1 : -1), popupContentSize.width, windowSize.width, horizontalMargin)
        let y = first(anchorPosition.yCandidates(scope), PixelGrid.round(contentOffset.y), popupContentSize.height, windowSize.height, verticalMargin)
        let to = calculateTransformOrigin(anchorBounds, CGRect(x: x, y: y, width: popupContentSize.width, height: popupContentSize.height))
        if origin.value != to { origin.value = to }
        return CGPoint(x: x, y: y)
    }
    private func first(_ candidates: [CGFloat], _ offset: CGFloat, _ size: CGFloat, _ window: CGFloat, _ margin: CGFloat) -> CGFloat {
        let near: CGFloat = 0.001
        for c in candidates where c + offset >= margin - near && c + offset + size <= window - margin + near { return c + offset }
        guard let last = candidates.last else { return 0 }
        return size >= window - 2 * margin ? PixelGrid.round((window - size) / 2) : min(max(last + offset, margin), window - margin - size)
    }
}
#endif
