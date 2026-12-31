/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import Foundation
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's LinkAnnotation: a URL (opened with LocalUriHandler) or a clickable tag.
public enum LinkAnnotation: Hashable {
    case url(String, styles: TextLinkStyles? = nil)
    case clickable(tag: String, styles: TextLinkStyles? = nil, onClick: LinkHandler?)

    public static func Url(_ url: String, styles: TextLinkStyles? = nil,
                           linkInteractionListener: ((LinkAnnotation) -> Void)? = nil) -> LinkAnnotation {
        guard let linkInteractionListener else { return .url(url, styles: styles) }
        var own = styles ?? TextLinkStyles()
        own.listener = LinkHandler(linkInteractionListener)
        return .url(url, styles: own)
    }
    public static func Clickable(_ tag: String, styles: TextLinkStyles? = nil,
                                 linkInteractionListener: ((LinkAnnotation) -> Void)? = nil) -> LinkAnnotation {
        .clickable(tag: tag, styles: styles, onClick: linkInteractionListener.map(LinkHandler.init))
    }
    /// Compose's `copy` of a Url or a Clickable: what is not given stays (`url` and `tag` name the case's string).
    public func copy(url: String? = nil, tag: String? = nil, styles: TextLinkStyles?? = nil,
                     linkInteractionListener: ((LinkAnnotation) -> Void)?? = nil) -> LinkAnnotation {
        var new = styles ?? self.styles
        new?.listener = nil
        let listener: LinkHandler? = linkInteractionListener.map { $0.map(LinkHandler.init) } ?? self.linkInteractionListener
        switch self {
        case .url(let old, _):
            if let listener { var own = new ?? TextLinkStyles(); own.listener = listener; new = own }
            return .url(url ?? old, styles: new)
        case .clickable(let old, _, _): return .clickable(tag: tag ?? old, styles: new, onClick: listener)
        }
    }
    public var styles: TextLinkStyles? {
        switch self { case .url(_, let s), .clickable(_, let s, _): return s }
    }
    /// Compose's `linkInteractionListener`: what is asked instead of the default action.
    public var linkInteractionListener: LinkHandler? {
        switch self {
        case .url(_, let s): return s?.listener
        case .clickable(_, _, let handler): return handler
        }
    }
}

/// Identity-compared click handler, so LinkAnnotation stays Hashable.
public final class LinkHandler: Hashable {
    let action: (LinkAnnotation) -> Void
    public init(_ action: @escaping (LinkAnnotation) -> Void) { self.action = action }
    public static func == (a: LinkHandler, b: LinkHandler) -> Bool { a === b }
    public func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
}

/// Compose's TextLinkStyles: span styles for link states (pressed applies while touched).
public struct TextLinkStyles: Hashable {
    public var style: SpanStyle?
    public var focusedStyle: SpanStyle?
    public var hoveredStyle: SpanStyle?
    public var pressedStyle: SpanStyle?
    /// A URL link's listener: kept here so that the `.url` case keeps its two values.
    package var listener: LinkHandler? = nil
    package var isEmpty: Bool { style == nil && focusedStyle == nil && hoveredStyle == nil && pressedStyle == nil }
    public init(style: SpanStyle? = nil, focusedStyle: SpanStyle? = nil, hoveredStyle: SpanStyle? = nil,
                pressedStyle: SpanStyle? = nil) {
        self.style = style; self.focusedStyle = focusedStyle; self.hoveredStyle = hoveredStyle; self.pressedStyle = pressedStyle
    }
}

/// Compose's AnnotatedString. Ranges are UTF-16 offsets (as Kotlin's String / NSString).
public struct AnnotatedString: Hashable, ExpressibleByStringLiteral, CustomStringConvertible {
    public struct Range<T: Hashable>: Hashable {
        public let item: T
        public let start: Int
        public let end: Int
        public let tag: String
        public init(_ item: T, start: Int, end: Int, tag: String = "") {
            precondition(start <= end, "Reversed range is not supported")
            self.item = item; self.start = start; self.end = end; self.tag = tag
        }
        public var range: Swift.Range<Int> { start..<end }
    }

