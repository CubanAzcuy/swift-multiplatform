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
// Modified for SwiftMultiplatform: only the plain string's short way (newLayoutWillBeDifferent), over TextLayouter; off unless its switch is set, to be measured
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What one plain text node laid out last, asked again without hashing its input into TextLayouter's cache.
final class ParagraphLayoutCache {
    /// The speed measurement's switch (SM_GOOGLE_TEXT_CACHE=1 in the environment). Off: every measure asks TextLayouter.
    static var enabled = getenv("SM_GOOGLE_TEXT_CACHE") != nil
    /// Goes up when every cached layout is thrown away (fonts, font scale).
    static var epoch = 0

    private var paragraph: TextLayoutResult?
    private var prevConstraints = Constraints()
    private var layoutDirection: LayoutDirection?
    private var madeIn = 0

    /// The node's text or its look changed.
    func markDirty() { paragraph = nil }

    /// No spans, links, inline content, autoSize or callback: what Compose's TextStringSimpleNode takes.
    static func takes(_ t: TextPayload) -> Bool {
        t.autoSize == nil && t.onTextLayout == nil && !FontLoads.used && t.text.spanStyles.isEmpty && t.text.paragraphStyles.isEmpty
            && t.text.linkAnnotations.isEmpty && t.text.placeholders.isEmpty
    }

    func layoutWithConstraints(_ t: TextPayload, _ constraints: Constraints, _ direction: LayoutDirection) -> TextLayoutResult {
        if let p = paragraph, !newLayoutWillBeDifferent(p, constraints, direction) {
            if constraints == prevConstraints { return p }
            let size = constraints.constrain(CGSize(width: PixelGrid.ceil(p.paragraphSize.width), height: PixelGrid.ceil(p.paragraphSize.height)))
            if size == p.size { prevConstraints = constraints; return p }
        }
        let new = TextLayouter.shared.layout(t.input(constraints, direction))
        paragraph = new; prevConstraints = constraints; layoutDirection = direction; madeIn = Self.epoch
        return new
    }

    private func newLayoutWillBeDifferent(_ p: TextLayoutResult, _ constraints: Constraints, _ direction: LayoutDirection) -> Bool {
        if madeIn != Self.epoch || direction != layoutDirection { return true }
        if constraints == prevConstraints { return false }
        if constraints.maxW != prevConstraints.maxW || constraints.minW != prevConstraints.minW { return true }
        return constraints.maxH < p.paragraphSize.height || p.didExceedMaxLines
    }
}
#endif
#endif
