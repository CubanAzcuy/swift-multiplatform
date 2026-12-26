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
    public typealias Arrange = (_ totalSize: CGFloat, _ sizes: [CGFloat], _ layoutDirection: LayoutDirection) -> [CGFloat]
    enum Mode: Equatable { case start, end, center, spaceBetween, spaceAround, spaceEvenly, aligned(CGFloat), custom(Own)
        static func == (a: Mode, b: Mode) -> Bool {
            switch (a, b) {
            case (.start, .start), (.end, .end), (.center, .center), (.spaceBetween, .spaceBetween), (.spaceAround, .spaceAround), (.spaceEvenly, .spaceEvenly): true
            case let (.aligned(x), .aligned(y)): x == y
            case let (.custom(x), .custom(y)): x == y
            default: false
            }
        }
    }
    struct Own: Equatable {
        let arrange: Arrange
        static func == (a: Own, b: Own) -> Bool { SameFunction(a.arrange) == SameFunction(b.arrange) }
    }
    var isCustom: Bool { if case .custom = mode { true } else { false } }
    let mode: Mode
    /// Fixed gap between items (Compose's `Arrangement.spacing`); 0 for the space* arrangements.
    public let spacing: CGFloat

    /// Arrangement.Absolute's: a Row doesn't mirror it in right-to-left.
    let absolute: Bool
    /// The gap stays as given, not on whole pixels: a few measured Cupertino controls keep their size this way.
    var exact = false
    /// Where an alignment that asks for a side (`AbsoluteAlignment.Left`) puts the group before a right-to-left Row mirrors it.
    var rtlPart: CGFloat?
    /// The gap a Row, Column or flow layout leaves: whole pixels, as Compose's `spacing.roundToPx()`.
    var pixelSpacing: CGFloat { exact ? spacing : PixelGrid.round(spacing) }
    static func exactly(_ space: CGFloat) -> Arrangement { var a = spacedBy(space); a.exact = true; return a }

    init(_ mode: Mode, spacing: CGFloat = 0, absolute: Bool = false) { self.mode = mode; self.spacing = spacing; self.absolute = absolute }

    /// An arrangement of your own (Compose's `Arrangement.Horizontal` / `Vertical` written by hand): where each item starts, from
    /// the room there is, their sizes and the layout direction. Positions are from the left, as Compose's `outPositions`.
    /// `spacing` is what a Row or Column leaves between items when it measures.
    public init(spacing: CGFloat = 0, _ arrange: @escaping Arrange) { self.init(.custom(Own(arrange: arrange)), spacing: spacing, absolute: true) }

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
        let a = aligned(alignment)
        var spaced = Arrangement(a.mode, spacing: space); spaced.rtlPart = a.rtlPart
        return spaced
    }

    public static func spacedBy(_ space: CGFloat, alignment: VAlign) -> Arrangement {
        Arrangement(aligned(alignment).mode, spacing: space)
    }

    /// Compose's `Arrangement.aligned`: the items side by side at `alignment`.
    public static func aligned(_ alignment: HAlign) -> Arrangement {
        if alignment == .start { return .start }
        if alignment == .end { return .end }
        if alignment == .center { return .center }
        var a = Arrangement(.aligned(alignment.fraction(rtl: false)))
        if case .bias = alignment.kind {} else { a.rtlPart = 1 - alignment.fraction(rtl: true) }
        return a
    }
    public static func aligned(_ alignment: VAlign) -> Arrangement { alignment == .top ? .top : alignment == .bottom ? .bottom : alignment == .center ? .center : Arrangement(.aligned(alignment.fraction)) }

    /// Arrangements that ignore layout direction.
    public enum Absolute {
        public static let left = Arrangement(.start, absolute: true)
        public static let right = Arrangement(.end, absolute: true)
        public static let center = Arrangement(.center, absolute: true)
        public static let spaceBetween = Arrangement(.spaceBetween, absolute: true)
        public static let spaceAround = Arrangement(.spaceAround, absolute: true)
        public static let spaceEvenly = Arrangement(.spaceEvenly, absolute: true)
        public static func spacedBy(_ space: CGFloat, alignment: HAlign = .start) -> Arrangement {
            Arrangement(Arrangement.spacedBy(space, alignment: alignment).mode, spacing: space, absolute: true)
        }
        public static func spacedBy(_ space: CGFloat, alignment: VAlign) -> Arrangement { .spacedBy(space, alignment: alignment) }
        public static func aligned(_ alignment: HAlign) -> Arrangement { Arrangement(Arrangement.aligned(alignment).mode, absolute: true) }
        public static func aligned(_ alignment: VAlign) -> Arrangement { .aligned(alignment) }
    }

    /// Offsets of each item along the main axis (rounded to pixels, as Compose).
    public func arrange(_ total: CGFloat, _ sizes: [CGFloat], _ layoutDirection: LayoutDirection = .ltr) -> [CGFloat] {
        var out = placed(total, sizes, layoutDirection)
        if layoutDirection == .rtl, !absolute, !isCustom { for i in out.indices { out[i] = total - out[i] - sizes[i] } }
        return out
    }

    /// `arrange` for a Row or flow layout, which mirrors the built-in arrangements' positions itself.
    func placed(_ total: CGFloat, _ sizes: [CGFloat], _ layoutDirection: LayoutDirection) -> [CGFloat] {
        let n = sizes.count
        guard n > 0 else { return [] }
        if case .custom(let own) = mode { return own.arrange(total, sizes, layoutDirection).map { PixelGrid.round($0) } }
        let sum = sizes.reduce(0, +)
        var out = [CGFloat](repeating: 0, count: n)
        func lay(start: CGFloat, gap: CGFloat) {
            var x = start
            for i in 0..<n { out[i] = PixelGrid.round(x); x += sizes[i] + gap }
        }
        let spacing = pixelSpacing
        switch mode {
        case .custom: break
        case .start, .end, .center, .aligned:
            // Where the group goes in the room that is left.
            let part: CGFloat
            switch mode { case .end: part = 1; case .center: part = 0.5; case .aligned(let f): part = layoutDirection == .rtl && !absolute ? rtlPart ?? f : f; default: part = 0 }
            if spacing != 0 {
                // As Compose's SpacedAligned: nothing starts past the end, and the group moves only into free room.
                var occupied: CGFloat = 0, last: CGFloat = 0
                for i in 0..<n {
                    out[i] = min(occupied, total - sizes[i])
                    last = min(spacing, total - out[i] - sizes[i])
                    occupied = out[i] + sizes[i] + last
                }
                let free = total - (occupied - last)
                let shift = free > 0 ? free * part : 0
                return out.map { PixelGrid.round($0 + shift) }
            }
            lay(start: (total - sum) * part, gap: 0)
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
