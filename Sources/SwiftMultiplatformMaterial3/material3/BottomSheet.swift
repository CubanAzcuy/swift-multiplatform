/*
 * Copyright 2026 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// A sheet at the bottom of whatever it is in, which can be dragged. ModalBottomSheet puts it over the whole screen.
public func BottomSheet(modifier: Modifier = .empty, state sheetState: SheetState? = nil, onDismissRequest: @escaping () -> Void = {}, maxWidth: CGFloat = BottomSheetDefaults.SheetMaxWidth, gesturesEnabled: Bool = true,
                        backHandlerEnabled: Bool = true, dragHandle: (() -> Void)? = { BottomSheetDefaults.DragHandle() }, contentWindowInsets: WindowInsets? = nil, shape: Shape? = nil, containerColor: Color? = nil,
                        contentColor: Color? = nil, tonalElevation: CGFloat = 1, shadowElevation: CGFloat = 0, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [modifier, sheetState as Any, SameClosure(f: onDismissRequest), maxWidth, gesturesEnabled, backHandlerEnabled, SameClosure(f: dragHandle), contentWindowInsets as Any, shape as Any, containerColor as Any, contentColor as Any, tonalElevation, shadowElevation, SameClosure(f: content)]) {
        let own = rememberBottomSheetState(initialValue: .hidden, file: file, line: line, column: column), state = sheetState ?? own
        BottomSheetImpl(modifier, state, onDismissRequest, maxWidth, gesturesEnabled, backHandlerEnabled, dragHandle, contentWindowInsets ?? BottomSheetDefaults.standardWindowInsets, topInsetFollowsSheet: false, shape, containerColor,
                        contentColor, tonalElevation, shadowElevation, file, line, column, content)
    }
}

func BottomSheetImpl(_ modifier: Modifier, _ state: SheetState, _ onDismissRequest: @escaping () -> Void, _ maxWidth: CGFloat, _ gesturesEnabled: Bool, _ backHandlerEnabled: Bool, _ dragHandle: (() -> Void)?,
                     _ insets: WindowInsets, topInsetFollowsSheet: Bool, _ shape: Shape?, _ containerColor: Color?, _ contentColor: Color?, _ tonalElevation: CGFloat, _ shadowElevation: CGFloat,
                     _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping () -> Void) {
    state.showMotionSpec = MotionSchemeKeyTokens.defaultSpatial; state.hideMotionSpec = MotionSchemeKeyTokens.fastEffects; state.anchoredDraggableMotionSpec = MotionSchemeKeyTokens.defaultSpatial
    let scope = rememberCoroutineScope(file: file, line: line, column: column), dismissed = rememberUpdatedState(onDismissRequest, file: file, line: line, column: column), anchored = state.anchoredDraggableState
    let hide = { scope.launch { await state.hide(); if !state.isVisible { dismissed.value() } } }, animateToDismiss = { if state.confirmValueChange(.hidden) { _ = hide() } }
    let back = remember(ObjectIdentifier(state), file: file, line: line, column: column) { Animatable(Float(0)) }
    let outer = remember(file: file, line: line, column: column) { LayerSize() }, inner = remember(file: file, line: line, column: column) { LayerSize() }
    PredictiveBackHandler(enabled: backHandlerEnabled && state.isVisible, file: file, line: line, column: column) { progress in
        for await event in progress { back.snapTo(PredictiveBack.transform(event.progress)) }
        if Task.isCancelled {
            _ = scope.launch { _ = await back.animateTo(0) }
        } else if state.currentValue == .expanded, state.hasPartiallyExpandedState {
            _ = scope.launch { await state.partialExpand() }
            _ = scope.launch { _ = await back.animateTo(0) }
        } else {
            _ = hide()
        }
    }
    let nested = remember(ObjectIdentifier(state), file: file, line: line, column: column) { ConsumeSwipeWithinBottomSheetBounds(state) }
    let maximumVelocity = LocalViewConfiguration.current.maximumFlingVelocity
    let fling: @MainActor (CGFloat) async -> CGFloat = { v in
        var safe = min(max(v, -maximumVelocity), maximumVelocity)
        // Near the bottom a fast swipe is slowed down, so the sheet doesn't shoot past the edge.
        if safe > 0, anchored.anchors.hasAnchorFor(.hidden) {
            let left = max(0, anchored.anchors.positionOf(.hidden) - state.requireOffset()), zone = BottomSheetDefaults.BoundaryDampeningZone
            if left < zone {
                safe *= left / zone * (left / zone)
                if v >= BottomSheetDefaults.VelocityThreshold { safe = max(safe, BottomSheetDefaults.VelocityThreshold) }
            }
        }
        #if os(Android) || os(Linux)
        let rest = await anchored.settleWithinAnchors(safe)
        #else
        let rest = await anchored.settle(safe)
        #endif
        if !state.isVisible { dismissed.value() }
        return rest
    }
    nested.fling = fling
    var m = modifier.widthIn(max: maxWidth).fillMaxWidth()
    if gesturesEnabled { m = m.nestedScroll(nested) }
    m = m.draggableAnchors(anchored, orientation: .vertical, anchors: { size, k in
        let full = k.maxH
        let new = DraggableAnchors<SheetValue> { a in
            a.at(.hidden, full)
            if !state.skipPartiallyExpanded, state.isPartiallyExpandedDeterministic || size.height > full / 2 {
                a.at(.partiallyExpanded, full - (state.isPartiallyExpandedDeterministic ? min(full / 2, size.height) : full / 2))
            }
            if size.height != 0 { a.at(.expanded, max(0, full - size.height)) }
        }
        let target: SheetValue
        switch anchored.targetValue {
        case .hidden: target = .hidden
        case .partiallyExpanded:
            // It was as high as its content, and the content grew: it stays all open.
            let old = anchored.anchors, wasAll = state.isPartiallyExpandedDeterministic && old.hasAnchorFor(.partiallyExpanded) && old.positionOf(.partiallyExpanded) == old.positionOf(.expanded)
            target = wasAll && new.hasAnchorFor(.expanded) ? .expanded : new.hasAnchorFor(.partiallyExpanded) ? .partiallyExpanded : new.hasAnchorFor(.expanded) ? .expanded : .hidden
        case .expanded: target = new.hasAnchorFor(.expanded) ? .expanded : .hidden
        }
        return (new, target)
    }, file: file, line: line, column: column)
    .anchoredDraggable(anchored, orientation: .vertical, enabled: gesturesEnabled && state.currentValue != .hidden, settle: fling, file: file, line: line, column: column)
    .semantics { $0.paneTitle = composeString("m3c_bottom_sheet_pane_title", "Bottom Sheet"); $0.traversalIndex = 0 }
    .sheetPredictiveBackScaling(anchored, back, outer)
    .measured(outer)
    .verticalScaleUp(state)
    let color = containerColor ?? BottomSheetDefaults.ContainerColor
    Surface(m, shape: shape ?? BottomSheetDefaults.ExpandedShape, color: color, contentColor: contentColor, tonalElevation: tonalElevation, shadowElevation: shadowElevation, file: file, line: line, column: column) {
        let sides = Modifier.empty.fillMaxWidth()
        Column((topInsetFollowsSheet ? sides.sheetInsetsPadding(state, insets) : sides.windowInsetsPadding(insets)).contentPredictiveBackScaling(back, inner).measured(inner).verticalScaleDown(state)) {
            if let dragHandle {
                DragHandleWithTooltip(Modifier.empty.clickable {
                    switch state.currentValue {
                    case .expanded: animateToDismiss()
                    case .partiallyExpanded: scope.launch { await state.expand() }
                    case .hidden: scope.launch { await state.show() }
                    }
                }.semantics(mergeDescendants: true) { s in
                    guard gesturesEnabled else { return }
                    s.dismiss(label: composeString("m3c_bottom_sheet_dismiss_description", "Dismiss bottom sheet")) { animateToDismiss(); return true }
                    if state.currentValue == .partiallyExpanded {
                        s.expand(label: composeString("m3c_bottom_sheet_expand_description", "Expand bottom sheet")) { if state.confirmValueChange(.expanded) { scope.launch { await state.expand() } }; return true }
                    } else if state.hasPartiallyExpandedState {
                        s.collapse(label: composeString("m3c_bottom_sheet_collapse_description", "Collapse bottom sheet")) { if state.confirmValueChange(.partiallyExpanded) { scope.launch { await state.partialExpand() } }; return true }
                    }
                }, dragHandle)
            }
            content()
        }
    }
}

private let PredictiveBackMaxScaleXDistance: CGFloat = 48, PredictiveBackMaxScaleYDistance: CGFloat = 24

private extension Modifier {
    __consuming func sheetPredictiveBackScaling(_ anchored: AnchoredDraggableState<SheetValue>, _ back: Animatable<Float>, _ size: LayerSize) -> Modifier {
        graphicsLayer { g in
            let offset = anchored.offset, p = CGFloat(back.value), s = size.value
            guard !offset.isNaN, s.height != 0 else { return }
            g.scaleX = PredictiveBack.shrink(s.width, PredictiveBackMaxScaleXDistance, p)
            g.scaleY = PredictiveBack.shrink(s.height, PredictiveBackMaxScaleYDistance, p)
            g.transformOrigin = TransformOrigin(0.5, (offset + s.height) / s.height)
        }
    }
    /// The content keeps its proportions while the sheet around it shrinks.
    __consuming func contentPredictiveBackScaling(_ back: Animatable<Float>, _ size: LayerSize) -> Modifier {
        graphicsLayer { g in
            let p = CGFloat(back.value), s = size.value
            let x = PredictiveBack.shrink(s.width, PredictiveBackMaxScaleXDistance, p), y = PredictiveBack.shrink(s.height, PredictiveBackMaxScaleYDistance, p)
            g.scaleY = y != 0 ? x / y : 1
            g.transformOrigin = TransformOrigin(0.5, 0)
        }
    }
    /// SheetWindowInsets: the room for the status bar appears only as the sheet gets up to it.
    __consuming func sheetInsetsPadding(_ state: SheetState, _ insets: WindowInsets) -> Modifier {
        let top = remember(ObjectIdentifier(state), insets.top) { derivedStateOf { () -> CGFloat in
            let o = state.anchoredDraggableState.offset
            return max(0, insets.top - max(0, o.isNaN ? 0 : o.rounded(.down)))
        } }
        return layout { m, k in
            let t = top.value, h = insets.left + insets.right, v = t + insets.bottom
            let p = m.measure(Constraints(minW: max(0, k.minW - h), maxW: max(0, k.maxW - h), minH: max(0, k.minH - v), maxH: max(0, k.maxH - v)))
            return SwiftMultiplatform.layout(p.width + h, p.height + v) { _ in p.place(x: insets.left, y: t) }
        }.consumeWindowInsets(insets)
    }
}
#endif
