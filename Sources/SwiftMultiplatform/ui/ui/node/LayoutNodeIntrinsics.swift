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

// Intrinsic measurements and alignment lines of LayoutNode (Compose's IntrinsicMeasurable and
// AlignmentLinesOwner).

/// Compose's DefaultIntrinsicMeasurable: "measures" by its natural size, so that nothing is really laid out for a question.
struct IntrinsicStandIn: Measurable {
    let of: Measurable, kind: IntrinsicKind
    func measure(_ c: Constraints) -> Placeable {
        let large: CGFloat = 32767
        switch kind {
        case .minWidth: return Placeable(width: of.minIntrinsicWidth(c.maxH), height: c.maxH.isFinite ? c.maxH : large)
        case .maxWidth: return Placeable(width: of.maxIntrinsicWidth(c.maxH), height: c.maxH.isFinite ? c.maxH : large)
        case .minHeight: return Placeable(width: c.maxW.isFinite ? c.maxW : large, height: of.minIntrinsicHeight(c.maxW))
        case .maxHeight: return Placeable(width: c.maxW.isFinite ? c.maxW : large, height: of.maxIntrinsicHeight(c.maxW))
        }
    }
    func minIntrinsicWidth(_ height: CGFloat) -> CGFloat { of.minIntrinsicWidth(height) }
    func maxIntrinsicWidth(_ height: CGFloat) -> CGFloat { of.maxIntrinsicWidth(height) }
    func minIntrinsicHeight(_ width: CGFloat) -> CGFloat { of.minIntrinsicHeight(width) }
    func maxIntrinsicHeight(_ width: CGFloat) -> CGFloat { of.maxIntrinsicHeight(width) }
    var parentData: Any? { of.parentData }
}

extension LayoutNode {
    // MARK: Alignment lines

    /// Position of `line` relative to the node's top-left (outer bounds); nil if not provided.
    func alignmentLinePosition(_ line: AlignmentLine) -> CGFloat? {
        if let own = line as? BlockAlignmentLine {
            return own.position(Placeable(width: measured.width, height: measured.height, target: .node(self), measured: measuredRaw))
        }
        return chainAlignmentLine(from: 0, line)
    }

    /// Position of `line` relative to the origin of chain element `k` (k == count: the content).
    /// `layers`: also moved as the graphics layers on the way draw it, as for a line that comes up from a grandchild.
    func chainAlignmentLine(from k: Int, _ line: AlignmentLine, layers: Bool = false) -> CGFloat? {
        if k == 0 { askedForMore = true }   // asked from outside; what the chain asks of itself ties no parent
        askOffsets(from: k)
        if let lines = chainLines, let at = lines.keys.filter({ $0 >= k && lines[$0]?[line] != nil }).min(), at < childOffsets.count {
            return outward(lines[at]![line]!, line, from: at, to: k, layers)
        }
        guard let v = contentAlignmentLine(line) else { return nil }
        return outward(v, line, from: min(modifier.elements.count, childOffsets.count), to: k, layers)
    }

    private func outward(_ value: CGFloat, _ line: AlignmentLine, from: Int, to: Int, _ layers: Bool) -> CGFloat {
        var v = value
        for i in stride(from: from - 1, through: to, by: -1) {
            v += line.isHorizontal ? childOffsets[i].y : childOffsets[i].x
            switch modifier.elements[i] {
            case .offsetBlock(let block), .absoluteOffsetBlock(let block):
                var d = block.fn()
                if layoutDirection == .rtl, case .offsetBlock = modifier.elements[i] { d.x = -d.x }
                v += PixelGrid.dimension(line.isHorizontal ? d.y : d.x)
            case .graphicsLayer, .graphicsLayerBlock:
                guard layers, i < slots.count, let l = slots[i]?.layer, l.bounds.width > 0 else { continue }
                let p = l.transform(CGPoint(x: l.bounds.minX + v, y: l.bounds.minY + v))
                v = line.isHorizontal ? p.y - l.bounds.minY : p.x - l.bounds.minX
            default: break
            }
        }
        return v
    }

