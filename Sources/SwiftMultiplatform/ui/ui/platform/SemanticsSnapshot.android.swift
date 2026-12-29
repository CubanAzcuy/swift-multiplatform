/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

// The unmerged semantics tree, written as 32-bit words for Kotlin (AndroidComposeViewAccessibilityDelegateCompat.kt).
// Follows Compose's SemanticsNode: which layout nodes count, which modifier gives the bounds, 48 dp touch bounds.

/// Which optional parts and actions a node has. Same numbers in Kotlin.
enum SemanticsBit {
    static let merging = 1, clearing = 2, hasShape = 4, heading = 8, disabled = 16, password = 32, hidden = 64, selectableGroup = 128, important = 256, testTagAsResourceId = 512
    static let editable = 1024, textEntry = 2048, passwordShown = 4096, sensitive = 8192, rtl = 16384, notSensitive = 32768
    static let outlined = 65536, credential = 131072
    static let click = 1, longClick = 2, expand = 4, collapse = 8, dismiss = 16, setText = 32, setProgress = 64, scrollBy = 128, setSelection = 256, requestFocus = 512, imeEnter = 1024, copy = 2048, cut = 4096, paste = 8192, pageUp = 16384, pageDown = 32768, pageLeft = 65536, pageRight = 131072, fillData = 262144
}

struct AndroidSemantics {
    var config: SemanticsPropertyReceiver
    /// Chain position whose size the node takes; nil when only a shape was declared.
    var boundsIndex: Int?
    var hasShape = false
    var viewport: CGFloat = -1
    var nativeView: Int32 = -1
    /// A text's links: services get them as spans in the text (AnnotatedString.toAccessibilitySpannableString).
    var links: [AnnotatedString.Range<LinkAnnotation>] = []
}

