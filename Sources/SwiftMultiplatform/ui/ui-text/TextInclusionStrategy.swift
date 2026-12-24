/*
 * Copyright 2023 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 *
 * Modified for SwiftMultiplatform: translated to Swift.
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public struct TextInclusionStrategy {
    private let included: (CGRect, CGRect) -> Bool
    public init(_ included: @escaping (_ textBounds: CGRect, _ rect: CGRect) -> Bool) { self.included = included }
    public func isIncluded(_ textBounds: CGRect, _ rect: CGRect) -> Bool { included(textBounds, rect) }

    public static let AnyOverlap = TextInclusionStrategy { $0.overlaps($1) }
    public static let ContainsAll = TextInclusionStrategy { text, rect in
        !rect.isEmpty && text.minX >= rect.minX && text.maxX <= rect.maxX && text.minY >= rect.minY && text.maxY <= rect.maxY
    }
    public static let ContainsCenter = TextInclusionStrategy { text, rect in rect.contains(CGPoint(x: text.midX, y: text.midY)) }
}
#endif
