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
// Modified for SwiftMultiplatform: translated to Swift; bounds are in dp. There is no lookahead pass: the measure pass works out each pane's target bounds and places it on the way there. ThreePaneScaffoldOverride is here too.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

func ThreePaneScaffold(modifier: Modifier, scaffoldDirective: PaneScaffoldDirective, scaffoldValue: ThreePaneScaffoldValue,
                       paneOrder: ThreePaneScaffoldHorizontalOrder, secondaryPane: @escaping (ThreePaneScaffoldPaneScope) -> Void,
                       tertiaryPane: ((ThreePaneScaffoldPaneScope) -> Void)?, paneExpansionState: PaneExpansionState?,
                       paneExpansionDragHandle: ((ThreePaneScaffoldScope, PaneExpansionState) -> Void)?,
                       primaryPane: @escaping (ThreePaneScaffoldPaneScope) -> Void,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let scaffoldState = remember { MutableThreePaneScaffoldState(scaffoldValue) }
    // By the value's own `==`: a new scrim or drag state counts, though the panes read the same.
    let seen = remember { SeenScaffoldValue(scaffoldValue) }
    if seen.value != scaffoldValue { seen.value = scaffoldValue; seen.version &+= 1 }
    LaunchedEffect(AnyHashable(seen.version)) { _ in await scaffoldState.animateTo(scaffoldValue) }
    ThreePaneScaffold(modifier: modifier, scaffoldDirective: scaffoldDirective, scaffoldState: scaffoldState, paneOrder: paneOrder,
                      secondaryPane: secondaryPane, tertiaryPane: tertiaryPane, paneExpansionState: paneExpansionState,
                      paneExpansionDragHandle: paneExpansionDragHandle, primaryPane: primaryPane, file: file, line: line, column: column)
}

private final class SeenScaffoldValue {
    var value: ThreePaneScaffoldValue
    var version = 0
    init(_ value: ThreePaneScaffoldValue) { self.value = value }
}

func ThreePaneScaffold(modifier: Modifier, scaffoldDirective: PaneScaffoldDirective, scaffoldState: any ThreePaneScaffoldState,
                       paneOrder: ThreePaneScaffoldHorizontalOrder, secondaryPane: @escaping (ThreePaneScaffoldPaneScope) -> Void,
                       tertiaryPane: ((ThreePaneScaffoldPaneScope) -> Void)?, paneExpansionState: PaneExpansionState?,
                       paneExpansionDragHandle: ((ThreePaneScaffoldScope, PaneExpansionState) -> Void)?,
                       primaryPane: @escaping (ThreePaneScaffoldPaneScope) -> Void,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let expansionState = paneExpansionState
        ?? rememberDefaultPaneExpansionState(keyProvider: { scaffoldState.targetState }, mutable: paneExpansionDragHandle != nil)
    let layoutDirection = LocalLayoutDirection.current
    let ltrPaneOrder = paneOrder.toLtrOrder(layoutDirection)
    let paneMotions = scaffoldState.calculateThreePaneMotion(ltrPaneOrder)

    let shared = remember { ThreePaneScaffoldScopeShared() }
    shared.state = scaffoldState
    shared.saveableStateHolder = rememberSaveableStateHolder()
    let motionDataProvider = shared.motionDataProvider
    motionDataProvider.scaffoldState = scaffoldState
    motionDataProvider.update(paneMotions, ltrPaneOrder)
    shared.transition = rememberTransition(scaffoldState.transitionState, label: "ThreePaneScaffoldState")
    let scaffoldScope = remember { ThreePaneScaffoldScope(shared) }
    let scaffoldValue = scaffoldState.targetState

    let pane = { (role: ThreePaneScaffoldRole, content: @escaping (ThreePaneScaffoldPaneScope) -> Void) -> () -> Void in
        { content(rememberThreePaneScaffoldPaneScope(role, scaffoldScope, paneMotions[role], scaffoldValue.isInteractable(role))) }
    }
    LocalThreePaneScaffoldOverride.current.ThreePaneScaffold(ThreePaneScaffoldOverrideScope(
        modifier: modifier, scaffoldDirective: scaffoldDirective, scaffoldState: scaffoldState, paneOrder: paneOrder,
        primaryPane: pane(.Primary, primaryPane), secondaryPane: pane(.Secondary, secondaryPane),
        tertiaryPane: tertiaryPane.map { pane(.Tertiary, $0) }, paneExpansionState: expansionState,
        paneExpansionDragHandle: paneExpansionDragHandle.map { handle in { handle(scaffoldScope, $0) } },
        motionDataProvider: motionDataProvider))

    if scaffoldDirective.shouldAutoFocusCurrentDestination {
        let destination = scaffoldValue.currentDestination
        LaunchedEffect(AnyHashable(destination?.rawValue ?? -1)) { _ in
            if let destination { shared.focusRequesters[destination]?.requestFocus() }
        }
    }
}

