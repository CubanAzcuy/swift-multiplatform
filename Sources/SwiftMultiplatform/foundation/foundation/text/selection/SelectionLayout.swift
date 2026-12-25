/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Offsets are Swift Ints; the text field has its own layout code, so getTextFieldSelectionLayout is left out.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

enum CrossStatus { case crossed, notCrossed, collapsed }
enum Direction { case before, on, after }
let UnassignedSlot = -1

/// The selection across the texts of a container, in slots: odd slots are texts, even ones the gaps between them.
protocol SelectionLayout: AnyObject {
    var size: Int { get }
    var startSlot: Int { get }
    var endSlot: Int { get }
    var crossStatus: CrossStatus { get }
    var startInfo: SelectableInfo { get }
    var endInfo: SelectableInfo { get }
    var currentInfo: SelectableInfo { get }
    var firstInfo: SelectableInfo { get }
    var lastInfo: SelectableInfo { get }
    func forEachMiddleInfo(_ block: (SelectableInfo) -> Void)
    var isStartHandle: Bool { get }
    var previousSelection: Selection? { get }
    func infoForSelectable(_ selectableId: Int64) -> SelectableInfo?
    func shouldRecomputeSelection(_ other: SelectionLayout?) -> Bool
    func createSubSelections(_ selection: Selection) -> [Int64: Selection]
}

private final class MultiSelectionLayout: SelectionLayout {
    let infoList: [SelectableInfo], startSlot: Int, endSlot: Int, isStartHandle: Bool, previousSelection: Selection?
    private let index: [Int64: Int]
    init(infoList: [SelectableInfo], index: [Int64: Int], startSlot: Int, endSlot: Int, isStartHandle: Bool, previousSelection: Selection?) {
        self.infoList = infoList; self.index = index; self.startSlot = startSlot; self.endSlot = endSlot
        self.isStartHandle = isStartHandle; self.previousSelection = previousSelection
    }
    var size: Int { infoList.count }
    var crossStatus: CrossStatus { startSlot < endSlot ? .notCrossed : startSlot > endSlot ? .crossed : startSlot % 2 == 0 ? .collapsed : infoList[startSlot / 2].rawCrossStatus }
    var startInfo: SelectableInfo { infoList[startOrEndSlotToIndex(startSlot, isStartSlot: true)] }
    var endInfo: SelectableInfo { infoList[startOrEndSlotToIndex(endSlot, isStartSlot: false)] }
    var currentInfo: SelectableInfo { isStartHandle ? startInfo : endInfo }
    var firstInfo: SelectableInfo { crossStatus == .crossed ? endInfo : startInfo }
    var lastInfo: SelectableInfo { crossStatus == .crossed ? startInfo : endInfo }
    func forEachMiddleInfo(_ block: (SelectableInfo) -> Void) {
        let lo = index[firstInfo.selectableId]!, hi = index[lastInfo.selectableId]!
        if lo + 1 >= hi { return }
        for i in (lo + 1)..<hi { block(infoList[i]) }
    }
    func infoForSelectable(_ selectableId: Int64) -> SelectableInfo? { index[selectableId].map { infoList[$0] } }
    func shouldRecomputeSelection(_ other: SelectionLayout?) -> Bool {
        guard previousSelection != nil, let other = other as? MultiSelectionLayout else { return true }
        if isStartHandle != other.isStartHandle || startSlot != other.startSlot || endSlot != other.endSlot || size != other.size { return true }
        return zip(infoList, other.infoList).contains { $0.shouldRecomputeSelection($1) }
    }
    func createSubSelections(_ selection: Selection) -> [Int64: Selection] {
        SwiftMultiplatform.createSubSelections(selection: selection, sortedItems: infoList, getId: { $0.selectableId },
            getSelectAll: { info, _ in
                selection.handlesCrossed ? info.makeSingleLayoutSelection(info.textLength, 0) : info.makeSingleLayoutSelection(0, info.textLength)
            },
            createBoundarySelection: { info, isStart, offset, _ in
                let crossed = selection.handlesCrossed
                if isStart { return info.makeSingleLayoutSelection(offset, crossed ? 0 : info.textLength) }
                return info.makeSingleLayoutSelection(crossed ? info.textLength : 0, offset)
            })
    }
    private func startOrEndSlotToIndex(_ slot: Int, isStartSlot: Bool) -> Int {
        let roundDown: Bool
        switch crossStatus {
        case .collapsed: roundDown = true
        case .notCrossed: roundDown = !isStartSlot
        case .crossed: roundDown = isStartSlot
        }
        return (slot - (roundDown ? 1 : 0)) / 2
    }
}

