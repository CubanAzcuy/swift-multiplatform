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
// Modified for SwiftMultiplatform: translated to Swift: the history of the value-based text field, used on Android and Linux (Apple's fields keep the state field's history).
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

private let SNAPSHOTS_INTERVAL_MILLIS: Int64 = 5000

private func timeNowMillis() -> Int64 { Int64(DispatchTime.now().uptimeNanoseconds / 1_000_000) }

extension AnnotatedString {
    /// TextFieldSelectionManager's cut and paste: the text before the selection, `piece`, the text after it, each with its styles.
    func replacing(_ start: Int, _ end: Int, with piece: AnnotatedString) -> AnnotatedString {
        subSequence(0, start) + piece + subSequence(end, length)
    }
}

final class LegacyUndoManager {
    let maxStoredCharacters: Int
    private var undoStack: [TextFieldValue] = []        // the newest is last
    private var redoStack: [TextFieldValue] = []
    private var storedCharacters = 0
    private var lastSnapshot: Int64?
    private var forced = false

    init(maxStoredCharacters: Int = 100_000) { self.maxStoredCharacters = maxStoredCharacters }

    var canUndo: Bool { undoStack.count > 1 }
    var canRedo: Bool { !redoStack.isEmpty }

    func snapshotIfNeeded(_ value: TextFieldValue, now: Int64 = timeNowMillis()) {
        if forced || lastSnapshot.map({ now > $0 + SNAPSHOTS_INTERVAL_MILLIS }) ?? true {
            lastSnapshot = now
            makeSnapshot(value)
        }
    }
    func forceNextSnapshot() { forced = true }

    func makeSnapshot(_ value: TextFieldValue) {
        forced = false
        // By code units: a change of normalisation is a change.
        if let last = undoStack.last, value.text.sameCharacters(last.text) { undoStack[undoStack.count - 1] = value; return }
        undoStack.append(value)
        redoStack.removeAll()
        storedCharacters += value.text.utf16.count
        if storedCharacters > maxStoredCharacters && undoStack.count > 1 { undoStack.removeFirst() }
    }

    func undo() -> TextFieldValue? {
        guard undoStack.count > 1 else { return nil }
        let top = undoStack.removeLast()
        storedCharacters -= top.text.utf16.count
        redoStack.append(top)
        return undoStack.last
    }

    func redo() -> TextFieldValue? {
        guard let value = redoStack.popLast() else { return nil }
        undoStack.append(value)
        storedCharacters += value.text.utf16.count
        return value
    }
}
#endif
