/*
 * Copyright 2025 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. On Apple's platforms a list without a window of its own prepares the next item only, as it did when its scrolling was tuned on the phone.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif

/// Compose's LazyListDefaults.
public enum LazyListDefaults {
    /// What a list has that is given no `cacheWindow`: about one item ahead, nothing kept behind.
    public static func cacheWindow(_ state: LazyListState, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> LazyLayoutCacheWindow {
        remember(ObjectIdentifier(state), file: file, line: line, column: column) { defaultCacheWindow(state) }
    }
}

/// Grids and staggered grids share the list's state, so their defaults are the list's.
public typealias LazyGridDefaults = LazyListDefaults
public typealias LazyStaggeredGridDefaults = LazyListDefaults

func defaultCacheWindow(_ state: LazyListState) -> DefaultLazyLayoutCacheWindow {
    DefaultLazyLayoutCacheWindow { [weak state] in state?.layoutInfoState.untrackedValue.visibleLinesAverageMainAxisSize() ?? 0 }
}

extension LazyListLayoutInfo {
    var singleAxisViewportSize: CGFloat { orientation == .vertical ? viewportSize.height : viewportSize.width }

    /// With the space after each; a grid's lines count as one, as long as their longest item.
    func visibleLinesAverageMainAxisSize() -> CGFloat {
        guard !visibleItemsInfo.isEmpty else { return 0 }
        var total: CGFloat = 0, lines = 0, k = 0
        while k < visibleItemsInfo.count {
            let line = visibleItemsInfo[k].line
            var longest: CGFloat = 0
            repeat { longest = max(longest, visibleItemsInfo[k].size); k += 1 } while k < visibleItemsInfo.count && visibleItemsInfo[k].line == line
            total += longest; lines += 1
        }
        return total / CGFloat(lines) + mainAxisItemSpacing
    }
}
#endif
