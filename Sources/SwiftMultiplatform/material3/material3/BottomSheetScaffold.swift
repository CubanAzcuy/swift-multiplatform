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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// A screen with a sheet that stays there: it peeks out at the bottom and can be pulled up.
public func BottomSheetScaffold(sheetContent: @escaping () -> Void, modifier: Modifier = .empty, scaffoldState: BottomSheetScaffoldState? = nil, sheetPeekHeight: CGFloat = BottomSheetDefaults.SheetPeekHeight,
                                sheetMaxWidth: CGFloat = BottomSheetDefaults.SheetMaxWidth, sheetShape: Shape? = nil, sheetContainerColor: Color? = nil, sheetContentColor: Color? = nil, sheetTonalElevation: CGFloat = 0,
                                sheetShadowElevation: CGFloat = 1, sheetDragHandle: (() -> Void)? = { BottomSheetDefaults.DragHandle() }, sheetSwipeEnabled: Bool = true, topBar: (() -> Void)? = nil,
                                snackbarHost: @escaping (SnackbarHostState) -> Void = { SnackbarHost($0) }, containerColor: Color? = nil, contentColor: Color? = nil,
                                file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping (EdgeInsets) -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: sheetContent), modifier, scaffoldState as Any, sheetPeekHeight, sheetMaxWidth, sheetShape as Any, sheetContainerColor as Any, sheetContentColor as Any, sheetTonalElevation, sheetShadowElevation, SameClosure(f: sheetDragHandle), sheetSwipeEnabled, SameClosure(f: topBar), SameFunction(snackbarHost), containerColor as Any, contentColor as Any, SameFunction(content)]) {
        let own = rememberBottomSheetScaffoldState(file: file, line: line, column: column), scaffold = scaffoldState ?? own, state = scaffold.bottomSheetState
        let color = containerColor ?? LocalMaterialColorScheme.current.surface
        Box(modifier.fillMaxSize().background(color), file: file, line: line, column: column) {
            CompositionLocalProvider(LocalContentColor.provides(contentColor ?? contentColorFor(color))) {
                Layout(content: {
                    Box(Modifier.empty.layoutId("top")) { topBar?() }
                    Box(Modifier.empty.layoutId("body")) { content(EdgeInsets(bottom: sheetPeekHeight)) }
                    Box(Modifier.empty.layoutId("sheet").fillMaxSize(), contentAlignment: .topCenter) {
                        StandardBottomSheet(state, sheetPeekHeight, sheetMaxWidth, sheetSwipeEnabled, sheetShape, sheetContainerColor, sheetContentColor, sheetTonalElevation, sheetShadowElevation, sheetDragHandle, sheetContent)
                    }
                    Box(Modifier.empty.layoutId("snackbar")) { snackbarHost(scaffold.snackbarHostState) }
                }) { (scope: MeasureScope, parts: [Measurable], k: Constraints) -> MeasureResult in
                    func measure(_ id: String, _ h: CGFloat) -> Placeable { parts.first { $0.layoutId == AnyHashable(id) }!.measure(Constraints(minW: 0, maxW: k.maxW, minH: 0, maxH: h)) }
                    let sheet = measure("sheet", k.maxH), top = measure("top", k.maxH), body = measure("body", k.maxH - top.height), snack = measure("snackbar", k.maxH)
                    return scope.layout(k.maxW, k.maxH) { _ in
                        body.placeRelative(x: 0, y: top.height); top.placeRelative(x: 0, y: 0); sheet.placeRelative(x: 0, y: 0)
                        snack.placeRelative(x: PixelGrid.halved(k.maxW - snack.width), y: (state.currentValue == .partiallyExpanded ? PixelGrid.round(state.requireOffset()) : k.maxH) - snack.height)
                    }
                }
            }
        }
    }
}

