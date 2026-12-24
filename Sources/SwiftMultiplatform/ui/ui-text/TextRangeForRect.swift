/*
 * Copyright 2023 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 *
 * Modified for SwiftMultiplatform: getRangeForRect over the character boxes, in place of Compose's walk over bidi runs.
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension TextLayoutResult {
    /// The text `rect` takes in: from the first included character or word to the last. `TextRange.Zero` when none is.
    func getRangeForRect(_ rect: CGRect, _ granularity: TextGranularity, _ inclusionStrategy: TextInclusionStrategy) -> TextRange {
        var found: (start: Int, end: Int)?, at = 0
        var word = TextRange(0), bounds = CGRect.null
        func take(_ start: Int, _ end: Int, _ box: CGRect) {
            // Only what is on a line the rectangle reaches can be in it.
            guard !box.isNull, box.minY < rect.maxY, box.maxY > rect.minY, inclusionStrategy.isIncluded(box, rect) else { return }
            found = (Swift.min(found?.start ?? start, start), Swift.max(found?.end ?? end, end))
        }
        for character in layoutInput.text.text {
            let start = at
            at += character.utf16.count
            if granularity == .Character { take(start, at, getBoundingBox(start)); continue }
            if start >= word.max {
                take(word.min, word.max, bounds)
                bounds = .null
                word = character.isWhitespace ? TextRange(start) : getWordBoundary(start)
                if word.max <= start { word = TextRange(start, at) }
            }
            if !character.isWhitespace { bounds = bounds.union(getBoundingBox(start)) }
        }
        if granularity == .Word { take(word.min, word.max, bounds) }
        return found.map { TextRange($0.start, $0.end) } ?? .Zero
    }
}
#endif
