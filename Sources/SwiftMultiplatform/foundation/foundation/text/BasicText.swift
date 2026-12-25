/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

let basicTextNodeKey = 0x7E48

/// Holds the latest layout so link taps can hit-test it.
final class TextLayoutHolder { var layout: TextLayoutResult? }

func validateMinMaxLines(minLines: Int, maxLines: Int) {
    precondition(minLines > 0 && maxLines > 0, "both minLines \(minLines) and maxLines \(maxLines) must be greater than zero")
    precondition(minLines <= maxLines, "minLines \(minLines) must be less than or equal to maxLines \(maxLines)")
}

/// Compose's BasicText(String).
public func BasicText(_ text: String, modifier: Modifier = .empty, style: TextStyle = .Default,
                      onTextLayout: ((TextLayoutResult) -> Void)? = nil, overflow: TextOverflow = .clip,
                      softWrap: Bool = true, maxLines: Int = .max, minLines: Int = 1, color: (() -> Color)? = nil,
                      autoSize: TextAutoSize? = nil,
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    BasicText(AnnotatedString(text), modifier: modifier, style: style, onTextLayout: onTextLayout, overflow: overflow,
              softWrap: softWrap, maxLines: maxLines, minLines: minLines, color: color, autoSize: autoSize,
              file: file, line: line, column: column)
}