    /// Position of `line` relative to the content origin.
    func contentAlignmentLine(_ line: AlignmentLine) -> CGFloat? {
        switch kind {
        case .text:
            guard line.isHorizontal, let layout = textLayout else { return nil }
            if line === FirstBaseline { return layout.firstBaseline }
            if line === LastBaseline { return layout.lastBaseline }
            return nil
        case .layout:
            if let v = layoutResult?.alignmentLines[line] { return v }
            guard let block = layoutResult?.placement else { return nil }
            let scope = PlacementScope(origin: .zero, parentWidth: layoutResult?.width ?? 0, layoutDirection: layoutDirection,
                                       ctx: nil, dryRun: true, parent: self)
            scope.run(block)
            return merged(line) { ch in scope.positions[ObjectIdentifier(ch)] }
        case .subcompose(let host):
            if let v = host.alignmentLines[line] { return v }
            guard let block = host.placement else { return nil }
            // The layout's own lines go first; without one, those of what it places.
            let scope = PlacementScope(origin: .zero, parentWidth: chainSizes.last?.width ?? measured.width,
                                       layoutDirection: layoutDirection, ctx: nil, dryRun: true, parent: self)
            scope.run(block)
            return merged(line) { ch in scope.positions[ObjectIdentifier(ch)] }
        case .lazyColumn:
            guard let at = lazyHost?.itemOffsets else { return nil }
            return merged(line) { ch in at[ObjectIdentifier(ch)] }
        case .box, .row, .column:
            let positions = childPositions(chainSizes.last ?? measured)
            let list = layoutChildren
            return merged(line) { ch in list.firstIndex { $0 === ch }.map { positions[$0] } }
        default:
            return nil
        }
    }

    private func merged(_ line: AlignmentLine, _ position: (LayoutNode) -> CGPoint?) -> CGFloat? {
        var result: CGFloat?
        // A layout with several contents has its children one level down.
        let children = layoutChildren.flatMap { c -> [LayoutNode] in if case .layoutGroup = c.kind { return c.layoutChildren }; return [c] }
        for ch in children {
            guard let v = ch.chainAlignmentLine(from: 0, line, layers: true), let p = position(ch) else { continue }
            let value = v + (line.isHorizontal ? p.y : p.x)
            result = result.map { line.merger($0, value) } ?? value
        }
        return result
    }

    // MARK: Intrinsics

