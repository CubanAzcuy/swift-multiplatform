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
// Modified for SwiftMultiplatform: translated to Swift. A link has no box of its own: the text's pointer input hit tests them.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What a BasicText with links keeps: the latest layout and, for each link with styles of its own, what is being done to it.
final class TextLinkScope {
    let holder = TextLayoutHolder()
    /// The link under a hovering pointer, or -1.
    let hovered = mutableStateOf(-1)
    private var sources: [Int: (source: MutableInteractionSource, observer: LinkStateInteractionSourceObserver)] = [:]
    private var hover: (link: Int, enter: HoverInteraction.Enter)?
    private var press: (link: Int, press: PressInteraction.Press)?

    func observer(_ link: Int) -> LinkStateInteractionSourceObserver {
        if let s = sources[link] { return s.observer }
        let source = MutableInteractionSource(), observer = LinkStateInteractionSourceObserver(source)
        sources[link] = (source, observer)
        return observer
    }

    /// Compose's LinksComposables and applyAnnotators: the text with each link in the style of its state.
    func applyAnnotators(_ text: AnnotatedString, file: StaticString, line: UInt, column: UInt) -> AnnotatedString {
        var states: [Int: (focused: Bool, hovered: Bool, pressed: Bool)] = [:]
        for (i, range) in text.linkAnnotations.enumerated() where range.start != range.end {
            guard let s = range.item.styles, s.focusedStyle != nil || s.hoveredStyle != nil || s.pressedStyle != nil else { continue }
            let observer = observer(i)
            key(i, file: file, line: line, column: column) {
                LaunchedEffect(ObjectIdentifier(observer), file: file, line: line, column: column) { _ in
                    await observer.collectInteractionsForLinks()
                }
            }
            states[i] = (observer.isFocused, observer.isHovered, observer.isPressed)
        }
        return TextLinkScope.styled(text, states)
    }

    static func styled(_ text: AnnotatedString, _ states: [Int: (focused: Bool, hovered: Bool, pressed: Bool)]) -> AnnotatedString {
        guard states.values.contains(where: { $0.focused || $0.hovered || $0.pressed }) else { return text }
        let links = text.linkAnnotations.enumerated().map { i, range -> AnnotatedString.Range<LinkAnnotation> in
            guard let state = states[i], let styles = range.item.styles else { return range }
            var merged = styles
            merged.style = mergeOrUse(mergeOrUse(mergeOrUse(styles.style, state.focused ? styles.focusedStyle : nil),
                                                 state.hovered ? styles.hoveredStyle : nil), state.pressed ? styles.pressedStyle : nil)
            let item: LinkAnnotation
            switch range.item {
            case .url(let u, _): item = .url(u, styles: merged)
            case .clickable(let tag, _, let handler): item = .clickable(tag: tag, styles: merged, onClick: handler)
            }
            return AnnotatedString.Range(item, start: range.start, end: range.end, tag: range.tag)
        }
        var out = AnnotatedString(text.text, spanStyles: text.spanStyles, paragraphStyles: text.paragraphStyles,
                                  stringAnnotations: text.stringAnnotations, linkAnnotations: links,
                                  bulletAnnotations: text.bulletAnnotations, ttsAnnotations: text.ttsAnnotations)
        out.placeholders = text.placeholders
        return out
    }

    private static func mergeOrUse(_ style: SpanStyle?, _ other: SpanStyle?) -> SpanStyle? { style?.merge(other) ?? other }

    /// The link of `text` under `p`, by its place in the list.
    func linkIndex(_ text: AnnotatedString, at p: CGPoint) -> Int? {
        guard let found = holder.layout?.linkAt(p) else { return nil }
        return text.linkAnnotations.firstIndex { $0.start == found.start && $0.end == found.end }
    }

    /// A press on a link: taken from what is around the text, so a tap beside the links still reaches it.
    func detectLinkTaps(_ scope: PointerInputScope, _ text: AnnotatedString, onClick: @escaping (LinkAnnotation) -> Void) async throws {
        try await scope.awaitEachGesture { s in
            let down = try await s.awaitFirstDown()
            guard let i = self.linkIndex(text, at: down.position) else { return }
            down.consume()
            self.pressed(i, at: down.position)
            var released = false
            defer { self.released(released) }
            guard let up = try await s.waitForUpOrCancellation(), self.linkIndex(text, at: up.position) == i else { return }
            up.consume()
            released = true
            onClick(text.linkAnnotations[i].item)
        }
    }

    func detectLinkHover(_ scope: PointerInputScope, _ text: AnnotatedString) async throws {
        defer { hover(nil) }
        try await scope.awaitPointerEventScope { s in
            while true {
                let event = try await s.awaitPointerEvent()
                guard let change = event.changes.first, change.type != .touch else { continue }
                switch event.type {
                case .enter, .move: self.hover(self.linkIndex(text, at: change.position))
                case .exit: self.hover(nil)
                default: break
                }
            }
        }
    }

    private func pressed(_ link: Int, at position: CGPoint) {
        guard let source = sources[link]?.source else { return }
        let p = PressInteraction.Press(pressPosition: position)
        press = (link, p)
        source.tryEmit(p)
    }

    private func released(_ release: Bool) {
        guard let press, let source = sources[press.link]?.source else { return }
        self.press = nil
        source.tryEmit(release ? PressInteraction.Release(press: press.press) : PressInteraction.Cancel(press: press.press))
    }

    private func hover(_ link: Int?) {
        if hovered.value != link ?? -1 { hovered.value = link ?? -1 }
        if hover?.link == link { return }
        if let h = hover { sources[h.link]?.source.tryEmit(HoverInteraction.Exit(enter: h.enter)); hover = nil }
        if let link, let source = sources[link]?.source {
            let enter = HoverInteraction.Enter()
            hover = (link, enter)
            source.tryEmit(enter)
        }
    }
}
#endif
