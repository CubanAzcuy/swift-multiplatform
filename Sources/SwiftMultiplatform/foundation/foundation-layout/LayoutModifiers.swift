/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// androidx.compose.foundation.layout: padding, offset, size, fill, wrapContent, aspectRatio, parent data

public extension Modifier {
    func padding(_ all: CGFloat) -> Modifier { adding(.padding(checkPadding(EdgeInsets(all: all)))) }
    func padding(horizontal: CGFloat = 0, vertical: CGFloat = 0) -> Modifier {
        adding(.padding(checkPadding(EdgeInsets(horizontal: horizontal, vertical: vertical))))
    }
    /// start/end follow the layout direction (mirrored in RTL), as in Compose.
    func padding(start: CGFloat = 0, top: CGFloat = 0, end: CGFloat = 0, bottom: CGFloat = 0) -> Modifier {
        adding(.paddingRelative(checkPadding(EdgeInsets(left: start, top: top, right: end, bottom: bottom))))
    }
    /// Compose's `absolutePadding(left, top, right, bottom)`: never mirrored.
    func absolutePadding(left: CGFloat = 0, top: CGFloat = 0, right: CGFloat = 0, bottom: CGFloat = 0) -> Modifier {
        adding(.padding(checkPadding(EdgeInsets(left: left, top: top, right: right, bottom: bottom))))
    }
    func padding(_ insets: EdgeInsets) -> Modifier { adding(checkPadding(insets).isRelative ? .paddingRelative(insets) : .padding(insets)) }

    /// x is mirrored in right-to-left layouts (Compose's `offset`); see `absoluteOffset`.
    func offset(x: CGFloat = 0, y: CGFloat = 0) -> Modifier { adding(.offset(x: PixelGrid.dimension(x), y: PixelGrid.dimension(y))) }     // whole pixels, as Compose's
    func absoluteOffset(x: CGFloat = 0, y: CGFloat = 0) -> Modifier { adding(.absoluteOffset(x: PixelGrid.dimension(x), y: PixelGrid.dimension(y))) }
    /// Lambda form: state read here only re-places (no recomposition, no re-measure of content). x is mirrored in right-to-left.
    func offset(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                _ offset: @escaping () -> CGPoint) -> Modifier {
        adding(.offsetBlock(memoLambda(file, line, column, offset)))
    }
    /// The same without the mirroring.
    func absoluteOffset(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                        _ offset: @escaping () -> CGPoint) -> Modifier {
        adding(.absoluteOffsetBlock(memoLambda(file, line, column, offset)))
    }

    func size(_ s: CGFloat) -> Modifier { size(s, s) }
    func size(_ s: CGSize) -> Modifier { size(s.width, s.height) }
    func size(_ w: CGFloat, _ h: CGFloat) -> Modifier { adding(.sizeIn(minW: w, maxW: w, minH: h, maxH: h, enforceIncoming: true)) }
    func width(_ w: CGFloat) -> Modifier { adding(.sizeIn(minW: w, maxW: w, minH: nil, maxH: nil, enforceIncoming: true)) }
    func height(_ h: CGFloat) -> Modifier { adding(.sizeIn(minW: nil, maxW: nil, minH: h, maxH: h, enforceIncoming: true)) }
    func sizeIn(minWidth: CGFloat? = nil, minHeight: CGFloat? = nil, maxWidth: CGFloat? = nil, maxHeight: CGFloat? = nil) -> Modifier {
        adding(.sizeIn(minW: minWidth, maxW: maxWidth, minH: minHeight, maxH: maxHeight, enforceIncoming: true))
    }
    func widthIn(min: CGFloat? = nil, max: CGFloat? = nil) -> Modifier { sizeIn(minWidth: min, maxWidth: max) }
    func heightIn(min: CGFloat? = nil, max: CGFloat? = nil) -> Modifier { sizeIn(minHeight: min, maxHeight: max) }
    /// Ignores incoming constraints (requiredSize).
    func requiredSize(_ w: CGFloat, _ h: CGFloat) -> Modifier { adding(.sizeIn(minW: w, maxW: w, minH: h, maxH: h, enforceIncoming: false)) }
    func requiredWidth(_ w: CGFloat) -> Modifier { adding(.sizeIn(minW: w, maxW: w, minH: nil, maxH: nil, enforceIncoming: false)) }
    func requiredHeight(_ h: CGFloat) -> Modifier { adding(.sizeIn(minW: nil, maxW: nil, minH: h, maxH: h, enforceIncoming: false)) }
    func defaultMinSize(minWidth: CGFloat? = nil, minHeight: CGFloat? = nil) -> Modifier {
        adding(.defaultMinSize(width: minWidth, height: minHeight))
    }

