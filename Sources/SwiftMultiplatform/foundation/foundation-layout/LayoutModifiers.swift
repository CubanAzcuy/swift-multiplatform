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
    __consuming func padding(_ all: CGFloat) -> Modifier { adding(.padding(checkPadding(EdgeInsets(all: all)))) }
    __consuming func padding(horizontal: CGFloat = 0, vertical: CGFloat = 0) -> Modifier {
        adding(.padding(checkPadding(EdgeInsets(horizontal: horizontal, vertical: vertical))))
    }
    /// start/end follow the layout direction (mirrored in RTL), as in Compose.
    __consuming func padding(start: CGFloat = 0, top: CGFloat = 0, end: CGFloat = 0, bottom: CGFloat = 0) -> Modifier {
        adding(.paddingRelative(checkPadding(EdgeInsets(left: start, top: top, right: end, bottom: bottom))))
    }
    /// Compose's `absolutePadding(left, top, right, bottom)`: never mirrored.
    __consuming func absolutePadding(left: CGFloat = 0, top: CGFloat = 0, right: CGFloat = 0, bottom: CGFloat = 0) -> Modifier {
        adding(.padding(checkPadding(EdgeInsets(left: left, top: top, right: right, bottom: bottom))))
    }
    __consuming func padding(_ insets: EdgeInsets) -> Modifier { adding(checkPadding(insets).isRelative ? .paddingRelative(insets) : .padding(insets)) }

    /// x is mirrored in right-to-left layouts (Compose's `offset`); see `absoluteOffset`.
    __consuming func offset(x: CGFloat = 0, y: CGFloat = 0) -> Modifier { adding(.offset(x: PixelGrid.dimension(x), y: PixelGrid.dimension(y))) }     // whole pixels, as Compose's
    __consuming func absoluteOffset(x: CGFloat = 0, y: CGFloat = 0) -> Modifier { adding(.absoluteOffset(x: PixelGrid.dimension(x), y: PixelGrid.dimension(y))) }
    /// Lambda form: state read here only re-places (no recomposition, no re-measure of content). x is mirrored in right-to-left.
    __consuming func offset(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                _ offset: @escaping () -> CGPoint) -> Modifier {
        adding(.offsetBlock(memoLambda(file, line, column, offset)))
    }
    /// The same without the mirroring.
    __consuming func absoluteOffset(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                        _ offset: @escaping () -> CGPoint) -> Modifier {
        adding(.absoluteOffsetBlock(memoLambda(file, line, column, offset)))
    }

    __consuming func size(_ s: CGFloat) -> Modifier { size(s, s) }
    __consuming func size(_ s: CGSize) -> Modifier { size(s.width, s.height) }
    __consuming func size(_ w: CGFloat, _ h: CGFloat) -> Modifier { adding(.sizeIn(minW: w, maxW: w, minH: h, maxH: h, enforceIncoming: true)) }
    __consuming func width(_ w: CGFloat) -> Modifier { adding(.sizeIn(minW: w, maxW: w, minH: nil, maxH: nil, enforceIncoming: true)) }
    __consuming func height(_ h: CGFloat) -> Modifier { adding(.sizeIn(minW: nil, maxW: nil, minH: h, maxH: h, enforceIncoming: true)) }
    __consuming func sizeIn(minWidth: CGFloat? = nil, minHeight: CGFloat? = nil, maxWidth: CGFloat? = nil, maxHeight: CGFloat? = nil) -> Modifier {
        adding(.sizeIn(minW: minWidth, maxW: maxWidth, minH: minHeight, maxH: maxHeight, enforceIncoming: true))
    }
    __consuming func widthIn(min: CGFloat? = nil, max: CGFloat? = nil) -> Modifier { sizeIn(minWidth: min, maxWidth: max) }
    __consuming func heightIn(min: CGFloat? = nil, max: CGFloat? = nil) -> Modifier { sizeIn(minHeight: min, maxHeight: max) }
    /// Ignores incoming constraints (requiredSize).
    __consuming func requiredSize(_ w: CGFloat, _ h: CGFloat) -> Modifier { adding(.sizeIn(minW: w, maxW: w, minH: h, maxH: h, enforceIncoming: false)) }
    __consuming func requiredWidth(_ w: CGFloat) -> Modifier { adding(.sizeIn(minW: w, maxW: w, minH: nil, maxH: nil, enforceIncoming: false)) }
    __consuming func requiredHeight(_ h: CGFloat) -> Modifier { adding(.sizeIn(minW: nil, maxW: nil, minH: h, maxH: h, enforceIncoming: false)) }
    __consuming func defaultMinSize(minWidth: CGFloat? = nil, minHeight: CGFloat? = nil) -> Modifier {
        adding(.defaultMinSize(width: minWidth, height: minHeight))
    }

    __consuming func fillMaxWidth(_ fraction: CGFloat = 1) -> Modifier { adding(.fillMax(width: fraction, height: nil)) }
    __consuming func fillMaxHeight(_ fraction: CGFloat = 1) -> Modifier { adding(.fillMax(width: nil, height: fraction)) }
    __consuming func fillMaxSize(_ fraction: CGFloat = 1) -> Modifier { adding(.fillMax(width: fraction, height: fraction)) }
    __consuming func wrapContentSize(_ align: Alignment = .center, unbounded: Bool = false) -> Modifier {
        adding(.wrapContent(align, unbounded: unbounded, width: true, height: true))
    }
    __consuming func wrapContentWidth(_ align: HAlign = .center, unbounded: Bool = false) -> Modifier {
        adding(.wrapContent(Alignment(align, .center), unbounded: unbounded, width: true, height: false))
    }
    __consuming func wrapContentHeight(_ align: VAlign = .center, unbounded: Bool = false) -> Modifier {
        adding(.wrapContent(Alignment(.center, align), unbounded: unbounded, width: false, height: true))
    }
    /// Sizes to `ratio` (width / height). Tries the width constraints first unless
    /// `matchHeightConstraintsFirst`.
    __consuming func aspectRatio(_ ratio: CGFloat, matchHeightConstraintsFirst: Bool = false) -> Modifier {
        precondition(ratio > 0, "aspectRatio must be > 0")
        return adding(.aspectRatio(ratio, heightFirst: matchHeightConstraintsFirst))
    }
    __consuming func requiredSize(_ s: CGFloat) -> Modifier { requiredSize(s, s) }
    __consuming func requiredSizeIn(minWidth: CGFloat? = nil, minHeight: CGFloat? = nil, maxWidth: CGFloat? = nil, maxHeight: CGFloat? = nil) -> Modifier {
        adding(.sizeIn(minW: minWidth, maxW: maxWidth, minH: minHeight, maxH: maxHeight, enforceIncoming: false))
    }
    __consuming func requiredWidthIn(min: CGFloat? = nil, max: CGFloat? = nil) -> Modifier { requiredSizeIn(minWidth: min, maxWidth: max) }
    __consuming func requiredHeightIn(min: CGFloat? = nil, max: CGFloat? = nil) -> Modifier { requiredSizeIn(minHeight: min, maxHeight: max) }



    // Parent data (RowScope/ColumnScope/BoxScope in Compose).
    __consuming func weight(_ w: CGFloat, fill: Bool = true) -> Modifier {
        #if os(Android) || os(Linux)
        precondition(w > 0, "invalid weight; must be greater than zero")
        #endif
        return adding(.weight(w, fill: fill))
    }
    __consuming func align(_ a: Alignment) -> Modifier { adding(.align(a)) }
    __consuming func matchParentSize() -> Modifier { adding(.matchParentSize) }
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
