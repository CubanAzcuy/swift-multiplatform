/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Holds what SelectionController keeps too: the last layout, the node and the highlight.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

final class MultiWidgetSelectionDelegate: Selectable {
    let selectableId: Int64
    let bringIntoViewRequester = BringIntoViewRequester()
    let ref = SelectionNodeRef()
    /// What onTextLayout last said, else the node's: a reused node with the same text doesn't lay out (and report) again.
    var reported: TextLayoutResult?
    var layout: TextLayoutResult? { ref.node?.textLayout ?? reported }
    /// Read by the text's drawing only, so that only texts whose highlight changes are drawn again.
    let selected = mutableStateOf(TextRange?.none), color = mutableStateOf(Color.clear)

    init(_ selectableId: Int64) { self.selectableId = selectableId }

    private var measured: TextLayoutResult?
    private var lastVisible = -1
    private func lastVisibleOffset(_ l: TextLayoutResult) -> Int {
        if measured !== l {
            var lastVisibleLine = l.lineCount - 1
            if l.didOverflowHeight && !l.didExceedMaxLines {
                var line = min(l.getLineForVerticalPosition(l.size.height), l.lineCount - 1)
                // Lines whose top is at or below the bottom of the layout don't show.
                while line >= 0 && l.getLineTop(line) >= l.size.height { line -= 1 }
                lastVisibleLine = max(line, 0)
            }
            lastVisible = l.lineCount > 0 ? l.getLineEnd(lastVisibleLine, visibleEnd: true) : 0
            measured = l
        }
        return lastVisible
    }

    func appendSelectableInfoToBuilder(_ builder: SelectionLayoutBuilder, isLast: Bool) {
        guard let coordinates = getLayoutCoordinates(), let l = layout else { return }
        let relative = builder.containerCoordinates.localPositionOf(coordinates, .zero)
        let local = CGPoint(x: builder.currentPosition.x - relative.x, y: builder.currentPosition.y - relative.y)
        // The previous raw offset from the previous layout: the text may have moved since its position was taken.
        var rawPrevious = -1
        if let info = builder.previousLayout?.infoForSelectable(selectableId) {
            rawPrevious = builder.isStartHandle ? info.rawStartHandleOffset : info.rawEndHandleOffset
        }
        let previous = builder.previousHandlePosition.map { CGPoint(x: $0.x - relative.x, y: $0.y - relative.y) }
        builder.appendSelectableInfo(textLayoutResult: l, localPosition: local, givenRawPreviousHandleOffset: rawPrevious,
                                     previousHandlePosition: previous, selectableId: selectableId, isLast: isLast)
    }

    func getSelectAllSelection() -> Selection? {
        guard let l = layout else { return nil }
        let end = l.layoutInput.text.length
        return Selection(start: .init(direction: l.getBidiRunDirection(0), offset: 0, selectableId: selectableId),
                         end: .init(direction: l.getBidiRunDirection(max(end - 1, 0)), offset: end, selectableId: selectableId),
                         handlesCrossed: false)
    }

    func getHandlePosition(_ selection: Selection, isStartHandle: Bool) -> CGPoint? {
        if isStartHandle && selection.start.selectableId != selectableId || !isStartHandle && selection.end.selectableId != selectableId { return nil }
        guard getLayoutCoordinates() != nil, let l = layout else { return nil }
        let offset = isStartHandle ? selection.start.offset : selection.end.offset
        return getSelectionHandleCoordinates(l, offset: min(max(offset, 0), lastVisibleOffset(l)), isStart: isStartHandle, areHandlesCrossed: selection.handlesCrossed)
    }

