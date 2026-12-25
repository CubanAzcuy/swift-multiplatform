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
    static let click = 1, longClick = 2, expand = 4, collapse = 8, dismiss = 16, setText = 32, setProgress = 64, scrollBy = 128, setSelection = 256, requestFocus = 512, imeEnter = 1024, copy = 2048, cut = 4096, paste = 8192, pageUp = 16384, pageDown = 32768, pageLeft = 65536, pageRight = 131072, fillData = 262144
}

struct AndroidSemantics {
    var config: SemanticsPropertyReceiver
    /// Chain position whose size the node takes; nil when only a shape was declared.
    var boundsIndex: Int?
    var hasShape = false
    var vertical: (value: CGFloat, max: CGFloat, reverse: Bool)?
    var horizontal: (value: CGFloat, max: CGFloat, reverse: Bool)?
    var viewport: CGFloat = -1
    var nativeView: Int32 = -1
    /// A text's links: services get them as spans in the text (AnnotatedString.toAccessibilitySpannableString).
    var links: [AnnotatedString.Range<LinkAnnotation>] = []
}

extension LayoutNode {
    /// Like `ownSemantics()`, with what Compose declares on Android: no role is assumed for `clickable`, backgrounds
    /// and clips declare a shape, scroll containers a range.
    func androidSemantics() -> AndroidSemantics? {
        // From the inside out: what an outer modifier says counts.
        var c = SemanticsPropertyReceiver()
        var out = AndroidSemantics(config: c), any = false, mergingIndex: Int?
        func bounds(_ k: Int, merges: Bool = false) {
            out.boundsIndex = k
            if merges { mergingIndex = k }
            any = true
        }
        if case .text = kind, let t = text { bounds(modifier.elements.count); c.text.append(t.string); out.links = t.text.linkAnnotations.filter { $0.start != $0.end } }
        if case .lazyColumn = kind, let host = lazyHost, let s = host.state {
            bounds(modifier.elements.count); c.isTraversalGroup = true
            c.collectionInfo = host.collectionInfo
            // Compose gives an estimate here too; services only look at "at the start" and "at the end".
            var v = CGFloat(s.index) * 500 + s.offset, max = v + (s.canScrollForward ? 100 : 0)
            // A pager knows where it is (Compose's LazyLayoutSemanticState of a pager).
            if host.isPager { (v, max) = host.pagerScrollRange }
            let r = (v, max, s.reverseLayout)
            if host.vertical { out.vertical = r } else { out.horizontal = r }
            out.viewport = host.viewportLength
            let vertical = host.vertical
            let count = host.itemCount
            c.scrollToIndex { i in
                guard i >= 0, i < count else { return false }
                s.scrollToItem(i); return true
            }
            c.indexForKey = { [weak host] in host?.indexForKey($0) ?? -1 }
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
            case .background, .border: out.hasShape = true; any = true
            case .graphicsLayer(let p): if p.clip { out.hasShape = true; any = true }
            case .graphicsLayerBlock: if slots[k]?.layer?.resolvedProps().clip == true { out.hasShape = true; any = true }
            case let .scroll(state, vertical):
                bounds(k); c.isTraversalGroup = true
                let r = (state.value, state.maxValue, state.reverseScrolling), s = elementRect(k).size
                if vertical { out.vertical = r } else { out.horizontal = r }
                out.viewport = vertical ? s.height : s.width
                c.scrollBy { dx, dy in Task { @MainActor in await state.animateScrollBy(vertical ? dy : dx) }; return true }     // semanticsScrollBy animates
            case .node:
                for m in (slots[k]?.custom?.flattened ?? []).reversed() {
                    if let s = m as? SemanticsModifierNode {
                        if s.shouldClearDescendantSemantics { c = SemanticsPropertyReceiver(); c.isClearingSemantics = true; out = AndroidSemantics(config: c); mergingIndex = nil }
                        bounds(k, merges: s.shouldMergeDescendantSemantics)
                        s.applySemantics(c)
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
        // combinedClickable declares its click through semantics; it merges and is focusable like clickable.
        if c.onClick != nil && !c.isMergingSemanticsOfDescendants && !c.isClearingSemantics { c.isMergingSemanticsOfDescendants = true; mergingIndex = mergingIndex ?? out.boundsIndex }
        if c.onClick != nil && !c.isDisabled && c.focused == nil { c.focused = false }
        if c.isInsideField { c.text = []; out.links = [] }
        if c.isMergingSemanticsOfDescendants, let m = mergingIndex { out.boundsIndex = m }
        return any ? out : nil
    }
}

/// What lies between a node and the root, outermost first: clips, and layers that move, scale or turn their content.
/// Clips are in the coordinates inside the transforms before them.
enum SemanticsStep { case clip(CGRect), transform(CGAffineTransform) }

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
        if let s = n.androidSemantics() { write(n, s, parent: parent, clips: clips, tagsAreIds: tagsAreIds) }
        else { let c = clips + own(n); for ch in n.drawOrder { visit(ch, parent: parent, clips: c, tagsAreIds: tagsAreIds) } }
    }
    /// The rectangles this node clips its contents to, outermost first.
    static func clips(_ n: LayoutNode) -> [CGRect] { own(n).compactMap { if case .clip(let r) = $0 { return r }; return nil } }
    private func own(_ n: LayoutNode, before limit: Int = .max) -> [SemanticsStep] { Self.own(n, before: limit) }
    static func own(_ n: LayoutNode, before limit: Int = .max) -> [SemanticsStep] {
        var out: [SemanticsStep] = []
        func layer(_ p: GraphicsLayerScope, _ r: CGRect) {
            if p.scaleX != 1 || p.scaleY != 1 || p.rotationZ != 0 || p.translationX != 0 || p.translationY != 0 {
                let x = r.minX + r.width * p.transformOrigin.pivotFractionX, y = r.minY + r.height * p.transformOrigin.pivotFractionY
                out.append(.transform(CGAffineTransform(translationX: -x, y: -y).concatenating(CGAffineTransform(scaleX: p.scaleX, y: p.scaleY))
                    .concatenating(CGAffineTransform(rotationAngle: p.rotationZ * .pi / 180)).concatenating(CGAffineTransform(translationX: x + p.translationX, y: y + p.translationY))))
            }
            if p.clip { out.append(.clip(r)) }
        }
        for (k, e) in n.modifier.elements.enumerated() where k < limit {
            switch e {
            case .graphicsLayer(let p): layer(p, n.elementRect(k))
            case .graphicsLayerBlock: if let p = n.slots[k]?.layer?.resolvedProps() { layer(p, n.elementRect(k)) }
            case .layout, .node: if let p = n.placementLayer(at: k)?.resolvedProps() { layer(p, n.elementRect(k + 1)) }
            case .scroll: out.append(.clip(n.elementRect(k)))
            default: break
            }
        }
        if limit == .max, case .lazyColumn = n.kind { out.append(.clip(n.contentRect)) }
        return out
    }
    /// NodeCoordinator.touchBoundsInRoot: grown to 48 dp, then clipped by ancestors, which leave small targets some room.
    private func touchBounds(_ r: CGRect, _ clips: [SemanticsStep], grow: Bool) -> CGRect {
        let m = Self.minTouch
        var b = grow ? r.insetBy(dx: -max(0, (m - r.width) / 2), dy: -max(0, (m - r.height) / 2)) : r
        for step in clips.reversed() {
            guard case let .clip(c) = step else { if case let .transform(t) = step { b = b.applying(t) }; continue }
            guard grow else { b = b.intersection(c); if b.isNull || b.isEmpty { return .zero }; continue }
            func range(_ lo: CGFloat, _ hi: CGFloat, _ size: CGFloat) -> (CGFloat, CGFloat) {
                if hi < 0 || lo > size { return (0, min(size + m, max(size, m))) }
                let under = (m - (hi - lo)) / 2, start = under > 0 ? lo - under : max(lo, -m / 2)
                return (start, min(size + m, max(size, start + m)))
            }
            let x = range(b.minX - c.minX, b.maxX - c.minX, c.width), y = range(b.minY - c.minY, b.maxY - c.minY, c.height)
            b = b.intersection(CGRect(x: c.minX + x.0, y: c.minY + y.0, width: x.1 - x.0, height: y.1 - y.0))
            if b.isNull || b.isEmpty { return .zero }
        }
        return b
    }

    private func isTransparent(_ n: LayoutNode) -> Bool {
        var p: LayoutNode? = n
        while let x = p {
            for (k, e) in x.modifier.elements.enumerated() {
                switch e {
                case .graphicsLayer(let g): if g.alpha <= 0 { return true }
                case .graphicsLayerBlock: if let a = x.slots[k]?.layer?.resolvedProps().alpha, a <= 0 { return true }
                case .layout, .node: if let a = x.placementLayer(at: k)?.resolvedProps().alpha, a <= 0 { return true }
                default: break
                }
            }
            p = x.parent
        }
        return false
    }
    private func put(_ s: String?) {
        guard let s else { words.append(-1); return }
        let at = words.count; words.append(0)
        for u in s.utf16 { words.append(Int32(u)) }
        words[at] = Int32(words.count - at - 1)
    }
    private func put(_ v: Float) { words.append(Int32(bitPattern: v.bitPattern)) }
    private func put(_ r: CGRect) { for v in [r.minX, r.minY, r.maxX, r.maxY] { words.append(Int32((v * scale + 0.5 + 1e-4).rounded(.down))) } }

    private func write(_ n: LayoutNode, _ s: AndroidSemantics, parent: Int32, clips: [SemanticsStep], overlays: [LayoutNode] = [], tagsAreIds inherited: Bool = false) {
        let c = s.config, id = n.semanticsId, B = SemanticsBit.self
        nodes[id] = Weak(n)
        let tagsAreIds = c.testTagsAsResourceId ?? inherited
        let k = s.boundsIndex ?? n.modifier.elements.count, rect = n.elementRect(k), outer = clips + own(n, before: k)
        words.append(id); words.append(parent)
        var f = 0
        if c.isMergingSemanticsOfDescendants { f |= B.merging }; if c.isClearingSemantics { f |= B.clearing }; if s.hasShape { f |= B.hasShape }
        if c.isHeading { f |= B.heading }; if c.isDisabled { f |= B.disabled }; if c.isPassword { f |= B.password }
        if c.isHiddenFromAccessibility || isTransparent(n) { f |= B.hidden }; if c.isSelectableGroup { f |= B.selectableGroup }
        if tagsAreIds && c.testTag != nil { f |= B.testTagAsResourceId }
        if s.boundsIndex != nil && !(c.isEmptyForAccessibility && c.liveRegion == nil && c.error == nil && !c.isTraversalGroup && c.focused == nil && !c.isDisabled && !c.isHiddenFromAccessibility)
            && !c.hasOnlyTestTag { f |= B.important }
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
        for a in [s.horizontal, s.vertical] {
            if let a { words.append(1); put(Float(a.value * scale)); put(Float(a.max * scale)); words.append(a.reverse ? 1 : 0) } else { words += [0, 0, 0, 0] }
        }
        put(Float(s.viewport < 0 ? -1 : s.viewport * scale))
        words.append(Int32(c.textSelectionRange?.lowerBound ?? -1)); words.append(Int32(c.textSelectionRange?.upperBound ?? -1))
        var layout: Int32 = -1
        if case .text = n.kind, !c.isInsideField { layout = n.textLayout?.rendered?.id ?? -1 }
        words.append(layout)
        words.append(s.nativeView)
        put(c.contentDescription); put(c.text.first); put(c.stateDescription); put(c.paneTitle); put(c.testTag); put(c.error); put(c.editableText); put(c.accessibilityClassName)
        put(c.contentType?.contentHints.joined(separator: "\n")); words.append(Int32(c.contentDataType?.dataType ?? -1)); put(c.fillableData?.textValue)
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

    /// Runs one of the node's actions. `action` is a SemanticsBit, or 1000 + n for the n-th custom action.
    func perform(_ id: Int32, _ action: Int32, _ x: Float, _ y: Float, _ text: String?) -> Bool {
        guard let s = node(id) else { return false }
        let c = s.config, B = SemanticsBit.self
        if action >= 2000 {      // the n-th link of a text
            let i = Int(action) - 2000
            guard i < s.links.count, case .clickable(_, _, let handler) = s.links[i].item else { return false }
            handler?.action(s.links[i].item); return handler != nil
        }
        if action >= 1000 { let i = Int(action) - 1000; return i < c.customActions.count && c.customActions[i].action() }
        switch Int(action) {
        case B.click: return c.onClick?.action() ?? false
        case B.longClick: return c.onLongClick?.action() ?? false
        case B.expand: return c.expand?.action() ?? false
        case B.collapse: return c.collapse?.action() ?? false
        case B.dismiss: return c.dismiss?.action() ?? false
        case B.setText: return c.setText?.action(text ?? "") ?? false
        case B.setProgress: return c.setProgress?.action(x) ?? false
        case B.scrollBy: return c.scrollBy?.action(CGFloat(x) / scale, CGFloat(y) / scale) ?? false
        case B.setSelection: return c.setSelection?.action(Int(x), Int(y), true) ?? false
        case B.requestFocus: return c.requestFocus?.action() ?? false
        case B.imeEnter: return c.onImeAction?.action() ?? false
        case B.copy: return c.copyText?.action() ?? false
        case B.cut: return c.cutText?.action() ?? false
        case B.paste: return c.pasteText?.action() ?? false
        case B.pageUp: return c.pageUp?.action() ?? false
        case B.pageDown: return c.pageDown?.action() ?? false
        case B.pageLeft: return c.pageLeft?.action() ?? false
        case B.pageRight: return c.pageRight?.action() ?? false
        case B.fillData:       // x: View.AUTOFILL_TYPE_*
            var d = FillableData()
            switch Int(x) {
            case 2: d.booleanValue = text == "true"
            case 3: d.listIndexValue = text.flatMap { Int($0) }
            case 4: d.dateMillisValue = text.flatMap { Int64($0) }
            default: d.textValue = text ?? ""
            }
            let filled = d.textValue.flatMap { t in c.onAutofillText?.action(t) } ?? false
            return (c.onFillData?.action(d) ?? false) || filled
        default: return false
        }
    }
}

extension SemanticsPropertyReceiver {
    /// A test tag alone doesn't make a node matter to services.
    var hasOnlyTestTag: Bool {
        guard let t = testTag else { return false }
        testTag = nil; defer { testTag = t }
        return isEmptyForAccessibility && liveRegion == nil && error == nil && !isTraversalGroup && focused == nil
    }
}
#endif