public final class BottomSheetScaffoldState {
    public let bottomSheetState: SheetState, snackbarHostState: SnackbarHostState
    public init(bottomSheetState: SheetState, snackbarHostState: SnackbarHostState) { self.bottomSheetState = bottomSheetState; self.snackbarHostState = snackbarHostState }
}
public func rememberBottomSheetScaffoldState(bottomSheetState: SheetState? = nil, snackbarHostState: SnackbarHostState? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> BottomSheetScaffoldState {
    let sheet = rememberBottomSheetState(initialValue: .partiallyExpanded, enabledValues: [.partiallyExpanded, .expanded], file: file, line: line, column: column)
    let snacks = remember(file: file, line: line, column: column) { SnackbarHostState() }, a = bottomSheetState ?? sheet, b = snackbarHostState ?? snacks
    return remember(ObjectIdentifier(a), ObjectIdentifier(b), file: file, line: line, column: column) { BottomSheetScaffoldState(bottomSheetState: a, snackbarHostState: b) }
}
public func rememberStandardBottomSheetState(initialValue: SheetValue = .partiallyExpanded, confirmValueChange: @escaping (SheetValue) -> Bool = { _ in true }, skipHiddenState: Bool = true,
                                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> SheetState {
    rememberSheetState(skipHiddenState ? [.partiallyExpanded, .expanded] : [.hidden, .partiallyExpanded, .expanded], confirmValueChange, initialValue, false, file, line, column)
}

private func StandardBottomSheet(_ state: SheetState, _ peek: CGFloat, _ maxWidth: CGFloat, _ swipe: Bool, _ shape: Shape?, _ containerColor: Color?, _ contentColor: Color?, _ tonal: CGFloat, _ shadow: CGFloat,
                                 _ dragHandle: (() -> Void)?, _ content: @escaping () -> Void) {
    state.showMotionSpec = MotionSchemeKeyTokens.defaultSpatial; state.hideMotionSpec = MotionSchemeKeyTokens.fastEffects; state.anchoredDraggableMotionSpec = MotionSchemeKeyTokens.defaultSpatial
    let scope = rememberCoroutineScope(), anchored = state.anchoredDraggableState
    let nested = remember(ObjectIdentifier(state)) { ConsumeSwipeWithinBottomSheetBounds(state) }
    #if os(Android) || os(Linux)
    let settle: @MainActor (CGFloat) async -> CGFloat = { await anchored.settleWithinAnchors($0) }
    #else
    let settle: @MainActor (CGFloat) async -> CGFloat = { await anchored.settle($0) }
    #endif
    nested.fling = settle
    var m = Modifier.empty.widthIn(max: maxWidth).fillMaxWidth().requiredHeightIn(min: peek)
    if swipe { m = m.nestedScroll(nested) }
    m = m.draggableAnchors(anchored, orientation: .vertical, anchors: { size, k in
        let full = k.maxH, atPeek = state.currentValue == .partiallyExpanded && !state.isAnimationRunning
        state.height = size.height
        let new = DraggableAnchors<SheetValue> { a in
            if !state.skipPartiallyExpanded, peek > 0 || anchored.anchors.size == 0 || atPeek, peek != size.height { a.at(.partiallyExpanded, full - peek) }
            if size.height == 0 || peek == 0 || !state.skipHiddenState { a.at(.hidden, full) }
            if size.height > 0 { a.at(.expanded, full - size.height) }
        }
        let old = anchored.targetValue, wanted: [SheetValue]
        switch old {
        case .hidden: wanted = [.hidden]
        case .partiallyExpanded: wanted = [.partiallyExpanded, .expanded, .hidden]
        case .expanded: wanted = [.expanded, .hidden]
        }
        return (new, wanted.first { new.hasAnchorFor($0) } ?? old)
    }, file: #fileID, line: #line, column: #column)
    .anchoredDraggable(anchored, orientation: .vertical, enabled: swipe, settle: settle, file: #fileID, line: #line, column: #column).verticalScaleUp(state)
    Surface(m, shape: shape ?? BottomSheetDefaults.ExpandedShape, color: containerColor ?? BottomSheetDefaults.ContainerColor, contentColor: contentColor, tonalElevation: tonal, shadowElevation: shadow) {
        Column(Modifier.empty.fillMaxWidth().verticalScaleDown(state)) {
            if let dragHandle {
                DragHandleWithTooltip(Modifier.empty.clickable {
                    scope.launch {
                        switch state.currentValue {
                        case .expanded: if state.skipHiddenState { await state.partialExpand() } else { await state.hide() }
                        case .partiallyExpanded: await state.expand()
                        case .hidden: await state.show()
                        }
                    }
                }.semantics(mergeDescendants: true) { s in
                    guard anchored.anchors.size > 1, swipe else { return }
                    if state.currentValue == .partiallyExpanded {
                        s.expand(label: composeString("m3c_bottom_sheet_expand_description", "Expand bottom sheet")) { let ok = state.confirmValueChange(.expanded); if ok { scope.launch { await state.expand() } }; return ok }
                    } else {
                        s.collapse(label: composeString("m3c_bottom_sheet_collapse_description", "Collapse bottom sheet")) { let ok = state.confirmValueChange(.partiallyExpanded); scope.launch { await state.partialExpand() }; return ok }
                    }
                    if !state.skipHiddenState { s.dismiss(label: composeString("m3c_bottom_sheet_dismiss_description", "Dismiss bottom sheet")) { let ok = state.confirmValueChange(.hidden); scope.launch { await state.hide() }; return ok } }
                }, dragHandle)
            }
            content()
        }
    }
}
#endif
