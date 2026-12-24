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
}
#endif
