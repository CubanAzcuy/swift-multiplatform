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

/// Compose's Constraints (in points). `.infinity` max means unbounded.
public struct Constraints: Hashable {
    public var minW: CGFloat, maxW: CGFloat, minH: CGFloat, maxH: CGFloat
    public init(minW: CGFloat = 0, maxW: CGFloat = .infinity, minH: CGFloat = 0, maxH: CGFloat = .infinity) {
        self.minW = minW; self.maxW = maxW; self.minH = minH; self.maxH = maxH
        // Compose's `requirePrecondition` for a mistake: always on Android and Linux, in debug builds on Apple.
        #if os(Android) || os(Linux)
        precondition(Self.isValid(minW, maxW, minH, maxH), Self.refusal(minW, maxW, minH, maxH))
        #else
        assert(Self.isValid(minW, maxW, minH, maxH), Self.refusal(minW, maxW, minH, maxH))
        #endif
    }
    /// NaN passes (a measure of ours gone wrong, not the caller's mistake), and so does what rounding leaves over in sums of points.
    static func isValid(_ minW: CGFloat, _ maxW: CGFloat, _ minH: CGFloat, _ maxH: CGFloat) -> Bool {
        !(minW > maxW + 0.01 || minH > maxH + 0.01 || minW < -0.01 || minH < -0.01)
    }
    private static func refusal(_ minW: CGFloat, _ maxW: CGFloat, _ minH: CGFloat, _ maxH: CGFloat) -> String {
        "maxWidth(\(maxW)) must be >= than minWidth(\(minW)), maxHeight(\(maxH)) must be >= than minHeight(\(minH)), "
            + "minWidth(\(minW)) and minHeight(\(minH)) must be >= 0"
    }

    // Compose names
    public var minWidth: CGFloat { minW }
    public var maxWidth: CGFloat { maxW }
    public var minHeight: CGFloat { minH }
    public var maxHeight: CGFloat { maxH }
    public var hasBoundedWidth: Bool { maxW.isFinite }
    public var hasBoundedHeight: Bool { maxH.isFinite }
    public var hasFixedWidth: Bool { minW == maxW }
    public var hasFixedHeight: Bool { minH == maxH }
    public var isZero: Bool { maxW == 0 || maxH == 0 }
    public static let Infinity = CGFloat.infinity

    /// The same maximums, with no minimum.
    public func copyMaxDimensions() -> Constraints { Constraints(maxW: maxW, maxH: maxH) }
    public func isSatisfiedBy(_ s: IntSize) -> Bool {
        let w = CGFloat(s.width), h = CGFloat(s.height)
        return w >= minW && w <= maxW && h >= minH && h <= maxH
    }
    public func constrain(_ s: IntSize) -> IntSize { constrain(s.toSize()).round() }
    // Points are not packed into bits here, so every size fits and there is nothing to cut down.
    public static func fitPrioritizingWidth(minWidth: CGFloat, maxWidth: CGFloat, minHeight: CGFloat, maxHeight: CGFloat) -> Constraints {
        Constraints(minW: minWidth, maxW: maxWidth, minH: minHeight, maxH: maxHeight)
    }
    public static func fitPrioritizingHeight(minWidth: CGFloat, maxWidth: CGFloat, minHeight: CGFloat, maxHeight: CGFloat) -> Constraints {
        Constraints(minW: minWidth, maxW: maxWidth, minH: minHeight, maxH: maxHeight)
    }
    public static func restrictConstraints(minWidth: CGFloat, maxWidth: CGFloat, minHeight: CGFloat, maxHeight: CGFloat,
                                           prioritizeWidth: Bool = true) -> Constraints {
        prioritizeWidth ? fitPrioritizingWidth(minWidth: minWidth, maxWidth: maxWidth, minHeight: minHeight, maxHeight: maxHeight)
            : fitPrioritizingHeight(minWidth: minWidth, maxWidth: maxWidth, minHeight: minHeight, maxHeight: maxHeight)
    }

    public static func fixed(width: CGFloat, height: CGFloat) -> Constraints {
        Constraints(minW: width, maxW: width, minH: height, maxH: height)
    }
    public static func fixedWidth(_ width: CGFloat) -> Constraints { Constraints(minW: width, maxW: width) }
    public static func fixedHeight(_ height: CGFloat) -> Constraints { Constraints(minH: height, maxH: height) }

    public func constrain(_ s: CGSize) -> CGSize {
        CGSize(width: constrainWidth(s.width), height: constrainHeight(s.height))
    }
    public func constrainWidth(_ w: CGFloat) -> CGFloat { min(max(w, minW), maxW) }
    public func constrainHeight(_ h: CGFloat) -> CGFloat { min(max(h, minH), maxH) }

    /// Constrains `other` to fit inside these constraints (Compose's `constrain(Constraints)`).
    public func constrain(_ other: Constraints) -> Constraints {
        Constraints(minW: constrainWidth(other.minW), maxW: constrainWidth(other.maxW),
                    minH: constrainHeight(other.minH), maxH: constrainHeight(other.maxH))
    }

    /// Shrinks (negative) or grows the constraints by the given amounts, never below zero.
    public func offset(horizontal: CGFloat = 0, vertical: CGFloat = 0) -> Constraints {
        Constraints(minW: max(0, minW + horizontal), maxW: max(0, maxW + horizontal),
                    minH: max(0, minH + vertical), maxH: max(0, maxH + vertical))
    }

    public func copy(minWidth: CGFloat? = nil, maxWidth: CGFloat? = nil, minHeight: CGFloat? = nil, maxHeight: CGFloat? = nil) -> Constraints {
        Constraints(minW: minWidth ?? minW, maxW: maxWidth ?? maxW, minH: minHeight ?? minH, maxH: maxHeight ?? maxH)
    }

    public var loosened: Constraints { Constraints(minW: 0, maxW: maxW, minH: 0, maxH: maxH) }
    func deflated(by p: EdgeInsets) -> Constraints {
        let h = p.left + p.right, v = p.top + p.bottom
        return Constraints(minW: max(0, minW - h), maxW: max(0, maxW - h), minH: max(0, minH - v), maxH: max(0, maxH - v))
    }
}
#endif