private final class SingleSelectionLayout: SelectionLayout {
    let isStartHandle: Bool, startSlot: Int, endSlot: Int, previousSelection: Selection?
    private let info: SelectableInfo
    init(info: SelectableInfo, startSlot: Int, endSlot: Int, isStartHandle: Bool, previousSelection: Selection?) {
        self.info = info; self.startSlot = startSlot; self.endSlot = endSlot; self.isStartHandle = isStartHandle; self.previousSelection = previousSelection
    }
    var size: Int { 1 }
    var crossStatus: CrossStatus {
        let raw = info.rawCrossStatus
        return raw != .collapsed ? raw : startSlot < endSlot ? .notCrossed : startSlot > endSlot ? .crossed : raw
    }
    var startInfo: SelectableInfo { info }
    var endInfo: SelectableInfo { info }
    var currentInfo: SelectableInfo { info }
    var firstInfo: SelectableInfo { info }
    var lastInfo: SelectableInfo { info }
    func forEachMiddleInfo(_ block: (SelectableInfo) -> Void) {}
    func infoForSelectable(_ selectableId: Int64) -> SelectableInfo? { selectableId == info.selectableId ? info : nil }
    func shouldRecomputeSelection(_ other: SelectionLayout?) -> Bool {
        guard previousSelection != nil, let other = other as? SingleSelectionLayout else { return true }
        return startSlot != other.startSlot || endSlot != other.endSlot || isStartHandle != other.isStartHandle || info.shouldRecomputeSelection(other.info)
    }
    func createSubSelections(_ selection: Selection) -> [Int64: Selection] {
        var s = selection
        if !s.handlesCrossed && s.start.offset > s.end.offset || s.handlesCrossed && s.start.offset <= s.end.offset { s.handlesCrossed.toggle() }
        return [info.selectableId: s]
    }
}

final class SelectionLayoutBuilder {
    let currentPosition: CGPoint, previousHandlePosition: CGPoint?, containerCoordinates: LayoutCoordinates
    let isStartHandle: Bool, previousSelection: Selection?, previousLayout: SelectionLayout?
    /// The place of a selectable in the sorted list.
    let order: (Int64) -> Int
    let allowSelectionBetweenSelectables: Bool
    private var index: [Int64: Int] = [:]
    private var infoList: [SelectableInfo] = []
    private var startSlot = UnassignedSlot, endSlot = UnassignedSlot, currentSlot = UnassignedSlot

    init(currentPosition: CGPoint, previousHandlePosition: CGPoint?, containerCoordinates: LayoutCoordinates, isStartHandle: Bool,
         previousSelection: Selection?, previousLayout: SelectionLayout?, order: @escaping (Int64) -> Int, allowSelectionBetweenSelectables: Bool = false) {
        self.currentPosition = currentPosition; self.previousHandlePosition = previousHandlePosition; self.containerCoordinates = containerCoordinates
        self.isStartHandle = isStartHandle; self.previousSelection = previousSelection; self.previousLayout = previousLayout
        self.order = order; self.allowSelectionBetweenSelectables = allowSelectionBetweenSelectables
    }
    var isEmpty: Bool { infoList.isEmpty }
    func build() -> SelectionLayout? {
        let lastSlot = currentSlot + 1
        let start = startSlot == UnassignedSlot ? lastSlot : startSlot, end = endSlot == UnassignedSlot ? lastSlot : endSlot
        if infoList.isEmpty { return nil }
        if infoList.count == 1 {
            return SingleSelectionLayout(info: infoList[0], startSlot: start, endSlot: end, isStartHandle: isStartHandle, previousSelection: previousSelection)
        }
        return MultiSelectionLayout(infoList: infoList, index: index, startSlot: start, endSlot: end, isStartHandle: isStartHandle, previousSelection: previousSelection)
    }
    func appendInfo(selectableId: Int64, rawStartHandleOffset: Int, startXHandleDirection: Direction, startYHandleDirection: Direction,
                    rawEndHandleOffset: Int, endXHandleDirection: Direction, endYHandleDirection: Direction,
                    rawPreviousHandleOffset: Int, textLayoutResult: TextLayoutResult) {
        currentSlot += 2
        let info = SelectableInfo(selectableId: selectableId, slot: currentSlot, rawStartHandleOffset: rawStartHandleOffset,
                                  rawEndHandleOffset: rawEndHandleOffset, rawPreviousHandleOffset: rawPreviousHandleOffset, textLayoutResult: textLayoutResult)
        startSlot = updateSlot(startSlot, startXHandleDirection, startYHandleDirection)
        endSlot = updateSlot(endSlot, endXHandleDirection, endYHandleDirection)
        index[selectableId] = infoList.count
        infoList.append(info)
    }
    private func updateSlot(_ slot: Int, _ x: Direction, _ y: Direction) -> Int {
        if slot != UnassignedSlot { return slot }
        switch resolve2dDirection(x, y) {
        case .before: return currentSlot - 1
        case .on: return currentSlot
        case .after: return slot
        }
    }
}