/// Compose's BasicText(AnnotatedString, inlineContent). LinkAnnotations are clickable (URLs open via
/// LocalUriHandler). `appendInlineContent(id)` ranges are replaced by `inlineContent[id]`'s composable,
/// measured at its placeholder size and placed where the text layout put the placeholder.
public func BasicText(_ text: AnnotatedString, modifier: Modifier = .empty, style: TextStyle = .Default,
                      onTextLayout: ((TextLayoutResult) -> Void)? = nil, overflow: TextOverflow = .clip,
                      softWrap: Bool = true, maxLines: Int = .max, minLines: Int = 1, color: (() -> Color)? = nil,
                      autoSize: TextAutoSize? = nil, inlineContent: [String: InlineTextContent] = [:],
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    validateMinMaxLines(minLines: minLines, maxLines: maxLines)
    if !inlineContent.isEmpty {
        let items: [(id: String, alt: String, content: InlineTextContent)] = text.stringAnnotations.compactMap { a in
            guard a.tag == inlineContentTag, let c = inlineContent[a.item] else { return nil }
            let alt = NSString(string: text.text).substring(with: NSRange(location: a.start, length: a.end - a.start))
            return (a.item, alt, c)
        }
        if !items.isEmpty {
            var withPlaceholders = text
            withPlaceholders.placeholders = text.stringAnnotations.compactMap { a in
                guard a.tag == inlineContentTag, let c = inlineContent[a.item] else { return nil }
                return AnnotatedString.Range(c.placeholder, start: a.start, end: a.end)
            }
            let holder = remember(file: file, line: line, column: column) { TextLayoutHolder() }
            let user = onTextLayout
            Layout(modifier, file: file, line: line, column: column, content: {
                BasicText(withPlaceholders, style: style, onTextLayout: { holder.layout = $0; user?($0) },
                          overflow: overflow, softWrap: softWrap, maxLines: maxLines, minLines: minLines, color: color,
                          autoSize: autoSize, file: file, line: line, column: column &+ 1)
                for (i, item) in items.enumerated() {
                    key(i, item.id, file: file, line: line, column: column) {
                        // One box for each, however much its content makes; the content may be smaller and stands at the top.
                        Layout(content: { item.content.children(item.alt) }) { children, c in
                            let placed = children.map { $0.measure(Constraints(minW: 0, maxW: c.maxW, minH: 0, maxH: c.maxH)) }
                            return layout(c.maxW, c.maxH) { _ in for p in placed { p.placeRelative(x: 0, y: 0) } }
                        }
                    }
                }
            }) { measurables, constraints in
                let textPlaceable = measurables[0].measure(constraints)
                let rects = holder.layout?.placeholderRects ?? []
                var children: [(Placeable, CGPoint)] = []
                for (k, m) in measurables.dropFirst().enumerated() {
                    guard k < rects.count, let r = rects[k] else { continue }
                    children.append((m.measure(.fixed(width: r.width, height: r.height)), r.origin))
                }
                return layout(textPlaceable.width, textPlaceable.height) { _ in
                    textPlaceable.place(x: 0, y: 0)
                    for (p, o) in children { p.place(x: o.x, y: o.y) }
                }
            }
            return
        }
    }
    #if os(Android) || os(Linux)
    let (text, style) = locallyAdjustedWeights(text, style)
    #else
    // sp follow the text size setting. (Placeholders were added above, so inline content's are scaled here too.)
    let textScale = LocalDensity.current.fontScale
    let autoSize = autoSize?.atTextSize(textScale)
    let text = text.atTextSize(textScale, size: style.size), style = style.atTextSize(textScale)
    #endif
    let drawColor = style.color ?? LocalContentColor.current      // `color` is asked while drawing
    var mod = modifier
    var callback = onTextLayout
#if canImport(UIKit)
    if let manager = LocalSelectionRegistrar.current {
        let (m, onLayout) = selectableTextModifier(manager, text, mod, file: file, line: line, column: column)
        mod = m
        let user = callback
        callback = { onLayout($0); user?($0) }
    }
#endif
    var shown = text, linkHovered = false
    var linkScope: TextLinkScope?
    if !text.linkAnnotations.isEmpty {
        let links = remember(text, file: file, line: line, column: column) { TextLinkScope() }
        linkScope = links
        let user = callback
        callback = { links.holder.layout = $0; user?($0) }
        shown = links.applyAnnotators(text, file: file, line: line, column: column)
#if canImport(UIKit)
        let uri = LocalUriHandler.current
        linkHovered = links.hovered.value >= 0
        mod = mod.pointerInput(text) { scope in
            try await links.detectLinkTaps(scope, text) { found in
                // Tap and link action both run on the main thread; async only lets the gesture finish first.
                nonisolated(unsafe) let link = found, uri = uri
                DispatchQueue.main.async { TextLinkScope.handleLink(link, uri) }
            }
        }.pointerInput(text, 1) { scope in try await links.detectLinkHover(scope, text) }
        if linkHovered { mod = mod.pointerHoverIcon(.Hand) }
#endif
    }
    if FontLoads.used { FontLoads.compose(shown, style) }
#if os(Android) || os(Linux)
    // After the links, so that the selection is innermost and hears of a press first.
    var selecting: ObjectIdentifier?
    if let manager = LocalSelectionRegistrar.current {
        let (m, onLayout) = selectableTextModifier(manager, mod, callback, file: file, line: line, column: column)
        mod = m; callback = onLayout; selecting = ObjectIdentifier(manager)
    }
    var inputs: [Any] = [shown, linkHovered, modifier, style, drawColor, SameFunction(color), maxLines, minLines, softWrap, overflow, autoSize as Any]
    if let selecting { inputs.append(selecting) }      // entering or leaving a container sets the node up again
#else
    let inputs: [Any] = [shown, linkHovered, modifier, style, drawColor, SameFunction(color), maxLines, minLines, softWrap, overflow, autoSize as Any]
#endif
    restartable(siteKey(file, line, column), inputs) {
        let mod = mod.materialized(basicTextNodeKey)
#if os(Android)
        if let executor = LocalBackgroundTextMeasurementExecutor.current {
            BackgroundTextMeasurement(TextPayload(text: shown, style: style, color: drawColor, maxLines: maxLines, minLines: minLines,
                                                  softWrap: softWrap, overflow: overflow),
                                      last: remember(file: file, line: line, column: column) { TextPayloadHolder() }, executor)
        }
#endif
        emitNode(basicTextNodeKey, .text, update: { n in
            n.setModifier(mod)
            n.setText(TextPayload(text: shown, style: style, color: drawColor, colorProducer: color, maxLines: maxLines, minLines: minLines,
                                  softWrap: softWrap, overflow: overflow, autoSize: autoSize, onTextLayout: callback))
        }, content: { linkScope?.linksComposables(text, file: file, line: line, column: column) })
    }
}
#endif