    func fillMaxWidth(_ fraction: CGFloat = 1) -> Modifier { adding(.fillMax(width: fraction, height: nil)) }
    func fillMaxHeight(_ fraction: CGFloat = 1) -> Modifier { adding(.fillMax(width: nil, height: fraction)) }
    func fillMaxSize(_ fraction: CGFloat = 1) -> Modifier { adding(.fillMax(width: fraction, height: fraction)) }
    func wrapContentSize(_ align: Alignment = .center, unbounded: Bool = false) -> Modifier {
        adding(.wrapContent(align, unbounded: unbounded, width: true, height: true))
    }
    func wrapContentWidth(_ align: HAlign = .center, unbounded: Bool = false) -> Modifier {
        adding(.wrapContent(Alignment(align, .center), unbounded: unbounded, width: true, height: false))
    }
    func wrapContentHeight(_ align: VAlign = .center, unbounded: Bool = false) -> Modifier {
        adding(.wrapContent(Alignment(.center, align), unbounded: unbounded, width: false, height: true))
    }
    /// Sizes to `ratio` (width / height). Tries the width constraints first unless
    /// `matchHeightConstraintsFirst`.
    func aspectRatio(_ ratio: CGFloat, matchHeightConstraintsFirst: Bool = false) -> Modifier {
        precondition(ratio > 0, "aspectRatio must be > 0")
        return adding(.aspectRatio(ratio, heightFirst: matchHeightConstraintsFirst))
    }
    func requiredSize(_ s: CGFloat) -> Modifier { requiredSize(s, s) }
    func requiredSizeIn(minWidth: CGFloat? = nil, minHeight: CGFloat? = nil, maxWidth: CGFloat? = nil, maxHeight: CGFloat? = nil) -> Modifier {
        adding(.sizeIn(minW: minWidth, maxW: maxWidth, minH: minHeight, maxH: maxHeight, enforceIncoming: false))
    }
    func requiredWidthIn(min: CGFloat? = nil, max: CGFloat? = nil) -> Modifier { requiredSizeIn(minWidth: min, maxWidth: max) }
    func requiredHeightIn(min: CGFloat? = nil, max: CGFloat? = nil) -> Modifier { requiredSizeIn(minHeight: min, maxHeight: max) }



    // Parent data (RowScope/ColumnScope/BoxScope in Compose).
    func weight(_ w: CGFloat, fill: Bool = true) -> Modifier {
        #if os(Android) || os(Linux)
        precondition(w > 0, "invalid weight; must be greater than zero")
        #endif
        return adding(.weight(w, fill: fill))
    }
    func align(_ a: Alignment) -> Modifier { adding(.align(a)) }
    func matchParentSize() -> Modifier { adding(.matchParentSize) }
}
/// Compose's check, on Android and Linux: padding is never negative. Apple's systems take it, as apps have been doing.
@inline(__always) private func checkPadding(_ p: EdgeInsets) -> EdgeInsets {
    #if os(Android) || os(Linux)
    precondition(p.left >= 0 && p.top >= 0 && p.right >= 0 && p.bottom >= 0, "Padding must be non-negative")
    #else
    assert(p.left >= 0 && p.top >= 0 && p.right >= 0 && p.bottom >= 0, "Padding must be non-negative")
    #endif
    return p
}
#endif