/// Replaces how a three pane scaffold lays its slots out, for those below `LocalThreePaneScaffoldOverride`.
public protocol ThreePaneScaffoldOverride {
    func ThreePaneScaffold(_ scope: ThreePaneScaffoldOverrideScope)
}

/// What a `ThreePaneScaffoldOverride` is given.
public struct ThreePaneScaffoldOverrideScope {
    public let modifier: Modifier
    public let scaffoldDirective: PaneScaffoldDirective
    public let scaffoldState: any ThreePaneScaffoldState
    public let paneOrder: ThreePaneScaffoldHorizontalOrder
    public let primaryPane: () -> Void
    public let secondaryPane: () -> Void
    public let tertiaryPane: (() -> Void)?
    public let paneExpansionState: PaneExpansionState
    public let paneExpansionDragHandle: ((PaneExpansionState) -> Void)?
    let motionDataProvider: ThreePaneScaffoldMotionDataProvider
}

public let LocalThreePaneScaffoldOverride = compositionLocalOf { DefaultThreePaneScaffoldOverride() as any ThreePaneScaffoldOverride }

private struct DefaultThreePaneScaffoldOverride: ThreePaneScaffoldOverride {
    func ThreePaneScaffold(_ scope: ThreePaneScaffoldOverrideScope) {
        let ltrPaneOrder = scope.paneOrder.toLtrOrder(LocalLayoutDirection.current)
        let scaffoldState = scope.scaffoldState, scaffoldValue = scope.scaffoldState.targetState
        let scaffoldDirective = scope.scaffoldDirective, expansionState = scope.paneExpansionState
        let motionDataProvider = scope.motionDataProvider

        CollectPredictiveBackScale(scaffoldState, motionDataProvider.predictiveBackScaleState)

        let measureState = remember { ThreePaneScaffoldMeasureState() }
        let scaleState = motionDataProvider.predictiveBackScaleState
        Layout(scope.modifier.graphicsLayer { layer in
                   let scale = CGFloat(scaleState.scale)
                   layer.scaleX = scale; layer.scaleY = scale
               },
               contents: [
                   scope.primaryPane,
                   scope.secondaryPane,
                   scope.tertiaryPane ?? {},
                   { scope.paneExpansionDragHandle?(expansionState) },
                   // A default scrim when no AnimatedPane is being used. Compose looks at the first role only.
                   { scaffoldValue.primary.scrim?() },
               ]) { scope, measurables, constraints in
            let size = CGSize(width: constraints.maxWidth, height: constraints.maxHeight)
            // Read while measuring, so every step of a transition and of a resize measures again.
            let fraction: Float = scaffoldState.currentState != scaffoldState.targetState ? scaffoldState.progressFraction : 1
            _ = [scaffoldValue.primary, scaffoldValue.secondary, scaffoldValue.tertiary].compactMap { $0.dragToResizeState?.size }
            let policy = ThreePaneContentMeasure(directive: scaffoldDirective, value: scaffoldValue, expansion: expansionState,
                                                 order: ltrPaneOrder, motion: motionDataProvider, state: measureState,
                                                 fraction: fraction, layoutDirection: scope.layoutDirection)
            motionDataProvider.scaffoldSize = size
            expansionState.onMeasured(size.width, scope.layoutDirection)
            let dragging = expansionState.currentDraggingOffset, unspecified = expansionState.isUnspecified()
            let firstWidth = expansionState.firstPaneWidth, proportion = expansionState.firstPaneProportion
            let settling = expansionState.isDraggingOrSettling
            return scope.layout(size.width, size.height) { placement in
                policy.place(placement, measurables, size, expansion: (dragging, unspecified, firstWidth, proportion, settling))
            }
        }
    }
}

