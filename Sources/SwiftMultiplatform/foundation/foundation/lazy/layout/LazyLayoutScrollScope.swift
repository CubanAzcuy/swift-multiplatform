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
// Modified for SwiftMultiplatform: translated to Swift. A scroll is laid out after the frame it was asked in, so where it got to is looked at in
// the next one. The public scope is left out.
#if canImport(UIKit) || os(Android) || os(Linux)
import Foundation

private let targetDistance: CGFloat = 2500, boundDistance: CGFloat = 1500, minimumDistance: CGFloat = 50

extension LazyListState {
    /// How far the start of an item is from the start of the content; a guess by the mean size when it doesn't show.
    private func distance(to index: Int) -> CGFloat {
        let info = layoutInfoState.untrackedValue, items = info.visibleItemsInfo
        if let item = items.first(where: { $0.index == index }) { return item.offset }
        guard !items.isEmpty else { return 0 }
        let lanes = node?.lazyHost?.laneCount ?? 1
        let size = items.reduce(0) { $0 + $1.size } / CGFloat(items.count) + info.mainAxisItemSpacing
        return size * CGFloat(index / lanes - self.index / lanes) - offset
    }

    @MainActor
    func scroll(toItem index: Int, _ scrollOffset: CGFloat, _ clock: FrameClock, isCurrent: () -> Bool) async {
        func shows() -> Bool { layoutInfoState.untrackedValue.visibleItemsInfo.contains { $0.index == index } }
        let forward = index > self.index, teleport = 100 * (node?.lazyHost?.laneCount ?? 1)
        func isOvershot() -> Bool {
            if self.index == index { return forward ? offset > scrollOffset : offset < scrollOffset }
            return forward ? self.index > index : self.index < index
        }
        func atEnd() -> Bool { forward ? !listCanForward : !listCanBackward }
        var velocity: CGFloat = 0, loops = 1
        while !shows() {
            guard layoutInfoState.untrackedValue.totalItemsCount > 0 else { return }
            let expected = abs(distance(to: index) + scrollOffset)
            let target = (forward ? 1 : -1) * (expected < targetDistance ? max(expected, minimumDistance) : targetDistance)
            var applied: CGFloat = 0, bound = false
            velocity = await animateScalar(from: 0, to: target, velocity: velocity, spec: .spring(), clock: clock,
                                           isCurrent: { isCurrent() && !shows() && !isOvershot() && !(applied != 0 && atEnd()) && !bound }) { value in
                let to = target > 0 ? min(value, target) : max(value, target)
                scrollBy(to - applied); applied = to
                if abs(value) > boundDistance { bound = true }
                guard loops >= 2 else { return }
                let items = layoutInfoState.untrackedValue.visibleItemsInfo
                if forward, let last = items.last, index - last.index > teleport { jump(to: index - teleport) }
                if !forward, self.index - index > teleport { jump(to: index + teleport) }
            }
            if pendingScroll != 0 || bound { _ = await clock.awaitFrame() }
            guard isCurrent() else { return }
            if !shows(), isOvershot() || atEnd() { return jump(to: index, scrollOffset: scrollOffset) }
            loops += 1
        }
        guard isCurrent() else { return }
        let target = distance(to: index) + scrollOffset
        if target != 0 {
            var applied: CGFloat = 0
            _ = await animateScalar(from: 0, to: target, velocity: velocity, spec: .spring(), clock: clock,
                                    isCurrent: { isCurrent() && !(applied != 0 && (target > 0 ? !listCanForward : !listCanBackward)) }) { value in
                let to = target > 0 ? min(value, target) : max(value, target)
                scrollBy(to - applied); applied = to
            }
        }
        if isCurrent() { jump(to: index, scrollOffset: scrollOffset) }
    }
}
#endif
