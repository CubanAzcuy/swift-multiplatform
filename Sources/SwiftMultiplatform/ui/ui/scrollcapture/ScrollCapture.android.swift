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
// Modified for SwiftMultiplatform: translated to Swift; the candidates are found in the layout tree, and Kotlin runs the session (ComposeScrollCaptureCallback).
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Long screenshots (Android 12+): finds the list to scroll and scrolls it for ComposeScrollCaptureCallback.
final class ScrollCapture {
    /// LocalScrollCaptureInProgress.
    let inProgress = mutableStateOf(false)
    private var scroll: ((CGPoint) async -> CGPoint)?
    private var consumed: Float = .nan

    /// visitScrollCaptureCandidates and the choice among them: the most deeply nested, and of those the tallest.
    /// The answer: the viewport in pixels of the view (left, top, right, bottom), then 1 when it scrolls in reverse.
    /// Empty without one. `scrollByAction` of the chosen one is kept for `scrollBy`.
    func search(_ roots: [LayoutNode], viewport: CGRect, scale: CGFloat) -> [Int32] {
        var best: (depth: Int, rect: CGRect, reverse: Bool, scroll: (CGPoint) async -> CGPoint)?
        func visit(_ n: LayoutNode, _ depth: Int) {
            var depth = depth
            if let s = n.androidSemantics() {
                let c = s.config
                if c.isHiddenFromAccessibility || c.isDisabled { return }
                let k = s.boundsIndex ?? n.modifier.elements.count
                let rect = n.shownRect(n.elementRect(k), upTo: k, clipBounds: true).intersection(viewport)
                if rect.isNull || rect.width < 0.5 || rect.height < 0.5 { return }
                if let by = c.getOrNull(SemanticsActions.ScrollByOffset), let range = c.verticalScrollAxisRange, range.maxValue() > 0 {
                    depth += 1
                    if best.map({ (depth, rect.height) >= ($0.depth, $0.rect.height) }) ?? true { best = (depth, rect, range.reverseScrolling, by) }
                }
            }
            for ch in n.drawOrder { visit(ch, depth) }
        }
        for r in roots { visit(r, 0) }
        scroll = best?.scroll
        guard let best else { return [] }
        let r = best.rect
        return [r.minX, r.minY, r.maxX, r.maxY].map { Int32(($0 * scale).rounded()) } + [best.reverse ? 1 : 0]
    }

    /// Scrolls by `delta` pixels; `takeConsumed` has what was used once it is done.
    func scrollBy(_ delta: Float, scale: CGFloat) {
        consumed = .nan
        guard let scroll else { consumed = 0; return }
        Task { @MainActor [weak self] in
            let used = await scroll(CGPoint(x: 0, y: CGFloat(delta) / scale))
            self?.consumed = Float(used.y * scale)
        }
    }
    /// NaN while the scroll is still under way.
    func takeConsumed() -> Float { consumed }
}
#endif
