/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for MetalCompose: translated to Swift. Not here yet: RangeSlider, VerticalSlider, the centred track, arrow keys and the focus ring.
#if os(Android)
import ComposeFoundation
import MetalComposeRuntime

/// Picks a value from a range by sliding; with `steps` it stops at that many places between the ends.
public func Slider(value: Float, onValueChange: @escaping (Float) -> Void, modifier: Modifier = .empty, enabled: Bool = true, valueRange: ClosedRange<Float> = 0...1, steps: Int = 0,
                   onValueChangeFinished: (() -> Void)? = nil, colors: SliderColors? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let state = remember(steps, valueRange, file: file, line: line, column: column) { SliderState(value: value, steps: steps, trackRange: valueRange) }
    state.value = value
    Slider(state: state, onValueChange: onValueChange, modifier: modifier, enabled: enabled, onValueChangeFinished: onValueChangeFinished, colors: colors, interactionSource: interactionSource,
           file: file, line: line, column: column &+ 1)
}

/// A slider with its own thumb or track, or a state of the caller's.
public func Slider(state: SliderState, onValueChange: @escaping (Float) -> Void, modifier: Modifier = .empty, enabled: Bool = true, onValueChangeFinished: (() -> Void)? = nil, colors: SliderColors? = nil,
                   interactionSource: MutableInteractionSource? = nil, thumb: ((SliderState) -> Void)? = nil, track: ((SliderState) -> Void)? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    precondition(state.steps >= 0, "steps should be >= 0")
    let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = interactionSource ?? own, c = colors ?? SliderDefaults.colors()
    let changed = rememberUpdatedState(onValueChange), finished = rememberUpdatedState(onValueChangeFinished), rtl = LocalLayoutDirection.current == .rtl
    state.isRtl = rtl
    var input = Modifier.empty
    if enabled {
        input = input.pointerInput(ObjectIdentifier(state), ObjectIdentifier(source)) { scope in
            try await scope.detectTapGestures(onPress: { gesture, at in
                let press = PressInteraction.Press(pressPosition: at)
                source.tryEmit(press); state.onPress(at)
                source.tryEmit(await gesture.tryAwaitRelease() ? PressInteraction.Release(press: press) : PressInteraction.Cancel(press: press))
            }, onTap: { _ in
                state.dispatchRawDelta(0, changed.value)
                if !state.isDragging { finished.value?() }
            })
        }
    }
    let drag = rememberDraggableState { state.dispatchRawDelta($0, changed.value) }
    input = input.draggable(drag, orientation: .horizontal, enabled: enabled, interactionSource: source, startDragImmediately: state.isDragging, onDragStarted: { _ in state.isDragging = true },
                            onDragStopped: { _ in state.isDragging = false; finished.value?() }, reverseDirection: rtl)
    Layout(modifier.minimumInteractiveComponentSize(file: file, line: line, column: column).requiredSizeIn(minWidth: SliderTokens.handleWidth, minHeight: SliderTokens.inactiveTrackHeight)
            .sliderSemantics(state, enabled, { changed.value($0) }, { finished.value?() }).focusable(enabled, interactionSource: source).then(input),
           file: file, line: line, column: column &+ 1, content: {
        Box(Modifier.empty.layoutId("thumb").wrapContentWidth().onSizeChanged { if state.thumbWidth != $0.width { state.thumbWidth = $0.width } }) {
            if let thumb { thumb(state) } else { SliderDefaults.Thumb(interactionSource: source, colors: c, enabled: enabled) }
        }
        Box(Modifier.empty.layoutId("track")) { if let track { track(state) } else { SliderDefaults.Track(state, colors: c, enabled: enabled) } }
    }) { (scope: MeasureScope, parts: [Measurable], k: Constraints) -> MeasureResult in
        let thumb = parts.first { $0.layoutId == AnyHashable("thumb") }!.measure(k), room = max(0, k.maxW - thumb.width)
        let track = parts.first { $0.layoutId == AnyHashable("track") }!.measure(Constraints(minW: max(0, k.minW - thumb.width), maxW: room, minH: 0, maxH: k.maxH))
        let width = thumb.width + track.width, height = max(track.height, thumb.height), f = CGFloat(state.coercedValueAsFraction), half = PixelGrid.halved
        // On a step the thumb stands where the dot is, which is a corner's radius in from the end.
        let inner = state.steps > 0 && !state.isAtAnEnd, corner = inner ? track[CornerSizeAlignmentLine] ?? 0 : 0
        let x = PixelGrid.round((track.width - corner * 2) * f) + corner
        state.totalWidth = width
        return scope.layout(width, height) { _ in
            track.placeRelative(x: half(thumb.width), y: half(height - track.height))
            thumb.placeRelative(x: x + half(thumb.width) - half(thumb.width), y: half(height - thumb.height))
        }
    }
}