extension LayoutNode {
    /// TextAnnotatedStringNode's semantics for translation.
    /// Like `ownSemantics()`, with what Compose declares on Android: no role is assumed for `clickable`, backgrounds
    /// and clips declare a shape, scroll containers a range.
    func androidSemantics() -> AndroidSemantics? {
        // From the inside out: what an outer modifier says counts.
        var c = SemanticsConfiguration()
        var out = AndroidSemantics(config: c), any = false, mergingIndex: Int?
        func bounds(_ k: Int, merges: Bool = false) {
            out.boundsIndex = k
            if merges { mergingIndex = k }
            any = true
        }
        if case .text = kind, let t = text { bounds(modifier.elements.count); c.set(SemanticsProperties.Text, [t.text]); out.links = t.text.linkAnnotations.filter { $0.start != $0.end }; textNodeSemantics(c) }
        if case .lazyColumn = kind, let host = lazyHost, let s = host.state {
            bounds(modifier.elements.count); c.isTraversalGroup = true
            c.collectionInfo = host.collectionInfo
            // Compose gives an estimate here too; services only look at "at the start" and "at the end".
            var v = CGFloat(s.index) * 500 + s.offset, max = v + (s.canScrollForward ? 100 : 0)
            // A pager knows where it is (Compose's LazyLayoutSemanticState of a pager).
            if host.isPager { (v, max) = host.pagerScrollRange }
            let r = ScrollAxisRange(value: { Float(v) }, maxValue: { Float(max) }, reverseScrolling: s.reverseLayout)
            if host.vertical { c.verticalScrollAxisRange = r } else { c.horizontalScrollAxisRange = r }
            out.viewport = host.viewportLength
            let vertical = host.vertical
            let count = host.itemCount
            if host.userScrollEnabled {
                c.scrollToIndex { i in
                    guard i >= 0, i < count else { return false }
                    s.scrollToItem(i); return true
                }
            }
            c.indexForKey = { [weak host] in host?.indexForKey($0) ?? -1 }
            if host.userScrollEnabled {
                c.scrollByOffset { o in vertical ? CGPoint(x: 0, y: s.dispatchRawDelta(o.y)) : CGPoint(x: s.dispatchRawDelta(o.x), y: 0) }
            }
            if host.userScrollEnabled { c.scrollBy { dx, dy in Task { @MainActor in await s.animateScrollBy(vertical ? dy : dx) }; return true } }
        }
        for (k, e) in modifier.elements.enumerated().reversed() {
            switch e {
            case let .clickable(cb, enabled, label, role):
                bounds(k, merges: true)
                c.onClick(label: label) { cb(); return true }
                if let role { c.role = role }
                if !enabled { c.disabled() } else if c.focused == nil { c.focused = false; c.requestFocus { false } }
                c.isMergingSemanticsOfDescendants = true
            case .onTap: break                                       // pointer input declares nothing in Compose
            // BackgroundNode and BorderModifierNode: the shape, and a plain background its colour.
            case let .background(brush, shape):
                out.hasShape = true; any = true; c.shape = shape
                if brush.kind == .solid { c.backgroundColor = { brush.start } }
            case let .border(_, _, shape): out.hasShape = true; any = true; c.shape = shape
            case .graphicsLayer(let p): if p.clip { out.hasShape = true; any = true }
            case .graphicsLayerBlock: if slots[k]?.layer?.resolvedProps().clip == true { out.hasShape = true; any = true }
            case let .scroll(state, vertical):
                bounds(k); c.isTraversalGroup = true
                let r = ScrollAxisRange(value: { Float(state.value) }, maxValue: { Float(state.maxValue) }, reverseScrolling: state.reverseScrolling)
                let s = elementRect(k).size
                if vertical { c.verticalScrollAxisRange = r } else { c.horizontalScrollAxisRange = r }
                out.viewport = vertical ? s.height : s.width
                if state.scrollEnabled {
                    c.scrollBy { dx, dy in Task { @MainActor in await state.animateScrollBy(vertical ? dy : dx) }; return true }     // semanticsScrollBy animates
                    c.scrollByOffset { o in vertical ? CGPoint(x: 0, y: state.dispatchRawDelta(o.y)) : CGPoint(x: state.dispatchRawDelta(o.x), y: 0) }
                }
            case .node:
                for m in (slots[k]?.custom?.flattened ?? []).reversed() {
                    if let s = m as? SemanticsModifierNode {
                        if s.shouldClearDescendantSemantics { c = SemanticsConfiguration(); c.isClearingSemantics = true; out = AndroidSemantics(config: c); mergingIndex = nil }
                        if s.isImportantForBounds { bounds(k, merges: s.shouldMergeDescendantSemantics) } else { any = true }
                        readingSemantics { s.applySemantics(c) }
#if os(Android)   // Android only
                        if let v = m as? AndroidViewNode { out.nativeView = v.id }
#endif
                        if s.shouldMergeDescendantSemantics { c.isMergingSemanticsOfDescendants = true }
                    }
                    if let f = m as? FocusTargetNode, f.canFocus { any = true; c.focused = f.focusState.isFocused; c.requestFocus { f.requestFocus() } }
                }
            default: break
            }
        }
        if c.onClick != nil && !c.isDisabled && c.focused == nil { c.focused = false }
        if c.isInsideField { c.text = []; out.links = [] }
        if c.isMergingSemanticsOfDescendants, let m = mergingIndex { out.boundsIndex = m }
        return any ? out : nil
    }
}

final class SemanticsSnapshot {
    private(set) var words: [Int32] = []
    private var nodes: [Int32: Weak<LayoutNode>] = [:]
    private var scale: CGFloat = 1
    private static let minTouch: CGFloat = 48

