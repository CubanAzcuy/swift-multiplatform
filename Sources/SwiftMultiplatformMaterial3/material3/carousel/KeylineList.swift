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
// Modified for SwiftMultiplatform: translated to Swift. Also holds CarouselAlignment from Carousel.kt.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// A point along the carousel where an item has a given size and position.
struct Keyline: Equatable {
    var size: CGFloat
    var offset: CGFloat
    var unadjustedOffset: CGFloat
    var isFocal: Bool
    var isAnchor: Bool
    var isPivot: Bool
    var cutoff: CGFloat
}

/// Where a list's focal items sit (Kotlin's internal `CarouselAlignment`, from Carousel.kt).
enum CarouselAlignment { case start, center, end }

struct KeylineList: Equatable, RandomAccessCollection {
    let keylines: [Keyline]
    let minSize: CGFloat
    let maxSize: CGFloat
    let pivotIndex: Int
    let firstNonAnchorIndex: Int
    let lastNonAnchorIndex: Int
    let firstFocalIndex: Int
    let lastFocalIndex: Int

    init(_ keylines: [Keyline]) {
        self.keylines = keylines
        var lo = CGFloat.greatestFiniteMagnitude, hi: CGFloat = 0
        for k in keylines { lo = Swift.min(lo, k.size); hi = Swift.max(hi, k.size) }
        minSize = lo; maxSize = hi
        pivotIndex = keylines.firstIndex { $0.isPivot } ?? -1
        firstNonAnchorIndex = keylines.firstIndex { !$0.isAnchor } ?? -1
        lastNonAnchorIndex = keylines.lastIndex { !$0.isAnchor } ?? -1
        firstFocalIndex = keylines.firstIndex { $0.isFocal } ?? -1
        lastFocalIndex = keylines.lastIndex { $0.isFocal } ?? -1
    }

    static let empty = KeylineList([])
    static func == (a: KeylineList, b: KeylineList) -> Bool { a.keylines == b.keylines }

    var startIndex: Int { 0 }
    var endIndex: Int { keylines.count }
    subscript(i: Int) -> Keyline { keylines[i] }

    var pivot: Keyline { keylines[pivotIndex] }
    var firstNonAnchor: Keyline { keylines[firstNonAnchorIndex] }
    var lastNonAnchor: Keyline { keylines[lastNonAnchorIndex] }
    var firstFocal: Keyline {
        precondition(firstFocalIndex >= 0, "All KeylineLists must have at least one focal keyline")
        return keylines[firstFocalIndex]
    }
    var lastFocal: Keyline {
        precondition(lastFocalIndex >= 0, "All KeylineLists must have at least one focal keyline")
        return keylines[lastFocalIndex]
    }

    func isFirstFocalItemAtStartOfContainer() -> Bool {
        firstFocal.offset - firstFocal.size / 2 >= 0 && firstFocal == firstNonAnchor
    }
    func isLastFocalItemAtEndOfContainer(_ carouselMainAxisSize: CGFloat) -> Bool {
        lastFocal.offset + lastFocal.size / 2 <= carouselMainAxisSize && lastFocal == lastNonAnchor
    }
    func firstIndexAfterFocalRangeWithSize(_ size: CGFloat) -> Int {
        let last = keylines.count - 1
        return (lastFocalIndex..<keylines.count).first { keylines[$0].size == size } ?? last
    }
    func lastIndexBeforeFocalRangeWithSize(_ size: CGFloat) -> Int {
        var i = firstFocalIndex - 1
        while i >= 0 { if keylines[i].size == size { return i }; i -= 1 }
        return 0
    }
    func getKeylineBefore(_ unadjustedOffset: CGFloat) -> Keyline {
        keylines.last { $0.unadjustedOffset < unadjustedOffset } ?? keylines[0]
    }
    func getKeylineAfter(_ unadjustedOffset: CGFloat) -> Keyline {
        keylines.first { $0.unadjustedOffset >= unadjustedOffset } ?? keylines[keylines.count - 1]
    }
}