    /// Intrinsic size of the chain from element `k` inward. `other` is the size on the other axis
    /// (height for widths, width for heights); `.infinity` when unbounded.
    func intrinsic(_ kind: IntrinsicKind, from k: Int, _ other: CGFloat, _ ctx: MeasureContext) -> CGFloat {
        if k == 0 { askedForMore = true }   // asked from outside; what the chain asks of itself ties no parent
        let elems = modifier.elements
        guard k < elems.count else { return contentIntrinsic(kind, other, ctx) }
        let next = { (o: CGFloat) in self.intrinsic(kind, from: k + 1, o, ctx) }
        switch elems[k] {
        case .padding(let dp), .paddingRelative(let dp):
            #if os(Android) || os(Linux)
            let p = PixelGrid.dimension(dp)
            #else
            let p = dp
            #endif
            let along = kind.isWidth ? p.left + p.right : p.top + p.bottom
            let across = kind.isWidth ? p.top + p.bottom : p.left + p.right
            return next(other.isFinite ? max(0, other - across) : other) + along
        case let .sizeIn(minW, maxW, minH, maxH, _):
            #if os(Android) || os(Linux)
            let lo = (kind.isWidth ? minW : minH).map { PixelGrid.dimension($0) }, hi = (kind.isWidth ? maxW : maxH).map { PixelGrid.dimension($0) }
            #else
            let lo = kind.isWidth ? minW : minH, hi = kind.isWidth ? maxW : maxH
            #endif
            if let lo, let hi, lo == hi { return lo }
            var v = next(other)
            if let lo { v = max(v, lo) }
            if let hi { v = min(v, hi) }
            return v
        case let .scroll(_, vertical):   // no limit along the way it scrolls (Compose's ScrollNode)
            return next(kind.isWidth == vertical ? .infinity : other)
        case let .defaultMinSize(w, h):
            return max(next(other), (kind.isWidth ? w : h).map { PixelGrid.dimension($0) } ?? 0)
        case let .aspectRatio(r, _):
            if other.isFinite { return PixelGrid.round(kind.isWidth ? other * r : other / r) }
            return next(other)
        case .layout(let block):
            let m = ChainMeasurable(node: self, index: k + 1, ctx: ctx)
            let c = kind.isWidth ? Constraints(maxH: other) : Constraints(maxW: other)
            let r = block.fn(IntrinsicStandIn(of: m, kind: kind), c)
            return kind.isWidth ? r.width : r.height
        case .skipToLookaheadSize(let spec):
            if !ctx.lookahead, spec.enabled(), let la = lookaheadElements[k]?.size { return kind.isWidth ? la.width : la.height }
            return next(other)
        case .approachLayout(let spec):
            guard let scope = approachScope(k, ctx) else { return next(other) }
            let m = IntrinsicStandIn(of: ChainMeasurable(node: self, index: k + 1, ctx: ctx), kind: kind)
            let r = spec.measure(scope, m, kind.isWidth ? Constraints(maxH: other) : Constraints(maxW: other))
            return kind.isWidth ? r.width : r.height
        case .node:
            if let a = slots[k]?.custom?.firstNode(ApproachLayoutModifierNode.self), let scope = approachScope(k, ctx) {
                let m = ChainMeasurable(node: self, index: k + 1, ctx: ctx)
                switch kind {
                case .minWidth: return a.minApproachIntrinsicWidth(scope, m, other)
                case .maxWidth: return a.maxApproachIntrinsicWidth(scope, m, other)
                case .minHeight: return a.minApproachIntrinsicHeight(scope, m, other)
                case .maxHeight: return a.maxApproachIntrinsicHeight(scope, m, other)
                }
            }
            if let lm = slots[k]?.custom?.firstNode(LayoutModifierNode.self) {
                let m = ChainMeasurable(node: self, index: k + 1, ctx: ctx)
                switch kind {
                case .minWidth: return lm.minIntrinsicWidth(m, other)
                case .maxWidth: return lm.maxIntrinsicWidth(m, other)
                case .minHeight: return lm.minIntrinsicHeight(m, other)
                case .maxHeight: return lm.maxIntrinsicHeight(m, other)
                }
            }
            return next(other)
        case let .paddingFrom(line, before, after):
            let inner = next(other)
            guard line.isHorizontal != kind.isWidth else { return inner }
            return max(0, before) + inner + max(0, after - inner)
        case let .intrinsicSize(w, h, _):
            if kind.isWidth, let w { return intrinsic(w == .min ? .minWidth : .maxWidth, from: k + 1, other, ctx) }
            if !kind.isWidth, let h { return intrinsic(h == .min ? .minHeight : .maxHeight, from: k + 1, other, ctx) }
            // The other side is asked at the size this one takes.
            if !kind.isWidth, let w { return next(min(intrinsic(w == .min ? .minWidth : .maxWidth, from: k + 1, .infinity, ctx), other)) }
            if kind.isWidth, let h { return next(min(intrinsic(h == .min ? .minHeight : .maxHeight, from: k + 1, .infinity, ctx), other)) }
            return next(other)
        default:
            return next(other)
        }
    }

    /// The approach pass asks the approach element `k` once the lookahead has measured it; the lookahead asks it as any other.
    private func approachScope(_ k: Int, _ ctx: MeasureContext) -> ApproachMeasureScope? {
        guard !ctx.lookahead, lookaheadScopeNode != nil, let r = lookaheadElements[k] else { return nil }
        return ApproachMeasureScope(lookaheadSize: r.size, lookaheadConstraints: look?.approachConstraints[k] ?? Constraints(),
                                    layoutDirection: layoutDirection, density: ctx.scale, scopeRoot: lookaheadScopeNode)
    }

