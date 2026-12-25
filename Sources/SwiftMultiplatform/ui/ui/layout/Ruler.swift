/*
 * Copyright 2022 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift. Who provides rulers and who reads them is in RulerSource.swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's Ruler: a line that a layout provides (`layout(width, height, rulers: { $0.provides(ruler, 20) })`), and that anything
/// inside it can be placed by (`scope.current(ruler, 0)` in a placement block).
public class Ruler {
    let calculate: ((PlacementScope, CGFloat) -> CGFloat)?
    fileprivate init(_ calculate: ((PlacementScope, CGFloat) -> CGFloat)?) { self.calculate = calculate }
    /// A place in the provider's coordinates, in those of the one that reads it.
    func calculateCoordinate(_ coordinate: CGFloat, _ source: LayoutCoordinates, _ target: LayoutCoordinates) -> CGFloat { preconditionFailure() }
}

/// Compose's VerticalRuler: a line from top to bottom, at an x.
public final class VerticalRuler: Ruler {
    public init() { super.init(nil) }
    private override init(_ c: ((PlacementScope, CGFloat) -> CGFloat)?) { super.init(c) }
    override func calculateCoordinate(_ coordinate: CGFloat, _ source: LayoutCoordinates, _ target: LayoutCoordinates) -> CGFloat {
        target.localPositionOf(source, CGPoint(x: coordinate, y: source.size.height / 2)).x
    }
    /// The one furthest right of those that are provided.
    public static func maxOf(_ rulers: VerticalRuler...) -> VerticalRuler { maxOf(rulers) }
    public static func maxOf(_ rulers: [VerticalRuler]) -> VerticalRuler { derived { $0.mergeRulerValues(true, rulers, $1) } }
    /// The one furthest left of those that are provided.
    public static func minOf(_ rulers: VerticalRuler...) -> VerticalRuler { minOf(rulers) }
    public static func minOf(_ rulers: [VerticalRuler]) -> VerticalRuler { derived { $0.mergeRulerValues(false, rulers, $1) } }
    /// One calculated from others, where it is read.
    public static func derived(_ calculation: @escaping (PlacementScope, _ defaultValue: CGFloat) -> CGFloat) -> VerticalRuler { VerticalRuler(calculation) }
}

/// Compose's HorizontalRuler: a line from side to side, at a y.
public final class HorizontalRuler: Ruler {
    public init() { super.init(nil) }
    private override init(_ c: ((PlacementScope, CGFloat) -> CGFloat)?) { super.init(c) }
    override func calculateCoordinate(_ coordinate: CGFloat, _ source: LayoutCoordinates, _ target: LayoutCoordinates) -> CGFloat {
        target.localPositionOf(source, CGPoint(x: source.size.width / 2, y: coordinate)).y
    }
    /// The lowest of those that are provided.
    public static func maxOf(_ rulers: HorizontalRuler...) -> HorizontalRuler { maxOf(rulers) }
    public static func maxOf(_ rulers: [HorizontalRuler]) -> HorizontalRuler { derived { $0.mergeRulerValues(true, rulers, $1) } }
    /// The highest of those that are provided.
    public static func minOf(_ rulers: HorizontalRuler...) -> HorizontalRuler { minOf(rulers) }
    public static func minOf(_ rulers: [HorizontalRuler]) -> HorizontalRuler { derived { $0.mergeRulerValues(false, rulers, $1) } }
    /// One calculated from others, where it is read.
    public static func derived(_ calculation: @escaping (PlacementScope, _ defaultValue: CGFloat) -> CGFloat) -> HorizontalRuler { HorizontalRuler(calculation) }
}

private extension PlacementScope {
    func mergeRulerValues(_ useGreater: Bool, _ rulers: [Ruler], _ defaultValue: CGFloat) -> CGFloat {
        var value = CGFloat.nan
        for r in rulers {
            let next = current(r, .nan)
            // As Google's: a missing ruler counts as the smaller one, though its documentation says that only provided rulers count.
            if value.isNaN || useGreater == (next > value) { value = next }
        }
        return value.isNaN ? defaultValue : value
    }
}

/// Compose's RulerScope: provides rulers, in the layout's own coordinates.
public final class RulerScope {
    /// The layout that provides them. Read it, and the rulers are provided anew when that moves.
    public let coordinates: LayoutCoordinates
    let layoutDirection: LayoutDirection
    private(set) var values: [ObjectIdentifier: (ruler: Ruler, value: CGFloat)] = [:]
    init(_ c: LayoutCoordinates, _ d: LayoutDirection) { coordinates = c; layoutDirection = d }
    /// Compose's `ruler provides value`.
    public func provides(_ ruler: Ruler, _ value: CGFloat) { values[ObjectIdentifier(ruler)] = (ruler, value) }
    /// Compose's `ruler providesRelative value`: from the side where the layout direction begins.
    public func providesRelative(_ ruler: VerticalRuler, _ value: CGFloat) { provides(ruler, layoutDirection == .ltr ? value : coordinates.size.width - value) }
}
#endif
