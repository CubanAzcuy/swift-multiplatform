#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

/// SwiftUI's `Axis.Set`, for `ViewThatFits`.
public struct AxisSet: OptionSet, Hashable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let horizontal = AxisSet(rawValue: 1), vertical = AxisSet(rawValue: 2)
}

/// SwiftUI's `ViewThatFits(in:) { … }`: the first of `views` whose ideal size fits, or else the last.
public func ViewThatFits(in axes: AxisSet = [.horizontal, .vertical], modifier: Modifier = .empty,
                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, _ views: (() -> Void)...) {
    SubcomposeLayout(modifier, file: file, line: line, column: column) { scope, c in
        for (i, view) in views.enumerated() {
            let children = scope.subcompose(i, view)
            if i < views.count - 1 {
                let wide = axes.contains(.horizontal) && (children.map { $0.maxIntrinsicWidth(.infinity) }.max() ?? 0) > c.maxW + 0.01
                let high = axes.contains(.vertical) && (children.map { $0.maxIntrinsicHeight(c.maxW) }.max() ?? 0) > c.maxH + 0.01
                if wide || high { continue }
            }
            let placed = children.map { $0.measure(c.loosened) }
            return scope.layout(c.constrainWidth(placed.map(\.width).max() ?? 0), c.constrainHeight(placed.map(\.height).max() ?? 0)) { _ in
                for p in placed { p.placeRelative(x: 0, y: 0) }
            }
        }
        return scope.layout(c.minW, c.minH) { _ in }
    }
}
#endif