    private func contentIntrinsic(_ kind: IntrinsicKind, _ other: CGFloat, _ ctx: MeasureContext) -> CGFloat {
        let list = layoutChildren
        func child(_ ch: LayoutNode, _ kk: IntrinsicKind, _ o: CGFloat) -> CGFloat { ch.intrinsic(kk, from: 0, o, ctx) }
        // Compose's `intrinsicMainAxisSize`: weighted children share by weight, so each gets room for the most demanding one.
        func mainAxis(_ spacing: CGFloat) -> CGFloat {
            var fixed: CGFloat = 0, unit: CGFloat = 0, total: CGFloat = 0
            for ch in list {
                let size = child(ch, kind, other), w = CGFloat(ch.modifier.weight)
                // Whole pixels, rounded where Kotlin rounds.
                if w > 0 { total += w; unit = max(unit, PixelGrid.round(size / w)) } else { fixed += size }
            }
            return PixelGrid.round(unit * total) + fixed + spacing * CGFloat(max(0, list.count - 1))
        }
        // RowColumnImpl.intrinsicCrossAxisSize: each gets the length it would have, the weighted ones their share of what is left.
        func crossAxis(_ spacing: CGFloat, _ main: IntrinsicKind) -> CGFloat {
            var fixed = min(spacing * CGFloat(max(0, list.count - 1)), other), most: CGFloat = 0, total: CGFloat = 0
            for ch in list {
                let w = CGFloat(ch.modifier.weight)
                if w > 0 { total += w; continue }
                let length = min(child(ch, main, .infinity), other.isFinite ? other - fixed : .infinity)
                fixed += length
                most = max(most, child(ch, kind, length))
            }
            guard total > 0 else { return most }
            let unit = other.isFinite ? PixelGrid.round(max(other - fixed, 0) / total) : .infinity
            for ch in list where ch.modifier.weight > 0 {
                most = max(most, child(ch, kind, unit.isFinite ? PixelGrid.round(unit * CGFloat(ch.modifier.weight)) : .infinity))
            }
            return most
        }
        switch self.kind {
        case .text:
            guard let t = shownText else { return 0 }
            switch kind {
            case .maxWidth:
                #if os(Android) || os(Linux)
                return PixelGrid.ceil(TextLayouter.shared.layout(t.input(Constraints(), layoutDirection)).maxIntrinsicWidth)
                #else
                return ceil(TextLayouter.shared.layout(t.input(Constraints(), layoutDirection)).maxIntrinsicWidth)
                #endif
            case .minWidth:
                // Widest word: lines never break inside a word.
                return TextLayouter.shared.minIntrinsicWidth(text: t.text, style: t.style)
            case .minHeight, .maxHeight:
                return TextLayouter.shared.layout(t.input(Constraints(maxW: other), layoutDirection)).size.height
            }
        case .spacer, .layoutGroup:
            return 0
        case .box:
            // Compose: one that takes the Box's size (matchParentSize) gives the Box none.
            return list.filter { !$0.modifier.matchesParentSize }.map { child($0, kind, other) }.max() ?? 0
        case .row(let a, _):
            if kind.isWidth { return mainAxis(a.spacing) }
            return crossAxis(a.spacing, .maxWidth)
        case .column(let a, _):
            if !kind.isWidth { return mainAxis(a.spacing) }
            return crossAxis(a.spacing, .maxHeight)
        case .layout(let holder):
            let shared = SharedMeasureContext(ctx)
            let ms: [Measurable] = list.map { NodeMeasurable(node: $0, shared: shared) }
            var scope = MeasureScope(layoutDirection: layoutDirection, density: ctx.scale)
            scope.locals = compositionLocals
            if let p = holder.policy {
                let v: CGFloat?
                switch kind {
                case .minWidth: v = p.minIntrinsicWidth(scope, ms, other)
                case .maxWidth: v = p.maxIntrinsicWidth(scope, ms, other)
                case .minHeight: v = p.minIntrinsicHeight(scope, ms, other)
                case .maxHeight: v = p.maxIntrinsicHeight(scope, ms, other)
                }
                if let v { return v }
                let c = kind.isWidth ? Constraints(maxH: other) : Constraints(maxW: other)
                let r = p.measure(scope, ms.map { IntrinsicStandIn(of: $0, kind: kind) }, c)
                return kind.isWidth ? r.width : r.height
            }
            if let multi = holder.multi {
                let groups: [[Measurable]] = layoutChildren.map { g in g.layoutChildren.map { NodeMeasurable(node: $0, shared: shared) } }
                let v: CGFloat?
                switch kind {
                case .minWidth: v = multi.minIntrinsicWidth(scope, groups, other)
                case .maxWidth: v = multi.maxIntrinsicWidth(scope, groups, other)
                case .minHeight: v = multi.minIntrinsicHeight(scope, groups, other)
                case .maxHeight: v = multi.maxIntrinsicHeight(scope, groups, other)
                }
                if let v { return v }
                let c = kind.isWidth ? Constraints(maxH: other) : Constraints(maxW: other)
                let r = multi.measure(scope, groups.map { $0.map { IntrinsicStandIn(of: $0, kind: kind) } }, c)
                return kind.isWidth ? r.width : r.height
            }
            return 0
        case .subcompose, .lazyColumn:
            #if os(Android) || os(Linux)
            // SubcomposeLayout's NoIntrinsicsMeasurePolicy. Apple's systems go on measuring for an answer, as apps have been doing.
            preconditionFailure("Asking for intrinsic measurements of SubcomposeLayout layouts is not supported. This includes "
                + "components that are built on top of SubcomposeLayout, such as lazy lists, BoxWithConstraints, TabRow, etc.")
            #else
            let c = kind.isWidth ? Constraints(maxH: other) : Constraints(maxW: other)
            var asking = ctx
            asking.sizing = true
            let s = measure(c, asking)
            return kind.isWidth ? s.width : s.height
            #endif
        }
    }
}

