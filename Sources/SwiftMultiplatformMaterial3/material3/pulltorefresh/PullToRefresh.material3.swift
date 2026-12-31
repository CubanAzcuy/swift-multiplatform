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
// Named .material3 because a Swift module cannot hold two files called PullToRefresh.swift (the other is the iOS one).
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// Content that is refreshed by pulling it down; `onRefresh` should set `isRefreshing` until the work is done.
public func PullToRefreshBox(isRefreshing: Bool, onRefresh: @escaping () -> Void, _ modifier: Modifier = .empty,
                             state: PullToRefreshState? = nil, contentAlignment: Alignment = .topStart, indicator: ((PullToRefreshState, Bool) -> Void)? = nil,
                             enabled: Bool = true, threshold: CGFloat = PullToRefreshDefaults.PositionalThreshold,
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [isRefreshing, SameClosure(f: onRefresh), modifier, state as Any, contentAlignment, SameFunction(indicator), enabled, threshold, SameClosure(f: content)]) {
        let own = rememberPullToRefreshState(file: file, line: line, column: column), state = state ?? own
        Box(modifier.pullToRefresh(isRefreshing: isRefreshing, state: state, enabled: enabled, threshold: threshold,
                                   file: file, line: line, column: column, onRefresh: onRefresh),
            contentAlignment: contentAlignment, file: file, line: line, column: column) {
            content()
            // A custom indicator places itself in the box.
            if let indicator { indicator(state, isRefreshing) }
            else { PullToRefreshDefaults.Indicator(state, isRefreshing: isRefreshing, modifier: Modifier.empty.align(.topCenter)) }
        }
    }
}

public extension Modifier {
    __consuming func pullToRefresh(isRefreshing: Bool, state: PullToRefreshState, enabled: Bool = true, threshold: CGFloat = PullToRefreshDefaults.PositionalThreshold,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, onRefresh: @escaping () -> Void) -> Modifier {
        let node = remember(file: file, line: line, column: column) { PullToRefreshModifierNode(state, isRefreshing: isRefreshing, threshold: threshold) }
        node.onRefresh = onRefresh; node.enabled = enabled; node.state = state; node.threshold = threshold
        LaunchedEffect(isRefreshing, file: file, line: line, column: column) { _ in await node.update(isRefreshing) }
        return nestedScroll(node)
    }
}

final class PullToRefreshModifierNode: NestedScrollConnection {
    var onRefresh: () -> Void = {}, enabled = true, state: PullToRefreshState, threshold: CGFloat
    private var isRefreshing: Bool
    private var verticalOffset: CGFloat = 0, distancePulled: CGFloat = 0
    private var adjustedDistancePulled: CGFloat { distancePulled * DragMultiplier }

    init(_ state: PullToRefreshState, isRefreshing: Bool, threshold: CGFloat) {
        self.state = state; self.isRefreshing = isRefreshing; self.threshold = threshold
        MainActor.assumeIsolated { state.anim.snapTo(isRefreshing ? 1 : 0) }
        if isRefreshing { verticalOffset = threshold }
    }

    func onPreScroll(_ available: CGPoint, source: NestedScrollSource) -> CGPoint {
        guard !state.isAnimating, enabled, source == .UserInput, available.y < 0 else { return .zero }      // swiping up
        return consumeAvailableOffset(available)
    }

    func onPostScroll(consumed: CGPoint, available: CGPoint, source: NestedScrollSource) -> CGPoint {
        guard !state.isAnimating, enabled, source == .UserInput else { return .zero }                       // swiping down
        let used = consumeAvailableOffset(available)
        MainActor.assumeIsolated { state.anim.snapTo(Float(verticalOffset / threshold)) }
        return used
    }

    @MainActor func onPreFling(_ available: Velocity) async -> Velocity { Velocity(0, await onRelease(available.y)) }

    @MainActor func update(_ refreshing: Bool) async {
        guard refreshing != isRefreshing else { return }
        isRefreshing = refreshing
        if refreshing {
            await state.animateToThreshold()
            distancePulled = threshold; verticalOffset = threshold
        } else { await animateToHidden() }
    }

    private func consumeAvailableOffset(_ available: CGPoint) -> CGPoint {
        guard !isRefreshing else { return .zero }
        let new = max(0, distancePulled + available.y), used = new - distancePulled
        distancePulled = new
        verticalOffset = calculateVerticalOffset()
        return CGPoint(x: 0, y: used)
    }

    @MainActor private func onRelease(_ velocity: CGFloat) async -> CGFloat {
        if isRefreshing { return 0 }
        if adjustedDistancePulled > threshold { onRefresh() }
        // A fling that didn't pull the indicator, or goes up, belongs to the list; otherwise it is all used here.
        let consumed = distancePulled == 0 || velocity < 0 ? 0 : velocity
        await animateToHidden()
        return consumed
    }

