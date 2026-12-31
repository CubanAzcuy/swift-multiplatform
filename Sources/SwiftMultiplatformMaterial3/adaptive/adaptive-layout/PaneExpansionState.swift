/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; widths and positions are in dp.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

public protocol PaneExpansionStateKeyProvider {
    var paneExpansionStateKey: PaneExpansionStateKey { get }
}

/// Which pair of panes an expansion belongs to.
public enum PaneExpansionStateKey: Hashable {
    case `default`
    case twoPane(ThreePaneScaffoldRole, ThreePaneScaffoldRole)
    public static let Default = PaneExpansionStateKey.default
}

/// The expansion of each pair of panes, kept across recreation.
private final class PaneExpansionStore {
    var data: [PaneExpansionStateKey: PaneExpansionStateData] = [:]
}

private let paneExpansionStoreSaver: Saver<PaneExpansionStore, [Any]> = listSaver(
    save: { store in
        store.data.map { key, d -> Any in
            var first = -1, second = -1
            if case let .twoPane(a, b) = key { first = a.rawValue; second = b.rawValue }
            let anchor = d.currentAnchorState.untrackedValue
            return [first, second, Double(d.firstPaneWidthState.untrackedValue), Double(d.firstPaneProportionState.untrackedValue),
                    Double(d.currentDraggingOffsetState.untrackedValue), anchor?.type ?? 0, anchor?.savedValue ?? 0] as [Any]
        }
    },
    restore: { list in
        let store = PaneExpansionStore()
        for case let item as [Any] in list where item.count == 7 {
            guard let first = item[0] as? Int, let second = item[1] as? Int, let width = item[2] as? Double, let proportion = item[3] as? Double,
                  let offset = item[4] as? Double, let type = item[5] as? Int, let value = item[6] as? Double else { continue }
            var key = PaneExpansionStateKey.Default
            if let a = ThreePaneScaffoldRole(rawValue: first), let b = ThreePaneScaffoldRole(rawValue: second) { key = .twoPane(a, b) }
            let anchor: PaneExpansionAnchor? = type == 1 ? .Proportion(Float(value)) : type == 2 ? .Offset.fromStart(CGFloat(value))
                : type == 3 ? .Offset.fromEnd(CGFloat(value)) : nil
            store.data[key] = PaneExpansionStateData(firstPaneWidth: CGFloat(width), firstPaneProportion: Float(proportion),
                                                     currentDraggingOffset: CGFloat(offset), currentAnchor: anchor)
        }
        return store
    })

