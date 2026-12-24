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
// Modified for SwiftMultiplatform: translated to Swift. Sizes and speeds are in dp.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

public enum SheetValue: String, Hashable { case hidden, expanded, partiallyExpanded }

/// State of a bottom sheet: hidden, half open or open, and where it is in between.
public final class SheetState {
    let enabledValues: Set<SheetValue>, positionalThreshold: () -> CGFloat, velocityThreshold: () -> CGFloat, confirmValueChange: (SheetValue) -> Bool
    let isPartiallyExpandedDeterministic: Bool
    let anchoredDraggableState: AnchoredDraggableState<SheetValue>
    var showMotionSpec = AnimationSpec.snap(), hideMotionSpec = AnimationSpec.snap()
    var anchoredDraggableMotionSpec: AnimationSpec { get { anchoredDraggableState.snapAnimationSpec } set { anchoredDraggableState.snapAnimationSpec = newValue } }
    /// The sheet's height, for stretching it when the spring goes past the top.
    var height: CGFloat = 0

    public convenience init(enabledValues: Set<SheetValue>, positionalThreshold: @escaping () -> CGFloat = { 56 }, velocityThreshold: @escaping () -> CGFloat = { 125 }, initialValue: SheetValue = .hidden,
                            confirmValueChange: @escaping (SheetValue) -> Bool = { _ in true }) {
        self.init(enabledValues, positionalThreshold, velocityThreshold, initialValue, confirmValueChange, true)
    }
    init(_ enabledValues: Set<SheetValue>, _ positionalThreshold: @escaping () -> CGFloat, _ velocityThreshold: @escaping () -> CGFloat, _ initialValue: SheetValue, _ confirmValueChange: @escaping (SheetValue) -> Bool,
         _ deterministic: Bool) {
        precondition(enabledValues.contains(.expanded), "Expanded must be one of the enabled values.")
        precondition(enabledValues.contains(initialValue), "The initial value must be one of the enabled values.")
        self.enabledValues = enabledValues; self.positionalThreshold = positionalThreshold; self.velocityThreshold = velocityThreshold; self.confirmValueChange = confirmValueChange
        isPartiallyExpandedDeterministic = deterministic
        anchoredDraggableState = AnchoredDraggableState(initialValue: initialValue, positionalThreshold: { _ in positionalThreshold() }, velocityThreshold: velocityThreshold, snapAnimationSpec: BottomSheetAnimationSpec,
                                                        confirmValueChange: confirmValueChange)
    }
    var skipPartiallyExpanded: Bool { !enabledValues.contains(.partiallyExpanded) }
    var skipHiddenState: Bool { !enabledValues.contains(.hidden) }

    public var currentValue: SheetValue { anchoredDraggableState.settledValue }
    public var targetValue: SheetValue { anchoredDraggableState.targetValue }
    public var isVisible: Bool { anchoredDraggableState.currentValue != .hidden }
    public var isAnimationRunning: Bool { anchoredDraggableState.isAnimationRunning }
    public func requireOffset() -> CGFloat { anchoredDraggableState.requireOffset() }
    public var hasExpandedState: Bool { anchoredDraggableState.anchors.hasAnchorFor(.expanded) }
    public var hasPartiallyExpandedState: Bool { anchoredDraggableState.anchors.hasAnchorFor(.partiallyExpanded) }

    @MainActor public func expand() async { if confirmValueChange(.expanded) { await animateTo(.expanded, showMotionSpec) } }
    @MainActor public func partialExpand() async {
        precondition(!skipPartiallyExpanded, "Attempted to animate to partial expanded when it isn't one of the enabled values.")
        if confirmValueChange(.partiallyExpanded) { await animateTo(.partiallyExpanded, hideMotionSpec) }
    }
    @MainActor public func show() async {
        let target: SheetValue = hasPartiallyExpandedState ? .partiallyExpanded : .expanded
        if confirmValueChange(target) { await animateTo(target, showMotionSpec) }
    }
    @MainActor public func hide() async {
        precondition(!skipHiddenState, "Attempted to animate to hidden when it isn't one of the enabled values.")
        if confirmValueChange(.hidden) { await animateTo(.hidden, hideMotionSpec) }
    }
    @MainActor func animateTo(_ target: SheetValue, _ spec: AnimationSpec) async { await anchoredDraggableState.animateTo(target, animationSpec: spec) }

    /// How far the spring has gone past the top.
    var overflow: CGFloat {
        let offset = anchoredDraggableState.offset, top = anchoredDraggableState.anchors.minAnchor()
        return offset < top ? top - offset : 0
    }
}

public enum BottomSheetDefaults {
    public static var HiddenShape: Shape { SheetBottomTokens.dockedMinimizedContainerShape(LocalMaterialShapes.current) }
    public static var ExpandedShape: Shape { SheetBottomTokens.dockedContainerShape(LocalMaterialShapes.current) }
    public static var ContainerColor: Color { SheetBottomTokens.dockedContainerColor(LocalMaterialColorScheme.current) }
    public static var Elevation: CGFloat { SheetBottomTokens.dockedModalContainerElevation }
    public static var ScrimColor: Color { ScrimDefaults.color }
    public static let SheetPeekHeight: CGFloat = 56, SheetMaxWidth: CGFloat = 640
    public static var standardWindowInsets: WindowInsets { WindowInsets.safeDrawing.only(.bottom) }
    public static var modalWindowInsets: WindowInsets { WindowInsets.safeDrawing.only([.top, .bottom]) }
    static let BoundaryDampeningZone: CGFloat = 125, VelocityThreshold: CGFloat = 125