    public let text: String
    public internal(set) var spanStyles: [Range<SpanStyle>]
    public internal(set) var paragraphStyles: [Range<ParagraphStyle>]
    public let stringAnnotations: [Range<String>]
    public internal(set) var linkAnnotations: [Range<LinkAnnotation>]
    public internal(set) var bulletAnnotations: [Range<Bullet>] = []
    public internal(set) var ttsAnnotations: [Range<TtsAnnotation>] = []
    /// Inline content placeholders (set by BasicText from `inlineContent`; Compose passes them to layout).
    public internal(set) var placeholders: [Range<Placeholder>] = []
    /// Compose keeps one list of annotations, in the order added. Here there is a list per kind, and this says which kind each entry
    /// of the one list is (`AnnotationKind`). Empty when they are in the order of the kinds, as the initializers put them.
    var annotationOrder: [UInt8] = []

    public init(_ text: String, spanStyles: [Range<SpanStyle>] = [], paragraphStyles: [Range<ParagraphStyle>] = [],
                stringAnnotations: [Range<String>] = [], linkAnnotations: [Range<LinkAnnotation>] = [],
                bulletAnnotations: [Range<Bullet>] = [], ttsAnnotations: [Range<TtsAnnotation>] = []) {
        self.text = text; self.spanStyles = spanStyles; self.paragraphStyles = paragraphStyles
        self.stringAnnotations = stringAnnotations; self.linkAnnotations = linkAnnotations
        self.bulletAnnotations = bulletAnnotations; self.ttsAnnotations = ttsAnnotations
        if self.paragraphStyles.count > 1 {      // as Compose: paragraphs may stand in one another, not across one another
            var ends: [Int] = []
            for p in self.paragraphStyles.sorted(by: { $0.start < $1.start }) {
                while let last = ends.last, p.start >= last { ends.removeLast() }
                if let last = ends.last { precondition(p.end <= last, "Paragraph overlap not allowed, end \(p.end) should be less than or equal to \(last)") }
                ends.append(p.end)
            }
        }
    }
    public init(stringLiteral value: String) { self.init(value) }

    /// The text is compared as written: an accent typed as its own character moves every offset after it.
    public static func == (a: AnnotatedString, b: AnnotatedString) -> Bool {
        a.text.sameCharacters(b.text) && a.spanStyles == b.spanStyles && a.paragraphStyles == b.paragraphStyles
            && a.stringAnnotations == b.stringAnnotations && a.linkAnnotations == b.linkAnnotations && a.placeholders == b.placeholders
            && a.bulletAnnotations == b.bulletAnnotations && a.ttsAnnotations == b.ttsAnnotations && a.annotationOrder == b.annotationOrder
    }
    public var description: String { text }
    public var length: Int { text.utf16.count }
    public var isPlain: Bool { spanStyles.isEmpty && paragraphStyles.isEmpty && linkAnnotations.isEmpty && bulletAnnotations.isEmpty }
    public func getTtsAnnotations(start: Int, end: Int) -> [Range<TtsAnnotation>] {
        ttsAnnotations.filter { intersect(start, end, $0.start, $0.end) }
    }

    public func getStringAnnotations(tag: String? = nil, start: Int, end: Int) -> [Range<String>] {
        stringAnnotations.filter { (tag == nil || $0.tag == tag) && intersect(start, end, $0.start, $0.end) }
    }
    public func hasStringAnnotations(tag: String, start: Int, end: Int) -> Bool {
        stringAnnotations.contains { $0.tag == tag && intersect(start, end, $0.start, $0.end) }
    }
    public func getLinkAnnotations(start: Int, end: Int) -> [Range<LinkAnnotation>] {
        linkAnnotations.filter { intersect(start, end, $0.start, $0.end) }
    }
    public func hasLinkAnnotations(start: Int = 0, end: Int = .max) -> Bool { !getLinkAnnotations(start: start, end: end).isEmpty }

