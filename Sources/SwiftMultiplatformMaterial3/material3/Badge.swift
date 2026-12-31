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
// Modified for SwiftMultiplatform: translated to Swift. BadgeTopRuler and BadgeEndRuler are the node of the tab or item, handed down as a composition local.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// Compose's badgeBounds: the tab or item a badge must stay inside. Its placement block sets `node`.
final class BadgeBounds { @WeakNode var node: LayoutNode? }
let LocalBadgeBounds = staticCompositionLocalOf { Optional<BadgeBounds>.none }

/// `badge` at the top corner of `content`, which is usually an icon.
public func BadgedBox(badge: @escaping () -> Void, modifier: Modifier = .empty, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: badge), modifier, SameClosure(f: content)]) {
        let bounds = LocalBadgeBounds.current
        Layout(modifier, file: file, line: line, column: column, content: {
            Box(Modifier.empty.layoutId("anchor"), contentAlignment: .center, content: content)
            Box(Modifier.empty.layoutId("badge"), content: badge)
        }) { (scope: MeasureScope, parts: [Measurable], c: Constraints) -> MeasureResult in
            let badge = parts.first { $0.layoutId == AnyHashable("badge") }!.measure(Constraints(minW: c.minW, maxW: c.maxW, minH: 0, maxH: c.maxH))
            let anchor = parts.first { $0.layoutId == AnyHashable("anchor") }!.measure(c)
            var lines: [AlignmentLine: CGFloat] = [:]
            if let first = anchor[FirstBaseline] { lines[FirstBaseline] = first }
            if let last = anchor[LastBaseline] { lines[LastBaseline] = last }
            return scope.layout(anchor.width, anchor.height, alignmentLines: lines) { s in
                let hasContent = badge.width > PixelGrid.round(BadgeTokens.size)
                anchor.placeRelative(x: 0, y: 0)
                var end = CGFloat.infinity, top = -CGFloat.infinity
                if let item = bounds?.node { end = item.frame.maxX - s.origin.x; top = item.frame.minY - s.origin.y }
                badge.placeRelative(x: min(anchor.width - PixelGrid.round(hasContent ? 12 : 6), end - badge.width),
                                    y: max(PixelGrid.round(hasContent ? 14 : 6) - badge.height, top))
            }
        }
    }
}

/// A small dot, or with `content` a small pill around a number or a short word.
public func Badge(_ modifier: Modifier = .empty, containerColor: Color? = nil, contentColor: Color? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: (() -> Void)? = nil) {
    restartable(siteKey(file, line, column), [modifier, containerColor as Any, contentColor as Any, SameClosure(f: content)]) {
        let color = containerColor ?? BadgeDefaults.containerColor, ink = contentColor ?? contentColorFor(color), size = content == nil ? BadgeTokens.size : BadgeTokens.largeSize
        let shape = content == nil ? BadgeTokens.shape(LocalMaterialShapes.current) : BadgeTokens.largeShape(LocalMaterialShapes.current)
        let box = modifier.defaultMinSize(minWidth: size, minHeight: size).background(color, shape: shape)
        Row(content == nil ? box : box.padding(horizontal: 4), horizontalArrangement: .center, verticalAlignment: .center, file: file, line: line, column: column) {
            if let content { ProvideContentColorTextStyle(ink, BadgeTokens.largeLabelTextFont(LocalMaterialTypography.current), content: content) }
        }
    }
}

public enum BadgeDefaults {
    public static var containerColor: Color { BadgeTokens.color(LocalMaterialColorScheme.current) }
}
#endif
