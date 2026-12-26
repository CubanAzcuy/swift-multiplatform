/*
 * Copyright 2025 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Sizes are points, so shares are not rounded to whole pixels; the scope's
// receiver is the closure's parameter, and `Modifier.flex` is not limited to a FlexBoxScope.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's `FlexBox`: CSS flexbox. `config` says the direction, wrapping, alignment and gaps; `Modifier.flex` what one child does.
public func FlexBox(_ modifier: Modifier = .empty, config: FlexBoxConfig = .empty,
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: () -> Void) {
    Layout(modifier, measurePolicy: FlexBoxMeasurePolicy(config: config), file: file, line: line, column: column, content: content)
}

public extension Modifier {
    /// Compose's `FlexBoxScope.flex`: grow, shrink, basis, order and alignSelf of this child.
    __consuming func flex(_ flexConfig: FlexConfig) -> Modifier { then(FlexBoxChildElement(config: flexConfig)) }
    __consuming func flex(_ flexConfig: @escaping (FlexConfigScope) -> Void) -> Modifier { flex(FlexConfig(flexConfig)) }
}

// MARK: - Values

public enum FlexDirection: Equatable {
    case row, column, rowReverse, columnReverse
    public static let Row = FlexDirection.row, Column = FlexDirection.column, RowReverse = FlexDirection.rowReverse, ColumnReverse = FlexDirection.columnReverse
}
public enum FlexWrap: Equatable {
    case noWrap, wrap, wrapReverse
    public static let NoWrap = FlexWrap.noWrap, Wrap = FlexWrap.wrap, WrapReverse = FlexWrap.wrapReverse
}
public enum FlexAlignItems: Equatable {
    case start, end, center, stretch, baseline
    public static let Start = FlexAlignItems.start, End = FlexAlignItems.end, Center = FlexAlignItems.center, Stretch = FlexAlignItems.stretch,
                      Baseline = FlexAlignItems.baseline
}
public enum FlexAlignSelf: Equatable {
    case auto, start, end, center, stretch, baseline
    public static let Auto = FlexAlignSelf.auto, Start = FlexAlignSelf.start, End = FlexAlignSelf.end, Center = FlexAlignSelf.center,
                      Stretch = FlexAlignSelf.stretch, Baseline = FlexAlignSelf.baseline
}
public enum FlexAlignContent: Equatable {
    case start, end, center, stretch, spaceBetween, spaceAround
    public static let Start = FlexAlignContent.start, End = FlexAlignContent.end, Center = FlexAlignContent.center, Stretch = FlexAlignContent.stretch,
                      SpaceBetween = FlexAlignContent.spaceBetween, SpaceAround = FlexAlignContent.spaceAround
}
public enum FlexJustifyContent: Equatable {
    case start, end, center, spaceBetween, spaceAround, spaceEvenly
    public static let Start = FlexJustifyContent.start, End = FlexJustifyContent.end, Center = FlexJustifyContent.center,
                      SpaceBetween = FlexJustifyContent.spaceBetween, SpaceAround = FlexJustifyContent.spaceAround, SpaceEvenly = FlexJustifyContent.spaceEvenly
}
/// The size of an item before it grows or shrinks.
public enum FlexBasis: Equatable {
    case auto
    case dp(CGFloat)
    /// A fraction of the container's main size, 0...1.
    case percent(CGFloat)
    public static let Auto = FlexBasis.auto
    public static func Dp(_ value: CGFloat) -> FlexBasis { .dp(value) }
    public static func Percent(_ value: CGFloat) -> FlexBasis { .percent(value) }
}

// MARK: - Configuration

public struct FlexBoxConfig {
    let configure: (FlexBoxConfigScope) -> Void
    public init(_ configure: @escaping (FlexBoxConfigScope) -> Void) { self.configure = configure }
    public init(_ configs: FlexBoxConfig...) { configure = { scope in configs.forEach { $0.configure(scope) } } }
    public static let empty = FlexBoxConfig { _ in }
    /// This one, then `other`, whose settings win.
    public func then(_ other: FlexBoxConfig) -> FlexBoxConfig { FlexBoxConfig(self, other) }
}

public struct FlexConfig {
    let configure: (FlexConfigScope) -> Void
    public init(_ configure: @escaping (FlexConfigScope) -> Void) { self.configure = configure }
    public init(_ configs: FlexConfig...) { configure = { scope in configs.forEach { $0.configure(scope) } } }
    public static let empty = FlexConfig { _ in }
    public func then(_ other: FlexConfig) -> FlexConfig { FlexConfig(self, other) }
}

/// What a FlexBoxConfig sets.
public final class FlexBoxConfigScope {
    public let constraints: Constraints
    public let density: CGFloat
    var direction = FlexDirection.row, wrap = FlexWrap.noWrap, justifyContent = FlexJustifyContent.start
    var alignItems = FlexAlignItems.start, alignContent = FlexAlignContent.start
    var maxItemsInEachLine = Int.max
    var rowGap: CGFloat = 0, columnGap: CGFloat = 0
    private var baselineAlignmentLine: AlignmentLine?
    private var baselineAlignmentBlock: ((Placeable) -> CGFloat)?

    init(constraints: Constraints, density: CGFloat) { self.constraints = constraints; self.density = density }

    public func direction(_ value: FlexDirection) { direction = value }
    public func wrap(_ value: FlexWrap) { wrap = value }
    public func justifyContent(_ value: FlexJustifyContent) { justifyContent = value }
    public func alignItems(_ value: FlexAlignItems) { alignItems = value }
    public func alignItems(_ alignmentLine: AlignmentLine) { alignItems = .baseline; baselineAlignmentLine = alignmentLine; baselineAlignmentBlock = nil }
    public func alignItems(_ alignmentLineBlock: @escaping (Placeable) -> CGFloat) {
        alignItems = .baseline; baselineAlignmentLine = nil; baselineAlignmentBlock = alignmentLineBlock
    }
    public func alignContent(_ value: FlexAlignContent) { alignContent = value }
    public func maxItemsInEachLine(_ value: Int) {
        precondition(value > 0, "maxItemsInEachLine must be positive: \(value)")
        maxItemsInEachLine = value
    }
    public func rowGap(_ value: CGFloat) { rowGap = value }
    public func columnGap(_ value: CGFloat) { columnGap = value }
    public func gap(_ all: CGFloat) { rowGap = all; columnGap = all }
    public func gap(row: CGFloat, column: CGFloat) { rowGap = row; columnGap = column }

    var isHorizontal: Bool { direction == .row || direction == .rowReverse }
    var isWrapEnabled: Bool { wrap != .noWrap }
    var isCrossAxisReverse: Bool { wrap == .wrapReverse }
    var isMainAxisReverse: Bool { direction == .rowReverse || direction == .columnReverse }
    var hasBaseline: Bool { alignItems == .baseline }
    var mainAxisGap: CGFloat { isHorizontal ? columnGap : rowGap }
    var crossAxisGap: CGFloat { isHorizontal ? rowGap : columnGap }

    func getBaseline(_ placeable: Placeable) -> CGFloat {
        if let block = baselineAlignmentBlock { return block(placeable) }
        if let line = baselineAlignmentLine { return placeable[line] ?? (line is VerticalAlignmentLine ? placeable.width : placeable.height) }
        return placeable[FirstBaseline] ?? placeable.height
    }
}

/// What a FlexConfig sets for one item, and the item's state while it is measured.
public final class FlexConfigScope {
    public let flexBoxMainAxisMax: CGFloat, flexBoxMainAxisMin: CGFloat, flexBoxCrossAxisMax: CGFloat, flexBoxCrossAxisMin: CGFloat
    public let density: CGFloat
    var alignSelf = FlexAlignSelf.auto
    var order = 0
    /// NaN until it is set.
    var grow = CGFloat.nan
    var shrink: CGFloat = 1
    var basis = FlexBasis.auto
    private var baselineAlignmentLine: AlignmentLine?
    private var baselineAlignmentBlock: ((Placeable) -> CGFloat)?

    var measurable: Measurable?
    var flexBaseSize: CGFloat = 0, hypotheticalMainSize: CGFloat = 0, targetMainSize: CGFloat = 0
    var isFrozen = false
    var mainPosition: CGFloat = 0, crossPosition: CGFloat = 0, crossAxisSize: CGFloat = 0
    var placeable: Placeable?
    var baseline: CGFloat?
    private var minMainAxisSize: CGFloat?

    init(mainMin: CGFloat, mainMax: CGFloat, crossMin: CGFloat, crossMax: CGFloat, density: CGFloat) {
        flexBoxMainAxisMin = mainMin; flexBoxMainAxisMax = mainMax; flexBoxCrossAxisMin = crossMin; flexBoxCrossAxisMax = crossMax
        self.density = density
    }

    public func alignSelf(_ value: FlexAlignSelf) { alignSelf = value }
    public func alignSelf(_ alignmentLine: AlignmentLine) { alignSelf = .baseline; baselineAlignmentLine = alignmentLine; baselineAlignmentBlock = nil }
    public func alignSelf(_ alignmentLineBlock: @escaping (Placeable) -> CGFloat) {
        alignSelf = .baseline; baselineAlignmentLine = nil; baselineAlignmentBlock = alignmentLineBlock
    }
    public func order(_ value: Int) { order = value }
    public func grow(_ value: CGFloat) { precondition(value >= 0, "Flex grow cannot be negative: \(value)"); grow = value }
    public func shrink(_ value: CGFloat) { precondition(value >= 0, "Flex shrink cannot be negative: \(value)"); shrink = value }
    public func basis(_ value: FlexBasis) { basis = value }
    /// Compose's `basis(Dp)`.
    public func basis(_ value: CGFloat) { basis = .dp(value) }
    /// Compose's `basis(Float)`: a fraction of the container's main size.
    public func basis(fraction: CGFloat) { basis = .percent(fraction) }

    func getBaseline(_ placeable: Placeable, _ fallback: FlexBoxConfigScope) -> CGFloat? {
        if let block = baselineAlignmentBlock { return block(placeable) }
        if let line = baselineAlignmentLine { return placeable[line] ?? (line is VerticalAlignmentLine ? placeable.width : placeable.height) }
        if alignSelf == .baseline || (fallback.hasBaseline && alignSelf == .auto) { return fallback.getBaseline(placeable) }
        return nil
    }
    func getMinMainAxisSize(_ isHorizontal: Bool) -> CGFloat {
        if let minMainAxisSize { return minMainAxisSize }
        let s = (isHorizontal ? measurable?.minIntrinsicWidth(flexBoxCrossAxisMax) : measurable?.minIntrinsicHeight(flexBoxCrossAxisMax)) ?? 0
        minMainAxisSize = s
        return s
    }
    func getMaxContentSize(_ isHorizontal: Bool) -> CGFloat {
        (isHorizontal ? measurable?.maxIntrinsicWidth(flexBoxCrossAxisMax) : measurable?.maxIntrinsicHeight(flexBoxCrossAxisMax)) ?? 0
    }
}

struct FlexBoxChildElement: ModifierNodeElement {
    let config: FlexConfig
    static func == (a: Self, b: Self) -> Bool { false }
    func create() -> FlexBoxChildDataNode { let n = FlexBoxChildDataNode(); n.config = config; return n }
    /// Closures can't be compared, so the parent measures again.
    func update(_ node: FlexBoxChildDataNode) { node.config = config; node.owner?.parent?.requestLayout() }
}
final class FlexBoxChildDataNode: ModifierNode, ParentDataModifierNode {
    var config = FlexConfig.empty
    func modifyParentData(_ parentData: Any?) -> Any? { self }
}

// MARK: - Measuring

private struct FlexLine {
    var startIndex = 0, endIndex = 0
    var mainAxisSize: CGFloat = 0, crossAxisSize: CGFloat = 0, crossStart: CGFloat = 0, maxAboveBaseline: CGFloat = 0
}

/// Room for what adding and subtracting points leaves over.
private let flexEpsilon: CGFloat = 0.001

struct FlexBoxMeasurePolicy: MeasurePolicy {
    let config: FlexBoxConfig

    private func resolve(_ constraints: Constraints, _ density: CGFloat) -> FlexBoxConfigScope {
        let scope = FlexBoxConfigScope(constraints: constraints, density: density)
        config.configure(scope)
        return scope
    }

    func measure(_ scope: MeasureScope, _ measurables: [Measurable], _ constraints: Constraints) -> MeasureResult {
        if measurables.isEmpty { return scope.layout(constraints.minWidth, constraints.minHeight) }
        let box = resolve(constraints, scope.density)
        let horizontal = box.isHorizontal
        let mainMin = horizontal ? constraints.minW : constraints.minH, mainMax = horizontal ? constraints.maxW : constraints.maxH
        let crossMin = horizontal ? constraints.minH : constraints.minW, crossMax = horizontal ? constraints.maxH : constraints.maxW

        var needsUpfront = box.alignItems == .stretch || box.alignItems == .baseline
            || (box.isWrapEnabled && box.alignContent == .stretch && crossMax != .infinity)
        var items = measurables.map { createFlexItem($0, horizontal, mainMin, mainMax, crossMin, crossMax, scope.density) }
        if items.contains(where: { $0.alignSelf == .baseline || $0.alignSelf == .stretch }) { needsUpfront = true }
        if items.contains(where: { $0.order != 0 }) {
            items = items.enumerated().sorted { ($0.element.order, $0.offset) < ($1.element.order, $1.offset) }.map(\.element)
        }

        let mainGap = box.mainAxisGap, crossGap = box.crossAxisGap
        var lines: [FlexLine] = []
        var total: CGFloat = 0
        // Break into lines.
        do {
            var lineStart = 0, used: CGFloat = 0, crossPosition: CGFloat = 0, remaining = crossMax
            func close(_ end: Int, _ size: CGFloat) {
                var line = FlexLine()
                line.startIndex = lineStart; line.endIndex = end
                line.mainAxisSize = resolveFlexibleLengths(box, items[lineStart..<end], size, mainMax)
                if needsUpfront { calculateLineCrossAxisSize(box, items[lineStart..<end], &line, remaining) }
                total += line.crossAxisSize
                line.crossStart = crossPosition
                crossPosition += line.crossAxisSize + crossGap
                remaining = max(0, remaining - (line.crossAxisSize + crossGap))
                lines.append(line)
            }
            for (index, item) in items.enumerated() {
                if box.isWrapEnabled && index > lineStart
                    && (index - lineStart >= box.maxItemsInEachLine || used + item.hypotheticalMainSize > mainMax + flexEpsilon) {
                    close(index, used - mainGap)
                    lineStart = index
                    used = item.hypotheticalMainSize + mainGap
                } else {
                    used += item.hypotheticalMainSize + mainGap
                }
            }
            if lineStart < items.count { close(items.count, used - mainGap) }
        }
        if !box.isWrapEnabled && !lines.isEmpty { lines[0].crossAxisSize = max(lines[0].crossAxisSize, crossMin) }

        // alignContent stretch: the lines share what is left of the minimum.
        if box.isWrapEnabled && box.alignContent == .stretch && crossMin != .infinity && !lines.isEmpty {
            let spacing = CGFloat(lines.count - 1) * crossGap
            if total + spacing < crossMin {
                let perLine = max(0, crossMin - total - spacing) / CGFloat(lines.count)
                var y: CGFloat = 0
                for i in lines.indices {
                    lines[i].crossStart = y
                    lines[i].crossAxisSize += perLine
                    y += lines[i].crossAxisSize + crossGap
                    total += perLine
                }
            }
        }

        // Measure what the lines did not need yet.
        var remaining = crossMax, measuredTotal = total
        for i in lines.indices {
            var lineCross = needsUpfront ? lines[i].crossAxisSize : 0
            for item in items[lines[i].startIndex..<lines[i].endIndex] {
                if item.placeable != nil {
                    if !needsUpfront { lineCross = max(lineCross, item.crossAxisSize) }
                    continue
                }
                let stretch = item.alignSelf == .stretch || (item.alignSelf == .auto && box.alignItems == .stretch)
                measureItem(item, box, stretch ? lines[i].crossAxisSize : 0, stretch, remaining)
                if !needsUpfront { lineCross = max(lineCross, item.crossAxisSize) }
                if !box.isWrapEnabled { lineCross = max(lineCross, crossMin) }
            }
            if !needsUpfront { lines[i].crossAxisSize = lineCross; measuredTotal += lineCross }
            remaining = max(0, remaining - lines[i].crossAxisSize - crossGap)
        }
        if !needsUpfront { total = measuredTotal }

        calculateLineCrossPositions(box, max(total, crossMin), &lines, total)
        let last = box.isCrossAxisReverse ? lines.first! : lines.last!
        total = max(last.crossStart + last.crossAxisSize, crossMin)
        let mainSize = min(max(lines.map(\.mainAxisSize).max() ?? mainMin, mainMin), mainMax)
        let crossSize = min(max(total, crossMin), crossMax)
        let width = horizontal ? mainSize : crossSize, height = horizontal ? crossSize : mainSize
        return scope.layout(width, height) { _ in
            let ordered = box.isCrossAxisReverse ? Array(lines.reversed()) : lines
            for line in ordered {
                positionItemsOnMainAxis(box, items[line.startIndex..<line.endIndex], mainSize, line)
                let inLine = items[line.startIndex..<line.endIndex]
                for item in box.isMainAxisReverse ? Array(inLine.reversed()) : Array(inLine) {
                    item.placeable?.placeRelative(x: horizontal ? item.mainPosition : item.crossPosition,
                                                  y: horizontal ? item.crossPosition : item.mainPosition)
                }
            }
        }
    }

    private func createFlexItem(_ measurable: Measurable, _ horizontal: Bool, _ mainMin: CGFloat, _ mainMax: CGFloat,
                                _ crossMin: CGFloat, _ crossMax: CGFloat, _ density: CGFloat) -> FlexConfigScope {
        let item = FlexConfigScope(mainMin: mainMin, mainMax: mainMax, crossMin: crossMin, crossMax: crossMax, density: density)
        (measurable.parentData as? FlexBoxChildDataNode)?.config.configure(item)
        if item.grow.isNaN {
            // fillMaxWidth / fillMaxHeight along the main axis grows the item by that fraction.
            var fraction: CGFloat = 0
            for element in (measurable as? NodeMeasurable)?.node.modifier.elements ?? [] {
                if case let .fillMax(w, h) = element, let f = horizontal ? w : h { fraction = f }
            }
            item.grow = max(0, fraction)
        }
        item.measurable = measurable
        let minMain = item.getMinMainAxisSize(horizontal)
        switch item.basis {
        case .dp(let v): item.flexBaseSize = v
        case .percent(let f): item.flexBaseSize = mainMax == .infinity || f.isNaN ? item.getMaxContentSize(horizontal) : mainMax * f
        case .auto: item.flexBaseSize = item.getMaxContentSize(horizontal)
        }
        item.hypotheticalMainSize = max(item.flexBaseSize, minMain)
        item.targetMainSize = item.hypotheticalMainSize
        return item
    }

    /// Grows or shrinks the items of one line; returns the line's main size.
    private func resolveFlexibleLengths(_ box: FlexBoxConfigScope, _ items: ArraySlice<FlexConfigScope>,
                                        _ hypotheticalLineSize: CGFloat, _ containerSize: CGFloat) -> CGFloat {
        let totalGap = items.isEmpty ? 0 : CGFloat(items.count - 1) * box.mainAxisGap
        if containerSize == .infinity {
            return items.reduce(totalGap) { $0 + $1.hypotheticalMainSize }
        }
        for item in items { item.targetMainSize = item.hypotheticalMainSize }
        let growing = hypotheticalLineSize < containerSize
        var unfrozen = 0
        var sumGrow: CGFloat = 0, sumScaledShrink: CGFloat = 0, sumBase: CGFloat = 0, sumFrozen: CGFloat = 0, sumFactors: CGFloat = 0
        for item in items {
            let factor = growing ? item.grow : item.shrink
            if factor == 0 || (!growing && item.flexBaseSize < item.hypotheticalMainSize) {
                item.isFrozen = true
                sumFrozen += item.targetMainSize
            } else {
                item.isFrozen = false
                unfrozen += 1
                sumBase += item.flexBaseSize
                sumFactors += factor
                if growing { sumGrow += item.grow } else { sumScaledShrink += item.shrink * item.flexBaseSize }
            }
        }
        let initialFree = containerSize - totalGap - sumFrozen - sumBase
        var allocated: CGFloat = 0
        func freeSpace() -> CGFloat {
            let free = containerSize - (totalGap + sumFrozen + sumBase)
            // Factors under 1 in all take only that part of the space.
            return sumFactors < 1 && abs(initialFree * sumFactors) < abs(free) ? initialFree * sumFactors : free
        }
        if growing {
            var free = freeSpace(), factors = sumGrow
            for item in items where !item.isFrozen {
                let space = factors > 0 ? free * item.grow / factors : 0
                free -= space
                factors -= item.grow
                item.targetMainSize = item.flexBaseSize + space
                allocated += item.targetMainSize
            }
        } else {
            var redistribute = true, loops = 0
            while redistribute && loops < items.count {
                redistribute = false
                loops += 1
                allocated = 0
                if unfrozen == 0 { break }
                var free = abs(freeSpace()), factors = sumScaledShrink
                for item in items where !item.isFrozen {
                    let scaled = item.shrink * item.flexBaseSize
                    let space = factors > 0 ? free * scaled / factors : 0
                    let target = item.flexBaseSize - space
                    let minSize = item.getMinMainAxisSize(box.isHorizontal)
                    if target < minSize - flexEpsilon {
                        item.isFrozen = true
                        redistribute = true
                        free -= item.flexBaseSize - minSize
                        factors -= scaled
                        item.targetMainSize = minSize
                        unfrozen -= 1
                        sumFrozen += minSize
                        sumBase -= item.flexBaseSize
                        sumScaledShrink -= scaled
                        sumFactors -= item.shrink
                    } else {
                        free -= space
                        factors -= scaled
                        item.targetMainSize = max(0, target)
                        allocated += item.targetMainSize
                    }
                }
            }
        }
        return totalGap + sumFrozen + allocated
    }

    private func calculateLineCrossAxisSize(_ box: FlexBoxConfigScope, _ items: ArraySlice<FlexConfigScope>, _ line: inout FlexLine, _ remaining: CGFloat) {
        var lineSize: CGFloat = 0, above: CGFloat = 0, below: CGFloat = 0
        for item in items {
            var size: CGFloat
            if item.alignSelf == .baseline || (box.hasBaseline && item.alignSelf == .auto) {
                measureItem(item, box, 0, false, remaining)
                let baseline = item.placeable.flatMap { item.getBaseline($0, box) } ?? 0
                item.baseline = baseline
                above = max(above, baseline)
                below = max(below, item.crossAxisSize - baseline)
                size = above + below
            } else {
                size = (box.isHorizontal ? item.measurable?.maxIntrinsicHeight(item.targetMainSize)
                    : item.measurable?.maxIntrinsicWidth(item.targetMainSize)) ?? 0
                item.crossAxisSize = size
            }
            lineSize = max(lineSize, size)
        }
        line.maxAboveBaseline = above
        line.crossAxisSize = lineSize
    }

    private func measureItem(_ item: FlexConfigScope, _ box: FlexBoxConfigScope, _ lineCross: CGFloat, _ stretch: Bool, _ remaining: CGFloat) {
        let horizontal = box.isHorizontal, main = item.targetMainSize
        let constraints: Constraints, remaining = max(0, remaining)
        if stretch && lineCross > 0 {
            let cross = min(lineCross, remaining)
            constraints = .fixed(width: horizontal ? main : cross, height: horizontal ? cross : main)
        } else if horizontal {
            constraints = Constraints(minW: main, maxW: main, minH: 0, maxH: remaining)
        } else {
            constraints = Constraints(minW: 0, maxW: remaining, minH: main, maxH: main)
        }
        item.placeable = item.measurable?.measureAgain(constraints)     // ours may ask a second time
        item.crossAxisSize = (horizontal ? item.placeable?.height : item.placeable?.width) ?? 0
    }

    private func calculateLineCrossPositions(_ box: FlexBoxConfigScope, _ space: CGFloat, _ lines: inout [FlexLine], _ linesSize: CGFloat) {
        if !box.isWrapEnabled || lines.isEmpty { return }
        let count = CGFloat(lines.count), gap = box.crossAxisGap
        let free = space - linesSize - (count - 1) * gap
        let between: CGFloat = box.alignContent == .spaceAround ? free / count
            : box.alignContent == .spaceBetween && lines.count > 1 ? free / (count - 1) : 0
        var position: CGFloat
        switch box.alignContent {
        case .end: position = box.isCrossAxisReverse ? 0 : free
        case .center: position = free / 2
        case .spaceAround: position = between / 2
        default: position = box.isCrossAxisReverse ? free : 0
        }
        for i in box.isCrossAxisReverse ? Array(lines.indices.reversed()) : Array(lines.indices) {
            lines[i].crossStart = position
            position += lines[i].crossAxisSize + between + gap
        }
    }

    private func positionItemsOnMainAxis(_ box: FlexBoxConfigScope, _ items: ArraySlice<FlexConfigScope>, _ containerSize: CGFloat, _ line: FlexLine) {
        if items.isEmpty { return }
        let count = CGFloat(items.count), free = containerSize - line.mainAxisSize, reverse = box.isMainAxisReverse
        let between: CGFloat
        switch box.justifyContent {
        case .spaceAround: between = free / count
        case .spaceBetween: between = items.count > 1 ? free / (count - 1) : 0
        case .spaceEvenly: between = free / (count + 1)
        default: between = 0
        }
        var position: CGFloat
        switch box.justifyContent {
        case .end: position = reverse ? 0 : free
        case .center: position = free / 2
        case .spaceAround: position = between / 2
        case .spaceEvenly: position = between
        case .spaceBetween: position = items.count == 1 && reverse ? free : 0
        case .start: position = reverse ? free : 0
        }
        for item in reverse ? Array(items.reversed()) : Array(items) {
            item.mainPosition = position
            position += item.targetMainSize + between + box.mainAxisGap
            var align = item.alignSelf
            if align == .auto {
                switch box.alignItems {
                case .start: align = .start
                case .end: align = .end
                case .center: align = .center
                case .stretch: align = .stretch
                case .baseline: align = .baseline
                }
            }
            let offset: CGFloat
            switch align {
            case .end: offset = line.crossAxisSize - item.crossAxisSize
            case .center: offset = (line.crossAxisSize - item.crossAxisSize) / 2
            case .baseline: offset = item.baseline.map { line.maxAboveBaseline - $0 } ?? 0
            default: offset = 0
            }
            item.crossPosition = line.crossStart + offset
        }
    }

    // MARK: intrinsics

    func minIntrinsicWidth(_ measurables: [Measurable], _ height: CGFloat) -> CGFloat? {
        if measurables.isEmpty { return 0 }
        let box = resolve(Constraints(maxH: height), PixelGrid.scale)
        if box.isHorizontal {
            if box.isWrapEnabled { return measurables.map { $0.minIntrinsicWidth(height) }.max() ?? 0 }
            return measurables.reduce(0) { $0 + $1.minIntrinsicWidth(height) } + CGFloat(measurables.count - 1) * box.mainAxisGap
        }
        return intrinsicCrossAxisSize(box, measurables, height, { $0.minIntrinsicHeight(.infinity) }, { $0.minIntrinsicWidth($1) })
    }
    func minIntrinsicHeight(_ measurables: [Measurable], _ width: CGFloat) -> CGFloat? {
        if measurables.isEmpty { return 0 }
        let box = resolve(Constraints(maxW: width), PixelGrid.scale)
        if box.isHorizontal {
            return intrinsicCrossAxisSize(box, measurables, width, { $0.minIntrinsicWidth(.infinity) }, { $0.minIntrinsicHeight($1) })
        }
        if box.isWrapEnabled { return measurables.map { $0.minIntrinsicHeight(width) }.max() ?? 0 }
        return measurables.reduce(0) { $0 + $1.minIntrinsicHeight(width) } + CGFloat(measurables.count - 1) * box.mainAxisGap
    }
    func maxIntrinsicWidth(_ measurables: [Measurable], _ height: CGFloat) -> CGFloat? {
        if measurables.isEmpty { return 0 }
        let box = resolve(Constraints(maxH: height), PixelGrid.scale)
        if box.isHorizontal { return maxIntrinsicMainAxisSize(box, measurables) { $0.maxIntrinsicWidth(height) } }
        return intrinsicCrossAxisSize(box, measurables, height, { $0.maxIntrinsicHeight(.infinity) }, { $0.maxIntrinsicWidth($1) })
    }
    func maxIntrinsicHeight(_ measurables: [Measurable], _ width: CGFloat) -> CGFloat? {
        if measurables.isEmpty { return 0 }
        let box = resolve(Constraints(maxW: width), PixelGrid.scale)
        if box.isHorizontal {
            return intrinsicCrossAxisSize(box, measurables, width, { $0.maxIntrinsicWidth(.infinity) }, { $0.maxIntrinsicHeight($1) })
        }
        return maxIntrinsicMainAxisSize(box, measurables) { $0.maxIntrinsicHeight(width) }
    }

    private func maxIntrinsicMainAxisSize(_ box: FlexBoxConfigScope, _ measurables: [Measurable], _ mainSize: (Measurable) -> CGFloat) -> CGFloat {
        let perLine = box.isWrapEnabled ? box.maxItemsInEachLine : Int.max
        var longest: CGFloat = 0, current: CGFloat = 0, count = 0
        for m in measurables {
            current += count == 0 ? mainSize(m) : box.mainAxisGap + mainSize(m)
            count += 1
            if count == perLine { longest = max(longest, current); current = 0; count = 0 }
        }
        return max(longest, current)
    }
    private func intrinsicCrossAxisSize(_ box: FlexBoxConfigScope, _ measurables: [Measurable], _ available: CGFloat,
                                        _ mainSize: (Measurable) -> CGFloat, _ crossSize: (Measurable, CGFloat) -> CGFloat) -> CGFloat {
        var lineMain: CGFloat = 0, lineCross: CGFloat = 0, total: CGFloat = 0, count = 0
        for m in measurables {
            let main = mainSize(m), cross = crossSize(m, main)
            let projected = count == 0 ? main : lineMain + box.mainAxisGap + main
            if box.isWrapEnabled && count > 0 && (count >= box.maxItemsInEachLine || projected > available + flexEpsilon) {
                total += lineCross + box.crossAxisGap
                lineMain = main; lineCross = cross; count = 1
            } else {
                lineMain = projected; lineCross = max(lineCross, cross); count += 1
            }
        }
        return total + lineCross
    }
}
#endif