    /// Whether two ranges share a character, or one of them is empty at the other's start.
    private func intersect(_ lStart: Int, _ lEnd: Int, _ rStart: Int, _ rEnd: Int) -> Bool {
        ((lStart == lEnd || rStart == rEnd) && lStart == rStart) || (lStart < rEnd && rStart < lEnd)
    }

    public func subSequence(_ start: Int, _ end: Int) -> AnnotatedString {
        let ns = NSString(string: text)
        let s = max(0, start), e = min(ns.length, end)
        // Compose's filterRanges: empty annotations inside the piece stay.
        func clip<T>(_ list: [Range<T>]) -> [Range<T>] {
            list.compactMap { r in
                intersect(s, e, r.start, r.end) ? Range(r.item, start: max(r.start, s) - s, end: min(r.end, e) - s, tag: r.tag) : nil
            }
        }
        var out = AnnotatedString(ns.substring(with: NSRange(location: s, length: e - s)), spanStyles: clip(spanStyles),
                                  paragraphStyles: clip(paragraphStyles), stringAnnotations: clip(stringAnnotations),
                                  linkAnnotations: clip(linkAnnotations), bulletAnnotations: clip(bulletAnnotations),
                                  ttsAnnotations: clip(ttsAnnotations))
        out.placeholders = clip(placeholders)
        if !annotationOrder.isEmpty {
            func kept<T>(_ list: [Range<T>]) -> [Bool] { list.map { intersect(s, e, $0.start, $0.end) } }
            let kept = [kept(spanStyles), kept(paragraphStyles), kept(stringAnnotations), kept(linkAnnotations), kept(bulletAnnotations), kept(ttsAnnotations)]
            var next = [Int](repeating: 0, count: kept.count)
            out.annotationOrder = Self.ordered(annotationOrder.filter { k in defer { next[Int(k)] += 1 }; return kept[Int(k)][next[Int(k)]] })
        }
        return out
    }

    /// Nothing to keep when the kinds follow each other anyway.
    static func ordered(_ order: [UInt8]) -> [UInt8] {
        var last: UInt8 = 0
        for k in order { if k < last { return order }; last = k }
        return []
    }

    public static func + (a: AnnotatedString, b: AnnotatedString) -> AnnotatedString {
        buildAnnotatedString { $0.append(a); $0.append(b) }
    }

    /// Compose's `AnnotatedString.Builder`.
    public final class Builder {
        private var text = ""
        private var length = 0
        private var spans: [Range<SpanStyle>] = []
        private var paragraphs: [Range<ParagraphStyle>] = []
        private var annotations: [Range<String>] = []
        private var links: [Range<LinkAnnotation>] = []
        private var bullets: [Range<Bullet>] = []
        private var tts: [Range<TtsAnnotation>] = []
        private var order: [UInt8] = []
        /// The indentation and bullet of each list being written.
        private var lists: [(indentation: TextUnit, bullet: Bullet)] = []
        /// Which list an open range is in, and where: it takes its place when it is pushed, so that what is inside comes after it.
        private enum Open { case span(Int), paragraph(Int), annotation(Int), link(Int), bullet(Int), tts(Int) }
        private var stack: [Open] = []

        public init() {}
        public init(_ text: String) { append(text) }
        public init(_ text: AnnotatedString) { append(text) }