func keylineListOf(_ carouselMainAxisSize: CGFloat, _ itemSpacing: CGFloat, pivotIndex: Int, pivotOffset: CGFloat,
                   _ keylines: (KeylineListScope) -> Void) -> KeylineList {
    let scope = KeylineListScope()
    keylines(scope)
    return scope.createWithPivot(carouselMainAxisSize, itemSpacing, pivotIndex, pivotOffset)
}

func keylineListOf(_ carouselMainAxisSize: CGFloat, _ itemSpacing: CGFloat, alignment: CarouselAlignment,
                   _ keylines: (KeylineListScope) -> Void) -> KeylineList {
    let scope = KeylineListScope()
    keylines(scope)
    return scope.createWithAlignment(carouselMainAxisSize, itemSpacing, alignment)
}

final class KeylineListScope {
    private var tmp: [(size: CGFloat, isAnchor: Bool)] = []
    private var firstFocalIndex = -1
    private var focalItemSize: CGFloat = 0

    func add(_ size: CGFloat, isAnchor: Bool = false) {
        tmp.append((size, isAnchor))
        if !isAnchor && size > focalItemSize {
            firstFocalIndex = tmp.count - 1
            focalItemSize = size
        }
    }

    func createWithPivot(_ carouselMainAxisSize: CGFloat, _ itemSpacing: CGFloat, _ pivotIndex: Int, _ pivotOffset: CGFloat) -> KeylineList {
        KeylineList(createKeylines(pivotIndex, pivotOffset, findLastFocalIndex(), carouselMainAxisSize, itemSpacing))
    }

    func createWithAlignment(_ carouselMainAxisSize: CGFloat, _ itemSpacing: CGFloat, _ alignment: CarouselAlignment) -> KeylineList {
        let lastFocalIndex = findLastFocalIndex()
        let focalItemCount = lastFocalIndex - firstFocalIndex
        let pivotOffset: CGFloat
        switch alignment {
        case .center:
            let itemSpacingSplit = itemSpacing == 0 || focalItemCount % 2 == 0 ? 0 : itemSpacing / 2
            let itemSpaceCounts = CGFloat(focalItemCount / 2) * itemSpacing
            pivotOffset = carouselMainAxisSize / 2 - (focalItemSize / 2) * CGFloat(focalItemCount) - itemSpacingSplit - itemSpaceCounts
        case .end: pivotOffset = carouselMainAxisSize - focalItemSize / 2
        case .start: pivotOffset = focalItemSize / 2
        }
        return KeylineList(createKeylines(firstFocalIndex, pivotOffset, lastFocalIndex, carouselMainAxisSize, itemSpacing))
    }

    private func findLastFocalIndex() -> Int {
        if firstFocalIndex < 0 { return -1 }
        var last = firstFocalIndex
        while last < tmp.count - 1 && tmp[last + 1].size == focalItemSize { last += 1 }
        return last
    }