    private func calculateVerticalOffset() -> CGFloat {
        if adjustedDistancePulled <= threshold { return adjustedDistancePulled }
        // Past the threshold it gives way less and less, up to twice as far.
        let tension = min(max(abs(adjustedDistancePulled / threshold) - 1, 0), 2)
        return threshold + threshold * (tension - tension * tension / 4)
    }

    @MainActor private func animateToHidden() async {
        await state.animateToHidden()
        distancePulled = 0; verticalOffset = 0
    }
}

public enum PullToRefreshDefaults {
    public static let PositionalThreshold: CGFloat = 80
    public static let IndicatorMaxDistance = PositionalThreshold
    public static let Elevation: CGFloat = 3            // ElevationTokens.Level2
    public static let LoadingIndicatorElevation = ElevationTokens.level0
    public static var loadingIndicatorContainerColor: Color { LoadingIndicatorDefaults.containedContainerColor }
    public static var loadingIndicatorColor: Color { LoadingIndicatorDefaults.containedIndicatorColor }
    public static let indicatorShape = Shape.circle
    public static var indicatorContainerColor: Color { LocalMaterialColorScheme.current.surfaceContainerHigh }
    public static var indicatorColor: Color { LocalMaterialColorScheme.current.onSurfaceVariant }

    /// The round container that comes down from the top edge.
    public static func IndicatorBox(_ state: PullToRefreshState, isRefreshing: Bool, modifier: Modifier = .empty, maxDistance: CGFloat = IndicatorMaxDistance,
                                    shape: Shape = indicatorShape, containerColor: Color? = nil, elevation: CGFloat = Elevation,
                                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
        restartable(siteKey(file, line, column), [state, isRefreshing, modifier, maxDistance, shape, containerColor as Any, elevation, SameClosure(f: content)]) {
            // The caller's modifier may make it bigger; it starts just above the edge whatever its height.
            let height = remember(file: file, line: line, column: column) { Ref(SpinnerContainerSize) }
            var m = modifier.size(SpinnerContainerSize)
                .drawWithContent(file: file, line: line, column: column) { d in d.clipRect(left: -10_000, top: 0, right: 10_000, bottom: 10_000) { d.drawContent() } }
                .onSizeChanged(file: file, line: line, column: column) { height.value = $0.height }
                .graphicsLayer { g in
                    g.translationY = CGFloat(state.distanceFraction) * maxDistance - height.value
                    g.shadowElevation = state.distanceFraction > 0 || isRefreshing ? elevation : 0
                    g.shape = shape; g.clip = true
                }
            if let containerColor { m = m.background(containerColor, shape: shape) }
            Box(m, contentAlignment: .center, file: file, line: line, column: column) { content() }
        }
    }

    /// The loading indicator that changes shape, in place of the arrow and the circle.
    public static func LoadingIndicator(_ state: PullToRefreshState, isRefreshing: Bool, modifier: Modifier = .empty, containerColor: Color? = nil,
                                        color: Color? = nil, elevation: CGFloat = LoadingIndicatorElevation, maxDistance: CGFloat = IndicatorMaxDistance,
                                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [state, isRefreshing, modifier, containerColor as Any, color as Any, elevation, maxDistance]) {
            let container = containerColor ?? loadingIndicatorContainerColor, ink = color ?? loadingIndicatorColor
            let width = LoadingIndicatorDefaults.ContainerWidth, high = LoadingIndicatorDefaults.ContainerHeight
            IndicatorBox(state, isRefreshing: isRefreshing, modifier: modifier.size(width, high), maxDistance: maxDistance, containerColor: container, elevation: elevation,
                         file: file, line: line, column: column) {
                Crossfade(isRefreshing, animationSpec: MotionSchemeKeyTokens.defaultEffects) { refreshing in
                    if refreshing {
                        ContainedLoadingIndicator(modifier: Modifier.empty.requiredSize(width, high), containerColor: container, indicatorColor: ink)
                    } else {
                        // Past the threshold the whole indicator goes on turning, until it starts to refresh.
                        ContainedLoadingIndicator(progress: { state.distanceFraction }, modifier: Modifier.empty.requiredSize(width, high).drawWithContent { d in
                            let p = CGFloat(state.distanceFraction)
                            if p > 1 { d.rotate(-(p - 1) * 180) { d.drawContent() } } else { d.drawContent() }
                        }, containerColor: container, indicatorColor: ink)
                    }
                }
            }
        }
    }

    public static func Indicator(_ state: PullToRefreshState, isRefreshing: Bool, modifier: Modifier = .empty, containerColor: Color? = nil,
                                 color: Color? = nil, maxDistance: CGFloat = IndicatorMaxDistance, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [state, isRefreshing, modifier, containerColor as Any, color as Any, maxDistance]) {
            let color = color ?? indicatorColor
            IndicatorBox(state, isRefreshing: isRefreshing, modifier: modifier, maxDistance: maxDistance, containerColor: containerColor ?? indicatorContainerColor) {
                Crossfade(isRefreshing, animationSpec: MotionSchemeKeyTokens.defaultEffects) { refreshing in
                    if refreshing { CircularProgressIndicator(modifier: Modifier.empty.size(SpinnerSize), color: color, strokeWidth: StrokeWidth) }
                    else { CircularArrowProgressIndicator({ state.distanceFraction }, color) }
                }
            }
        }
    }
}

