/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// The keyline lists a carousel moves through as it scrolls from start to end.
final class Strategy: Equatable {
    let defaultKeylines: KeylineList
    let startKeylineSteps: [KeylineList]
    let endKeylineSteps: [KeylineList]
    let availableSpace: CGFloat
    let itemSpacing: CGFloat
    let beforeContentPadding: CGFloat
    let afterContentPadding: CGFloat
    let minItemSize: CGFloat
    let maxItemSize: CGFloat
    /// The size of the large, fully unmasked items.
    let itemMainAxisSize: CGFloat
    private let startShiftDistance: CGFloat
    private let endShiftDistance: CGFloat
    private let startShiftPoints: [CGFloat]
    private let endShiftPoints: [CGFloat]
    let isValid: Bool
    private var lastStartAndEndSteps: [KeylineList]?
    private var cachedScrollOffset: CGFloat = -1
    private var cachedMaxScrollOffset: CGFloat = -1
    private var cachedRoundToNearestStep = false
    private var cachedKeylineList: KeylineList?

    private init(defaultKeylines: KeylineList, startKeylineSteps: [KeylineList], endKeylineSteps: [KeylineList],
                 availableSpace: CGFloat, itemSpacing: CGFloat, beforeContentPadding: CGFloat, afterContentPadding: CGFloat) {
        self.defaultKeylines = defaultKeylines
        self.startKeylineSteps = startKeylineSteps
        self.endKeylineSteps = endKeylineSteps
        self.availableSpace = availableSpace
        self.itemSpacing = itemSpacing
        self.beforeContentPadding = beforeContentPadding
        self.afterContentPadding = afterContentPadding
        var lo = defaultKeylines.minSize, hi = defaultKeylines.maxSize
        for step in startKeylineSteps + endKeylineSteps { lo = min(lo, step.minSize); hi = max(hi, step.maxSize) }
        minItemSize = lo
        maxItemSize = hi
        itemMainAxisSize = defaultKeylines.isEmpty ? 0 : defaultKeylines.firstFocal.size
        startShiftDistance = getStartShiftDistance(startKeylineSteps, beforeContentPadding)
        endShiftDistance = getEndShiftDistance(endKeylineSteps, afterContentPadding)
        startShiftPoints = getStepInterpolationPoints(startShiftDistance, startKeylineSteps, isShiftingLeft: true)
        endShiftPoints = getStepInterpolationPoints(endShiftDistance, endKeylineSteps, isShiftingLeft: false)
        isValid = !defaultKeylines.isEmpty && availableSpace != 0 && itemMainAxisSize != 0
    }

    convenience init(_ defaultKeylines: KeylineList, availableSpace: CGFloat, itemSpacing: CGFloat,
                     beforeContentPadding: CGFloat, afterContentPadding: CGFloat) {
        self.init(defaultKeylines: defaultKeylines,
                  startKeylineSteps: getStartKeylineSteps(defaultKeylines, availableSpace, itemSpacing, beforeContentPadding),
                  endKeylineSteps: getEndKeylineSteps(defaultKeylines, availableSpace, itemSpacing, afterContentPadding),
                  availableSpace: availableSpace, itemSpacing: itemSpacing,
                  beforeContentPadding: beforeContentPadding, afterContentPadding: afterContentPadding)
    }

    static var empty: Strategy {
        Strategy(defaultKeylines: .empty, startKeylineSteps: [], endKeylineSteps: [], availableSpace: 0, itemSpacing: 0,
                 beforeContentPadding: 0, afterContentPadding: 0)
    }

    func getKeylineListForScrollOffset(_ scrollOffset: CGFloat, _ maxScrollOffset: CGFloat, roundToNearestStep: Bool = false) -> KeylineList {
        if scrollOffset == cachedScrollOffset, maxScrollOffset == cachedMaxScrollOffset,
           roundToNearestStep == cachedRoundToNearestStep, let cached = cachedKeylineList { return cached }
        let result = keylineList(scrollOffset, maxScrollOffset, roundToNearestStep)
        cachedScrollOffset = scrollOffset
        cachedMaxScrollOffset = maxScrollOffset
        cachedRoundToNearestStep = roundToNearestStep
        cachedKeylineList = result
        return result
    }

