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
// Modified for SwiftMultiplatform: translated to Swift. A pager is a list of pages, so CacheWindowLogic does the rest.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation

/// One page ahead of a scroll, none behind, nothing before the first one. On Apple's systems the next page is prefetched as the next item.
final class PagerCacheWindow: LazyLayoutCacheWindow {
    private weak var state: LazyListState?
    init(_ state: LazyListState) { self.state = state }
    var isNonScrollCachingEnabled: Bool { false }
    func calculateAheadWindow(_ viewport: CGFloat) -> CGFloat {
        guard let info = state?.layoutInfoState.untrackedValue, let page = info.visibleItemsInfo.first?.size else { return 0 }
        // Past the pages the pager keeps composed anyway.
        return (page + info.mainAxisItemSpacing) * CGFloat(1 + (state?.beyondBoundsPages ?? 0))
    }
    func calculateBehindWindow(_ viewport: CGFloat) -> CGFloat { 0 }
}
#endif