func resolve2dDirection(_ x: Direction, _ y: Direction) -> Direction {
    switch y {
    case .before: return .before
    case .on: return x
    case .after: return .after
    }
}

final class SelectableInfo {
    let selectableId: Int64, slot: Int, rawStartHandleOffset: Int, rawEndHandleOffset: Int, rawPreviousHandleOffset: Int
    let textLayoutResult: TextLayoutResult
    init(selectableId: Int64, slot: Int, rawStartHandleOffset: Int, rawEndHandleOffset: Int, rawPreviousHandleOffset: Int, textLayoutResult: TextLayoutResult) {
        self.selectableId = selectableId; self.slot = slot; self.rawStartHandleOffset = rawStartHandleOffset
        self.rawEndHandleOffset = rawEndHandleOffset; self.rawPreviousHandleOffset = rawPreviousHandleOffset; self.textLayoutResult = textLayoutResult
    }
    var inputText: String { textLayoutResult.layoutInput.text.text }
    var textLength: Int { textLayoutResult.layoutInput.text.length }
    var rawCrossStatus: CrossStatus {
        rawStartHandleOffset < rawEndHandleOffset ? .notCrossed : rawStartHandleOffset > rawEndHandleOffset ? .crossed : .collapsed
    }
    func shouldRecomputeSelection(_ other: SelectableInfo) -> Bool {
        selectableId != other.selectableId || rawStartHandleOffset != other.rawStartHandleOffset || rawEndHandleOffset != other.rawEndHandleOffset
    }
    func anchorForOffset(_ offset: Int) -> Selection.AnchorInfo {
        .init(direction: textLayoutResult.getTextDirectionForOffset(offset), offset: offset, selectableId: selectableId)
    }
    func makeSingleLayoutSelection(_ start: Int, _ end: Int) -> Selection {
        Selection(start: anchorForOffset(start), end: anchorForOffset(end), handlesCrossed: start > end)
    }
}

func isCollapsed(_ selection: Selection?, _ layout: SelectionLayout?) -> Bool {
    guard let selection, let layout else { return true }
    if selection.start.selectableId == selection.end.selectableId { return selection.start.offset == selection.end.offset }
    let maxAnchor = selection.handlesCrossed ? selection.start : selection.end
    if maxAnchor.offset != 0 { return false }
    let minAnchor = selection.handlesCrossed ? selection.end : selection.start
    if layout.firstInfo.textLength != minAnchor.offset { return false }
    var allTextsEmpty = true
    layout.forEachMiddleInfo { if !$0.inputText.isEmpty { allTextsEmpty = false } }
    return allTextsEmpty
}

/// The part of `selection` in each of the sorted items it covers.
func createSubSelections<T>(selection: Selection, sortedItems: [T], getId: (T) -> Int64, getSelectAll: (T, Bool) -> Selection?,
                            createBoundarySelection: (T, Bool, Int, Bool) -> Selection?) -> [Int64: Selection] {
    let startId = selection.start.selectableId, endId = selection.end.selectableId
    if startId == endId { return [startId: selection] }
    guard let startIndex = sortedItems.firstIndex(where: { getId($0) == startId }),
          let endIndex = sortedItems.firstIndex(where: { getId($0) == endId }) else { return [:] }
    let handlesCrossed = startIndex > endIndex
    var result: [Int64: Selection] = [:]
    for i in min(startIndex, endIndex)...max(startIndex, endIndex) {
        let item = sortedItems[i], id = getId(item)
        let sub = id == startId ? createBoundarySelection(item, true, selection.start.offset, handlesCrossed)
            : id == endId ? createBoundarySelection(item, false, selection.end.offset, handlesCrossed)
            : getSelectAll(item, handlesCrossed)
        if let sub { result[id] = sub }
    }
    return result
}
#endif