    func getLayoutCoordinates() -> LayoutCoordinates? { ref.coordinates }
    func textLayoutResult() -> TextLayoutResult? { layout }
    func getText() -> AnnotatedString { layout?.layoutInput.text ?? AnnotatedString("") }
    func getBoundingBox(_ offset: Int) -> CGRect {
        guard let l = layout, l.layoutInput.text.length >= 1 else { return .zero }
        return l.getBoundingBox(min(max(offset, 0), l.layoutInput.text.length - 1))
    }
    private func line(_ offset: Int) -> (TextLayoutResult, Int)? {
        guard let l = layout else { return nil }
        let line = l.getLineForOffset(offset)
        return line < l.lineCount ? (l, line) : nil
    }
    func getLineLeft(_ offset: Int) -> CGFloat { line(offset).map { $0.0.getLineLeft($0.1) } ?? -1 }
    func getLineRight(_ offset: Int) -> CGFloat { line(offset).map { $0.0.getLineRight($0.1) } ?? -1 }
    func getCenterYForOffset(_ offset: Int) -> CGFloat { line(offset).map { (l, i) in (l.getLineBottom(i) - l.getLineTop(i)) / 2 + l.getLineTop(i) } ?? -1 }
    func getRangeOfLineContaining(_ offset: Int) -> TextRange {
        guard let l = layout else { return .Zero }
        let visible = lastVisibleOffset(l)
        if visible < 1 { return .Zero }
        let line = l.getLineForOffset(min(max(offset, 0), visible - 1))
        return TextRange(l.getLineStart(line), l.getLineEnd(line, visibleEnd: true))
    }
    func getLastVisibleOffset() -> Int { layout.map { lastVisibleOffset($0) } ?? 0 }
    func getLineHeight(_ offset: Int) -> CGFloat { line(offset).map { $0.0.getLineHeight($0.1) } ?? 0 }
    /// Compose's `pinnableContainer`: what `LocalPinnableContainer` gave the text, an item of a custom lazy layout too.
    weak var pinnableContainer: PinnableContainer?
    func pin() -> (() -> Void)? {
        if let container = pinnableContainer { let handle = container.pin(); return { handle.release() } }
        return ref.node.flatMap { lazyPin($0) }
    }
    func highlight(_ range: TextRange?) { if selected.untrackedValue != range { selected.value = range } }
}

extension SelectionLayoutBuilder {
    /// Appends the SelectableInfo of one text. `localPosition` is where the handle is, or where it is being dragged.
    func appendSelectableInfo(textLayoutResult l: TextLayoutResult, localPosition: CGPoint, givenRawPreviousHandleOffset: Int,
                              previousHandlePosition: CGPoint?, selectableId: Int64, isLast: Bool) {
        let bounds = CGRect(x: 0, y: 0, width: l.size.width, height: l.size.height)
        let x: Direction = localPosition.x < bounds.minX ? .before : localPosition.x > bounds.maxX ? .after : .on
        let y: Direction = localPosition.y < bounds.minY ? .before : localPosition.y > bounds.maxY ? .after : .on
        func byId(_ anchor: Int64) -> Direction {
            let a = order(anchor), b = order(selectableId)
            return a < b ? .before : a > b ? .after : .on
        }
        let current = resolve2dDirection(x, y)
        func otherDirection() -> Direction {
            guard let previousSelection else { return current }
            let by = byId((isStartHandle ? previousSelection.end : previousSelection.start).selectableId)
            if by != .on || !allowSelectionBetweenSelectables { return by }
            guard let previousLayout else { return .on }
            let handle = isStartHandle ? previousLayout.endSlot : previousLayout.startSlot
            let slot = (isStartHandle ? previousLayout.endInfo : previousLayout.startInfo).slot
            return handle < slot ? .before : handle > slot ? .after : .on
        }
        let other = otherDirection()
        if allowSelectionBetweenSelectables {
            if current == .after, other == .after, !isLast { return }
            if current == .before, other == .before, !isEmpty { return }
        } else if current != .on, current == other { return }      // neither handle is in it, and both are on the same side
        let length = l.layoutInput.text.length
        func previousAdjusted(_ a: Selection.AnchorInfo) -> Int {
            let c = order(a.selectableId), me = order(selectableId)
            return c < me ? 0 : c > me ? length : a.offset
        }
        // Positions above and below the text are its two ends.
        func offset(_ p: CGPoint) -> Int { p.y <= 0 ? 0 : p.y >= l.paragraphSize.height ? length : l.getOffsetForPosition(p) }
        let rawStart: Int, rawEnd: Int
        if isStartHandle {
            rawStart = offset(localPosition)
            rawEnd = previousSelection.map { previousAdjusted($0.end) } ?? rawStart
        } else {
            rawEnd = offset(localPosition)
            rawStart = previousSelection.map { previousAdjusted($0.start) } ?? rawEnd
        }
        let rawPrevious = givenRawPreviousHandleOffset != -1 ? givenRawPreviousHandleOffset : previousHandlePosition.map(offset) ?? -1
        appendInfo(selectableId: selectableId, rawStartHandleOffset: rawStart,
                   startXHandleDirection: isStartHandle ? x : other, startYHandleDirection: isStartHandle ? y : other,
                   rawEndHandleOffset: rawEnd,
                   endXHandleDirection: isStartHandle ? other : x, endYHandleDirection: isStartHandle ? other : y,
                   rawPreviousHandleOffset: rawPrevious, textLayoutResult: l)
    }
}
#endif
