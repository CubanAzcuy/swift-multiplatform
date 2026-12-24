/*
 * Copyright 2020 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime

// Compose for desktop's Scrollbar.skiko.kt and v2/Scrollbar.skiko.kt: a bar of its own beside or over what scrolls. It is there while there is
// something to scroll, its thumb can be dragged, and a press beside the thumb scrolls by pages. In points. The old adapters are left out.
// Other than in Compose the bar of a lazy list knows the sizes of all lines it has shown (LineLengths), not only the mean of the visible ones.

/// How to scroll something and how to show a bar for it. Any unit will do.
public protocol ScrollbarAdapter: AnyObject {
    /// How far the content is scrolled.
    var scrollOffset: Double { get }
    var contentSize: Double { get }
    var viewportSize: Double { get }
    /// Jumps there; values outside the range are brought into it.
    func scrollTo(_ scrollOffset: Double)
}

public extension ScrollbarAdapter {
    var maxScrollOffset: Double { max(contentSize - viewportSize, 0) }
}

final class ScrollableScrollbarAdapter: ScrollbarAdapter {
    private let state: ScrollState
    init(_ state: ScrollState) { self.state = state }
    var scrollOffset: Double { Double(state.value) }
    var viewportSize: Double { _ = state.sizeChanges.value; return Double(state.viewportSize) }
    var contentSize: Double { viewportSize + (state.maxValue.isFinite ? Double(state.maxValue) : 0) }
    func scrollTo(_ scrollOffset: Double) {
        state.stopFling()
        state.scrollTo(CGFloat(min(max(scrollOffset, 0), maxScrollOffset)))
    }
}

/// Lists and grids.
final class LazyListScrollbarAdapter: ScrollbarAdapter {
    private let state: LazyListState
    init(_ state: LazyListState) { self.state = state }
    private var extent: (content: CGFloat, position: CGFloat) {
        _ = state.layoutInfo
        return state.extent?() ?? (0, 0)
    }
    /// With what the next layout will scroll: several drags may come before it.
    var scrollOffset: Double { Double(extent.position + state.pendingScroll) }
    var contentSize: Double { Double(extent.content) }
    var viewportSize: Double {
        let info = state.layoutInfo
        return Double(info.orientation == .vertical ? info.viewportSize.height : info.viewportSize.width)
    }
    func scrollTo(_ scrollOffset: Double) {
        let target = min(max(scrollOffset, 0), maxScrollOffset), distance = target - self.scrollOffset
        // Within a viewport scroll, or the content jumps where lines differ in size; farther, don't make all the lines between.
        if abs(distance) <= viewportSize {
            state.stopFling()
            state.scrollBy(CGFloat(state.reverseLayout ? -distance : distance))
        } else if let at = state.itemAt?(CGFloat(target)) {
            state.scrollToItem(at.index, scrollOffset: at.offset)
        }
    }
}

public func rememberScrollbarAdapter(_ scrollState: ScrollState, file: StaticString = #fileID, line: UInt = #line,
                                     column: UInt = #column) -> any ScrollbarAdapter {
    remember(ObjectIdentifier(scrollState), file: file, line: line, column: column) { ScrollableScrollbarAdapter(scrollState) }
}

/// For lists and grids.
public func rememberScrollbarAdapter(_ scrollState: LazyListState, file: StaticString = #fileID, line: UInt = #line,
                                     column: UInt = #column) -> any ScrollbarAdapter {
    remember(ObjectIdentifier(scrollState), file: file, line: line, column: column) { LazyListScrollbarAdapter(scrollState) }
}

public struct ScrollbarStyle: Equatable {
    /// The shortest the thumb gets.
    public var minimalHeight: CGFloat
    public var thickness: CGFloat
    public var shape: Shape
    /// How long the colour takes to change when the pointer comes or goes.
    public var hoverDurationMillis: Int
    public var unhoverColor: Color
    public var hoverColor: Color
    /// The room the bar takes, with the thumb in its middle; it can be dragged by all of it. nil: as thick as the thumb. Not in Compose.
    public var trackThickness: CGFloat?

    public init(minimalHeight: CGFloat, thickness: CGFloat, shape: Shape, hoverDurationMillis: Int, unhoverColor: Color, hoverColor: Color,
                trackThickness: CGFloat? = nil) {
        self.minimalHeight = minimalHeight; self.thickness = thickness; self.shape = shape
        self.hoverDurationMillis = hoverDurationMillis; self.unhoverColor = unhoverColor; self.hoverColor = hoverColor; self.trackThickness = trackThickness
    }
}

public func defaultScrollbarStyle() -> ScrollbarStyle {
    ScrollbarStyle(minimalHeight: 16, thickness: 8, shape: .rounded(4), hoverDurationMillis: 300,
                   unhoverColor: Color(0, 0, 0, 0.12), hoverColor: Color(0, 0, 0, 0.5))
}

public let LocalScrollbarStyle = staticCompositionLocalOf { defaultScrollbarStyle() }

/// A bar for something that scrolls vertically: `VerticalScrollbar(rememberScrollbarAdapter(state), Modifier.align(.centerEnd).fillMaxHeight())`.
/// - Parameter reverseLayout: as the list's, the start is at the bottom.
public func VerticalScrollbar(_ adapter: any ScrollbarAdapter, _ modifier: Modifier = .empty, reverseLayout: Bool = false,
                              style: ScrollbarStyle? = nil, interactionSource: MutableInteractionSource? = nil,
                              file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    key("\(file):\(line):\(column)") {
        Scrollbar(adapter, modifier, reverseLayout: reverseLayout, style: style ?? LocalScrollbarStyle.current, interactionSource, isVertical: true)
    }
}

public func HorizontalScrollbar(_ adapter: any ScrollbarAdapter, _ modifier: Modifier = .empty, reverseLayout: Bool = false,
                                style: ScrollbarStyle? = nil, interactionSource: MutableInteractionSource? = nil,
                                file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    key("\(file):\(line):\(column)") {
        let reversed = LocalLayoutDirection.current == .rtl ? !reverseLayout : reverseLayout
        Scrollbar(adapter, modifier, reverseLayout: reversed, style: style ?? LocalScrollbarStyle.current, interactionSource, isVertical: false)
    }
}

private func Scrollbar(_ adapter: any ScrollbarAdapter, _ modifier: Modifier, reverseLayout: Bool, style: ScrollbarStyle,
                       _ source: MutableInteractionSource?, isVertical: Bool) {
    let own = remember { MutableInteractionSource() }, source = source ?? own
    let dragging = remember { mutableStateOf(false) }
    let slider = remember(ObjectIdentifier(adapter), isVertical) { SliderAdapter(adapter, isVertical: isVertical) }
    slider.minHeight = Double(style.minimalHeight)
    slider.reverseLayout = reverseLayout
    let scope = rememberCoroutineScope()
    let scroller = remember(ObjectIdentifier(slider)) { TrackPressScroller(slider, scope) }

    let color = animateColorAsState(source.collectIsHoveredAsState().value || dragging.value ? style.hoverColor : style.unhoverColor,
                                    animationSpec: .tween(durationMillis: style.hoverDurationMillis))
    // Not read here directly: every scrolled frame would run this again.
    let isVisible = remember(ObjectIdentifier(slider)) { derivedStateOf { slider.thumbSize < slider.trackSize.value } }.value

    let room = style.trackThickness ?? style.thickness
    Layout(modifier.hoverable(source).pointerInput(ObjectIdentifier(scroller)) { try await $0.detectScrollViaTrackGestures(scroller, isVertical: isVertical) },
           content: {
        let beside = max(0, room - style.thickness) / 2
        Box(Modifier.pointerInput(ObjectIdentifier(slider), ObjectIdentifier(source)) { try await $0.detectThumbDrag(slider, source, dragging) }
            .padding(horizontal: isVertical ? beside : 0, vertical: isVertical ? 0 : beside).background(isVisible ? color : .transparent, shape: style.shape))
    }) { parts, c in
        let track = isVertical ? c.maxH : c.maxW
        slider.setTrackSize(Double(track))
        let thumb = CGFloat(slider.thumbSize), at = CGFloat(slider.position)
        if isVertical {
            let p = parts[0].measure(.fixed(width: c.constrainWidth(room), height: thumb))
            return layout(p.width, track) { _ in p.place(x: 0, y: at) }
        }
        let p = parts[0].measure(.fixed(width: thumb, height: c.constrainHeight(room)))
        return layout(track, p.height) { _ in p.place(x: at, y: 0) }
    }
}

/// Where the thumb is on its track, and what dragging it does.
final class SliderAdapter {
    let adapter: any ScrollbarAdapter
    let isVertical: Bool
    var minHeight = 0.0
    var reverseLayout = false
    let trackSize = mutableStateOf(0.0)

    init(_ adapter: any ScrollbarAdapter, isVertical: Bool) { self.adapter = adapter; self.isVertical = isVertical }

    func setTrackSize(_ size: Double) { if trackSize.untrackedValue != size { trackSize.value = size } }

    private var visiblePart: Double {
        let content = adapter.contentSize
        return content == 0 ? 1 : min(adapter.viewportSize / content, 1)
    }
    /// Never longer than the track (Compose's is, on a track shorter than the smallest thumb).
    var thumbSize: Double { min(max(trackSize.value * visiblePart, minHeight), trackSize.value) }

    private var scrollScale: Double {
        let extra = adapter.maxScrollOffset
        return extra == 0 ? 1 : (trackSize.value - thumbSize) / extra
    }
    private var rawPosition: Double { min(max(scrollScale * adapter.scrollOffset, 0), trackSize.value - thumbSize) }
    var position: Double { reverseLayout ? trackSize.value - thumbSize - rawPosition : rawPosition }

    /// How much of the drag was left over at an end of the track.
    private var unscrolledDragDistance = 0.0
    func onDragStarted() { unscrolledDragDistance = 0 }

    func onDragDelta(_ delta: Double) {
        let scale = scrollScale, current = position
        guard scale > 0 else { return }
        let target = min(max(current + delta + unscrolledDragDistance, 0), adapter.maxScrollOffset * scale)
        // Added to the position, for a smooth scroll where the lines differ in size.
        adapter.scrollTo((reverseLayout ? trackSize.value - thumbSize - target : target) / scale)
        unscrolledDragDistance += delta - (target - current)
    }

    /// Which way to scroll to get to a place on the track; 0 on the thumb.
    func direction(towards offset: Double) -> Int {
        let start = position
        if offset < start { return reverseLayout ? 1 : -1 }
        if offset >= start + thumbSize { return reverseLayout ? -1 : 1 }
        return 0
    }
}

/// Scrolls by pages while the track beside the thumb is pressed, until the thumb is under the pointer.
final class TrackPressScroller {
    static let delayBeforeSecondScroll = 300
    static let delayBetweenScrolls = 100

    private let slider: SliderAdapter
    private let scope: TaskScope
    private var direction = 0
    private var offset: Double?
    private var job: Task<Void, Never>?

    init(_ slider: SliderAdapter, _ scope: TaskScope) { self.slider = slider; self.scope = scope }

    private func scrollTowardsOffset() {
        guard let offset, slider.direction(towards: offset) == direction else { return }
        slider.adapter.scrollTo(slider.adapter.scrollOffset + Double(direction) * slider.adapter.viewportSize)
    }

    func onPress(_ at: Double) {
        offset = at
        direction = slider.direction(towards: at)
        guard direction != 0 else { return }
        job?.cancel()
        scrollTowardsOffset()
        job = scope.launch { [weak self] in
            guard (try? await delay(Self.delayBeforeSecondScroll)) != nil else { return }
            while !Task.isCancelled {
                self?.scrollTowardsOffset()
                guard self != nil, (try? await delay(Self.delayBetweenScrolls)) != nil else { return }
            }
        }
    }
    func onMovePressed(_ at: Double) { offset = at }
    func onEnd() { job?.cancel(); job = nil; direction = 0; offset = nil }
}

private extension PointerInputScope {
    func detectThumbDrag(_ slider: SliderAdapter, _ source: MutableInteractionSource, _ dragging: MutableState<Bool>) async throws {
        claimGestures(slider.isVertical ? .vertical : .horizontal)
        try await awaitEachGesture { scope in
            let down = try await scope.awaitFirstDown(requireUnconsumed: false)
            down.consume()          // the page below must not scroll, and the track not page
            let start = DragInteraction.Start()
            _ = source.tryEmit(start)
            dragging.value = true
            var finished = false
            defer {
                _ = source.tryEmit(finished ? DragInteraction.Stop(start: start) : DragInteraction.Cancel(start: start))
                dragging.value = false
            }
            slider.onDragStarted()
            finished = try await scope.drag(down.id) { change in
                let d = change.positionChange()
                slider.onDragDelta(Double(slider.isVertical ? d.y : d.x))
                change.consume()
            }
        }
    }

    func detectScrollViaTrackGestures(_ scroller: TrackPressScroller, isVertical: Bool) async throws {
        func along(_ p: CGPoint) -> Double { Double(isVertical ? p.y : p.x) }
        claimGestures(isVertical ? .vertical : .horizontal)
        try await awaitEachGesture { scope in
            let down = try await scope.awaitFirstDown()
            down.consume()
            scroller.onPress(along(down.position))
            defer { scroller.onEnd() }
            while true {
                let e = try await scope.awaitPointerEvent()
                guard let change = e.changes.first(where: { $0.id == down.id }), change.pressed, !change.isConsumed else { return }
                scroller.onMovePressed(along(change.position))
                change.consume()
            }
        }
    }
}
#endif
