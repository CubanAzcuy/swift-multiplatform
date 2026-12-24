/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. getParagraphBoundary is here; character breaks are the text field's (no EmojiCompat).
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Turns the raw offsets under the handles into the selection that is made.
struct SelectionAdjustment {
    let adjust: (SelectionLayout) -> Selection

    /// The raw selection.
    static let None = SelectionAdjustment { layout in
        Selection(start: layout.startInfo.anchorForOffset(layout.startInfo.rawStartHandleOffset),
                  end: layout.endInfo.anchorForOffset(layout.endInfo.rawEndHandleOffset),
                  handlesCrossed: layout.crossStatus == .crossed)
    }
    /// By character, never less than one.
    static let Character = SelectionAdjustment { layout in ensureAtLeastOneChar(None.adjust(layout), layout) }
    /// Out to word boundaries.
    static let Word = SelectionAdjustment { layout in adjustToBoundaries(layout) { $0.textLayoutResult.getWordBoundary($1) } }
    /// Out to paragraph boundaries.
    static let Paragraph = SelectionAdjustment { layout in adjustToBoundaries(layout) { getParagraphBoundary($0.inputText, $1) } }
    /// Grows by word, shrinks by character: what dragging a handle does.
    static let CharacterWithWordAccelerate = SelectionAdjustment { layout in
        guard let previous = layout.previousSelection else { return Word.adjust(layout) }
        let previousAnchor: Selection.AnchorInfo, newAnchor: Selection.AnchorInfo, start: Selection.AnchorInfo, end: Selection.AnchorInfo
        if layout.isStartHandle {
            previousAnchor = previous.start
            newAnchor = updateSelectionBoundary(layout, layout.startInfo, previousAnchor)
            start = newAnchor; end = previous.end
        } else {
            previousAnchor = previous.end
            newAnchor = updateSelectionBoundary(layout, layout.endInfo, previousAnchor)
            start = previous.start; end = newAnchor
        }
        // In bidi text a one character move can jump far; reuse the old selection when the anchor didn't change.
        if newAnchor == previousAnchor { return previous }
        let crossed = layout.crossStatus == .crossed || layout.crossStatus == .collapsed && start.offset > end.offset
        return ensureAtLeastOneChar(Selection(start: start, end: end, handlesCrossed: crossed), layout)
    }
}

private func updateSelectionBoundary(_ layout: SelectionLayout, _ info: SelectableInfo, _ previous: Selection.AnchorInfo) -> Selection.AnchorInfo {
    let isStart = layout.isStartHandle
    let raw = isStart ? info.rawStartHandleOffset : info.rawEndHandleOffset
    if (isStart ? layout.startSlot : layout.endSlot) != info.slot { return info.anchorForOffset(raw) }   // between texts
    let l = info.textLayoutResult
    func snapped() -> Selection.AnchorInfo {
        snapToWordBoundary(info, currentLine: l.getLineForOffset(raw), currentOffset: raw,
                           otherOffset: isStart ? info.rawEndHandleOffset : info.rawStartHandleOffset,
                           isStart: isStart, crossed: layout.crossStatus == .crossed)
    }
    if info.selectableId != previous.selectableId { return snapped() }       // moved to another text
    if raw == info.rawPreviousHandleOffset { return previous }
    // The raw lines: the adjusted offset may stay on another line after snapping.
    if l.getLineForOffset(raw) != l.getLineForOffset(info.rawPreviousHandleOffset) { return snapped() }
    let word = l.getWordBoundary(previous.offset)
    if !isExpanding(info, raw, isStart) { return info.anchorForOffset(raw) }
    if previous.offset == word.start || previous.offset == word.end { return snapped() }
    return info.anchorForOffset(raw)
}

private func isExpanding(_ info: SelectableInfo, _ raw: Int, _ isStart: Bool) -> Bool {
    if info.rawPreviousHandleOffset == -1 { return true }
    if raw == info.rawPreviousHandleOffset { return false }
    return isStart != (info.rawCrossStatus == .crossed) ? raw < info.rawPreviousHandleOffset : raw > info.rawPreviousHandleOffset
}

private func snapToWordBoundary(_ info: SelectableInfo, currentLine: Int, currentOffset: Int, otherOffset: Int, isStart: Bool, crossed: Bool) -> Selection.AnchorInfo {
    let l = info.textLayoutResult, word = l.getWordBoundary(currentOffset)
    let line = min(currentLine, l.lineCount - 1)
    let start = l.getLineForOffset(word.start) == currentLine ? word.start : l.getLineStart(line)
    let end = l.getLineForOffset(word.end) == currentLine ? word.end : l.getLineEnd(line)
    if start == otherOffset { return info.anchorForOffset(end) }
    if end == otherOffset { return info.anchorForOffset(start) }
    let result = isStart != crossed ? (currentOffset <= end ? start : end) : (currentOffset >= start ? end : start)
    return info.anchorForOffset(result)
}

private func adjustToBoundaries(_ layout: SelectionLayout, _ boundary: (SelectableInfo, Int) -> TextRange) -> Selection {
    let crossed = layout.crossStatus == .crossed
    func anchor(_ info: SelectableInfo, isStart: Bool, slot: Int) -> Selection.AnchorInfo {
        let offset = isStart ? info.rawStartHandleOffset : info.rawEndHandleOffset
        if slot != info.slot { return info.anchorForOffset(offset) }
        let range = boundary(info, offset)
        return info.anchorForOffset(isStart != crossed ? range.start : range.end)
    }
    return Selection(start: anchor(layout.startInfo, isStart: true, slot: layout.startSlot),
                     end: anchor(layout.endInfo, isStart: false, slot: layout.endSlot), handlesCrossed: crossed)
}

func getParagraphBoundary(_ text: String, _ index: Int) -> TextRange {
    let u = Array(text.utf16)
    var start = 0, end = u.count
    var i = min(index, u.count)
    while i >= 1 { if u[i - 1] == 10 { start = i; break }; i -= 1 }
    i = index
    while i < u.count { if u[i] == 10 { end = i; break }; i += 1 }
    return TextRange(start, end)
}

func ensureAtLeastOneChar(_ selection: Selection, _ layout: SelectionLayout) -> Selection {
    if !isCollapsed(selection, layout) { return selection }
    let info = layout.currentInfo, text = info.inputText
    if layout.size > 1 || layout.previousSelection == nil || text.isEmpty { return selection }
    let offset = info.rawStartHandleOffset       // start and end are the same
    var s = selection
    let new: Int, crossed: Bool
    if offset == 0 {
        new = nextCharacter(text, 0); crossed = layout.isStartHandle
    } else if offset == info.textLength {
        new = previousCharacter(text, offset); crossed = !layout.isStartHandle
    } else {
        crossed = layout.previousSelection?.handlesCrossed == true
        new = layout.isStartHandle != crossed ? previousCharacter(text, offset) : nextCharacter(text, offset)
    }
    let direction = info.textLayoutResult.getBidiRunDirection(new)
    if layout.isStartHandle { s.start.offset = new; s.start.direction = direction } else { s.end.offset = new; s.end.direction = direction }
    s.handlesCrossed = crossed
    return s
}
#endif
