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

/// Main-axis placement for Row/Column/LazyColumn (Compose's Arrangement.Horizontal/Vertical).
/// One type serves both axes; `top`/`bottom` are aliases of `start`/`end`.
public struct Arrangement: Equatable {
    enum Mode: Equatable { case start, end, center, spaceBetween, spaceAround, spaceEvenly }
    let mode: Mode
    /// Fixed gap between items (Compose's `Arrangement.spacing`); 0 for the space* arrangements.
    public let spacing: CGFloat

    init(_ mode: Mode, spacing: CGFloat = 0) { self.mode = mode; self.spacing = spacing }

    public static let start = Arrangement(.start)
    public static let end = Arrangement(.end)
    public static let center = Arrangement(.center)
    public static let top = Arrangement(.start)
    public static let bottom = Arrangement(.end)
    public static let spaceBetween = Arrangement(.spaceBetween)
    public static let spaceAround = Arrangement(.spaceAround)
    public static let spaceEvenly = Arrangement(.spaceEvenly)

    /// Fixed space between items; the group sits at `alignment` when there is room left over.
    public static func spacedBy(_ space: CGFloat, alignment: HAlign = .start) -> Arrangement {
        switch alignment {
        case .start: return Arrangement(.start, spacing: space)
        case .center: return Arrangement(.center, spacing: space)
        case .end: return Arrangement(.end, spacing: space)
        }
    }

    public static func spacedBy(_ space: CGFloat, alignment: VAlign) -> Arrangement {
        switch alignment {
        case .top: return Arrangement(.start, spacing: space)
        case .center: return Arrangement(.center, spacing: space)
        case .bottom: return Arrangement(.end, spacing: space)
        }
    }

    /// Compose's `Arrangement.aligned`: the items side by side at `alignment`.
    public static func aligned(_ alignment: HAlign) -> Arrangement { alignment == .start ? .start : alignment == .end ? .end : .center }
    public static func aligned(_ alignment: VAlign) -> Arrangement { alignment == .top ? .top : alignment == .bottom ? .bottom : .center }

    /// Arrangements that ignore layout direction. Until RTL lands these equal the relative ones.
    public enum Absolute {
        public static let left = Arrangement.start
        public static let right = Arrangement.end
        public static let center = Arrangement.center
        public static let spaceBetween = Arrangement.spaceBetween
        public static let spaceAround = Arrangement.spaceAround
        public static let spaceEvenly = Arrangement.spaceEvenly
        public static func spacedBy(_ space: CGFloat) -> Arrangement { .spacedBy(space) }
    }

    /// Offsets of each item along the main axis (rounded to pixels, as Compose).
    public func arrange(_ total: CGFloat, _ sizes: [CGFloat]) -> [CGFloat] {
        let n = sizes.count
        guard n > 0 else { return [] }
        let sum = sizes.reduce(0, +)
        var out = [CGFloat](repeating: 0, count: n)
        func lay(start: CGFloat, gap: CGFloat) {
            var x = start
            for i in 0..<n { out[i] = PixelGrid.round(x); x += sizes[i] + gap }
        }
        let spacing = PixelGrid.dimension(self.spacing)
        switch mode {
        case .start, .end, .center:
            if spacing != 0 {
                // As Compose's SpacedAligned: nothing starts past the end, and the group moves only into free room.
                var occupied: CGFloat = 0, last: CGFloat = 0
                for i in 0..<n {
                    out[i] = min(occupied, total - sizes[i])
                    last = min(spacing, total - out[i] - sizes[i])
                    occupied = out[i] + sizes[i] + last
                }
                let free = total - (occupied - last)
                let shift = free > 0 ? mode == .end ? free : mode == .center ? free / 2 : 0 : 0
                return out.map { PixelGrid.round($0 + shift) }
            }
            lay(start: mode == .start ? 0 : mode == .end ? total - sum : (total - sum) / 2, gap: 0)
        // Items that don't fit overlap: the gap goes below zero.
        case .spaceBetween:
            lay(start: 0, gap: n == 1 ? 0 : (total - sum) / CGFloat(n - 1))
        case .spaceAround:
            let gap = (total - sum) / CGFloat(n)
            lay(start: gap / 2, gap: gap)
        case .spaceEvenly:
            let gap = (total - sum) / CGFloat(n + 1)
            lay(start: gap, gap: gap)
        }
        return out
    }
}
#endif