    private func createKeylines(_ pivotIndex: Int, _ pivotOffset: CGFloat, _ lastFocalIndex: Int,
                                _ carouselMainAxisSize: CGFloat, _ itemSpacing: CGFloat) -> [Keyline] {
        guard !tmp.isEmpty, tmp.indices.contains(pivotIndex) else { return [] }
        let itemMainAxisSize = focalItemSize
        let pivot = tmp[pivotIndex]
        var keylines: [Keyline] = []
        keylines.reserveCapacity(tmp.count)
        func isFocal(_ i: Int) -> Bool { i >= firstFocalIndex && i <= lastFocalIndex }
        let pivotCutoff: CGFloat
        if isCutoffLeft(pivot.size, pivotOffset) {
            pivotCutoff = pivotOffset - pivot.size / 2
        } else if isCutoffRight(pivot.size, pivotOffset, carouselMainAxisSize) {
            pivotCutoff = pivotOffset + pivot.size / 2 - carouselMainAxisSize
        } else {
            pivotCutoff = 0
        }
        keylines.append(Keyline(size: pivot.size, offset: pivotOffset, unadjustedOffset: pivotOffset, isFocal: isFocal(pivotIndex),
                                isAnchor: pivot.isAnchor, isPivot: true, cutoff: pivotCutoff))
        var offset = pivotOffset - itemMainAxisSize / 2 - itemSpacing
        var unadjustedOffset = pivotOffset - itemMainAxisSize / 2 - itemSpacing
        for i in stride(from: pivotIndex - 1, through: 0, by: -1) {
            let t = tmp[i]
            let tmpOffset = offset - t.size / 2
            let tmpUnadjustedOffset = unadjustedOffset - itemMainAxisSize / 2
            let cutoff = isCutoffLeft(t.size, tmpOffset) ? abs(tmpOffset - t.size / 2) : 0
            keylines.insert(Keyline(size: t.size, offset: tmpOffset, unadjustedOffset: tmpUnadjustedOffset, isFocal: isFocal(i),
                                    isAnchor: t.isAnchor, isPivot: false, cutoff: cutoff), at: 0)
            offset -= t.size + itemSpacing
            unadjustedOffset -= itemMainAxisSize + itemSpacing
        }
        offset = pivotOffset + itemMainAxisSize / 2 + itemSpacing
        unadjustedOffset = pivotOffset + itemMainAxisSize / 2 + itemSpacing
        for i in (pivotIndex + 1)..<Swift.max(pivotIndex + 1, tmp.count) {
            let t = tmp[i]
            let tmpOffset = offset + t.size / 2
            let tmpUnadjustedOffset = unadjustedOffset + itemMainAxisSize / 2
            let cutoff = isCutoffRight(t.size, tmpOffset, carouselMainAxisSize) ? tmpOffset + t.size / 2 - carouselMainAxisSize : 0
            keylines.append(Keyline(size: t.size, offset: tmpOffset, unadjustedOffset: tmpUnadjustedOffset, isFocal: isFocal(i),
                                    isAnchor: t.isAnchor, isPivot: false, cutoff: cutoff))
            offset += t.size + itemSpacing
            unadjustedOffset += itemMainAxisSize + itemSpacing
        }
        return keylines
    }

    private func isCutoffLeft(_ size: CGFloat, _ offset: CGFloat) -> Bool { offset - size / 2 < 0 && offset + size / 2 > 0 }
    private func isCutoffRight(_ size: CGFloat, _ offset: CGFloat, _ carouselMainAxisSize: CGFloat) -> Bool {
        offset - size / 2 < carouselMainAxisSize && offset + size / 2 > carouselMainAxisSize
    }
}

func lerpFloat(_ a: CGFloat, _ b: CGFloat, _ f: CGFloat) -> CGFloat { a + (b - a) * f }

func lerpKeyline(_ start: Keyline, _ end: Keyline, _ fraction: CGFloat) -> Keyline {
    Keyline(size: lerpFloat(start.size, end.size, fraction), offset: lerpFloat(start.offset, end.offset, fraction),
            unadjustedOffset: lerpFloat(start.unadjustedOffset, end.unadjustedOffset, fraction),
            isFocal: fraction < 0.5 ? start.isFocal : end.isFocal, isAnchor: fraction < 0.5 ? start.isAnchor : end.isAnchor,
            isPivot: fraction < 0.5 ? start.isPivot : end.isPivot, cutoff: lerpFloat(start.cutoff, end.cutoff, fraction))
}

func lerpKeylineList(_ from: KeylineList, _ to: KeylineList, _ fraction: CGFloat) -> KeylineList {
    KeylineList(from.enumerated().map { lerpKeyline($1, to[$0], fraction) })
}
#endif
