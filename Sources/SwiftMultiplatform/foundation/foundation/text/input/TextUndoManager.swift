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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// SnapshotStateObserver's interval: edits closer together than this merge.
private let SNAPSHOTS_INTERVAL_MILLIS = 5000
private let TEXT_UNDO_CAPACITY = 100

/// The text field's history. The last step is kept aside (`stagingUndo`) while the next one may still join it.
struct TextUndoManager {
    private var stagingUndo: TextUndoOperation?
    private var undoManager = ComposeUndoManager<TextUndoOperation>(capacity: TEXT_UNDO_CAPACITY)

    var canUndo: Bool { undoManager.canUndo || stagingUndo != nil }
    var canRedo: Bool { undoManager.canRedo && stagingUndo == nil }

    /// The operation to take back, or nil.
    mutating func undo() -> TextUndoOperation? {
        if !canUndo { return nil }
        flush()
        return undoManager.undo()
    }
    mutating func redo() -> TextUndoOperation? { canRedo ? undoManager.redo() : nil }

    mutating func record(_ op: TextUndoOperation) {
        guard let staging = stagingUndo else { stagingUndo = op; return }
        if let merged = staging.merge(op) { stagingUndo = merged; return }
        flush()
        stagingUndo = op
    }
    mutating func clearHistory() { stagingUndo = nil; undoManager.clearHistory() }
    private mutating func flush() {
        if let op = stagingUndo { undoManager.record(op) }
        stagingUndo = nil
    }

    /// Only the range is copied: the texts may be long, and this runs for every key.
    private func utf16Substring(_ s: String, _ r: TextRange) -> String {
        let u = s.utf16, a = u.index(u.startIndex, offsetBy: r.min), b = u.index(a, offsetBy: r.length)
        return String(decoding: u[a..<b], as: UTF16.self)
    }

    mutating func recordChanges(pre: TextFieldCharSequence, post: TextFieldCharSequence, changes: ChangeList, allowMerge: Bool = true) {
        let preLength = pre.text.utf16.count, postLength = post.text.utf16.count
        func whole() {
            record(TextUndoOperation(index: 0, preText: pre.text, postText: post.text, preSelection: pre.selection,
                                     postSelection: post.selection, canMerge: false))
        }
        if changes.changeCount > 1 { whole(); return }
        guard changes.changeCount == 1 else { return }
        let origPre = changes.getOriginalRange(0), origPost = changes.getRange(0)
        let preRange = origPre.coerceIn(0, preLength), postRange = origPost.coerceIn(0, postLength)
        guard origPre == preRange && origPost == postRange && preRange.min == postRange.min else { whole(); return }
        if preRange.collapsed && postRange.collapsed { return }
        record(TextUndoOperation(index: preRange.min,
                                 preText: utf16Substring(pre.text, preRange),
                                 postText: utf16Substring(post.text, postRange),
                                 preSelection: pre.selection, postSelection: post.selection, canMerge: allowMerge))
    }

    /// TextUndoManager.Saver: [staging, undo, redo].
    var saved: [Any] { [stagingUndo?.saved ?? [], undoManager.undoStack.map(\.saved), undoManager.redoStack.map(\.saved)] }
    init() {}
    init?(saved: Any) {
        guard let a = saved as? [Any], a.count == 3, let undo = a[1] as? [Any], let redo = a[2] as? [Any],
              undo.count + redo.count <= TEXT_UNDO_CAPACITY else { return nil }
        stagingUndo = TextUndoOperation(saved: a[0])
        undoManager = ComposeUndoManager(initialUndoStack: undo.compactMap { TextUndoOperation(saved: $0) },
                                  initialRedoStack: redo.compactMap { TextUndoOperation(saved: $0) }, capacity: TEXT_UNDO_CAPACITY)
    }
}

extension TextUndoOperation {
    private var isNewLineInsert: Bool { postText.utf16.elementsEqual("\n".utf16) || postText.utf16.elementsEqual("\r\n".utf16) }

    func merge(_ next: TextUndoOperation) -> TextUndoOperation? {
        if !canMerge || !next.canMerge { return nil }
        if next.timeInMillis < timeInMillis || next.timeInMillis - timeInMillis >= SNAPSHOTS_INTERVAL_MILLIS { return nil }
        if isNewLineInsert || next.isNewLineInsert { return nil }
        if textEditType != next.textEditType { return nil }
        func joined(_ index: Int, _ pre: String, _ post: String) -> TextUndoOperation {
            TextUndoOperation(index: index, preText: pre, postText: post, preSelection: preSelection, postSelection: next.postSelection,
                              timeInMillis: timeInMillis)
        }
        if textEditType == .Insert && index + postText.utf16.count == next.index { return joined(index, "", postText + next.postText) }
        if textEditType == .Delete && deletionType == next.deletionType && (deletionType == .Start || deletionType == .End) {
            if index == next.index + next.preText.utf16.count { return joined(next.index, next.preText + preText, "") }
            if index == next.index { return joined(index, preText + next.preText, "") }
        }
        return nil
    }
}
#endif