        public func append(_ s: String) { text += s; length += s.utf16.count }
        public func append(_ c: Character) { append(String(c)) }
        /// Compose's `append(text, start, end)`: a part of another text, in UTF-16 offsets.
        public func append(_ a: AnnotatedString, _ start: Int, _ end: Int) { append(a.subSequence(start, end)) }
        public func append(_ s: String, _ start: Int, _ end: Int) { append(NSString(string: s).substring(with: NSRange(location: start, length: end - start))) }
        public func append(_ a: AnnotatedString) {
            let o = length
            text += a.text; length += a.length
            if a.annotationOrder.isEmpty {
                let counts = [a.spanStyles.count, a.paragraphStyles.count, a.stringAnnotations.count, a.linkAnnotations.count,
                              a.bulletAnnotations.count, a.ttsAnnotations.count]
                for (k, n) in counts.enumerated() where n > 0 { order += repeatElement(UInt8(k), count: n) }
            } else { order += a.annotationOrder }
            spans += a.spanStyles.map { Range($0.item, start: $0.start + o, end: $0.end + o, tag: $0.tag) }
            paragraphs += a.paragraphStyles.map { Range($0.item, start: $0.start + o, end: $0.end + o, tag: $0.tag) }
            annotations += a.stringAnnotations.map { Range($0.item, start: $0.start + o, end: $0.end + o, tag: $0.tag) }
            links += a.linkAnnotations.map { Range($0.item, start: $0.start + o, end: $0.end + o, tag: $0.tag) }
            bullets += a.bulletAnnotations.map { Range($0.item, start: $0.start + o, end: $0.end + o, tag: $0.tag) }
            tts += a.ttsAnnotations.map { Range($0.item, start: $0.start + o, end: $0.end + o, tag: $0.tag) }
        }
        public func addBullet(_ bullet: Bullet, start: Int, end: Int) { order.append(4); bullets.append(Range(bullet, start: start, end: end)) }
        public func addTtsAnnotation(_ ttsAnnotation: TtsAnnotation, start: Int, end: Int) { order.append(5); tts.append(Range(ttsAnnotation, start: start, end: end)) }
        @discardableResult public func pushBullet(_ bullet: Bullet) -> Int { order.append(4); bullets.append(Range(bullet, start: length, end: Self.open)); stack.append(.bullet(bullets.count - 1)); return stack.count - 1 }
        @discardableResult public func pushTtsAnnotation(_ ttsAnnotation: TtsAnnotation) -> Int { order.append(5); tts.append(Range(ttsAnnotation, start: length, end: Self.open)); stack.append(.tts(tts.count - 1)); return stack.count - 1 }

        /// Compose's BulletScope: where the items of one bullet list are written.
        public struct BulletScope {
            let builder: Builder
            /// One item: a paragraph of its own, indented, with a bullet.
            public func withBulletListItem(_ bullet: Bullet? = nil, _ block: (Builder) -> Void) {
                let last = builder.lists.last
                let indentation = last?.indentation ?? Bullet.DefaultIndentation
                let paragraph = builder.pushStyle(ParagraphStyle(textIndent: TextIndent(firstLine: indentation, restLine: indentation)))
                let mark = builder.pushBullet(bullet ?? last?.bullet ?? Bullet.Default)
                block(builder)
                builder.pop(mark)
                builder.pop(paragraph)
            }
        }
        /// Compose's `withBulletList`; a list inside a list is indented by both.
        public func withBulletList(indentation: TextUnit = Bullet.DefaultIndentation, bullet: Bullet = .Default, _ block: (BulletScope) -> Void) {
            var adjusted = indentation
            if let outer = lists.last?.indentation {
                precondition(outer.isSp == indentation.isSp && outer.isEm == indentation.isEm,
                             "Indentation unit types of nested bullet lists must match. Current \(outer) and previous is \(indentation)")
                if indentation.isSp { adjusted = .sp(indentation.value + outer.value) }
                if indentation.isEm { adjusted = .em(indentation.value + outer.value) }
            }
            let paragraph = pushStyle(ParagraphStyle(textIndent: TextIndent(firstLine: adjusted, restLine: adjusted)))
            lists.append((adjusted, bullet))
            block(BulletScope(builder: self))
            lists.removeLast()
            pop(paragraph)
        }
        public func addStyle(_ style: SpanStyle, start: Int, end: Int) { order.append(0); spans.append(Range(style, start: start, end: end)) }
        public func addStyle(_ style: ParagraphStyle, start: Int, end: Int) { order.append(1); paragraphs.append(Range(style, start: start, end: end)) }
        public func addStringAnnotation(tag: String, annotation: String, start: Int, end: Int) {
            order.append(2)
            annotations.append(Range(annotation, start: start, end: end, tag: tag))
        }
        public func addLink(_ link: LinkAnnotation, start: Int, end: Int) { order.append(3); links.append(Range(link, start: start, end: end)) }