/// What the measure pass remembers between frames.
final class ThreePaneScaffoldMeasureState {
    var bounds: [ThreePaneScaffoldRole: BoundsTracker] = [:]
    var handle = FadingTracker()
}

private enum ThreePaneScaffoldDefaults {
    static let PrimaryPanePriority = 10, SecondaryPanePriority = 5, TertiaryPanePriority = 1
    static let LevitatedPaneZIndex: CGFloat = 1
    static let MinPaneWidth: Dp = 48, MinPaneHeight: Dp = 48
    static let HiddenPaneZIndexOffset: CGFloat = -0.1
}

private final class PaneMeasurable {
    let measurable: any Measurable
    let priority: Int
    let role: ThreePaneScaffoldRole
    let value: PaneAdaptedValue
    let data: PaneScaffoldParentData
    var measuringWidth: CGFloat
    var measuringHeight: CGFloat
    var zIndex: CGFloat
    var measuredBounds: CGRect?

    init(_ measurable: any Measurable, _ priority: Int, _ role: ThreePaneScaffoldRole, _ value: PaneAdaptedValue,
         _ directive: PaneScaffoldDirective, _ scaffoldSize: CGSize) {
        self.measurable = measurable; self.priority = priority; self.role = role; self.value = value
        let data = measurable.parentData as? PaneScaffoldParentData ?? PaneScaffoldParentData()
        self.data = data
        measuringWidth = !data.preferredWidth.isNaN ? data.preferredWidth
            : data.preferredWidthInProportion.isFinite ? floorPane(scaffoldSize.width * CGFloat(data.preferredWidthInProportion))
            : directive.defaultPanePreferredWidth
        measuringHeight = !data.preferredHeight.isNaN ? data.preferredHeight
            : data.preferredHeightInProportion.isFinite ? floorPane(scaffoldSize.height * CGFloat(data.preferredHeightInProportion))
            : directive.defaultPanePreferredHeight
        zIndex = value.isLevitated ? ThreePaneScaffoldDefaults.LevitatedPaneZIndex : 0
    }

    var measuredAndPlaced: Bool { measuredBounds != nil }
    var measuredWidth: CGFloat { max(measuredBounds?.width ?? 0, 0) }
    var placedPositionX: CGFloat { measuredBounds?.minX ?? 0 }
}

private struct ThreePaneContentMeasure {
    let directive: PaneScaffoldDirective
    let value: ThreePaneScaffoldValue
    let expansion: PaneExpansionState
    let order: ThreePaneScaffoldHorizontalOrder
    let motion: ThreePaneScaffoldMotionDataProvider
    let state: ThreePaneScaffoldMeasureState
    let fraction: Float
    let layoutDirection: LayoutDirection

