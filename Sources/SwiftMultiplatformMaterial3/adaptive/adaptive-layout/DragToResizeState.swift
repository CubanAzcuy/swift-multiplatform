/*
 * Copyright 2025 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Sizes are in dp. One class takes the docked edge where Compose has four subclasses; restoring sets the ranges before the size.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

/// The edge a levitated pane is docked to; it is resized from the opposite side.
public enum DockedEdge: Hashable { case Top, Bottom, Start, End }

/// Makes the state for `AdaptStrategy.Levitate(dragToResizeState:)`. The sizes bound what the user can drag to.
public func rememberDragToResizeState(dockedEdge: DockedEdge, minSize: Dp = .nan, maxSize: Dp = .nan,
                                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> DragToResizeState {
    let layoutDirection = LocalLayoutDirection.current
    let coroutineScope = rememberCoroutineScope(file: file, line: line, column: column)
    let state = rememberSaveable(dockedEdge, saver: DragToResizeState.Saver(dockedEdge, layoutDirection), file: file, line: line, column: column) {
        DragToResizeState(dockedEdge, layoutDirection)
    }
    state.coroutineScope = coroutineScope
    state.minSize = minSize
    state.maxSize = maxSize.isNaN ? .infinity : maxSize
    return state
}

/// How far a levitated pane has been dragged: its width or height, by the edge it is docked to.
public final class DragToResizeState: DraggableState {
    enum Value: Int { case Expanded, Collapsed, Dragged, Default }
    /// The side of the scaffold the pane sits on, with start and end resolved.
    enum Side { case left, right, top, bottom }

    let side: Side
    var coroutineScope: TaskScope?
    private let sizeState = mutableStateOf(CGFloat.nan)
    private let valueState = mutableStateOf(Value.Default)
    var widthRange: (start: CGFloat, end: CGFloat) = (0, 0)
    var heightRange: (start: CGFloat, end: CGFloat) = (0, 0)
    var minSize: Dp = .nan
    var maxSize: Dp = .infinity
    private var lastMeasuredSize = CGFloat.nan
    private var lastDraggedSize = CGFloat.nan

    init(_ dockedEdge: DockedEdge, _ layoutDirection: LayoutDirection) {
        switch dockedEdge {
        case .Top: side = .top
        case .Bottom: side = .bottom
        case .Start: side = layoutDirection == .ltr ? .left : .right
        case .End: side = layoutDirection == .ltr ? .right : .left
        }
    }

    var orientation: Orientation { side == .left || side == .right ? .horizontal : .vertical }
    private var sizeRange: (start: CGFloat, end: CGFloat) { orientation == .horizontal ? widthRange : heightRange }

    var size: CGFloat {
        get { sizeState.value }
        set {
            let range = sizeRange
            var next = newValue
            if range.start <= range.end {
                if newValue <= range.start { state = .Collapsed; next = range.start }
                else if newValue >= range.end { state = .Expanded; next = range.end }
            }
            if sizeState.untrackedValue != next { sizeState.value = next }
        }
    }
    var state: Value {
        get { valueState.value }
        set { if valueState.untrackedValue != newValue { valueState.value = newValue } }
    }
    private var defaultSize: CGFloat { lastDraggedSize.isNaN ? lastMeasuredSize : lastDraggedSize }

    func animateTo(_ targetState: Value) {
        if valueState.untrackedValue == targetState { return }
        let target = getTargetSize(targetState)
        if valueState.untrackedValue == .Default {
            size = target
        } else if let coroutineScope {
            let from = Float(sizeState.untrackedValue)
            _ = coroutineScope.launch { [self] in
                await animate(initialValue: from, targetValue: Float(target)) { value, _ in self.size = CGFloat(value) }
            }
        } else {
            size = target
        }
        state = targetState
    }

    public func dispatchRawDelta(_ delta: CGFloat) {
        if sizeState.untrackedValue.isNaN { return }
        let actual = side == .right || side == .bottom ? -delta : delta
        state = .Dragged
        size = sizeState.untrackedValue + actual
        lastDraggedSize = sizeState.untrackedValue
    }

    func getDraggedWidth(measuringWidth: CGFloat, defaultMinWidth: Dp, scaffoldWidth: CGFloat) -> CGFloat {
        if orientation != .horizontal { return measuringWidth }
        widthRange = (minSize.isNaN ? defaultMinWidth : minSize, min(maxSize, scaffoldWidth))
        return getAndUpdateDraggedSize(measuringWidth)
    }
    func getDraggedHeight(measuringHeight: CGFloat, defaultMinHeight: Dp, scaffoldHeight: CGFloat) -> CGFloat {
        if orientation != .vertical { return measuringHeight }
        heightRange = (minSize.isNaN ? defaultMinHeight : minSize, min(maxSize, scaffoldHeight))
        return getAndUpdateDraggedSize(measuringHeight)
    }
    private func getAndUpdateDraggedSize(_ measuringSize: CGFloat) -> CGFloat {
        lastMeasuredSize = measuringSize
        size = sizeState.untrackedValue.isNaN ? getTargetSize(valueState.untrackedValue) : sizeState.untrackedValue
        return sizeState.untrackedValue
    }
    private func getTargetSize(_ targetState: Value) -> CGFloat {
        switch targetState {
        case .Expanded: return sizeRange.end
        case .Collapsed: return sizeRange.start
        case .Default: return defaultSize
        case .Dragged: return sizeState.untrackedValue
        }
    }

    /// What a click on the handle goes to next.
    var nextState: Value {
        switch state {
        case .Expanded: return .Collapsed
        case .Collapsed: return .Default
        default: return .Expanded
        }
    }

    static func Saver(_ dockedEdge: DockedEdge, _ layoutDirection: LayoutDirection) -> SwiftMultiplatformRuntime.Saver<DragToResizeState, [Any]> {
        listSaver(
            save: { s in
                let size = s.sizeState.untrackedValue
                if size.isNaN { return [] }
                return [Double(size), s.valueState.untrackedValue.rawValue, Double(s.widthRange.start), Double(s.widthRange.end),
                        Double(s.heightRange.start), Double(s.heightRange.end)]
            },
            restore: { list in
                let n = list.map { ($0 as? Double) ?? ($0 as? Int).map(Double.init) ?? 0 }
                guard n.count == 6 else { return nil }
                let s = DragToResizeState(dockedEdge, layoutDirection)
                s.widthRange = (CGFloat(n[2]), CGFloat(n[3]))
                s.heightRange = (CGFloat(n[4]), CGFloat(n[5]))
                s.sizeState.value = CGFloat(n[0])
                s.state = Value(rawValue: Int(n[1])) ?? .Default
                return s
            })
    }
}

extension Modifier {
    __consuming func dragToResize(_ state: DragToResizeState, showIndication: Bool = true,
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        draggable(state, orientation: state.orientation, file: file, line: line, column: column)
            .clickToResize(state, showIndication: showIndication)
    }

    __consuming func clickToResize(_ state: DragToResizeState, showIndication: Bool = true) -> Modifier {
        let click = { state.animateTo(state.nextState) }
        let clickable = showIndication ? self.clickable { click() }
            : self.clickable(interactionSource: nil, indication: nil, onClick: click)
        return clickable.semantics { s in
            let next = state.nextState
            let label: String
            switch next {
            case .Expanded: label = composeString("m3_adaptive_drag_to_resize_click_to_expand_description", "Click to expand")
            case .Collapsed: label = composeString("m3_adaptive_drag_to_resize_click_to_collapse_description", "Click to collapse")
            default: label = composeString("m3_adaptive_drag_to_resize_click_to_partially_expand_description", "Click to partially expand")
            }
            s.onClick(label: label) { state.animateTo(next); return true }
            switch state.state {
            case .Expanded: s.stateDescription = composeString("m3_adaptive_drag_to_resize_expanded_state_description", "Expanded")
            case .Collapsed: s.stateDescription = composeString("m3_adaptive_drag_to_resize_collapsed_state_description", "Collapsed")
            default: s.stateDescription = composeString("m3_adaptive_drag_to_resize_partially_expanded_state_description", "Partially expanded")
            }
        }
    }
}
#endif