        /// Compose's `appendInlineContent(id, alternateText)`: a range replaced by the composable registered
        /// under `id` in `BasicText(inlineContent:)`; `alternateText` is what accessibility reads.
        public func appendInlineContent(_ id: String, alternateText: String = "\u{FFFD}") {
            precondition(!alternateText.isEmpty, "alternateText can't be an empty string.")
            let start = length
            append(alternateText)
            addStringAnnotation(tag: inlineContentTag, annotation: id, start: start, end: length)
        }

        @discardableResult public func pushStyle(_ style: SpanStyle) -> Int { order.append(0); spans.append(Range(style, start: length, end: Self.open)); stack.append(.span(spans.count - 1)); return stack.count - 1 }
        @discardableResult public func pushStyle(_ style: ParagraphStyle) -> Int { order.append(1); paragraphs.append(Range(style, start: length, end: Self.open)); stack.append(.paragraph(paragraphs.count - 1)); return stack.count - 1 }
        @discardableResult public func pushStringAnnotation(tag: String, annotation: String) -> Int {
            order.append(2)
            annotations.append(Range(annotation, start: length, end: Self.open, tag: tag)); stack.append(.annotation(annotations.count - 1)); return stack.count - 1
        }
        @discardableResult public func pushLink(_ link: LinkAnnotation) -> Int { order.append(3); links.append(Range(link, start: length, end: Self.open)); stack.append(.link(links.count - 1)); return stack.count - 1 }

        private static let open = Int.max
        private func closed<T>(_ r: Range<T>) -> Range<T> { r.end == Self.open ? Range(r.item, start: r.start, end: length, tag: r.tag) : r }

        public func pop() {
            precondition(!stack.isEmpty, "Nothing to pop.")
            let top = stack.removeLast()
            switch top {
            case .span(let i): spans[i] = closed(spans[i])
            case .paragraph(let i): paragraphs[i] = closed(paragraphs[i])
            case .annotation(let i): annotations[i] = closed(annotations[i])
            case .link(let i): links[i] = closed(links[i])
            case .bullet(let i): bullets[i] = closed(bullets[i])
            case .tts(let i): tts[i] = closed(tts[i])
            }
        }
        public func pop(_ index: Int) {
            precondition(index >= 0 && index < stack.count, "\(index) should be less than \(stack.count)")
            while stack.count > index { pop() }
        }

        public func withStyle(_ style: SpanStyle, _ block: (Builder) -> Void) { let i = pushStyle(style); block(self); pop(i) }
        public func withStyle(_ style: ParagraphStyle, _ block: (Builder) -> Void) { let i = pushStyle(style); block(self); pop(i) }
        public func withAnnotation(tag: String, annotation: String, _ block: (Builder) -> Void) {
            let i = pushStringAnnotation(tag: tag, annotation: annotation); block(self); pop(i)
        }
        public func withLink(_ link: LinkAnnotation, _ block: (Builder) -> Void) { let i = pushLink(link); block(self); pop(i) }

        public func toAnnotatedString() -> AnnotatedString {
            // What is still open ends with the text; the builder can go on.
            var out = AnnotatedString(text, spanStyles: spans.map(closed), paragraphStyles: paragraphs.map(closed), stringAnnotations: annotations.map(closed),
                                      linkAnnotations: links.map(closed), bulletAnnotations: bullets.map(closed), ttsAnnotations: tts.map(closed))
            out.annotationOrder = AnnotatedString.ordered(order)
            return out
        }
    }
}