    /// Popups and dialogs come last, as children of the root. Behind a dialog nothing can be reached.
    func build(_ root: LayoutNode, overlays: [LayoutNode], scale: CGFloat) {
        self.scale = scale
        words.removeAll(keepingCapacity: true); nodes.removeAll(keepingCapacity: true)
        write(root, root.androidSemantics() ?? AndroidSemantics(config: SemanticsPropertyReceiver()), parent: -1, clips: [], overlays: overlays)
    }
    func node(_ id: Int32) -> AndroidSemantics? { nodes[id]?.value?.androidSemantics() }

    private func visit(_ n: LayoutNode, parent: Int32, clips: [SemanticsStep], tagsAreIds: Bool) {
        if n.sharedRender != .normal { return }
        if let s = n.androidSemantics() {
            // A link's box: services get the link as a span of the text (Compose's isAccessibilityIgnoredLink).
            if s.config.getOrNull(SemanticsProperties.LinkTestMarker) != nil { return }
            write(n, s, parent: parent, clips: clips, tagsAreIds: tagsAreIds)
        } else { let c = clips + own(n); for ch in n.drawOrder { visit(ch, parent: parent, clips: c, tagsAreIds: tagsAreIds) } }
    }
    /// The rectangles this node clips its contents to, outermost first.
    static func clips(_ n: LayoutNode) -> [CGRect] { SemanticsGeometry.steps(n).compactMap { if case .clip(let r) = $0 { return r }; return nil } }
    private func own(_ n: LayoutNode, before limit: Int = .max) -> [SemanticsStep] { SemanticsGeometry.steps(n, before: limit) }
    private func touchBounds(_ r: CGRect, _ clips: [SemanticsStep], grow: Bool) -> CGRect {
        SemanticsGeometry.touchBounds(r, clips, grow: grow, minimum: Self.minTouch)
    }
    private func put(_ s: String?) {
        guard let s else { words.append(-1); return }
        let at = words.count; words.append(0)
        for u in s.utf16 { words.append(Int32(u)) }
        words[at] = Int32(words.count - at - 1)
    }
    private func put(_ v: Float) { words.append(Int32(bitPattern: v.bitPattern)) }
    private func put(_ r: CGRect) {
        for v in [r.minX, r.minY, r.maxX, r.maxY] {      // an app's translation may be infinite
            let p = (v * scale + 0.5 + 1e-4).rounded(.down)
            words.append(p.isNaN ? 0 : Int32(min(max(p, -1e9), 1e9)))
        }
    }

    /// Custom properties with an accessibility extra key: key, kind (0 text, 1 whole, 2 fraction, 3 yes or no), value.
    private func putExtras(_ c: SemanticsConfiguration) {
        let extras = c.filter { $0.key.accessibilityExtraKey != nil }
        words.append(Int32(extras.count))
        for (key, value) in extras {
            put(key.accessibilityExtraKey)
            words.append(value is Bool ? 3 : value is Int ? 1 : value is Float || value is CGFloat ? 2 : 0)
            put("\(value)")
        }
    }
    /// SemanticsUtils.android.kt's colours and the spans of AnnotatedString.toAccessibilitySpannableString.
    private func putTextLook(_ n: LayoutNode, _ c: SemanticsConfiguration) {
        func color(_ v: Color?) { if let v, v != .unspecified { words.append(1); words.append(Int32(bitPattern: v.toArgb())) } else { words += [0, 0] } }
        let style = n.textLayout?.layoutInput.style, text = c.getOrNull(SemanticsProperties.Text)?.first
        color(style?.color)
        color(text?.linkAnnotations.lazy.compactMap { $0.item.styles?.style?.color }.first { $0 != .unspecified })
        color(style?.background.flatMap { $0 == .unspecified ? nil : $0 } ?? c.backgroundColor?())
        let spans = c.editableText == nil && !c.isInsideField ? text?.spanStyles ?? [] : []
        words.append(Int32(spans.count))
        let fontScale = LocalDensity.value(in: n.compositionLocals).fontScale
        for r in spans {
            let s = r.item
            words.append(Int32(r.start)); words.append(Int32(r.end))
            color(s.color); color(s.background)
            words.append(Int32(s.fontWeight?.weight ?? -1)); words.append(s.fontStyle.map { $0 == .italic ? 1 : 0 } ?? -1)
            var size: CGFloat = -1
            if case .sp(let v) = s.fontSize { size = v * CGFloat(fontScale) * scale }
            put(Float(size))
            words.append(Int32(s.textDecoration?.rawValue ?? 0))
            put(s.localeList?.tags.first)
            put(s.fontFamily.flatMap { f in f == .Monospace ? "monospace" : f == .Serif ? "serif" : f == .SansSerif ? "sans-serif" : f == .Cursive ? "cursive" : nil })
        }
        let speech = c.editableText == nil && !c.isInsideField ? text?.ttsAnnotations ?? [] : []
        words.append(Int32(speech.count))
        for r in speech { words.append(Int32(r.start)); words.append(Int32(r.end)); put(r.item.verbatim) }
    }

