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
// Modified for SwiftMultiplatform: translated to Swift. On iPhone, iPad, Mac and Apple TV the text's own pointer input takes a
// link's taps and hovers, as before; the link's box there holds the keyboard (or remote) focus and the semantics.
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

    func observer(_ link: Int) -> LinkStateInteractionSourceObserver { entry(link).observer }

    private func entry(_ link: Int) -> (source: MutableInteractionSource, observer: LinkStateInteractionSourceObserver) {
        if let s = sources[link] { return s }
        let source = MutableInteractionSource()
        let new = (source, LinkStateInteractionSourceObserver(source))
        sources[link] = new
        return new
    }

    /// Compose's LinksComposables: a focusable, clickable box for each link, laid over its range.
    func linksComposables(_ text: AnnotatedString, file: StaticString, line: UInt, column: UInt) {
        let uri = LocalUriHandler.current
        for (i, range) in text.linkAnnotations.enumerated() where range.start != range.end {
            let source = entry(i).source
            key(i, file: file, line: line, column: column) {
                let click: () -> Void = { TextLinkScope.handleLink(range.item, uri) }
                let marked = Modifier.empty.textRange(range)
#if os(Android) || os(Linux)
                let box = marked.graphicsLayer(file: file, line: line, column: column) { [weak self] layer in
                        guard let self, let path = self.pathForRangeInRangeCoordinates(range) else { return }
                        layer.shape = GenericShape { p, _, _ in p.addPath(path) }
                        layer.clip = true
                    }
                    .semantics(file: file, line: line, column: column) { $0.set(SemanticsProperties.LinkTestMarker, ()) }
                    .hoverable(source)
                    .pointerHoverIcon(.Hand)
                    .combinedClickable(interactionSource: source, indication: nil, file: file, line: line, column: column, onClick: click)
#else
                // No pointer input of its own: a touch goes to the text, as before.
                let pressed = Composer.current!.rememberCallback(siteKey(file, line, column), click)
                let focus = remember(file: file, line: line, column: column) { FocusEmitter() }
                if focus.source !== source { focus.move(to: source) }
                let box = marked
                    .semantics(mergeDescendants: true, file: file, line: line, column: column) { s in
                        s.set(SemanticsProperties.LinkTestMarker, ())
                        s.onClick { pressed.fn(); return true }
                    }
                    .onFocusChanged(file: file, line: line, column: column) { focus.update($0.isFocused) }
                    .remoteTarget(pressed, enabled: true)
                    .keyTarget(pressed, enabled: true)
#endif
                Box(box, file: file, line: line, column: column)
            }
        }
    }

    /// The link's action: its listener, or else a URL is opened. One that nothing opens does nothing (Google catches the same error here).
    static func handleLink(_ link: LinkAnnotation, _ uriHandler: any UriHandler) {
        if let listener = link.linkInteractionListener { listener.action(link) }
        else if case .url(let url, _) = link { try? uriHandler.openUri(url) }
    }

    /// The box of a link's visible part, from the text's top left (Compose's Modifier.textRange).
    static func rangeBounds(_ link: AnnotatedString.Range<LinkAnnotation>, _ layout: TextLayoutResult) -> CGRect {
        guard let range = visibleRange(link, layout) else { return .zero }
        return layout.getPathForRange(range.lowerBound, range.upperBound).getBounds()
    }

    private static func visibleRange(_ link: AnnotatedString.Range<LinkAnnotation>, _ layout: TextLayoutResult) -> Range<Int>? {
        guard layout.lineCount > 0 else { return nil }
        let last = layout.getLineEnd(layout.lineCount - 1)
        return link.start < last ? link.start ..< min(link.end, last) : nil
    }

    /// The link's outline from its box's top left, for clipping the box: a link over two lines takes no touch beside them.
    private func pathForRangeInRangeCoordinates(_ link: AnnotatedString.Range<LinkAnnotation>) -> Path? {
        guard let layout = holder.layout, let range = TextLinkScope.visibleRange(link, layout), !range.isEmpty else { return nil }
        let path = layout.getPathForRange(range.lowerBound, range.upperBound)
        let first = layout.getBoundingBox(range.lowerBound), last = layout.getBoundingBox(range.upperBound - 1)
        let oneLine = layout.getLineForOffset(range.lowerBound) == layout.getLineForOffset(range.upperBound - 1)
        let x = oneLine ? min(last.minX, first.minX) : 0
        path.translate(CGPoint(x: -x, y: -first.minY))
        return path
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

/// Compose's TextRangeLayoutModifier: parent data by which the text measures and places a link's box.
struct TextRangeLayoutModifier: ModifierNodeElement {
    let link: AnnotatedString.Range<LinkAnnotation>
    func create() -> TextRangeLayoutNode { TextRangeLayoutNode(link) }
    func update(_ node: TextRangeLayoutNode) {
        if node.link != link { node.link = link; node.invalidateParentData() }
    }
}

final class TextRangeLayoutNode: ModifierNode, ParentDataModifierNode {
    var link: AnnotatedString.Range<LinkAnnotation>
    init(_ link: AnnotatedString.Range<LinkAnnotation>) { self.link = link }
    func modifyParentData(_ parentData: Any?) -> Any? { self }
}

extension Modifier {
    __consuming func textRange(_ link: AnnotatedString.Range<LinkAnnotation>) -> Modifier { then(TextRangeLayoutModifier(link: link)) }
}

extension LayoutNode {
    /// Where a link's box goes in its text; nil for another child, and while a translation is shown.
    func linkBounds(_ child: LayoutNode, _ layout: TextLayoutResult) -> CGRect? {
        guard let range = child.parentDataValue as? TextRangeLayoutNode, textSubstitution?.showing != true else { return nil }
        return TextLinkScope.rangeBounds(range.link, layout)
    }
}
#endif