#if canImport(UIKit)
public extension AnnotatedString {
    /// Data detectors (iOS): adds `LinkAnnotation.Url`s for URLs, phone numbers (tel:), addresses (maps)
    /// and dates (calshow:) found by NSDataDetector. Existing links are kept.
    func withDetectedLinks(_ types: NSTextCheckingResult.CheckingType = [.link, .phoneNumber],
                           styles: TextLinkStyles? = nil) -> AnnotatedString {
        guard let matches = DetectedLinkCache.matches(text, types) else { return self }
        var links = linkAnnotations
        let ns = text as NSString
        for m in matches {
            guard !links.contains(where: { $0.start < NSMaxRange(m.range) && $0.end > m.range.location }) else { continue }
            var url: String?
            switch m.resultType {
            case .link: url = m.url?.absoluteString
            case .phoneNumber: url = m.phoneNumber.map { "tel:" + $0.filter { "+0123456789".contains($0) } }
            case .address: url = "http://maps.apple.com/?q=" + (ns.substring(with: m.range).addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")
            case .date: url = m.date.map { "calshow:\(Int($0.timeIntervalSinceReferenceDate))" }
            default: break
            }
            if let url { links.append(Range(.url(url, styles: styles), start: m.range.location, end: NSMaxRange(m.range))) }
        }
        var out = AnnotatedString(text, spanStyles: spanStyles, paragraphStyles: paragraphStyles,
                                  stringAnnotations: stringAnnotations, linkAnnotations: links, bulletAnnotations: bulletAnnotations,
                                  ttsAnnotations: ttsAnnotations)
        out.placeholders = placeholders
        if !annotationOrder.isEmpty {
            out.annotationOrder = Self.ordered(annotationOrder + repeatElement(3, count: links.count - linkAnnotations.count))
        }
        return out
    }
}

/// NSDataDetector is costly to create and to run: detectors are kept per type set and matches per text,
/// so calling `withDetectedLinks()` in a composable body is cheap on recomposition.
enum DetectedLinkCache {
    private static let lock = NSLock()
    private static var detectors: [UInt64: NSDataDetector] = [:]
    private final class Box { let m: [NSTextCheckingResult]; init(_ m: [NSTextCheckingResult]) { self.m = m } }
    private static let results: NSCache<NSString, Box> = { let c = NSCache<NSString, Box>(); c.countLimit = 256; return c }()