    /// The little bar at the top of a sheet.
    public static func DragHandle(modifier: Modifier = .empty, width: CGFloat = 32, height: CGFloat = 4, shape: Shape? = nil, color: Color? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [modifier, width, height, shape as Any, color as Any]) {
            Surface(modifier.padding(vertical: 22).semantics { $0.contentDescription = DragHandleDescription }, shape: shape ?? LocalMaterialShapes.current.extraLarge,
                    color: color ?? SheetBottomTokens.dockedDragHandleColor(LocalMaterialColorScheme.current), file: file, line: line, column: column) { Box(Modifier.empty.size(width, height)) }
        }
    }
}
private var DragHandleDescription: String { composeString("m3c_bottom_sheet_drag_handle_description", "Drag handle") }

func DragHandleWithTooltip(_ modifier: Modifier, _ content: @escaping () -> Void) {
    Box(Modifier.empty.fillMaxWidth(), contentAlignment: .center) {
        TooltipBox(positionProvider: TooltipDefaults.rememberTooltipPositionProvider(.above), tooltip: { scope in
            scope.PlainTooltip(modifier: Modifier.empty.semantics { $0.liveRegion = .assertive; $0.paneTitle = DragHandleDescription }) { SwiftMultiplatform.Text(DragHandleDescription) }
        }, state: rememberTooltipState(), modifier: modifier, content: content)
    }
}

/// A list inside a sheet first opens the sheet, and moves it down again once the list is at its top.
final class ConsumeSwipeWithinBottomSheetBounds: NestedScrollConnection {
    let state: SheetState
    var fling: @MainActor (CGFloat) async -> CGFloat = { _ in 0 }
    init(_ state: SheetState) { self.state = state }
    /// The finger takes the sheet from an animation that still moves it. (In Compose both move it, which shows as a jump.)
    private func drag(_ delta: CGFloat) -> CGPoint {
        let used = state.anchoredDraggableState.dispatchRawDelta(delta)
        if used != 0 || state.isAnimationRunning { MainActor.assumeIsolated { state.anchoredDraggableState.stopAnimation() } }
        return CGPoint(x: 0, y: used)
    }
    func onPreScroll(_ available: CGPoint, source: NestedScrollSource) -> CGPoint {
        available.y < 0 && source == .userInput ? drag(available.y) : .zero
    }
    func onPostScroll(consumed: CGPoint, available: CGPoint, source: NestedScrollSource) -> CGPoint {
        source == .userInput && available.y != 0 ? drag(available.y) : .zero
    }
    func onPreFling(_ available: Velocity) async -> Velocity {
        guard available.y < 0, state.requireOffset() > state.anchoredDraggableState.anchors.minAnchor() else { return .Zero }
        _ = await fling(available.y)
        return available
    }
    func onPostFling(consumed: Velocity, available: Velocity) async -> Velocity { Velocity(consumed.x, await fling(available.y)) }
}

/// Which places the sheet has is up to `enabledValues`. Kept over rotation, as in Compose.
public func rememberBottomSheetState(initialValue: SheetValue, enabledValues: Set<SheetValue> = [.hidden, .partiallyExpanded, .expanded], confirmValueChange: @escaping (SheetValue) -> Bool = { _ in true },
                                     file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> SheetState {
    rememberSheetState(enabledValues, confirmValueChange, initialValue, true, file, line, column)
}
func rememberSheetState(_ enabledValues: Set<SheetValue>, _ confirm: @escaping (SheetValue) -> Bool, _ initialValue: SheetValue, _ deterministic: Bool, _ file: StaticString, _ line: UInt, _ column: UInt) -> SheetState {
    rememberSaveable(enabledValues, EqualKey(SameFunction(confirm)), saver: Saver<SheetState, String>(
        save: { $0.currentValue.rawValue },
        restore: { SheetValue(rawValue: $0).map { SheetState(enabledValues, { 56 }, { 125 }, $0, confirm, deterministic) } }),
        file: file, line: line, column: column) { SheetState(enabledValues, { 56 }, { 125 }, initialValue, confirm, deterministic) }.value
}

extension Modifier {
    /// Stretches the sheet when its spring goes past the top, so no gap shows under it; the content is squeezed by as much.
    func verticalScaleUp(_ state: SheetState) -> Modifier { sheetStretch(state) { $0 } }
    func verticalScaleDown(_ state: SheetState) -> Modifier { sheetStretch(state) { 1 / $0 } }
    private func sheetStretch(_ state: SheetState, _ scale: @escaping (CGFloat) -> CGFloat) -> Modifier {
        graphicsLayer { g in
            let over = state.overflow
            g.scaleY = over > 0 && state.height > 0 ? scale((state.height + over) / state.height) : 1
            g.transformOrigin = TransformOrigin(0.5, 0)
        }
    }
}

let BottomSheetAnimationSpec = AnimationSpec.tween(durationMillis: 300, easing: FastOutSlowInEasing)
#endif