extension LayoutNode {
    func isAttached(to root: LayoutNode) -> Bool {
        var n: LayoutNode? = self
        while let x = n { if x === root { return true }; n = x.parent }
        return false
    }
}

final class Weak<T: AnyObject> { weak var value: T?; init(_ v: T) { value = v } }

/// How the owner lays out an overlay node (Popup, Dialog).
package struct OverlaySpec: Equatable {
    package enum Kind: Equatable {
        case popup(Alignment, CGPoint), dialog(usePlatformDefaultWidth: Bool), fullscreen
        /// Android gives it a dialog's window: every kind but a popup.
        var hasDialogWindow: Bool { if case .popup = self { false } else { true } }
    }
    package var kind: Kind
    package var onDismissRequest: Callback?
    package var dismissOnClickOutside: Bool
    package var dismissOnBackPress: Bool
    package var focusable: Bool
    var clipping = true
    var placing: Placing?
    #if os(Android) || os(Linux)
    /// The Back handlers of what is in this window.
    package var back: BackDispatcher?
    /// Android's FLAG_NOT_TOUCH_MODAL: a focusable popup that lets a touch outside it go on to what is below.
    var notTouchModal = false
    var keepsOutsideTouches = false
    /// What Android's window of this popup or dialog gets, where it has one of its own (WindowOverlays.android.swift).
    package var window = AndroidWindowAttributes()
    #endif
    /// Compared by identity: a remembered provider is the same one.
    package struct Placing: Equatable {
        let provider: PopupPositionProvider
        /// PopupProperties.clippingEnabled: false lets the popup reach outside the window.
        var clipping = true
        package static func == (a: Placing, b: Placing) -> Bool { a.provider === b.provider && a.clipping == b.clipping }
    }
    /// Which touches are its own (nil: all inside its frame).
    package var touches: OverlayTouches?
    #if os(Android) || os(Linux)
    package init(kind: Kind, onDismissRequest: Callback? = nil, dismissOnClickOutside: Bool, dismissOnBackPress: Bool, focusable: Bool,
                 clipping: Bool = true, placing: Placing? = nil, back: BackDispatcher? = nil, notTouchModal: Bool = false,
                 keepsOutsideTouches: Bool = false, window: AndroidWindowAttributes = AndroidWindowAttributes(), touches: OverlayTouches? = nil) {
        self.kind = kind; self.onDismissRequest = onDismissRequest; self.dismissOnClickOutside = dismissOnClickOutside
        self.dismissOnBackPress = dismissOnBackPress; self.focusable = focusable; self.clipping = clipping; self.placing = placing; self.touches = touches
        self.back = back; self.notTouchModal = notTouchModal; self.keepsOutsideTouches = keepsOutsideTouches; self.window = window
    }
    #else
    package init(kind: Kind, onDismissRequest: Callback? = nil, dismissOnClickOutside: Bool, dismissOnBackPress: Bool, focusable: Bool,
                 clipping: Bool = true, placing: Placing? = nil, touches: OverlayTouches? = nil) {
        self.kind = kind; self.onDismissRequest = onDismissRequest; self.dismissOnClickOutside = dismissOnClickOutside
        self.dismissOnBackPress = dismissOnBackPress; self.focusable = focusable; self.clipping = clipping; self.placing = placing; self.touches = touches
    }
    #endif
}
package final class OverlayTouches: Equatable {
    let contains: (CGPoint) -> Bool
    package init(_ c: @escaping (CGPoint) -> Bool) { contains = c }
    package static func == (a: OverlayTouches, b: OverlayTouches) -> Bool { a === b }
}
#endif