    func place(_ placement: PlacementScope, _ measurables: [[any Measurable]], _ size: CGSize,
               expansion values: (dragging: CGFloat, unspecified: Bool, firstWidth: CGFloat, proportion: Float, settling: Bool)) {
        let outer = CGRect(origin: .zero, size: size)
        let unspecifiedOffset = PaneExpansionState.Unspecified
        var all: [PaneMeasurable] = []
        order.forEach { role in
            let index = role == .Primary ? 0 : role == .Secondary ? 1 : 2
            guard let measurable = measurables[index].first else { return }
            let priority = role == .Primary ? ThreePaneScaffoldDefaults.PrimaryPanePriority
                : role == .Secondary ? ThreePaneScaffoldDefaults.SecondaryPanePriority : ThreePaneScaffoldDefaults.TertiaryPanePriority
            all.append(PaneMeasurable(measurable, priority, role, value[role], directive, size))
        }
        let expanded = all.filter { $0.value == .Expanded }
        let reflowed = all.filter { $0.value.isReflowed }
        let levitated = all.filter { $0.value.isLevitated }
        let hidden = all.filter { $0.value == .Hidden }

        let verticalSpacerSize = directive.horizontalPartitionSpacerSize
        let horizontalSpacerSize = directive.verticalPartitionSpacerSize

        func partition(_ bounds: CGRect, _ pane: PaneMeasurable) {
            measureAndPlacePanesInPartition(bounds, horizontalSpacerSize, pane, reflowed)
        }
        func ltrb(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat) -> CGRect { CGRect(x: l, y: t, width: r - l, height: b - t) }

        if !values.unspecified && expanded.count == 2 {
            // Pane expansion overrides everything
            if values.dragging != unspecifiedOffset {
                let half = verticalSpacerSize / 2
                if values.dragging <= half {
                    partition(values.settling ? ltrb(values.dragging * 2, 0, outer.maxX, outer.maxY) : outer, expanded[1])
                } else if values.dragging >= outer.width - half {
                    partition(values.settling ? ltrb(0, 0, values.dragging * 2 - outer.maxX, outer.maxY) : outer, expanded[0])
                } else {
                    partition(ltrb(0, 0, values.dragging - half, outer.maxY), expanded[0])
                    partition(ltrb(values.dragging + half, 0, outer.maxX, outer.maxY), expanded[1])
                }
            } else {
                let available = size.width
                if values.firstWidth == 0 || values.proportion == 0 {
                    partition(outer, expanded[1])
                } else if values.firstWidth >= available - verticalSpacerSize || values.proportion >= 1 {
                    partition(outer, expanded[0])
                } else {
                    let firstPaneWidth = values.firstWidth != unspecifiedOffset ? values.firstWidth
                        : floorPane(CGFloat(values.proportion) * (available - verticalSpacerSize))
                    partition(ltrb(0, 0, firstPaneWidth, outer.maxY), expanded[0])
                    partition(ltrb(firstPaneWidth + verticalSpacerSize, 0, outer.maxX, outer.maxY), expanded[1])
                }
            }
        } else if !directive.excludedBounds.isEmpty {
            var partitions: [CGRect] = []
            var actualLeft = outer.minX, actualRight = outer.maxX
            let origin = placement.coordinates?.windowToLocal(.zero) ?? .zero      // hinges are in the window's coordinates
            // Hinge bounds are taken to be sorted from left to right and not to overlap.
            for hinge in directive.excludedBounds {
                let excluded = hinge.offsetBy(dx: origin.x, dy: origin.y)
                if excluded.minX <= actualLeft {
                    actualLeft = max(actualLeft, excluded.maxX)
                } else if excluded.maxX >= actualRight {
                    actualRight = min(excluded.minX, actualRight)
                } else {
                    partitions.append(ltrb(actualLeft, 0, excluded.minX, outer.maxY))
                    actualLeft = max(excluded.maxX, excluded.minX + verticalSpacerSize)
                }
            }
            if actualLeft < actualRight { partitions.append(ltrb(actualLeft, 0, actualRight, outer.maxY)) }
            if partitions.isEmpty {
                // Display nothing
            } else if partitions.count == 1 {
                measureAndPlacePartitionsInBounds(partitions[0], verticalSpacerSize, horizontalSpacerSize, expanded, reflowed)
            } else if partitions.count < expanded.count {
                // Two physical partitions for three panes: two panes go in the larger one.
                if partitions[0].width > partitions[1].width {
                    measureAndPlacePartitionsInBounds(partitions[0], verticalSpacerSize, horizontalSpacerSize, Array(expanded[0..<2]), reflowed)
                    partition(partitions[1], expanded[2])
                } else {
                    partition(partitions[0], expanded[0])
                    measureAndPlacePartitionsInBounds(partitions[1], verticalSpacerSize, horizontalSpacerSize, Array(expanded[1..<3]), reflowed)
                }
            } else {
                for (i, pane) in expanded.enumerated() { partition(partitions[i], pane) }
            }
        } else {
            measureAndPlacePartitionsInBounds(outer, verticalSpacerSize, horizontalSpacerSize, expanded, reflowed)
        }

        // The drag handle.
        var handle: (any Measurable)?
        var handleWidth: CGFloat = 0
        var handleCenter: CGPoint?
        if expanded.count == 2, let measurable = measurables[3].first {
            var offsetX: CGFloat
            if !values.settling || values.dragging == unspecifiedOffset {
                offsetX = getSpacerMiddleOffsetX(expanded[0], expanded[1])
                expansion.onExpansionOffsetMeasured(offsetX)
            } else {
                offsetX = values.dragging
            }
            if offsetX != unspecifiedOffset {
                let margin = verticalSpacerSize / 2
                let clamped = min(max(offsetX, outer.minX + margin), outer.maxX - margin)
                let applied = min(clamped - outer.minX, outer.maxX - clamped)
                // Near an edge the touch target grows, so what can be touched stays the minimum size.
                let minTarget = (measurable.parentData as? PaneScaffoldParentData).map { $0.minTouchTargetSize.isNaN ? 0 : $0.minTouchTargetSize } ?? 0
                handleWidth = applied < minTarget / 2 ? 2 * (minTarget - applied) : minTarget
                handle = measurable
                handleCenter = CGPoint(x: clamped, y: outer.midY)
            }
        } else {
            expansion.onExpansionOffsetMeasured(unspecifiedOffset)
        }

        // Levitated panes.
        for pane in levitated {
            var paneSize = CGSize(width: min(pane.measuringWidth, outer.width), height: min(pane.measuringHeight, outer.height))
            var alignment = Alignment.center
            if case let .levitated(a, _, drag) = pane.value {
                alignment = a
                if let drag {
                    paneSize = CGSize(
                        width: drag.getDraggedWidth(measuringWidth: paneSize.width, defaultMinWidth: ThreePaneScaffoldDefaults.MinPaneWidth, scaffoldWidth: outer.width),
                        height: drag.getDraggedHeight(measuringHeight: paneSize.height, defaultMinHeight: ThreePaneScaffoldDefaults.MinPaneHeight, scaffoldHeight: outer.height))
                }
            }
            pane.measuredBounds = CGRect(origin: alignment.align(paneSize, outer.size, layoutDirection), size: paneSize)
        }

        for pane in expanded + reflowed + levitated { record(pane) }

        // Hidden panes keep the place they had, so the exit animation draws there.
        for pane in hidden {
            if !pane.data.isAnimatedPane { break }      // as Compose: the first other pane ends the loop
            let measured = motion[pane.role]
            pane.measuredBounds = CGRect(origin: measured.targetPosition, size: measured.targetSize)
            pane.zIndex = measured.zIndex + ThreePaneScaffoldDefaults.HiddenPaneZIndexOffset
        }

        for pane in expanded + reflowed { measureAndPlace(pane, outer) }
        if let handle, let center = handleCenter {
            let placeable = handle.measure(Constraints(minW: handleWidth, maxH: outer.height))
            let (at, alpha) = state.handle.place(center, fraction: fraction)
            let x = at.x - placeable.width / 2, y = at.y - placeable.height / 2
            if alpha < 1 { placeable.placeWithLayer(x: x, y: y) { $0.alpha = CGFloat(alpha) } } else { placeable.place(x: x, y: y) }
        }
        // The scrim: a second node of a pane, or the default one.
        if let scrim = measurables[0..<3].first(where: { $0.count > 1 })?[1] ?? measurables[4].first {
            scrim.measure(Constraints.fixed(width: outer.width, height: outer.height)).place(x: 0, y: 0)
        }
        for pane in levitated + hidden { measureAndPlace(pane, outer) }
    }

