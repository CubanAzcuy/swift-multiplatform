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

/// Insets for padding/contentPadding (Compose's PaddingValues).
public struct EdgeInsets: Equatable {
    public var left, top, right, bottom: CGFloat
    public init(left: CGFloat = 0, top: CGFloat = 0, right: CGFloat = 0, bottom: CGFloat = 0) {
        self.left = left; self.top = top; self.right = right; self.bottom = bottom
    }
    public init(all: CGFloat) { self.init(left: all, top: all, right: all, bottom: all) }
    public init(horizontal: CGFloat = 0, vertical: CGFloat = 0) {
        self.init(left: horizontal, top: vertical, right: horizontal, bottom: vertical)
    }

    /// `PaddingValues.Zero`.
    public static let Zero = EdgeInsets()

    public func calculateLeftPadding(_ layoutDirection: LayoutDirection) -> CGFloat { left }
    public func calculateTopPadding() -> CGFloat { top }
    public func calculateRightPadding(_ layoutDirection: LayoutDirection) -> CGFloat { right }
    public func calculateBottomPadding() -> CGFloat { bottom }
    public func calculateStartPadding(_ layoutDirection: LayoutDirection) -> CGFloat { layoutDirection == .ltr ? left : right }
    public func calculateEndPadding(_ layoutDirection: LayoutDirection) -> CGFloat { layoutDirection == .ltr ? right : left }

    public static func + (a: EdgeInsets, b: EdgeInsets) -> EdgeInsets {
        EdgeInsets(left: a.left + b.left, top: a.top + b.top, right: a.right + b.right, bottom: a.bottom + b.bottom)
    }
    /// Never below zero.
    public static func - (a: EdgeInsets, b: EdgeInsets) -> EdgeInsets {
        EdgeInsets(left: max(0, a.left - b.left), top: max(0, a.top - b.top), right: max(0, a.right - b.right), bottom: max(0, a.bottom - b.bottom))
    }
}
#endif