    static func matches(_ text: String, _ types: NSTextCheckingResult.CheckingType) -> [NSTextCheckingResult]? {
        let key = "\(types.rawValue)|\(text)" as NSString
        if let hit = results.object(forKey: key) { return hit.m }
        lock.lock()
        let d: NSDataDetector?
        if let cached = detectors[types.rawValue] { d = cached }
        else { d = try? NSDataDetector(types: types.rawValue); detectors[types.rawValue] = d }
        lock.unlock()
        guard let d else { return nil }
        let m = d.matches(in: text, range: NSRange(location: 0, length: (text as NSString).length))
        results.setObject(Box(m), forKey: key)
        return m
    }
}

#endif
/// Compose's `buildAnnotatedString { }`.
public func buildAnnotatedString(_ build: (AnnotatedString.Builder) -> Void) -> AnnotatedString {
    let b = AnnotatedString.Builder()
    build(b)
    return b.toAnnotatedString()
}
#endif

/// Tag of `appendInlineContent` annotations (Compose's INLINE_CONTENT_TAG).
public let inlineContentTag = "androidx.compose.foundation.text.inlineContent"

/// Compose's PlaceholderVerticalAlign.
public enum PlaceholderVerticalAlign: Hashable {
    case aboveBaseline, top, bottom, center, textTop, textBottom, textCenter
    public static let AboveBaseline = PlaceholderVerticalAlign.aboveBaseline
    public static let Top = PlaceholderVerticalAlign.top
    public static let Bottom = PlaceholderVerticalAlign.bottom
    public static let Center = PlaceholderVerticalAlign.center
    public static let TextTop = PlaceholderVerticalAlign.textTop
    public static let TextBottom = PlaceholderVerticalAlign.textBottom
    public static let TextCenter = PlaceholderVerticalAlign.textCenter
}

/// Compose's Placeholder: space reserved in the text for inline content (sp or em sizes).
public struct Placeholder: Hashable {
    public var width: TextUnit
    public var height: TextUnit
    public var placeholderVerticalAlign: PlaceholderVerticalAlign
    public init(width: TextUnit, height: TextUnit, placeholderVerticalAlign: PlaceholderVerticalAlign) {
        self.width = width; self.height = height; self.placeholderVerticalAlign = placeholderVerticalAlign
    }
    public func copy(width: TextUnit? = nil, height: TextUnit? = nil, placeholderVerticalAlign: PlaceholderVerticalAlign? = nil) -> Placeholder {
        Placeholder(width: width ?? self.width, height: height ?? self.height,
                    placeholderVerticalAlign: placeholderVerticalAlign ?? self.placeholderVerticalAlign)
    }
}

/// Compose's InlineTextContent: a placeholder plus the composable drawn in it (given the alternate text).
public struct InlineTextContent {
    public let placeholder: Placeholder
    public let children: (String) -> Void
    public init(_ placeholder: Placeholder, children: @escaping (String) -> Void) {
        self.placeholder = placeholder; self.children = children
    }
}

#if canImport(UIKit) || os(Android) || os(Linux)
/// Compose's StringAnnotation: a string annotation as an item of `AnnotatedString.annotations`.
public struct StringAnnotation: Hashable {
    public var value: String
    public init(_ value: String) { self.value = value }
}

public extension AnnotatedString {
    /// Every annotation as one list, Compose's form: the items are SpanStyle, ParagraphStyle, StringAnnotation, LinkAnnotation,
    /// Bullet or TtsAnnotation, in the order added. Those given to an initializer in lists of their own come kind by kind.
    var annotations: [Range<AnyHashable>] {
        var out = spanStyles.map { Range(AnyHashable($0.item), start: $0.start, end: $0.end, tag: $0.tag) }
        out += paragraphStyles.map { Range(AnyHashable($0.item), start: $0.start, end: $0.end, tag: $0.tag) }
        out += stringAnnotations.map { Range(AnyHashable(StringAnnotation($0.item)), start: $0.start, end: $0.end, tag: $0.tag) }
        out += linkAnnotations.map { Range(AnyHashable($0.item), start: $0.start, end: $0.end, tag: $0.tag) }
        out += bulletAnnotations.map { Range(AnyHashable($0.item), start: $0.start, end: $0.end, tag: $0.tag) }
        out += ttsAnnotations.map { Range(AnyHashable($0.item), start: $0.start, end: $0.end, tag: $0.tag) }
        guard !annotationOrder.isEmpty else { return out }
        // Where each kind begins in the grouped list.
        var next = [0, spanStyles.count, paragraphStyles.count, stringAnnotations.count, linkAnnotations.count, bulletAnnotations.count]
        for k in 1..<next.count { next[k] += next[k - 1] }
        return annotationOrder.map { k in defer { next[Int(k)] += 1 }; return out[next[Int(k)]] }
    }