    private func record(_ pane: PaneMeasurable) {
        let data = motion[pane.role]
        data.zIndex = pane.zIndex
        guard let bounds = pane.measuredBounds else { return }
        if !data.isOriginSizeAndPositionSet {
            data.originSize = data.isTargetSizeAndPositionSet ? data.targetSize : bounds.size
            data.originPosition = data.isTargetSizeAndPositionSet ? data.targetPosition : bounds.origin
            data.isOriginSizeAndPositionSet = true
        }
        data.targetSize = bounds.size
        data.targetPosition = bounds.origin
        data.isTargetSizeAndPositionSet = true
    }

    private func measureAndPlace(_ pane: PaneMeasurable, _ scaffoldBounds: CGRect) {
        if let b = pane.measuredBounds, let margins = pane.data.paneMargins {
            pane.measuredBounds = margins.apply(b, parent: scaffoldBounds.size, layoutDirection, PlacementScope.current)
        }
        var bounds = pane.measuredBounds ?? .zero
        if pane.data.isAnimatedPane && pane.value != .Hidden {
            var tracker = state.bounds[pane.role] ?? BoundsTracker()
            tracker.animationSpec = pane.data.boundsAnimationSpec
            tracker.updateTarget(bounds)
            // Only a pane that keeps showing glides; one that enters is moved by its enter transition.
            let animating = motion[pane.role].motion == .AnimateBounds
            bounds = tracker.updateAndGetCurrentBounds(animating ? fraction : 1)
            state.bounds[pane.role] = tracker
            if animating && fraction != 1 {
                bounds.origin = motion.predictiveBackScaleState.convert(bounds.origin, scaffoldSize: scaffoldBounds.size,
                    isPredictiveBackInProgress: motion.scaffoldState?.isPredictiveBackInProgress == true)
            }
        }
        pane.measurable.measure(Constraints.fixed(width: max(bounds.width, 0), height: max(bounds.height, 0)))
            .place(x: bounds.minX, y: bounds.minY, zIndex: pane.zIndex)
    }