    /// The outline of the node's `shape` semantics for a service's extra data, in the host's pixels: the kind (0 rectangle,
    /// 1 rounded, 2 any path), the element's box, then the eight corner radii, or the path's steps (0 move, 1 line, 2 quad,
    /// 3 cubic, 4 close, each with its points). Empty without a shape.
    func outline(_ id: Int32, scale: CGFloat) -> [Float] {
        guard let n = nodes[id]?.value else { return [] }
        // The element of the chain that declared the shape: its box is the one the shape is of.
        var found: (k: Int, shape: Shape)?
        for (k, e) in n.modifier.elements.enumerated() {
            guard case .node = e else { continue }
            for m in n.slots[k]?.custom?.flattened ?? [] {
                guard found == nil, let s = m as? SemanticsModifierNode else { continue }
                let c = SemanticsConfiguration()
                s.applySemantics(c)
                if let shape = c.shape { found = (k, shape) }
            }
        }
        guard let found = found ?? n.androidSemantics()?.config.shape.map({ (n.modifier.elements.count, $0) }) else { return [] }
        let rect = n.shownRect(n.elementRect(found.k), upTo: found.k), s = Float(scale)
        let box = [Float(rect.minX) * s, Float(rect.minY) * s, Float(rect.maxX) * s, Float(rect.maxY) * s]
        var outline = found.shape.createOutline(size: rect.size, layoutDirection: n.layoutDirection)
        if case .rounded(_, _, _, _, _, let oval?) = outline { outline = .generic(oval.path) }
        switch outline {
        case .rectangle: return [0] + box
        case let .rounded(_, tl, tr, br, bl, _): return [1] + box + [tl, tl, tr, tr, br, br, bl, bl].map { Float($0) * s }
        case .generic(let path):
            var out: [Float] = [2] + box
            path.cgPath.applyWithBlock { e in
                let p = e.pointee.points
                func add(_ op: Float, _ count: Int) { out.append(op); for i in 0..<count { out.append(box[0] + Float(p[i].x) * s); out.append(box[1] + Float(p[i].y) * s) } }
                switch e.pointee.type {
                case .moveToPoint: add(0, 1)
                case .addLineToPoint: add(1, 1)
                case .addQuadCurveToPoint: add(2, 2)
                case .addCurveToPoint: add(3, 3)
                case .closeSubpath: add(4, 0)
                @unknown default: break
                }
            }
            return out
        }
    }

