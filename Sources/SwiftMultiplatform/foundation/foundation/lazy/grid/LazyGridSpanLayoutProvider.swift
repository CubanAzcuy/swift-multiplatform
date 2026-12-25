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
// Modified for SwiftMultiplatform: takes the item count and a span function in place of the interval content; off unless its switch is set, to be measured against LazyColumn.swift's line starts
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

import Foundation

/// Lines of a grid with spans, found from sqrt-sized buckets: an item is asked for its span only up to the line that is wanted.
final class LazyGridSpanLayoutProvider {
    /// The speed measurement's switch (SM_GOOGLE_GRID_SPANS=1 in the environment). Off: the engine keeps its arrays of line starts.
    static var enabled = getenv("SM_GOOGLE_GRID_SPANS") != nil

    struct LineConfiguration { let firstItemIndex: Int, spans: [Int] }
    private struct Bucket { let firstItemIndex: Int; var firstItemKnownSpan = 0 }

    let totalSize: Int
    private let hasCustomSpans: Bool
    /// (item, maxCurrentLineSpan, maxLineSpan).
    private let span: (Int, Int, Int) -> Int
    private var buckets = [Bucket(firstItemIndex: 0)]
    private var bucketSize: Int { Int((Double(totalSize) / Double(slotsPerLine)).squareRoot()) + 1 }
    private var lastLineIndex = 0, lastLineStartItemIndex = 0, lastLineStartKnownSpan = 0
    private var cachedBucketIndex = -1
    private var cachedBucket: [Int] = []
    private var previousDefaultSpans: [Int] = []

    var slotsPerLine = 0 { didSet { if oldValue != slotsPerLine { invalidateCache() } } }

    init(totalSize: Int, hasCustomSpans: Bool = true, span: @escaping (Int, Int, Int) -> Int) {
        self.totalSize = totalSize; self.hasCustomSpans = hasCustomSpans; self.span = span
    }

    private func defaultSpans(_ n: Int) -> [Int] {
        if n != previousDefaultSpans.count { previousDefaultSpans = Array(repeating: 1, count: n) }
        return previousDefaultSpans
    }

    func getLineConfiguration(_ lineIndex: Int) -> LineConfiguration {
        if !hasCustomSpans {
            let first = lineIndex * slotsPerLine
            return LineConfiguration(firstItemIndex: first, spans: defaultSpans(max(0, min(slotsPerLine, totalSize - first))))
        }
        let size = bucketSize
        let bucketIndex = min(lineIndex / size, buckets.count - 1)
        var currentLine = bucketIndex * size
        var currentItemIndex = buckets[bucketIndex].firstItemIndex
        var known = buckets[bucketIndex].firstItemKnownSpan
        if lastLineIndex >= currentLine && lastLineIndex <= lineIndex {
            currentLine = lastLineIndex
            currentItemIndex = lastLineStartItemIndex
            known = lastLineStartKnownSpan
        } else if bucketIndex == cachedBucketIndex && lineIndex - currentLine < cachedBucket.count {
            currentItemIndex = cachedBucket[lineIndex - currentLine]
            currentLine = lineIndex
            known = 0
        }
        let cacheThisBucket = currentLine % size == 0 && lineIndex - currentLine >= 2 && lineIndex - currentLine < size
        if cacheThisBucket {
            cachedBucketIndex = bucketIndex
            cachedBucket.removeAll(keepingCapacity: true)
        }
        precondition(currentLine <= lineIndex)
        while currentLine < lineIndex && currentItemIndex < totalSize {
            if cacheThisBucket { cachedBucket.append(currentItemIndex) }
            var used = 0
            while used < slotsPerLine && currentItemIndex < totalSize {
                let s: Int
                if known == 0 { s = spanOf(currentItemIndex, slotsPerLine - used) } else { s = known; known = 0 }
                if used + s > slotsPerLine { known = s; break }
                currentItemIndex += 1
                used += s
            }
            currentLine += 1
            if currentLine % size == 0 && currentItemIndex < totalSize {
                precondition(buckets.count == currentLine / size, "invalid starting point")
                buckets.append(Bucket(firstItemIndex: currentItemIndex, firstItemKnownSpan: known))
            }
        }
        lastLineIndex = lineIndex
        lastLineStartItemIndex = currentItemIndex
        lastLineStartKnownSpan = known
        let first = currentItemIndex
        var spans: [Int] = []
        var used = 0
        while used < slotsPerLine && currentItemIndex < totalSize {
            let s: Int
            if known == 0 { s = spanOf(currentItemIndex, slotsPerLine - used) } else { s = known; known = 0 }
            if used + s > slotsPerLine { break }
            currentItemIndex += 1
            spans.append(s)
            used += s
        }
        return LineConfiguration(firstItemIndex: first, spans: spans)
    }

    func getLineIndexOfItem(_ itemIndex: Int) -> Int {
        if totalSize <= 0 { return 0 }
        precondition(itemIndex < totalSize, "ItemIndex > total count")
        if !hasCustomSpans { return itemIndex / slotsPerLine }
        // The last bucket that starts at or before the item.
        var lo = 0, hi = buckets.count - 1
        while lo < hi { let mid = (lo + hi + 1) / 2; if buckets[mid].firstItemIndex <= itemIndex { lo = mid } else { hi = mid - 1 } }
        let size = bucketSize
        var currentLine = lo * size
        var currentItemIndex = buckets[lo].firstItemIndex
        precondition(currentItemIndex <= itemIndex)
        var used = 0
        while currentItemIndex < itemIndex {
            let s = spanOf(currentItemIndex, slotsPerLine - used)
            currentItemIndex += 1
            if used + s < slotsPerLine {
                used += s
            } else if used + s == slotsPerLine {
                currentLine += 1
                used = 0
            } else {
                currentLine += 1
                used = s
            }
            if currentLine % size == 0 && currentLine / size >= buckets.count {
                buckets.append(Bucket(firstItemIndex: currentItemIndex - (used > 0 ? 1 : 0)))
            }
        }
        if used + spanOf(itemIndex, slotsPerLine - used) > slotsPerLine { currentLine += 1 }
        return currentLine
    }

    func spanOf(_ itemIndex: Int, _ maxSpan: Int) -> Int { span(itemIndex, maxSpan, slotsPerLine) }

    private func invalidateCache() {
        buckets = [Bucket(firstItemIndex: 0)]
        lastLineIndex = 0; lastLineStartItemIndex = 0; lastLineStartKnownSpan = 0
        cachedBucketIndex = -1
        cachedBucket.removeAll()
    }
}
#endif