/// How far the indicator is out: 0 hidden, 1 at the threshold, more beyond it.
public final class PullToRefreshState {
    let anim: Animatable<Float>
    init(_ value: Float = 0, clock: FrameClock?) { anim = Animatable(value, converter: .float, clock: clock) }
    public convenience init() { self.init(clock: Composer.current?.composition.recomposer?.frameClock) }
    public var distanceFraction: Float { anim.value }
    public var isAnimating: Bool { anim.isRunning }
    @MainActor public func animateToThreshold() async { _ = await anim.animateTo(1) }
    @MainActor public func animateToHidden() async { _ = await anim.animateTo(0) }
    @MainActor public func snapTo(_ value: Float) { anim.snapTo(value) }
}

public func rememberPullToRefreshState(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> PullToRefreshState {
    let clock = Composer.current?.composition.recomposer?.frameClock
    return rememberSaveable(saver: Saver<PullToRefreshState, Float>(save: { $0.anim.value }, restore: { PullToRefreshState($0, clock: clock) }),
                            file: file, line: line, column: column) { PullToRefreshState(clock: clock) }
}

@Composable
private func CircularArrowProgressIndicator(_ progress: @escaping () -> Float, _ color: Color) {
    let past = remember { derivedStateOf { progress() >= 1 } }
    let alpha = animateFloatState(past.value ? 1 : 0.3, animationSpec: MotionSchemeKeyTokens.defaultEffects)
    Canvas(Modifier.empty.clearAndSetSemantics { s in
        if progress() > 0 { s.progressBarRangeInfo = ProgressBarRangeInfo(progress()) }
    }.size(SpinnerSize)) { d in
        let v = ArrowValues(CGFloat(progress())), alpha = CGFloat(alpha.value), radius = ArcRadius + StrokeWidth / 2
        let center = CGPoint(x: d.size.width / 2, y: d.size.height / 2)
        d.rotate(v.rotation) {
            d.drawArc(color.copy(alpha: color.a * Float(alpha)), startAngle: v.startAngle, sweepAngle: v.endAngle - v.startAngle, useCenter: false,
                      topLeft: CGPoint(x: center.x - radius, y: center.y - radius), size: CGSize(width: radius * 2, height: radius * 2),
                      style: Stroke(width: StrokeWidth, cap: .butt))
            let inset = ArrowWidth * v.scale / 2, x = radius + center.x - inset, y = center.y - StrokeWidth
            let arrow = Path()
            arrow.moveTo(x, y); arrow.lineTo(x + inset, y + ArrowHeight * v.scale); arrow.lineTo(x + ArrowWidth * v.scale, y)
            d.rotate(v.endAngle - StrokeWidth * PixelGrid.scale) { d.drawPath(arrow, color: color, alpha: alpha, style: Stroke(width: StrokeWidth)) }
        }
    }
}

private struct ArrowValues {
    var rotation: CGFloat, startAngle: CGFloat, endAngle: CGFloat, scale: CGFloat
    init(_ progress: CGFloat) {
        // The first 40% shows nothing; the rest is spread over the full range.
        let adjusted = max(min(1, progress) - 0.4, 0) * 5 / 3
        let linear = min(max(abs(progress) - 1, 0), 2), tension = linear - linear * linear / 4
        // SwipeRefreshLayout's numbers.
        rotation = (-0.25 + 0.4 * adjusted + tension) * 0.5
        startAngle = rotation * 360
        endAngle = (rotation + adjusted * 0.8) * 360
        scale = min(1, adjusted)
    }
}

private let StrokeWidth: CGFloat = 2.5
private let ArcRadius: CGFloat = 5.5
private let SpinnerSize: CGFloat = 16
private let SpinnerContainerSize: CGFloat = 40
private let ArrowWidth: CGFloat = 10
private let ArrowHeight: CGFloat = 5
private let DragMultiplier: CGFloat = 0.5
#endif