/// The track's corner radius, for whoever places something on it.
let CornerSizeAlignmentLine = VerticalAlignmentLine(merger: min)

public func rememberSliderState(value: Float = 0, steps: Int = 0, trackRange: ClosedRange<Float> = 0...1, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> SliderState {
    let kept = rememberSaveable(file: file, line: line, column: column) { mutableStateOf(value) }
    return remember(steps, trackRange, file: file, line: line, column: column) { SliderState(kept, steps, trackRange) }
}

public final class SliderState {
    public let steps: Int, trackRange: ClosedRange<Float>
    /// Whether a value goes to the nearest step.
    public var shouldAutoSnap = true
    private let valueState: MutableState<Float>
    private let dragging = mutableStateOf(false), thumb = mutableStateOf(CGFloat(0))
    let tickFractions: [Float]
    var isRtl = false, totalWidth: CGFloat = 0
    private var rawOffset: CGFloat = 0, pressOffset: CGFloat = 0

    public convenience init(value: Float = 0, steps: Int = 0, trackRange: ClosedRange<Float> = 0...1) { self.init(mutableStateOf(value), steps, trackRange) }
    init(_ value: MutableState<Float>, _ steps: Int, _ range: ClosedRange<Float>) {
        valueState = value; self.steps = steps; trackRange = range
        tickFractions = steps == 0 ? [] : (0...(steps + 1)).map { Float($0) / Float(steps + 1) }
    }
    public var value: Float {
        get { valueState.value }
        set { let v = shouldAutoSnap ? snapped(newValue) : newValue; if valueState.untrackedValue != v { valueState.value = v } }
    }
    public internal(set) var isDragging: Bool { get { dragging.value } set { dragging.value = newValue } }
    var thumbWidth: CGFloat { get { thumb.value } set { thumb.value = newValue } }
    public var coercedValueAsFraction: Float {
        let length = trackRange.upperBound - trackRange.lowerBound
        return length == 0 ? 0 : min(max((min(max(value, trackRange.lowerBound), trackRange.upperBound) - trackRange.lowerBound) / length, 0), 1)
    }
    var isAtAnEnd: Bool { coercedValueAsFraction == tickFractions.first || coercedValueAsFraction == tickFractions.last }

    private func snapped(_ v: Float) -> Float {
        let inside = min(max(v, trackRange.lowerBound), trackRange.upperBound)
        guard !tickFractions.isEmpty else { return inside }
        let ticks = tickFractions.indices.map { Float(Double(trackRange.lowerBound) + (Double(trackRange.upperBound) - Double(trackRange.lowerBound)) * Double($0) / Double(tickFractions.count - 1)) }
        return ticks.min { abs($0 - inside) < abs($1 - inside) } ?? inside
    }
    func onPress(_ at: CGPoint) { pressOffset = (isRtl ? totalWidth - at.x : at.x) - rawOffset }
    func dispatchRawDelta(_ delta: CGFloat, _ onValueChange: ((Float) -> Void)?) {
        let most = max(totalWidth - thumbWidth / 2, 0), least = min(thumbWidth / 2, most)
        rawOffset += delta + pressOffset; pressOffset = 0
        let part = most == least ? 0 : Float((min(max(rawOffset, least), most) - least) / (most - least))
        let new = snapped(trackRange.lowerBound + (trackRange.upperBound - trackRange.lowerBound) * part)
        if new != value { if let onValueChange { onValueChange(new) } else { value = new } }
    }
}

public struct SliderColors: Equatable {
    public var thumbColor, activeTrackColor, activeTickColor, inactiveTrackColor, inactiveTickColor, disabledThumbColor, disabledActiveTrackColor, disabledActiveTickColor, disabledInactiveTrackColor,
        disabledInactiveTickColor: Color
    func thumb(_ enabled: Bool) -> Color { enabled ? thumbColor : disabledThumbColor }
    func track(_ enabled: Bool, active: Bool) -> Color { enabled ? (active ? activeTrackColor : inactiveTrackColor) : active ? disabledActiveTrackColor : disabledInactiveTrackColor }
    func tick(_ enabled: Bool, active: Bool) -> Color { enabled ? (active ? activeTickColor : inactiveTickColor) : active ? disabledActiveTickColor : disabledInactiveTickColor }
}

public enum SliderDefaults {
    public static let TrackStopIndicatorSize = SliderTokens.stopIndicatorSize
    public static let TickSize = SliderTokens.stopIndicatorSize
    public static func colors(thumbColor: Color? = nil, activeTrackColor: Color? = nil, activeTickColor: Color? = nil, inactiveTrackColor: Color? = nil, inactiveTickColor: Color? = nil, disabledThumbColor: Color? = nil,
                              disabledActiveTrackColor: Color? = nil, disabledActiveTickColor: Color? = nil, disabledInactiveTrackColor: Color? = nil, disabledInactiveTickColor: Color? = nil) -> SliderColors {
        typealias T = SliderTokens
        let c = LocalMaterialColorScheme.current
        let offActive = T.disabledActiveTrackColor(c).copy(alpha: T.disabledActiveTrackOpacity), offInactive = T.disabledInactiveTrackColor(c).copy(alpha: T.disabledInactiveTrackOpacity)
        return SliderColors(thumbColor: thumbColor ?? T.handleColor(c), activeTrackColor: activeTrackColor ?? T.activeTrackColor(c), activeTickColor: activeTickColor ?? T.inactiveTrackColor(c),
            inactiveTrackColor: inactiveTrackColor ?? T.inactiveTrackColor(c), inactiveTickColor: inactiveTickColor ?? T.activeTrackColor(c),
            disabledThumbColor: disabledThumbColor ?? T.disabledHandleColor(c).copy(alpha: T.disabledHandleOpacity).compositeOver(c.surface), disabledActiveTrackColor: disabledActiveTrackColor ?? offActive,
            disabledActiveTickColor: disabledActiveTickColor ?? offInactive, disabledInactiveTrackColor: disabledInactiveTrackColor ?? offInactive, disabledInactiveTickColor: disabledInactiveTickColor ?? offActive)
    }

    /// The bar that is dragged. It gets half as wide while it is held.
    public static func Thumb(interactionSource: MutableInteractionSource, modifier: Modifier = .empty, colors: SliderColors? = nil, enabled: Bool = true,
                             thumbSize: CGSize = CGSize(width: 4, height: 44), file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        let c = colors ?? SliderDefaults.colors()
        let held = interactionSource.collectIsPressedAsState().value || interactionSource.collectIsDraggedAsState().value || interactionSource.collectIsFocusedAsState().value
        Box(modifier.size(thumbSize).hoverable(interactionSource), contentAlignment: .center, file: file, line: line, column: column) {
            Spacer(Modifier.empty.size(CGSize(width: held ? thumbSize.width / 2 : thumbSize.width, height: thumbSize.height)).background(c.thumb(enabled), shape: SliderTokens.handleShape(LocalMaterialShapes.current)))
        }
    }

    /// The two parts of the track with a gap for the thumb, a dot for each step and one at the end.
    public static func Track(_ sliderState: SliderState, modifier: Modifier = .empty, trackCornerSize: CGFloat? = nil, colors: SliderColors? = nil, enabled: Bool = true,
                             drawStopIndicator: ((DrawScope, CGPoint) -> Void)?? = .none,
                             drawTick: @escaping (DrawScope, CGPoint, Color) -> Void = { $0.drawCircle($2, radius: TickSize / 2, center: $1) },
                             thumbTrackGapSize: CGFloat = 6, trackInsideCornerSize: CGFloat = 2, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        let c = colors ?? SliderDefaults.colors(), rtl = LocalLayoutDirection.current == .rtl, endInk = c.track(enabled, active: true)
        let endDot = drawStopIndicator ?? { s, at in s.drawCircle(endInk, radius: TrackStopIndicatorSize / 2, center: at) }
        Canvas(modifier.fillMaxWidth().height(SliderTokens.inactiveTrackHeight).layout(file: file, line: line, column: column) { m, k in
            let p = m.measure(k)
            return MetalCompose.layout(p.width, p.height, alignmentLines: [CornerSizeAlignmentLine: trackCornerSize.map { PixelGrid.round($0) } ?? PixelGrid.halved(p.height)]) { _ in p.place(x: 0, y: 0) }
        }, file: file, line: line, column: column) { s in
            let w = s.size.width, h = s.size.height, corner = trackCornerSize ?? h / 2, f = sliderState.coercedValueAsFraction, ticks = sliderState.tickFractions
            let end = !ticks.isEmpty && !sliderState.isAtAnEnd ? (w - corner * 2) * CGFloat(f) + corner : w * CGFloat(f)
            let gap = thumbTrackGapSize > 0 ? sliderState.thumbWidth / 2 + thumbTrackGapSize : 0
            func part(_ from: CGFloat, _ to: CGFloat, _ start: CGFloat, _ stop: CGFloat, _ color: Color) {
                let p = Path(), r = CGRect(x: rtl ? w - to : from, y: 0, width: to - from, height: h), l = rtl ? stop : start, e = rtl ? start : stop
                p.addRoundRect(r, topLeft: l, topRight: e, bottomRight: e, bottomLeft: l)
                s.drawPath(p, color: color)
            }
            func dot(_ x: CGFloat) -> CGPoint { CGPoint(x: rtl ? w - x : x, y: h / 2) }
            if end < w - gap - corner {
                part(end + gap, w, trackInsideCornerSize, corner, c.track(enabled, active: false))
                endDot?(s, dot(w - corner))
            }
            if end - gap > (rtl ? trackInsideCornerSize : corner) { part(0, end - gap, corner, trackInsideCornerSize, c.track(enabled, active: true)) }
            for (i, t) in ticks.enumerated() {
                if endDot != nil, i == ticks.count - 1 { continue }
                let x = corner + (w - corner * 2) * CGFloat(t)
                if x >= end - gap, x <= end + gap { continue }
                drawTick(s, dot(x), c.tick(enabled, active: x >= 0 && x <= end - gap))
            }
        }
    }
}

private extension Modifier {
    func sliderSemantics(_ state: SliderState, _ enabled: Bool, _ onValueChange: @escaping (Float) -> Void, _ finished: @escaping () -> Void) -> Modifier {
        let value = state.value, range = state.trackRange
        return semantics { s in
            if !enabled { s.disabled() }
            let hundredths = Int((value * 100).rounded())
            s.stateDescription = "\(Float(hundredths) / 100)"
            s.setProgress { target in
                var new = min(max(target, range.lowerBound), range.upperBound)
                if state.steps > 0 {
                    let wanted = new
                    new = state.tickFractions.map { range.lowerBound + (range.upperBound - range.lowerBound) * $0 }.min { abs($0 - wanted) < abs($1 - wanted) } ?? new
                }
                if new == state.value { return false }
                onValueChange(new); finished()
                return true
            }
        }.progressSemantics(value, valueRange: range, steps: state.steps)
    }
}
#endif
