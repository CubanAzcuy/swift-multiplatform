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
// Modified for SwiftMultiplatform: translated to Swift. No hardware source flag.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// The changes of one edit, merged and in order (TextFieldBuffer.ChangeList).
public protocol ChangeList {
    var changeCount: Int { get }
    /// Where change `changeIndex` is in the text now.
    func getRange(_ changeIndex: Int) -> TextRange
    /// What it replaced, in the text before the edit.
    func getOriginalRange(_ changeIndex: Int) -> TextRange
}
public extension ChangeList {
    func forEachChange(_ block: (_ range: TextRange, _ originalRange: TextRange) -> Void) {
        for i in 0..<changeCount { block(getRange(i), getOriginalRange(i)) }
    }
    func forEachChangeReversed(_ block: (_ range: TextRange, _ originalRange: TextRange) -> Void) {
        for i in (0..<changeCount).reversed() { block(getRange(i), getOriginalRange(i)) }
    }
}

struct ChangeTracker: ChangeList, CustomStringConvertible {
    private struct Change { var preStart, preEnd, originalStart, originalEnd: Int }
    private var changes: [Change] = []

    var changeCount: Int { changes.count }

    mutating func trackChange(_ preStart: Int, _ preEnd: Int, _ postLength: Int) {
        if preStart == preEnd && postLength == 0 { return }
        let preMin = min(preStart, preEnd), preMax = max(preStart, preEnd)
        var recordedNewChange = false
        let postDelta = postLength - (preMax - preMin)
        var merged: Change?
        var out: [Change] = []
        for var change in changes {
            if (preMin...preMax).contains(change.preStart) || (preMin...preMax).contains(change.preEnd)
                || (change.preStart...change.preEnd).contains(preMin) || (change.preStart...change.preEnd).contains(preMax) {
                if merged == nil { merged = change } else { merged!.preEnd = change.preEnd; merged!.originalEnd = change.originalEnd }
                continue
            }
            if change.preStart > preMax && !recordedNewChange {
                Self.appendNewChange(&out, merged, preMin, preMax, postDelta)
                recordedNewChange = true
            }
            if recordedNewChange { change.preStart += postDelta; change.preEnd += postDelta }
            out.append(change)
        }
        if !recordedNewChange { Self.appendNewChange(&out, merged, preMin, preMax, postDelta) }
        changes = out
    }
    mutating func clearChanges() { changes = [] }

    func getRange(_ changeIndex: Int) -> TextRange { TextRange(changes[changeIndex].preStart, changes[changeIndex].preEnd) }
    func getOriginalRange(_ changeIndex: Int) -> TextRange { TextRange(changes[changeIndex].originalStart, changes[changeIndex].originalEnd) }
    var description: String {
        "ChangeList(changes=[" + changes.map { "(\($0.originalStart),\($0.originalEnd))->(\($0.preStart),\($0.preEnd))" }.joined(separator: ", ") + "])"
    }

    private static func appendNewChange(_ out: inout [Change], _ merged: Change?, _ preMin: Int, _ preMax: Int, _ postDelta: Int) {
        var originalDelta = out.last.map { $0.preEnd - $0.originalEnd } ?? 0
        guard var change = merged else {
            let originalStart = preMin - originalDelta
            out.append(Change(preStart: preMin, preEnd: preMax + postDelta, originalStart: originalStart, originalEnd: originalStart + (preMax - preMin)))
            return
        }
        if change.preStart > preMin { change.preStart = preMin; change.originalStart = preMin }
        if preMax > change.preEnd {
            originalDelta = change.preEnd - change.originalEnd
            change.preEnd = preMax
            change.originalEnd = preMax - originalDelta
        }
        change.preEnd += postDelta
        out.append(change)
    }
}
#endif