    private func keylineList(_ scrollOffset: CGFloat, _ maxScrollOffset: CGFloat, _ roundToNearestStep: Bool) -> KeylineList {
        let positiveScrollOffset = max(0, scrollOffset)
        let startShiftOffset = startShiftDistance
        let endShiftOffset = max(0, maxScrollOffset - endShiftDistance)
        if positiveScrollOffset >= startShiftOffset && positiveScrollOffset <= endShiftOffset { return defaultKeylines }
        var interpolation = lerpRange(1, 0, 0, startShiftOffset, positiveScrollOffset)
        var shiftPoints = startShiftPoints
        var steps = startKeylineSteps
        if positiveScrollOffset > endShiftOffset {
            interpolation = lerpRange(0, 1, endShiftOffset, maxScrollOffset, positiveScrollOffset)
            shiftPoints = endShiftPoints
            steps = endKeylineSteps
            if endShiftOffset < 0.01 && startKeylineSteps.count == 2 && endKeylineSteps.count == 2 {
                if lastStartAndEndSteps == nil { lastStartAndEndSteps = [startKeylineSteps.last!, endKeylineSteps.last!] }
                steps = lastStartAndEndSteps!
            }
        }
        var fromStepIndex = 0, toStepIndex = 0
        var steppedInterpolation: CGFloat = 0
        var lowerBounds = shiftPoints[0]
        for i in stride(from: 1, to: min(steps.count, shiftPoints.count), by: 1) {
            let upperBounds = shiftPoints[i]
            if interpolation <= upperBounds {
                fromStepIndex = i - 1
                toStepIndex = i
                steppedInterpolation = lerpRange(0, 1, lowerBounds, upperBounds, interpolation)
                break
            }
            lowerBounds = upperBounds
        }
        if roundToNearestStep { return steps[steppedInterpolation.rounded() == 0 ? fromStepIndex : toStepIndex] }
        return lerpKeylineList(steps[fromStepIndex], steps[toStepIndex], steppedInterpolation)
    }

    static func == (a: Strategy, b: Strategy) -> Bool {
        if a === b { return true }
        if !a.isValid && !b.isValid { return true }
        return a.isValid == b.isValid && a.availableSpace == b.availableSpace && a.itemSpacing == b.itemSpacing
            && a.beforeContentPadding == b.beforeContentPadding && a.afterContentPadding == b.afterContentPadding
            && a.itemMainAxisSize == b.itemMainAxisSize && a.startShiftDistance == b.startShiftDistance
            && a.endShiftDistance == b.endShiftDistance && a.startShiftPoints == b.startShiftPoints
            && a.endShiftPoints == b.endShiftPoints && a.defaultKeylines == b.defaultKeylines
    }
}

private func getStartShiftDistance(_ steps: [KeylineList], _ beforeContentPadding: CGFloat) -> CGFloat {
    if steps.isEmpty { return 0 }
    return max(steps.last![0].unadjustedOffset - steps.first![0].unadjustedOffset, beforeContentPadding)
}

private func getEndShiftDistance(_ steps: [KeylineList], _ afterContentPadding: CGFloat) -> CGFloat {
    if steps.isEmpty { return 0 }
    let first = steps.first!, last = steps.last!
    return max(first[first.count - 1].unadjustedOffset - last[last.count - 1].unadjustedOffset, afterContentPadding)
}

private func getStartKeylineSteps(_ defaultKeylines: KeylineList, _ carouselMainAxisSize: CGFloat, _ itemSpacing: CGFloat,
                                  _ beforeContentPadding: CGFloat) -> [KeylineList] {
    if defaultKeylines.isEmpty { return [] }
    var steps = [defaultKeylines]
    if defaultKeylines.isFirstFocalItemAtStartOfContainer() {
        if beforeContentPadding != 0 {
            steps.append(shiftedForContentPadding(defaultKeylines, carouselMainAxisSize, itemSpacing, beforeContentPadding,
                                                  defaultKeylines.firstFocal, defaultKeylines.firstFocalIndex))
        }
        return steps
    }
    let startIndex = defaultKeylines.firstNonAnchorIndex
    let numberOfSteps = defaultKeylines.firstFocalIndex - startIndex
    if numberOfSteps <= 0 && defaultKeylines.firstFocal.cutoff > 0 {
        steps.append(moveKeyline(defaultKeylines, 0, 0, carouselMainAxisSize, itemSpacing))
        return steps
    }
    for i in 0..<max(0, numberOfSteps) {
        let prevStep = steps.last!
        let originalItemIndex = startIndex + i
        var dstIndex = defaultKeylines.count - 1
        if originalItemIndex > 0 {
            dstIndex = prevStep.firstIndexAfterFocalRangeWithSize(defaultKeylines[originalItemIndex - 1].size) - 1
        }
        steps.append(moveKeyline(prevStep, defaultKeylines.firstNonAnchorIndex, dstIndex, carouselMainAxisSize, itemSpacing))
    }
    if beforeContentPadding != 0 {
        let last = steps.last!
        steps[steps.count - 1] = shiftedForContentPadding(last, carouselMainAxisSize, itemSpacing, beforeContentPadding,
                                                          last.firstFocal, last.firstFocalIndex)
    }
    return steps
}

