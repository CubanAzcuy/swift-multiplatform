/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit

public enum HAlign: Equatable {
    case start, center, end
    func offset(_ free: CGFloat) -> CGFloat {
        switch self { case .start: return 0; case .center: return (free / 2).rounded(); case .end: return free }
    }
}

public enum VAlign: Equatable {
    case top, center, bottom
    func offset(_ free: CGFloat) -> CGFloat {
        switch self { case .top: return 0; case .center: return (free / 2).rounded(); case .bottom: return free }
    }
}

public struct Alignment: Equatable {
    public var h: HAlign
    public var v: VAlign
    public init(_ h: HAlign, _ v: VAlign) { self.h = h; self.v = v }
    public static let topStart = Alignment(.start, .top)
    public static let center = Alignment(.center, .center)
    public static let bottomEnd = Alignment(.end, .bottom)
    public static let topCenter = Alignment(.center, .top)
    public static let topEnd = Alignment(.end, .top)
    public static let centerStart = Alignment(.start, .center)
    public static let centerEnd = Alignment(.end, .center)
    public static let bottomStart = Alignment(.start, .bottom)
    public static let bottomCenter = Alignment(.center, .bottom)

    /// Compose's `Alignment.align(size, space, layoutDirection)`: offset of `size` inside `space`.
    public func align(_ size: CGSize, _ space: CGSize, _ layoutDirection: LayoutDirection = .ltr) -> CGPoint {
        let fw = space.width - size.width, fh = space.height - size.height
        var x = h.offset(fw)
        if layoutDirection == .rtl { x = fw - x }
        return CGPoint(x: x, y: v.offset(fh))
    }
}
#endif