    /// Compose's `AnnotatedString(text, annotations)`.
    init(_ text: String, annotations: [Range<AnyHashable>]) {
        var spans: [Range<SpanStyle>] = [], paragraphs: [Range<ParagraphStyle>] = [], strings: [Range<String>] = []
        var links: [Range<LinkAnnotation>] = [], bullets: [Range<Bullet>] = [], spoken: [Range<TtsAnnotation>] = []
        var order: [UInt8] = []
        for r in annotations {
            switch r.item.base {
            case let i as SpanStyle: order.append(0); spans.append(Range(i, start: r.start, end: r.end, tag: r.tag))
            case let i as ParagraphStyle: order.append(1); paragraphs.append(Range(i, start: r.start, end: r.end, tag: r.tag))
            case let i as StringAnnotation: order.append(2); strings.append(Range(i.value, start: r.start, end: r.end, tag: r.tag))
            case let i as LinkAnnotation: order.append(3); links.append(Range(i, start: r.start, end: r.end, tag: r.tag))
            case let i as Bullet: order.append(4); bullets.append(Range(i, start: r.start, end: r.end, tag: r.tag))
            case let i as TtsAnnotation: order.append(5); spoken.append(Range(i, start: r.start, end: r.end, tag: r.tag))
            default: preconditionFailure("\(r.item.base) is not an annotation of a text")
            }
        }
        self.init(text, spanStyles: spans, paragraphStyles: paragraphs, stringAnnotations: strings, linkAnnotations: links,
                  bulletAnnotations: bullets, ttsAnnotations: spoken)
        annotationOrder = Self.ordered(order)
    }

    /// Compose's `mapAnnotations`: the same text with each annotation changed.
    func mapAnnotations(_ transform: (Range<AnyHashable>) -> Range<AnyHashable>) -> AnnotatedString {
        flatMapAnnotations { [transform($0)] }
    }

    /// Compose's `flatMapAnnotations`: each annotation replaced by any number of them.
    func flatMapAnnotations(_ transform: (Range<AnyHashable>) -> [Range<AnyHashable>]) -> AnnotatedString {
        var out = AnnotatedString(text, annotations: annotations.flatMap(transform))
        out.placeholders = placeholders
        return out
    }
}
#endif

#if canImport(UIKit)
extension AnnotatedString {
    /// The sp of its ranges and placeholders multiplied by the text size setting (`TextStyle.atTextSize`).
    /// `size`: the text's own, in sp: a paragraph's line height keeps its proportion to it.
    func atTextSize(_ scale: CGFloat, size: CGFloat) -> AnnotatedString {
        if scale == 1 || spanStyles.isEmpty && paragraphStyles.isEmpty && placeholders.isEmpty && bulletAnnotations.isEmpty && linkAnnotations.isEmpty { return self }
        var t = self
        func scaled(_ style: SpanStyle) -> SpanStyle {
            var s = style
            s.fontSize = s.fontSize.scaledSp(scale)
            s.letterSpacing = s.letterSpacing.scaledSp(scale)
            return s
        }
        t.spanStyles = spanStyles.map { r in Range(scaled(r.item), start: r.start, end: r.end, tag: r.tag) }
        t.bulletAnnotations = bulletAnnotations.map { r in
            Range(r.item.copy(width: r.item.width.scaledSp(scale), height: r.item.height.scaledSp(scale), padding: r.item.padding.scaledSp(scale)),
                  start: r.start, end: r.end, tag: r.tag)
        }
        t.linkAnnotations = linkAnnotations.map { r in
            guard var styles = r.item.styles else { return r }
            styles.style = styles.style.map(scaled); styles.focusedStyle = styles.focusedStyle.map(scaled)
            styles.hoveredStyle = styles.hoveredStyle.map(scaled); styles.pressedStyle = styles.pressedStyle.map(scaled)
            return Range(r.item.copy(styles: styles), start: r.start, end: r.end, tag: r.tag)
        }
        t.paragraphStyles = paragraphStyles.map { r in
            var p = r.item
            p.lineHeight = p.lineHeight.timesSp(size > 0 ? TextUnit.sp(size).scaledSp(scale).value / size : scale)
            p.textIndent = p.textIndent.map { TextIndent(firstLine: $0.firstLine.scaledSp(scale), restLine: $0.restLine.scaledSp(scale)) }
            return Range(p, start: r.start, end: r.end, tag: r.tag)
        }
        t.placeholders = placeholders.map { r in
            Range(r.item.copy(width: r.item.width.scaledSp(scale), height: r.item.height.scaledSp(scale)), start: r.start, end: r.end, tag: r.tag)
        }
        return t
    }
}
#endif