    private func write(_ n: LayoutNode, _ s: AndroidSemantics, parent: Int32, clips: [SemanticsStep], overlays: [LayoutNode] = [], tagsAreIds inherited: Bool = false) {
        let c = s.config, id = n.semanticsId, B = SemanticsBit.self
        nodes[id] = Weak(n)
        let tagsAreIds = c.testTagsAsResourceId ?? inherited
        let k = s.boundsIndex ?? n.modifier.elements.count, rect = n.elementRect(k), outer = clips + own(n, before: k)
        words.append(id); words.append(parent)
        var f = 0
        if c.isMergingSemanticsOfDescendants { f |= B.merging }; if c.isClearingSemantics { f |= B.clearing }; if s.hasShape { f |= B.hasShape }
        if c.isHeading { f |= B.heading }; if c.isDisabled { f |= B.disabled }; if c.isPassword { f |= B.password }
        if c.isHiddenFromAccessibility || n.isTransparentSemantics { f |= B.hidden }; if c.isSelectableGroup { f |= B.selectableGroup }
        if tagsAreIds && c.testTag != nil { f |= B.testTagAsResourceId }
        // The text in a field says nothing itself (Compose's has no semantics): it must not cover the label it lies on.
        if c.isMergingSemanticsOfDescendants || (!c.isInsideField && c.containsImportantForAccessibility()) { f |= B.important }
        if c.isEditable == true { f |= B.editable }; if c.contains(SemanticsProperties.TextEntryKey) { f |= B.textEntry }
        if c.isPassword && !c.isPasswordObfuscated { f |= B.passwordShown }; if c.isSensitiveData { f |= B.sensitive }
        if n.layoutDirection == .rtl { f |= B.rtl }
        if c.getOrNull(SemanticsProperties.IsSensitiveData) == false { f |= B.notSensitive }
        if c.contains(SemanticsProperties.Shape) { f |= B.outlined }
#if os(Android)   // Android only
        if c.contains(SemanticsProperties.CredentialRequest) { f |= B.credential }
#endif
        words.append(Int32(f))
        put(touchBounds(rect, outer, grow: s.boundsIndex == nil || c.onClick != nil))
        put(c.onClick != nil ? touchBounds(rect, outer, grow: true) : rect)
        put(touchBounds(rect, outer, grow: false))
        put(touchBounds(rect, outer.filter { if case .transform = $0 { true } else { false } }, grow: false))
        let role: Int32 = switch c.role { case .button?: 0; case .checkbox?: 1; case .switch?: 2; case .radioButton?: 3; case .tab?: 4; case .image?: 5; case .dropdownList?: 6; case .valuePicker?: 7; case .carousel?: 8; default: -1 }
        words.append(role)
        words.append(c.toggleableState.map { $0 == .on ? 1 : $0 == .off ? 0 : 2 } ?? -1)
        words.append(c.selected.map { $0 ? 1 : 0 } ?? -1); words.append(c.focused.map { $0 ? 1 : 0 } ?? -1)
        words.append(c.liveRegion.map { $0 == .assertive ? 2 : 1 } ?? 0); put(c.traversalIndex); words.append(c.isTraversalGroup ? 1 : 0)
        if let p = c.progressBarRangeInfo { words.append(1); put(p.current); put(p.range.lowerBound); put(p.range.upperBound); words.append(Int32(p.steps)) } else { words += [0, 0, 0, 0, 0] }
        if let i = c.collectionInfo { words += [1, Int32(clamping: i.rowCount), Int32(clamping: i.columnCount)] } else { words += [0, 0, 0] }
        if let i = c.collectionItemInfo { words += [1, Int32(i.rowIndex), Int32(i.rowSpan), Int32(i.columnIndex), Int32(i.columnSpan)] } else { words += [0, 0, 0, 0, 0] }
        words.append(Int32(clamping: n.placeOrder))      // CollectionInfo numbers a selectableGroup's items by it
        // AccessibilityEvent.textChangeTypes: still composing, a conversion picked, committed by the input method.
        let suggestion = c.inputTextSuggestionState
        words.append((c.textCompositionRange != nil ? 1 : 0) | (suggestion?.isTransliterationSuggestionSelected == true ? 2 : 0) | (suggestion?.isCommittedByInputMethodEditor == true ? 4 : 0))
        words.append(c.isShowingTextSubstitution.map { $0 ? 1 : 0 } ?? -1)
        for a in [c.horizontalScrollAxisRange, c.verticalScrollAxisRange] {
            if let a { words.append(1); put(a.value() * Float(scale)); put(a.maxValue() * Float(scale)); words.append(a.reverseScrolling ? 1 : 0) } else { words += [0, 0, 0, 0] }
        }
        put(Float(s.viewport < 0 ? -1 : s.viewport * scale))
        words.append(Int32(c.textSelectionRange?.start ?? -1)); words.append(Int32(c.textSelectionRange?.end ?? -1))
        var layout: Int32 = -1, textNode = n
        if case .text = n.kind, !c.isInsideField { layout = n.textLayout?.rendered?.id ?? -1 }
        else if c.editableText != nil, let get = c.getOrNull(SemanticsActions.GetTextLayoutResult)?.action {
            // A field's node is not the text's: its layout is asked for, and the box is that of the node that shows it.
            var results: [TextLayoutResult] = []
            if get(&results), let shown = results.first?.rendered?.id { layout = shown; textNode = holder(of: shown, under: n) ?? n }
        }
        words.append(layout)
        words.append(s.nativeView)
        put(c.contentDescription); put(c.text.first); put(c.stateDescription); put(c.paneTitle); put(c.testTag); put(c.error); put(c.editableText); put(c.accessibilityClassName)
        put(c.contentType?.contentHints.joined(separator: "\n")); words.append(Int32(c.contentDataType?.dataType ?? -1)); // What autofill fills in, and which of View.AUTOFILL_TYPE_* it is.
        let fill = c.fillableData
        put(fill?.textValue ?? fill?.booleanValue.map { $0 ? "true" : "false" } ?? fill?.listIndexValue.map { "\($0)" } ?? fill?.dateMillisValue.map { "\($0)" })
        words.append(fill?.booleanValue != nil ? 2 : fill?.listIndexValue != nil ? 3 : fill?.dateMillisValue != nil ? 4 : 1)
        put(c.hintText ?? (c.editableText != nil ? c.textPlaceholder : nil))
        words.append(Int32(clamping: c.maxTextLength ?? -1))
        // Where the text's own box starts (inside the node's paddings), for character locations.
        let textBox = textNode.elementRect(textNode.modifier.elements.count)
        words.append(Int32((textBox.minX * scale).rounded())); words.append(Int32((textBox.minY * scale).rounded()))
        putExtras(c)
        putTextLook(n, c)
        var a = 0
        let labels: [(Int, Bool, String?)] = [(B.click, c.onClick != nil, c.onClick?.label), (B.longClick, c.onLongClick != nil, c.onLongClick?.label),
            (B.expand, c.expand != nil, c.expand?.label), (B.collapse, c.collapse != nil, c.collapse?.label), (B.dismiss, c.dismiss != nil, c.dismiss?.label),
            (B.setText, c.setText != nil, c.setText?.label), (B.setProgress, c.setProgress != nil, c.setProgress?.label), (B.scrollBy, c.scrollBy != nil, nil),
            (B.setSelection, c.setSelection != nil, c.setSelection?.label), (B.requestFocus, c.requestFocus != nil, nil),
            (B.imeEnter, c.onImeAction != nil, c.onImeAction?.label), (B.copy, c.copyText != nil, c.copyText?.label), (B.cut, c.cutText != nil, c.cutText?.label), (B.paste, c.pasteText != nil, c.pasteText?.label),
            (B.pageUp, c.pageUp != nil, c.pageUp?.label), (B.pageDown, c.pageDown != nil, c.pageDown?.label), (B.pageLeft, c.pageLeft != nil, c.pageLeft?.label), (B.pageRight, c.pageRight != nil, c.pageRight?.label),
            (B.fillData, c.onFillData != nil || c.onAutofillText != nil, nil)]
        for l in labels where l.1 { a |= l.0 }
        words.append(Int32(a)); for l in labels where l.1 { put(l.2) }
        words.append(Int32(c.customActions.count)); for x in c.customActions { put(x.label) }
        words.append(Int32(s.links.count))
        for l in s.links {
            words.append(Int32(l.start)); words.append(Int32(l.end))
            if case .url(let u, _) = l.item { put(u) } else { put(nil) }
        }
        if c.isClearingSemantics { return }
        let inner = clips + own(n)
        let modal = overlays.lastIndex { $0.overlay?.focusable == true }
        if modal == nil { for ch in n.drawOrder { visit(ch, parent: id, clips: inner, tagsAreIds: tagsAreIds) } }
        for o in overlays[(modal ?? 0)...] { visit(o, parent: id, clips: [], tagsAreIds: tagsAreIds) }
    }