private func getEndKeylineSteps(_ defaultKeylines: KeylineList, _ carouselMainAxisSize: CGFloat, _ itemSpacing: CGFloat,
                                _ afterContentPadding: CGFloat) -> [KeylineList] {
    if defaultKeylines.isEmpty { return [] }
    var steps = [defaultKeylines]
    if defaultKeylines.isLastFocalItemAtEndOfContainer(carouselMainAxisSize) {
        if afterContentPadding != 0 {
            steps.append(shiftedForContentPadding(defaultKeylines, carouselMainAxisSize, itemSpacing, -afterContentPadding,
                                                  defaultKeylines.lastFocal, defaultKeylines.lastFocalIndex))
        }
        return steps
    }
    let endIndex = defaultKeylines.lastNonAnchorIndex
    let numberOfSteps = endIndex - defaultKeylines.lastFocalIndex
    if numberOfSteps <= 0 && defaultKeylines.lastFocal.cutoff > 0 {
        steps.append(moveKeyline(defaultKeylines, 0, 0, carouselMainAxisSize, itemSpacing))
        return steps
    }
    for i in 0..<max(0, numberOfSteps) {
        let prevStep = steps.last!
        let originalItemIndex = endIndex - i
        var dstIndex = 0
        if originalItemIndex < defaultKeylines.count - 1 {
            dstIndex = prevStep.lastIndexBeforeFocalRangeWithSize(defaultKeylines[originalItemIndex + 1].size) + 1
        }
        steps.append(moveKeyline(prevStep, defaultKeylines.lastNonAnchorIndex, dstIndex, carouselMainAxisSize, itemSpacing))
    }
    if afterContentPadding != 0 {
        let last = steps.last!
        steps[steps.count - 1] = shiftedForContentPadding(last, carouselMainAxisSize, itemSpacing, -afterContentPadding,
                                                          last.lastFocal, last.lastFocalIndex)
    }
    return steps
}

private func shiftedForContentPadding(_ from: KeylineList, _ carouselMainAxisSize: CGFloat, _ itemSpacing: CGFloat,
                                      _ contentPadding: CGFloat, _ pivot: Keyline, _ pivotIndex: Int) -> KeylineList {
    let nonAnchors = from.filter { !$0.isAnchor }.count
    let sizeReduction = contentPadding / CGFloat(nonAnchors)
    let new = keylineListOf(carouselMainAxisSize, itemSpacing, pivotIndex: pivotIndex,
                            pivotOffset: pivot.offset - sizeReduction / 2 + contentPadding) { scope in
        for k in from { scope.add(k.size - abs(sizeReduction), isAnchor: k.isAnchor) }
    }
    return KeylineList(new.enumerated().map { i, k in var c = k; c.unadjustedOffset = from[i].unadjustedOffset; return c })
}

private func moveKeyline(_ from: KeylineList, _ srcIndex: Int, _ dstIndex: Int, _ carouselMainAxisSize: CGFloat,
                         _ itemSpacing: CGFloat) -> KeylineList {
    let pivotDir = srcIndex > dstIndex ? 1 : -1
    let pivotDelta = (from[srcIndex].size - from[srcIndex].cutoff + itemSpacing) * CGFloat(pivotDir)
    let newPivotOffset = from.pivot.offset + pivotDelta
    return keylineListOf(carouselMainAxisSize, itemSpacing, pivotIndex: from.pivotIndex + pivotDir, pivotOffset: newPivotOffset) { scope in
        var moved = from.keylines
        let k = moved.remove(at: srcIndex)
        moved.insert(k, at: dstIndex)
        for k in moved { scope.add(k.size, isAnchor: k.isAnchor) }
    }
}

private func getStepInterpolationPoints(_ totalShiftDistance: CGFloat, _ steps: [KeylineList], isShiftingLeft: Bool) -> [CGFloat] {
    var points: [CGFloat] = [0]
    if totalShiftDistance == 0 || steps.isEmpty { return points }
    for i in stride(from: 1, to: steps.count, by: 1) {
        let prev = steps[i - 1], curr = steps[i]
        let distanceShifted = isShiftingLeft ? curr[0].unadjustedOffset - prev[0].unadjustedOffset
            : prev[prev.count - 1].unadjustedOffset - curr[curr.count - 1].unadjustedOffset
        points.append(i == steps.count - 1 ? 1 : points[i - 1] + distanceShifted / totalShiftDistance)
    }
    return points
}

func lerpRange(_ outputMin: CGFloat, _ outputMax: CGFloat, _ inputMin: CGFloat, _ inputMax: CGFloat, _ value: CGFloat) -> CGFloat {
    if value <= inputMin { return outputMin }
    if value >= inputMax { return outputMax }
    return lerpFloat(outputMin, outputMax, (value - inputMin) / (inputMax - inputMin))
}
#endif
