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

/// Compose's PaddingValues.
public typealias PaddingValues = EdgeInsets

/// Insets for padding/contentPadding (Compose's PaddingValues). Made with `start` or `end` it mirrors in right-to-left layouts:
/// `left` then holds the start and `right` the end. Made with `left` and `right` it never mirrors.
public struct EdgeInsets: Equatable {
    public var left, top, right, bottom: CGFloat
    /// `left` is the start and `right` the end.
    public private(set) var isRelative = false
    public init(start: CGFloat, top: CGFloat = 0, end: CGFloat = 0, bottom: CGFloat = 0) {
        self.init(left: start, top: top, right: end, bottom: bottom)
        isRelative = true
    }
    public init(top: CGFloat = 0, end: CGFloat, bottom: CGFloat = 0) {
        self.init(start: 0, top: top, end: end, bottom: bottom)
    }
    public init(left: CGFloat = 0, top: CGFloat = 0, right: CGFloat = 0, bottom: CGFloat = 0) {
        self.left = left; self.top = top; self.right = right; self.bottom = bottom
    }
    public init(all: CGFloat) { self.init(left: all, top: all, right: all, bottom: all) }
    public init(horizontal: CGFloat = 0, vertical: CGFloat = 0) {
        self.init(left: horizontal, top: vertical, right: horizontal, bottom: vertical)
    }

    /// `PaddingValues.Zero`.
    public static let Zero = EdgeInsets()

    public func calculateLeftPadding(_ layoutDirection: LayoutDirection) -> CGFloat { isRelative && layoutDirection == .rtl ? right : left }
    public func calculateTopPadding() -> CGFloat { top }
    public func calculateRightPadding(_ layoutDirection: LayoutDirection) -> CGFloat { isRelative && layoutDirection == .rtl ? left : right }
    public func calculateBottomPadding() -> CGFloat { bottom }
    public func calculateStartPadding(_ layoutDirection: LayoutDirection) -> CGFloat { isRelative || layoutDirection == .ltr ? left : right }
    public func calculateEndPadding(_ layoutDirection: LayoutDirection) -> CGFloat { isRelative || layoutDirection == .ltr ? right : left }

    /// A sum or difference with a part that mirrors mirrors as a whole (a part with the same left and right doesn't care).
    public static func + (a: EdgeInsets, b: EdgeInsets) -> EdgeInsets {
        var r = EdgeInsets(left: a.left + b.left, top: a.top + b.top, right: a.right + b.right, bottom: a.bottom + b.bottom)
        // Only a part that differs left from right has anything to mirror.
        r.isRelative = (a.isRelative && a.left != a.right) || (b.isRelative && b.left != b.right)
        return r
    }
    /// Never below zero.
    public static func - (a: EdgeInsets, b: EdgeInsets) -> EdgeInsets {
        var r = EdgeInsets(left: max(0, a.left - b.left), top: max(0, a.top - b.top), right: max(0, a.right - b.right), bottom: max(0, a.bottom - b.bottom))
        // Only a part that differs left from right has anything to mirror.
        r.isRelative = (a.isRelative && a.left != a.right) || (b.isRelative && b.left != b.right)
        return r
    }
}
#endif