/// How two panes share the width: dragged, set, or settled on an anchor.
public func rememberPaneExpansionState(_ keyProvider: PaneExpansionStateKeyProvider, anchors: [PaneExpansionAnchor] = [],
                                       initialAnchoredIndex: Int = -1,
                                       anchoringAnimationSpec: AnimationSpec = PaneExpansionState.DefaultAnchoringAnimationSpec,
                                       flingBehavior: FlingBehavior? = nil, consumeDragDelta: ((CGFloat) -> CGFloat)? = nil,
                                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> PaneExpansionState {
    rememberPaneExpansionState(key: keyProvider.paneExpansionStateKey, anchors: anchors, initialAnchoredIndex: initialAnchoredIndex,
                               anchoringAnimationSpec: anchoringAnimationSpec, flingBehavior: flingBehavior, consumeDragDelta: consumeDragDelta,
                               file: file, line: line, column: column)
}

public func rememberPaneExpansionState(key: PaneExpansionStateKey = .Default, anchors: [PaneExpansionAnchor] = [],
                                       initialAnchoredIndex: Int = -1,
                                       anchoringAnimationSpec: AnimationSpec = PaneExpansionState.DefaultAnchoringAnimationSpec,
                                       flingBehavior: FlingBehavior? = nil, consumeDragDelta: ((CGFloat) -> CGFloat)? = nil,
                                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> PaneExpansionState {
    let initialAnchor = initialAnchoredIndex == -1 ? nil : anchors[initialAnchoredIndex]
    let store = rememberSaveable(saver: paneExpansionStoreSaver, file: file, line: line, column: column) { PaneExpansionStore() }
    let data: PaneExpansionStateData
    if let d = store.data[key] { data = d } else {
        data = PaneExpansionStateData(currentAnchor: initialAnchor)
        store.data[key] = data
    }
    let state = remember(file: file, line: line, column: column &+ 1) { PaneExpansionState(data) }
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    let fling = remember(file: file, line: line, column: column &+ 2) { MainActor.assumeIsolated { ScrollableDefaults.flingBehavior() } }
    state.consumeDragDelta = consumeDragDelta ?? { $0 }
    state.scope = scope
    state.restore(data: data, anchors: anchors, anchoringAnimationSpec: anchoringAnimationSpec, flingBehavior: flingBehavior ?? fling,
                  initialAnchorForCurrentAnchors: initialAnchor)
    return state
}

func rememberDefaultPaneExpansionState(keyProvider: () -> PaneExpansionStateKeyProvider, mutable: Bool) -> PaneExpansionState {
    if mutable { return rememberPaneExpansionState(keyProvider()) }
    return remember { PaneExpansionState() }          // never moves
}

final class PaneExpansionStateData {
    let firstPaneWidthState: MutableState<CGFloat>
    let firstPaneProportionState: MutableState<Float>
    let currentDraggingOffsetState: MutableState<CGFloat>
    let currentAnchorState: MutableState<PaneExpansionAnchor?>
    init(firstPaneWidth: CGFloat = PaneExpansionState.Unspecified, firstPaneProportion: Float = .nan,
         currentDraggingOffset: CGFloat = PaneExpansionState.Unspecified, currentAnchor: PaneExpansionAnchor? = nil) {
        firstPaneWidthState = mutableStateOf(firstPaneWidth)
        firstPaneProportionState = mutableStateOf(firstPaneProportion)
        currentDraggingOffsetState = mutableStateOf(currentDraggingOffset)
        currentAnchorState = mutableStateOf(currentAnchor)
    }
}

public final class PaneExpansionState: DraggableState {
    public static let Unspecified: CGFloat = -1
    #if os(Android) || os(Linux)
    /// 200 pixels a second, in dp.
    private static var AnchoringVelocityThreshold: CGFloat { 200 / PixelGrid.scale }
    /// Cut off to whole pixels, as `toInt()` does.
    private static func wholePixels(_ v: CGFloat) -> CGFloat { (v * PixelGrid.scale).rounded(.towardZero) / PixelGrid.scale }
    #else
    private static let AnchoringVelocityThreshold: CGFloat = 200
    #endif
    #if os(Android) || os(Linux)
    // Compose animates whole pixels: a threshold of one, here in dp.
    public static var DefaultAnchoringAnimationSpec: AnimationSpec { .spring(dampingRatio: 0.8, stiffness: 380, visibilityThreshold: Float(1 / PixelGrid.scale)) }
    #else
    public static let DefaultAnchoringAnimationSpec = AnimationSpec.spring(dampingRatio: 0.8, stiffness: 380, visibilityThreshold: 1)
    #endif

    private let dataState: MutableState<PaneExpansionStateData>
    private var data: PaneExpansionStateData { dataState.value }
    var consumeDragDelta: (CGFloat) -> CGFloat = { $0 }
    weak var scope: TaskScope?
    private let dragging = mutableStateOf(false), settling = mutableStateOf(false)
    private let maxWidth = mutableStateOf(PaneExpansionState.Unspecified)
    private let anchorsState = mutableStateOf([PaneExpansionAnchor]())
    /// The handle's place as measured, so writing it doesn't recompose anyone.
    private(set) var currentMeasuredDraggingOffset = PaneExpansionState.Unspecified
    private(set) var measuredAnchorPositions: [(position: CGFloat, index: Int)] = []
    private var anchoringAnimationSpec = PaneExpansionState.DefaultAnchoringAnimationSpec
    private var flingBehavior: FlingBehavior?
    private var measuredLayoutDirection: LayoutDirection?

    init(_ data: PaneExpansionStateData = PaneExpansionStateData()) { dataState = mutableStateOf(data) }

    private var anchors: [PaneExpansionAnchor] { anchorsState.value }
    var maxExpansionWidth: CGFloat { maxWidth.value }
    var isDragging: Bool {
        get { dragging.value }
        set { if dragging.untrackedValue != newValue { dragging.value = newValue } }
    }
    private(set) var isSettling: Bool {
        get { settling.value }
        set { if settling.untrackedValue != newValue { settling.value = newValue } }
    }
    var isDraggingOrSettling: Bool { isDragging || isSettling }

    var firstPaneWidth: CGFloat {
        let width = data.firstPaneWidthState.value
        if maxExpansionWidth == Self.Unspecified || width == Self.Unspecified { return Self.Unspecified }
        return min(max(width, 0), maxExpansionWidth)
    }
    var firstPaneProportion: Float { data.firstPaneProportionState.value }
    var currentDraggingOffset: CGFloat { data.currentDraggingOffsetState.value }

    private func setDraggingOffset(_ value: CGFloat) {
        let coerced = min(max(value, 0), max(maxExpansionWidth, 0))
        if coerced == data.currentDraggingOffsetState.untrackedValue { return }
        data.currentDraggingOffsetState.value = coerced
        currentMeasuredDraggingOffset = coerced
    }

    public private(set) var currentAnchor: PaneExpansionAnchor? {
        get { data.currentAnchorState.value }
        set { if data.currentAnchorState.untrackedValue != newValue { data.currentAnchorState.value = newValue } }
    }

    var nextAnchor: PaneExpansionAnchor? {
        if maxExpansionWidth == Self.Unspecified || anchors.isEmpty { return nil }
        let current = currentDraggingOffset == Self.Unspecified ? currentMeasuredDraggingOffset : currentDraggingOffset
        for anchor in measuredAnchorPositions where current < anchor.position { return anchors[anchor.index] }
        return anchors[0]
    }

    public func dispatchRawDelta(_ delta: CGFloat) {
        if refused { return }
        let remaining = consumeDragDelta(delta)
        if currentMeasuredDraggingOffset == Self.Unspecified { return }
        #if os(Android) || os(Linux)
        setDraggingOffset(Self.wholePixels(currentMeasuredDraggingOffset + remaining))
        #else
        setDraggingOffset(currentMeasuredDraggingOffset + remaining)
        #endif
    }

    public func isUnspecified() -> Bool {
        firstPaneWidth == Self.Unspecified && firstPaneProportion.isNaN && currentDraggingOffset == Self.Unspecified
    }

    public func setFirstPaneWidth(_ firstPaneWidth: CGFloat) {
        data.firstPaneProportionState.value = .nan
        data.currentDraggingOffsetState.value = Self.Unspecified
        data.firstPaneWidthState.value = firstPaneWidth
        currentAnchor = nil
    }

    public func setFirstPaneProportion(_ firstPaneProportion: Float) {
        precondition(firstPaneProportion >= 0 && firstPaneProportion <= 1, "Proportion value needs to be in [0, 1]")
        data.firstPaneWidthState.value = Self.Unspecified
        data.currentDraggingOffsetState.value = Self.Unspecified
        data.firstPaneProportionState.value = firstPaneProportion
        currentAnchor = nil
    }

    public func clear() {
        data.firstPaneWidthState.value = Self.Unspecified
        data.firstPaneProportionState.value = .nan
        data.currentDraggingOffsetState.value = Self.Unspecified
    }

    @MainActor public func animateTo(_ anchor: PaneExpansionAnchor, initialVelocity: CGFloat = 0) async {
        precondition(anchors.contains(anchor), "The provided \(anchor) is not in the anchor list!")
        currentAnchor = anchor
        guard let direction = measuredLayoutDirection else { return }
        await animateToInternal(anchor.positionIn(maxExpansionWidth, direction), initialVelocity)
    }

    func restore(data: PaneExpansionStateData, anchors: [PaneExpansionAnchor], anchoringAnimationSpec: AnimationSpec,
                 flingBehavior: FlingBehavior, initialAnchorForCurrentAnchors: PaneExpansionAnchor?) {
        self.flingBehavior = flingBehavior
        // As Compose's effect, only when the key, the anchors or the spec change: a width or proportion that was set stays without an anchor.
        guard !restored || dataState.untrackedValue !== data || anchorsState.untrackedValue != anchors || self.anchoringAnimationSpec != anchoringAnimationSpec else { return }
        restored = true
        // What still moves the handle belongs to the old ones.
        dragMutex.end(dragMutex.take(.preventUserInput))
        dragTurn = nil
        isDragging = false; isSettling = false
        if dataState.untrackedValue !== data { dataState.value = data }
        if anchorsState.untrackedValue != anchors {
            anchorsState.value = anchors
            measuredAnchorPositions = []
            if let direction = measuredLayoutDirection { measuredAnchorPositions = positions(anchors, maxWidth.untrackedValue, direction) }
        }
        if let current = data.currentAnchorState.untrackedValue, anchors.contains(current) {} else {
            currentAnchor = initialAnchorForCurrentAnchors
        }
        self.anchoringAnimationSpec = anchoringAnimationSpec
    }
    private var restored = false

    private func positions(_ anchors: [PaneExpansionAnchor], _ width: CGFloat, _ direction: LayoutDirection) -> [(position: CGFloat, index: Int)] {
        anchors.enumerated().map { (position: $1.positionIn(width, direction), index: $0) }.sorted { $0.position < $1.position }
    }

    func onMeasured(_ measuredWidth: CGFloat, _ layoutDirection: LayoutDirection) {
        if measuredWidth == maxWidth.untrackedValue && measuredLayoutDirection == layoutDirection { return }
        maxWidth.value = measuredWidth
        measuredLayoutDirection = layoutDirection
        measuredAnchorPositions = positions(anchorsState.untrackedValue, measuredWidth, layoutDirection)
        if !dragging.untrackedValue && !settling.untrackedValue, let anchor = data.currentAnchorState.untrackedValue {
            setDraggingOffset(anchor.positionIn(measuredWidth, layoutDirection))
        } else if data.currentDraggingOffsetState.untrackedValue != Self.Unspecified {
            setDraggingOffset(data.currentDraggingOffsetState.untrackedValue)          // to hold it inside again
        }
    }

    func onExpansionOffsetMeasured(_ measuredOffset: CGFloat) { currentMeasuredDraggingOffset = measuredOffset }

    private let dragMutex = MutatorMutex()
    private var dragTurn: MutatorMutex.Turn?, refused = false
    /// While the handle settles it can't be grabbed (settling has the priority PreventUserInput).
    func onDragStarted() {
        dragTurn = dragMutex.take(.userInput)
        refused = dragTurn == nil
        isDragging = !refused
    }
    func onDragStopped(_ velocity: CGFloat) {
        if refused { refused = false; return }
        guard let turn = dragTurn, !turn.isOver else { dragTurn = nil; return }     // taken away by `restore`
        dragMutex.end(turn); dragTurn = nil
        isDragging = false
        guard !measuredAnchorPositions.isEmpty else { return }
        isSettling = true
        scope?.launch { [weak self] in await self?.settleToAnchorIfNeeded(velocity) }
    }

    @MainActor func settleToAnchorIfNeeded(_ velocity: CGFloat) async {
        if measuredAnchorPositions.isEmpty { return }
        await dragMutex.mutate(.preventUserInput) { [self] in await settle(velocity) }
    }
    @MainActor private func settle(_ velocity: CGFloat) async {
        isSettling = true
        defer { if !Task.isCancelled { isSettling = false } }
        let scrollScope = ExpansionScrollScope(self)
        let leftVelocity = await flingBehavior?.performFling(scrollScope, initialVelocity: velocity, clock: FrameClock.current) ?? velocity
        if Task.isCancelled || isDragging { return }
        let anchor = getPositionOfTheClosestAnchor(currentMeasuredDraggingOffset, leftVelocity)
        currentAnchor = anchors[anchor.index]
        await animateToInternal(anchor.position, leftVelocity)
    }

    private var animation = 0
    @MainActor private func animateToInternal(_ offset: CGFloat, _ initialVelocity: CGFloat) async {
        isSettling = true
        animation &+= 1
        let mine = data, turn = animation
        await animate(initialValue: Float(currentMeasuredDraggingOffset), targetValue: Float(offset), initialVelocity: Float(initialVelocity),
                      animationSpec: anchoringAnimationSpec) { value, _ in
            #if os(Android) || os(Linux)
            let at = Self.wholePixels(CGFloat(value))
            #else
            let at = CGFloat(value).rounded()
            #endif
            if !isDragging, data === mine, !Task.isCancelled { setDraggingOffset(at) }
        }
        // As Compose's `finally`: cancelled or not, the latest animation ends on its target.
        if turn != animation || data !== mine { return }
        if !isDragging { setDraggingOffset(offset) }
        isSettling = false
    }

    /// The nearest anchor, or the next one in the direction of a fast enough fling.
    func getPositionOfTheClosestAnchor(_ currentPosition: CGFloat, _ velocity: CGFloat) -> (position: CGFloat, index: Int) {
        let width = maxExpansionWidth
        func distance(_ position: CGFloat) -> CGFloat {
            if velocity >= Self.AnchoringVelocityThreshold { let d = position - currentPosition; return d < 0 ? width - d : d }
            if velocity <= -Self.AnchoringVelocityThreshold { let d = currentPosition - position; return d < 0 ? width - d : d }
            return abs(currentPosition - position)
        }
        return measuredAnchorPositions.min { distance($0.position) < distance($1.position) }!
    }
}

private final class ExpansionScrollScope: ScrollScope {
    unowned let state: PaneExpansionState
    init(_ state: PaneExpansionState) { self.state = state }
    func scrollBy(_ pixels: CGFloat) -> CGFloat {
        let before = state.currentDraggingOffset
        state.dispatchRawDelta(pixels)
        return state.currentDraggingOffset - before
    }
}

/// A place the drag handle settles on.
public enum PaneExpansionAnchor: Hashable, CustomStringConvertible {
    case proportion(Float)
    case offsetFromStart(Dp)
    case offsetFromEnd(Dp)

    public static func Proportion(_ proportion: Float) -> PaneExpansionAnchor { .proportion(proportion) }
    public enum Offset {
        public static func fromStart(_ offset: Dp) -> PaneExpansionAnchor {
            precondition(offset >= 0, "Offset must larger than or equal to 0 dp.")
            return .offsetFromStart(offset)
        }
        public static func fromEnd(_ offset: Dp) -> PaneExpansionAnchor {
            precondition(offset >= 0, "Offset must larger than or equal to 0 dp.")
            return .offsetFromEnd(offset)
        }
    }

    var type: Int { switch self { case .proportion: return 1; case .offsetFromStart: return 2; case .offsetFromEnd: return 3 } }
    var savedValue: Double {
        switch self { case .proportion(let p): return Double(p); case .offsetFromStart(let o), .offsetFromEnd(let o): return Double(o) }
    }

    func positionIn(_ totalSize: CGFloat) -> CGFloat {
        switch self {
        #if os(Android) || os(Linux)
        case .proportion(let p): return min(max(PixelGrid.round(totalSize * CGFloat(p)), 0), totalSize)
        case .offsetFromStart(let o): return PixelGrid.round(o)
        case .offsetFromEnd(let o): return totalSize - PixelGrid.round(o)
        #else
        case .proportion(let p): return min(max((totalSize * CGFloat(p)).rounded(), 0), totalSize)
        case .offsetFromStart(let o): return o
        case .offsetFromEnd(let o): return totalSize - o
        #endif
        }
    }
    func positionIn(_ totalSize: CGFloat, _ layoutDirection: LayoutDirection) -> CGFloat {
        layoutDirection == .rtl ? totalSize - positionIn(totalSize) : positionIn(totalSize)
    }

    public var description: String {
        switch self {
        case .proportion(let p): return "PaneExpansionAnchor(Proportion = \(p))"
        case .offsetFromStart(let o), .offsetFromEnd(let o): return "PaneExpansionAnchor(Offset = \(o))"
        }
    }

    /// What accessibility services call it.
    var label: String {
        switch self {
        case .proportion(let p): return formatString(composeString("m3_adaptive_default_pane_expansion_proportion_anchor_description", "%1$d percent"), Int(p * 100))
        case .offsetFromStart(let o): return formatString(composeString("m3_adaptive_default_pane_expansion_start_offset_anchor_description", "%1$d DP from the start"), Int(o))
        case .offsetFromEnd(let o): return formatString(composeString("m3_adaptive_default_pane_expansion_end_offset_anchor_description", "%1$d DP from the end"), Int(o))
        }
    }
}
#endif