    private func holder(of layout: Int32, under n: LayoutNode) -> LayoutNode? {
        if n.textLayout?.rendered?.id == layout { return n }
        for child in n.children { if let found = holder(of: layout, under: child) { return found } }
        return nil
    }

    /// Runs one of the node's actions. `action` is a SemanticsBit, or 1000 + n for the n-th custom action.
    func perform(_ id: Int32, _ action: Int32, _ x: Float, _ y: Float, _ text: String?) -> Bool {
        guard let s = node(id) else { return false }
        let c = s.config, B = SemanticsBit.self
        if action >= 2000 {      // the n-th link of a text
            let i = Int(action) - 2000
            guard i < s.links.count, case .clickable(_, _, let handler) = s.links[i].item else { return false }
            handler?.action(s.links[i].item); return handler != nil
        }
        switch action {      // translation (AndroidContentCaptureManager)
        case -1: return c.setTextSubstitution?.action?(AnnotatedString(text ?? "")) ?? false
        case -2: return c.showTextSubstitution?.action?(x != 0) ?? false
        case -3: return c.clearTextSubstitution?.action?() ?? false
        default: break
        }
        if action >= 1000 { let i = Int(action) - 1000; return i < c.customActions.count && c.customActions[i].action() }
        switch Int(action) {
        case B.click: return c.onClick?.action?() ?? false
        case B.longClick: return c.onLongClick?.action?() ?? false
        case B.expand: return c.expand?.action?() ?? false
        case B.collapse: return c.collapse?.action?() ?? false
        case B.dismiss: return c.dismiss?.action?() ?? false
        case B.setText: return c.setText?.action?(text ?? "") ?? false
        case B.setProgress: return c.setProgress?.action?(x) ?? false
        case B.scrollBy: return c.scrollBy?.action?(CGFloat(x) / scale, CGFloat(y) / scale) ?? false
        case B.setSelection: return c.setSelection?.action?(Int(x), Int(y), text != nil) ?? false      // traversalMode
        case B.requestFocus: return c.requestFocus?.action?() ?? false
        case B.imeEnter: return c.onImeAction?.action?() ?? false
        case B.copy: return c.copyText?.action?() ?? false
        case B.cut: return c.cutText?.action?() ?? false
        case B.paste: return c.pasteText?.action?() ?? false
        case B.pageUp: return c.pageUp?.action?() ?? false
        case B.pageDown: return c.pageDown?.action?() ?? false
        case B.pageLeft: return c.pageLeft?.action?() ?? false
        case B.pageRight: return c.pageRight?.action?() ?? false
        case B.fillData:       // x: View.AUTOFILL_TYPE_*
            var d = FillableData()
            switch Int(x) {
            case 2: d.booleanValue = text == "true"
            case 3: d.listIndexValue = text.flatMap { Int($0) }
            case 4: d.dateMillisValue = text.flatMap { Int64($0) }
            default: d.textValue = text ?? ""
            }
            let filled = d.textValue.flatMap { t in c.onAutofillText?.action?(t) } ?? false
            return (c.onFillData?.action?(d) ?? false) || filled
        default: return false
        }
    }
}

#endif