    private func measureAndPlacePartitionsInBounds(_ bounds: CGRect, _ verticalSpacerSize: CGFloat, _ horizontalSpacerSize: CGFloat,
                                                   _ expanded: [PaneMeasurable], _ reflowed: [PaneMeasurable]) {
        if expanded.isEmpty { return }
        let allocatable = bounds.width - CGFloat(expanded.count - 1) * verticalSpacerSize
        let preferred = expanded.reduce(0) { $0 + $1.measuringWidth }
        if allocatable > preferred {
            // What is left goes to the pane with the highest priority.
            expanded.max { $0.priority < $1.priority }!.measuringWidth += allocatable - preferred
        } else if allocatable < preferred {
            let scale = allocatable / preferred
            for pane in expanded { pane.measuringWidth = floorPane(pane.measuringWidth * scale) }
        }
        var x = bounds.minX
        for pane in expanded {
            let width = pane.measuringWidth
            measureAndPlacePanesInPartition(CGRect(x: x, y: bounds.minY, width: width, height: bounds.height), horizontalSpacerSize, pane, reflowed)
            x += width + verticalSpacerSize
        }
    }

    private func measureAndPlacePanesInPartition(_ bounds: CGRect, _ horizontalSpacerSize: CGFloat, _ expanded: PaneMeasurable,
                                                 _ reflowed: [PaneMeasurable]) {
        let under = reflowed.first
        if let under, case let .reflowed(anchor) = under.value, anchor == expanded.role {
            let available = bounds.height - horizontalSpacerSize
            expanded.measuringHeight = max(available - under.measuringHeight, floorPane(available / 2))
            under.measuringHeight = available - expanded.measuringHeight
        } else {
            expanded.measuringHeight = bounds.height
        }
        // As Compose, every partition places the reflowed pane, so the last one wins.
        if let under {
            let top = bounds.minY + expanded.measuringHeight + horizontalSpacerSize
            under.measuredBounds = CGRect(x: bounds.minX, y: top, width: bounds.width, height: max(bounds.maxY - top, 0))
        }
        expanded.measuredBounds = CGRect(x: bounds.minX, y: bounds.minY, width: bounds.width, height: expanded.measuringHeight)
    }

    private func getSpacerMiddleOffsetX(_ left: PaneMeasurable, _ right: PaneMeasurable) -> CGFloat {
        if left.measuredAndPlaced && right.measuredAndPlaced { return (left.placedPositionX + left.measuredWidth + right.placedPositionX) / 2 }
        if left.measuredAndPlaced { return left.placedPositionX + left.measuredWidth }
        if right.measuredAndPlaced { return 0 }
        return PaneExpansionState.Unspecified
    }
}

private func CollectPredictiveBackScale(_ state: any ThreePaneScaffoldState, _ scaleState: PredictiveBackScaleState) {
    LaunchedEffect(AnyHashable(ObjectIdentifier(state))) { _ in
        var previous: Float = 0
        for await value in snapshotFlow({ state.progressFraction }) where value != previous {
            previous = value
            if state.isPredictiveBackInProgress {
                scaleState.scaleAnimatable.snapTo(convertStateProgressToPredictiveBackScale(value))
            } else {
                _ = await scaleState.scaleAnimatable.animateTo(1)
            }
        }
    }
}

/// Compose's `toInt()` of pixels; a whole point on Apple.
private func floorPane(_ v: CGFloat) -> CGFloat {
    #if os(Android) || os(Linux)
    (v * PixelGrid.scale).rounded(.down) / PixelGrid.scale
    #else
    v.rounded(.down)
    #endif
}
#endif
