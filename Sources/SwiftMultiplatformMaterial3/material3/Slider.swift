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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// Picks a value from a range by sliding; with `steps` it stops at that many places between the ends.
public func Slider(value: Float, onValueChange: @escaping (Float) -> Void, modifier: Modifier = .empty, enabled: Bool = true, valueRange: ClosedRange<Float> = 0...1, steps: Int = 0,
                   onValueChangeFinished: (() -> Void)? = nil, colors: SliderColors? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [value, SameFunction(onValueChange), modifier, enabled, valueRange, steps, SameClosure(f: onValueChangeFinished), colors as Any, interactionSource as Any]) {
        let state = remember(steps, valueRange, file: file, line: line, column: column) { SliderState(value: value, steps: steps, trackRange: valueRange) }
        state.value = value
        Slider(state: state, onValueChange: onValueChange, modifier: modifier, enabled: enabled, onValueChangeFinished: onValueChangeFinished, colors: colors, interactionSource: interactionSource,
               file: file, line: line, column: column &+ 1)
    }
}

/// A slider with its own thumb or track, or a state of the caller's.
public func Slider(state: SliderState, onValueChange: @escaping (Float) -> Void, modifier: Modifier = .empty, enabled: Bool = true, onValueChangeFinished: (() -> Void)? = nil, colors: SliderColors? = nil,
                   interactionSource: MutableInteractionSource? = nil, thumb: ((SliderState) -> Void)? = nil, track: ((SliderState) -> Void)? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [state, SameFunction(onValueChange), modifier, enabled, SameClosure(f: onValueChangeFinished), colors as Any, interactionSource as Any, SameFunction(thumb), SameFunction(track)]) {
        state.orientation = .horizontal
        SliderImpl(state, onValueChange, modifier, enabled, onValueChangeFinished, colors, interactionSource, thumb, track, file, line, column)
    }
}

/// An upright slider: the smallest value is at the top, or at the bottom with `topToBottom: false`. Give it a height.
public func VerticalSlider(state: SliderState, onValueChange: @escaping (Float) -> Void, modifier: Modifier = .empty, enabled: Bool = true, onValueChangeFinished: (() -> Void)? = nil, topToBottom: Bool = true,
                           colors: SliderColors? = nil, interactionSource: MutableInteractionSource? = nil, thumb: ((SliderState) -> Void)? = nil, track: ((SliderState) -> Void)? = nil,
                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [state, SameFunction(onValueChange), modifier, enabled, SameClosure(f: onValueChangeFinished), topToBottom, colors as Any, interactionSource as Any, SameFunction(thumb), SameFunction(track)]) {
        state.orientation = .vertical; state.reverseVerticalDirection = !topToBottom
        SliderImpl(state, onValueChange, modifier, enabled, onValueChangeFinished, colors, interactionSource, thumb, track, file, line, column)
    }
}

private func SliderImpl(_ state: SliderState, _ onValueChange: @escaping (Float) -> Void, _ modifier: Modifier, _ enabled: Bool, _ onValueChangeFinished: (() -> Void)?, _ colors: SliderColors?,
                        _ interactionSource: MutableInteractionSource?, _ thumb: ((SliderState) -> Void)?, _ track: ((SliderState) -> Void)?, _ file: StaticString, _ line: UInt, _ column: UInt) {
    precondition(state.steps >= 0, "steps should be >= 0")
    let vertical = state.orientation == .vertical, upward = state.reverseVerticalDirection
    let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = interactionSource ?? own, c = colors ?? SliderDefaults.colors()
    let changed = rememberUpdatedState(onValueChange), finished = rememberUpdatedState(onValueChangeFinished), rtl = LocalLayoutDirection.current == .rtl
    state.isRtl = rtl
    let reversed = vertical ? upward : rtl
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
    let ring = isInsetFocusRingTheme, focused = source.collectIsFocusedAsState().value
    state.isFocused = focused
    let pad: CGFloat = ring && focused ? InsetFocusRingPadding : 0
    state.gestureChange = { changed.value($0) }
    input = input.draggable(state.turns, orientation: state.orientation, enabled: enabled, interactionSource: source, startDragImmediately: state.isDragging, onDragStarted: { _ in state.byFinger = true; state.isDragging = true },
                            onDragStopped: { _ in state.byFinger = false; state.isDragging = false; finished.value?() }, reverseDirection: reversed)
    Layout(modifier.minimumInteractiveComponentSize(file: file, line: line, column: column).requiredSizeIn(minWidth: vertical ? SliderTokens.inactiveTrackHeight : SliderTokens.handleWidth, minHeight: vertical ? SliderTokens.handleWidth : SliderTokens.inactiveTrackHeight)
            .sliderSemantics(state, enabled, { changed.value($0) }, { finished.value?() }).focusable(enabled, interactionSource: source)
            .slideOnKeyEvents(enabled, state.steps, state.trackRange, reversed, vertical, { state.value }, { changed.value($0) }, { finished.value?() }, file, line, column).then(input),
           file: file, line: line, column: column &+ 1, content: {
        let place = Modifier.empty.layoutId("thumb")
        Box((vertical ? place.wrapContentHeight() : place.wrapContentWidth()).then(sliderFocusRing(ring, source, focused, file, line, column)).onSizeChanged {
            let width = $0.width - pad * 2, height = $0.height - pad * 2
            if state.thumbWidth != width { state.thumbWidth = width }
            if state.thumbHeight != height { state.thumbHeight = height }
        }) {
            if let thumb { thumb(state) } else { SliderDefaults.Thumb(interactionSource: source, isVertical: vertical, colors: c, enabled: enabled) }
        }
        Box(Modifier.empty.layoutId("track")) { if let track { track(state) } else { SliderDefaults.Track(state, trackCornerSize: vertical ? .some(nil) : .none, colors: c, enabled: enabled) } }
    }) { (scope: MeasureScope, parts: [Measurable], k: Constraints) -> MeasureResult in
        let thumb = parts.first { $0.layoutId == AnyHashable("thumb") }!.measure(k), bar = parts.first { $0.layoutId == AnyHashable("track") }!, f = CGFloat(state.coercedValueAsFraction), half = PixelGrid.halved
        // The thumb without the focus ring's room.
        let coreW = thumb.width - pad * 2, coreH = thumb.height - pad * 2
        let track = bar.measure(vertical ? Constraints(minW: 0, maxW: k.maxW, minH: max(0, k.minH - coreH), maxH: max(0, k.maxH - coreH))
                                         : Constraints(minW: max(0, k.minW - coreW), maxW: max(0, k.maxW - coreW), minH: 0, maxH: k.maxH))
        // On a step the thumb stands where the dot is, which is a corner's radius in from the end.
        let corner = state.steps > 0 && !state.isAtAnEnd ? track[CornerSizeAlignmentLine] ?? 0 : 0, length = vertical ? track.height : track.width
        let along = PixelGrid.round((length - corner * 2) * f) + corner
        let width = vertical ? max(track.width, coreW) : coreW + track.width, height = vertical ? coreH + track.height : max(track.height, coreH)
        state.totalWidth = width; state.totalHeight = height
        return scope.layout(width, height) { _ in
            if vertical {
                track.placeRelative(x: half(width - track.width), y: half(coreH))
                thumb.placeRelative(x: half(width - thumb.width), y: (upward ? track.height - along : along) - pad)
            } else {
                track.placeRelative(x: half(coreW), y: half(height - track.height))
                thumb.placeRelative(x: along - pad, y: half(height - thumb.height))
            }
        }
    }
}

/// A slider with two thumbs, for a range.
public func RangeSlider(value: ClosedRange<Float>, onValueChange: @escaping (ClosedRange<Float>) -> Void, modifier: Modifier = .empty, enabled: Bool = true, valueRange: ClosedRange<Float> = 0...1, steps: Int = 0,
                        onValueChangeFinished: (() -> Void)? = nil, colors: SliderColors? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [value, SameFunction(onValueChange), modifier, enabled, valueRange, steps, SameClosure(f: onValueChangeFinished), colors as Any]) {
        let state = remember(steps, valueRange, file: file, line: line, column: column) { RangeSliderState(startValue: value.lowerBound, endValue: value.upperBound, steps: steps, trackRange: valueRange) }
        state.startValue = value.lowerBound; state.endValue = value.upperBound
        RangeSlider(state: state, onValueChange: onValueChange, modifier: modifier, enabled: enabled, onValueChangeFinished: onValueChangeFinished, colors: colors, file: file, line: line, column: column &+ 1)
    }
}

/// A range slider with its own thumbs or track, or a state of the caller's.
public func RangeSlider(state: RangeSliderState, onValueChange: @escaping (ClosedRange<Float>) -> Void, modifier: Modifier = .empty, enabled: Bool = true, onValueChangeFinished: (() -> Void)? = nil,
                        colors: SliderColors? = nil, startThumbInteractionSource: MutableInteractionSource? = nil, endThumbInteractionSource: MutableInteractionSource? = nil,
                        startThumb: ((RangeSliderState) -> Void)? = nil, endThumb: ((RangeSliderState) -> Void)? = nil, track: ((RangeSliderState) -> Void)? = nil,
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [state, SameFunction(onValueChange), modifier, enabled, SameClosure(f: onValueChangeFinished), colors as Any, startThumbInteractionSource as Any, endThumbInteractionSource as Any, SameFunction(startThumb), SameFunction(endThumb), SameFunction(track)]) {
        precondition(state.steps >= 0, "steps should be >= 0")
        let own = remember(file: file, line: line, column: column) { (MutableInteractionSource(), MutableInteractionSource()) }, c = colors ?? SliderDefaults.colors()
        let first = startThumbInteractionSource ?? own.0, last = endThumbInteractionSource ?? own.1
        let changed = rememberUpdatedState(onValueChange), finished = rememberUpdatedState(onValueChangeFinished), change = { (r: ClosedRange<Float>) in changed.value(r) }, finish = { () -> Void in finished.value?() }
        state.isRtl = LocalLayoutDirection.current == .rtl
        var input = Modifier.empty
        if enabled { input = input.pointerInput(ObjectIdentifier(first), ObjectIdentifier(last), ObjectIdentifier(state)) { try await $0.rangeSliderPressDrag(state, first, last, change, finish) } }
        let ring = isInsetFocusRingTheme, startFocused = first.collectIsFocusedAsState().value
        let endFocused = last.collectIsFocusedAsState().value
        state.isStartFocused = startFocused; state.isEndFocused = endFocused
        let startPad: CGFloat = ring && startFocused ? InsetFocusRingPadding : 0, endPad: CGFloat = ring && endFocused ? InsetFocusRingPadding : 0
        Layout(modifier.minimumInteractiveComponentSize(file: file, line: line, column: column).requiredSizeIn(minWidth: SliderTokens.handleWidth, minHeight: SliderTokens.inactiveTrackHeight).then(input),
               file: file, line: line, column: column &+ 1, content: {
            for isStart in [true, false] {
                key(isStart) {
                    let source = isStart ? first : last, content = isStart ? startThumb : endThumb
                    Box(Modifier.empty.layoutId(isStart ? "start" : "end").wrapContentWidth().then(sliderFocusRing(ring, source, isStart ? startFocused : endFocused, file, line, column)).onSizeChanged {
                        let wide = $0.width - (isStart ? startPad : endPad) * 2
                        if isStart { if state.startThumbWidth != wide { state.startThumbWidth = wide } } else if state.endThumbWidth != wide { state.endThumbWidth = wide }
                    }.rangeSliderThumbSemantics(state, isStart, enabled, change, finish)
                        .semantics(mergeDescendants: true) { $0.contentDescription = isStart ? composeString("range_start", "Range start") : composeString("range_end", "Range end") }
                        .slideOnKeyEvents(enabled, state.steps, isStart ? state.trackRange.lowerBound...state.endValue : state.startValue...state.trackRange.upperBound, state.isRtl, false,
                                          { isStart ? state.startValue : state.endValue }, { change(isStart ? min($0, state.endValue)...state.endValue : state.startValue...max($0, state.startValue)) }, finish,
                                          length: state.trackRange.upperBound - state.trackRange.lowerBound, file, line, column)
                        .focusable(enabled, interactionSource: source)) {
                        if let content { content(state) } else { SliderDefaults.Thumb(interactionSource: source, colors: c, enabled: enabled) }
                    }
                }
            }
            Box(Modifier.empty.layoutId("track")) { if let track { track(state) } else { SliderDefaults.Track(state, colors: c, enabled: enabled) } }
        }) { (scope: MeasureScope, parts: [Measurable], k: Constraints) -> MeasureResult in
            func part(_ id: String) -> Measurable { parts.first { $0.layoutId == AnyHashable(id) }! }
            let start = part("start").measure(k), end = part("end").measure(k), half = PixelGrid.halved
            let startCore = start.width - startPad * 2, endCore = end.width - endPad * 2, thumbs = half(startCore + endCore)
            let track = part("track").measure(Constraints(minW: max(0, k.minW - thumbs), maxW: max(0, k.maxW - thumbs), minH: 0, maxH: k.maxH))
            let width = track.width + thumbs, height = max(track.height, start.height - startPad * 2, end.height - endPad * 2), corner = track[CornerSizeAlignmentLine] ?? 0
            state.totalWidth = width; state.updateMinMax()
            func along(_ f: Float, _ more: CGFloat) -> CGFloat {
                let inner = state.steps > 0 && f != state.tickFractions.first && f != state.tickFractions.last ? corner : 0
                return PixelGrid.round((track.width - inner * 2) * CGFloat(f) + more) + inner
            }
            let x = along(state.coercedStartValueAsFraction, 0), y = along(state.coercedEndValueAsFraction, half(startCore - endCore))
            return scope.layout(width, height) { _ in
                track.placeRelative(x: half(start.width) - startPad, y: half(height - track.height))
                start.placeRelative(x: x - startPad, y: half(height - start.height))
                end.placeRelative(x: y - endPad, y: half(height - end.height))
            }
        }
    }
}

private extension PointerInputScope {
    /// Compose's `rangeSliderPressDragModifier`: the nearer thumb is taken; with both together, the way the finger goes decides.
    func rangeSliderPressDrag(_ state: RangeSliderState, _ first: MutableInteractionSource, _ last: MutableInteractionSource, _ onValueChange: @escaping (ClosedRange<Float>) -> Void, _ finished: @escaping () -> Void) async throws {
        claimGestures(.horizontal)
        try await awaitEachGesture { scope in
            var dragStart: DragInteraction.Start?, start = false, press: PressInteraction.Press?
            func source() -> MutableInteractionSource { start ? first : last }
            func endPress(_ released: Bool) {
                guard let p = press else { return }
                press = nil
                source().tryEmit(released ? PressInteraction.Release(press: p) : PressInteraction.Cancel(press: p))
            }
            defer {
                if state.isDragging {
                    if let d = dragStart { source().tryEmit(DragInteraction.Cancel(start: d)) }
                    finished(); state.isDragging = false
                }
                endPress(false)
            }
            let down = try await scope.awaitFirstDown(requireUnconsumed: false)
            state.updateMinMax()
            let x = state.isRtl ? state.totalWidth - down.position.x : down.position.x, slop = scope.viewConfiguration.pointerSlop(down.type)
            let toStart = abs(state.rawOffsetStart - x), toEnd = abs(state.rawOffsetEnd - x)
            start = toStart != toEnd ? toStart < toEnd : state.rawOffsetStart > x
            let p = PressInteraction.Press(pressPosition: down.position)
            press = p; source().tryEmit(p)
            // As Compose: past the slop any way, then sideways drags and up or down is left to others.
            var over = CGPoint.zero, last: PointerInputChange?
            repeat {
                last = try await scope.awaitPointerEvent().changes.first
                if let d = last?.positionChange() { over.x += d.x; over.y += d.y }
            } while last?.pressed == true && over.x * over.x + over.y * over.y < slop * slop
            if let drag = last, abs(over.x) > abs(over.y) {
                drag.consume()
                endPress(false)
                if toEnd < slop, toStart < slop { start = state.isRtl ? over.x >= 0 : over.x < 0 }
                let begun = DragInteraction.Start()
                dragStart = begun; source().tryEmit(begun)
                state.onDrag(start, x - (start ? state.rawOffsetStart : state.rawOffsetEnd) + (state.isRtl ? -over.x : over.x), onValueChange)
                state.isDragging = true
                let success = try await scope.drag(down.id) { change in
                    let dx = change.positionChange().x
                    state.onDrag(start, state.isRtl ? -dx : dx, onValueChange); change.consume()
                }
                state.isDragging = false; dragStart = nil
                finished()
                source().tryEmit(success ? DragInteraction.Stop(start: begun) : DragInteraction.Cancel(start: begun))
            } else if last?.pressed == false {
                endPress(true)
                state.onDrag(start, x - (start ? state.rawOffsetStart : state.rawOffsetEnd), onValueChange)
                finished()
            } else { endPress(false) }
        }
    }
}

public func rememberRangeSliderState(startValue: Float = 0, endValue: Float = 1, steps: Int = 0, trackRange: ClosedRange<Float> = 0...1, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> RangeSliderState {
    let a = rememberSaveable(file: file, line: line, column: column) { mutableStateOf(startValue) }, b = rememberSaveable(file: file, line: line, column: column &+ 1) { mutableStateOf(endValue) }
    // As in Compose, the state keeps the steps and range it was first given.
    return remember(file: file, line: line, column: column) { RangeSliderState(a, b, steps, trackRange) }
}

public final class RangeSliderState {
    public static func Saver(steps: Int, trackRange: ClosedRange<Float>) -> SwiftMultiplatformRuntime.Saver<RangeSliderState, [Float]> {
        SwiftMultiplatformRuntime.Saver(save: { [$0.startValue, $0.endValue] }, restore: { RangeSliderState(startValue: $0[0], endValue: $0[1], steps: steps, trackRange: trackRange) })
    }
    public let steps: Int, trackRange: ClosedRange<Float>
    let tickFractions: [Float]
    private let start: MutableState<Float>, end: MutableState<Float>
    private let widths = (mutableStateOf(CGFloat(0)), mutableStateOf(CGFloat(0))), dragging = mutableStateOf(false), focus = (mutableStateOf(false), mutableStateOf(false))
    var isStartFocused: Bool { get { focus.0.value } set { if focus.0.untrackedValue != newValue { focus.0.value = newValue } } }
    var isEndFocused: Bool { get { focus.1.value } set { if focus.1.untrackedValue != newValue { focus.1.value = newValue } } }
    var isRtl = false, totalWidth: CGFloat = 0, rawOffsetStart: CGFloat = 0, rawOffsetEnd: CGFloat = 0
    private var most: CGFloat = 0, least: CGFloat = 0

    public convenience init(startValue: Float = 0, endValue: Float = 1, steps: Int = 0, trackRange: ClosedRange<Float> = 0...1) { self.init(mutableStateOf(startValue), mutableStateOf(endValue), steps, trackRange) }
    init(_ start: MutableState<Float>, _ end: MutableState<Float>, _ steps: Int, _ range: ClosedRange<Float>) {
        self.start = start; self.end = end; self.steps = steps; trackRange = range; tickFractions = stepsToTickFractions(steps)
        let a = start.value.clamped(range), b = end.value.clamped(range)
        if start.value != min(a, b) { start.value = min(a, b) }
        if end.value != max(a, b) { end.value = max(a, b) }
    }
    public var startValue: Float {
        get { start.value }
        set { let v = snapValueToTick(newValue.clamped(trackRange.lowerBound...max(end.untrackedValue, trackRange.lowerBound)), tickFractions, trackRange); if start.untrackedValue != v { start.value = v } }
    }
    public var endValue: Float {
        get { end.value }
        set { let v = snapValueToTick(newValue.clamped(min(start.untrackedValue, trackRange.upperBound)...trackRange.upperBound), tickFractions, trackRange); if end.untrackedValue != v { end.value = v } }
    }
    var startThumbWidth: CGFloat { get { widths.0.value } set { widths.0.value = newValue } }
    var endThumbWidth: CGFloat { get { widths.1.value } set { widths.1.value = newValue } }
    var isDragging: Bool { get { dragging.value } set { dragging.value = newValue } }
    var coercedStartValueAsFraction: Float { calcFraction(trackRange.lowerBound, trackRange.upperBound, startValue) }
    var coercedEndValueAsFraction: Float { calcFraction(trackRange.lowerBound, trackRange.upperBound, endValue) }
    var startSteps: Int { Int((Float(steps) * coercedEndValueAsFraction).rounded(.down)) }
    var endSteps: Int { Int((Float(steps) * (1 - coercedStartValueAsFraction)).rounded(.down)) }

    private func userValue(_ at: CGFloat) -> Float { trackRange.lowerBound + (trackRange.upperBound - trackRange.lowerBound) * calcFraction(Float(least), Float(most), Float(at)) }
    private func offset(_ value: Float) -> CGFloat { least + (most - least) * CGFloat(calcFraction(trackRange.lowerBound, trackRange.upperBound, value)) }

    func onDrag(_ isStart: Bool, _ by: CGFloat, _ onValueChange: (ClosedRange<Float>) -> Void) {
        let a = startValue, b = endValue, new: ClosedRange<Float>
        if isStart {
            rawOffsetStart += by; rawOffsetEnd = offset(b)
            new = min(snapValueToTick(userValue(min(max(rawOffsetStart, least), rawOffsetEnd)), tickFractions, trackRange), b)...b
        } else {
            rawOffsetEnd += by; rawOffsetStart = offset(a)
            new = a...max(snapValueToTick(userValue(min(max(rawOffsetEnd, rawOffsetStart), most)), tickFractions, trackRange), a)
        }
        if new != a...b { onValueChange(new) }
    }
    func updateMinMax() {
        if isDragging { return }
        most = max(totalWidth - endThumbWidth / 2, 0); least = min(startThumbWidth / 2, most)
        rawOffsetStart = offset(startValue); rawOffsetEnd = offset(endValue)
    }
}

/// As AbsSeekBar in Compose: the later of two equally near steps.
func nearestStepForProgress(_ target: Float, _ steps: Int, _ range: ClosedRange<Float>) -> Float {
    var new = target
    if steps > 0 {
        var distance = target
        for i in 0...(steps + 1) {
            let step = range.lowerBound + (range.upperBound - range.lowerBound) * (Float(i) / Float(steps + 1))
            if abs(step - target) <= distance { distance = abs(step - target); new = step }
        }
    }
    return new
}
private func stepsToTickFractions(_ steps: Int) -> [Float] { steps == 0 ? [] : (0...(steps + 1)).map { Float($0) / Float(steps + 1) } }
private func calcFraction(_ a: Float, _ b: Float, _ at: Float) -> Float { b - a == 0 ? 0 : min(max((at - a) / (b - a), 0), 1) }
private func snapValueToTick(_ v: Float, _ ticks: [Float], _ range: ClosedRange<Float>) -> Float {
    let low = Double(range.lowerBound), length = Double(range.upperBound) - low
    return ticks.indices.map { Float(low + length * Double($0) / Double(ticks.count - 1)) }.min { abs($0 - v) < abs($1 - v) } ?? v
}
private extension Float { func clamped(_ r: ClosedRange<Float>) -> Float { min(max(self, r.lowerBound), r.upperBound) } }

/// The track's corner radius, for whoever places something on it.
let CornerSizeAlignmentLine = VerticalAlignmentLine(merger: min)

public func rememberSliderState(value: Float = 0, steps: Int = 0, trackRange: ClosedRange<Float> = 0...1, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> SliderState {
    let kept = rememberSaveable(file: file, line: line, column: column) { mutableStateOf(value) }
    return remember(file: file, line: line, column: column) { SliderState(kept, steps, trackRange) }
}

public final class SliderState: DraggableState {
    public static func Saver(steps: Int, trackRange: ClosedRange<Float>) -> SwiftMultiplatformRuntime.Saver<SliderState, Float> {
        SwiftMultiplatformRuntime.Saver(save: { $0.value }, restore: { SliderState(value: $0, steps: steps, trackRange: trackRange) })
    }
    public func dispatchRawDelta(_ delta: CGFloat) { dispatchRawDelta(delta, nil) }
    /// The finger's deltas and `drag`'s take turns here: a finger stops a drag of the app's.
    private(set) lazy var turns = DefaultDraggableState { [weak self] d in self?.dispatchRawDelta(d, self?.gestureChange) }
    var gestureChange: ((Float) -> Void)?
    var byFinger = false
    /// Kotlin's `drag(dragPriority) { dragBy(pixels) }`: moves the value while `isDragging` is true.
    @MainActor public func drag(_ dragPriority: MutatePriority = .default, _ block: @escaping @MainActor ((CGFloat) -> Void) async -> Void) async {
        await turns.drag(dragPriority) { [self] _ in
            isDragging = true
            defer { isDragging = byFinger }      // a finger that took over keeps it
            await block { [weak self] d in if !Task.isCancelled { self?.dispatchRawDelta(d, nil) } }
        }
    }
    public let steps: Int, trackRange: ClosedRange<Float>
    /// Whether a value goes to the nearest step.
    public var shouldAutoSnap = true
    private let valueState: MutableState<Float>
    private let dragging = mutableStateOf(false), thumb = mutableStateOf(CGFloat(0)), tall = mutableStateOf(CGFloat(0)), focus = mutableStateOf(false)
    /// The thumb has the focus: with the inset focus ring it is larger by the ring's room.
    var isFocused: Bool { get { focus.value } set { if focus.untrackedValue != newValue { focus.value = newValue } } }
    let tickFractions: [Float]
    var isRtl = false, totalWidth: CGFloat = 0, totalHeight: CGFloat = 0, orientation = Orientation.horizontal, reverseVerticalDirection = false
    private var rawOffset: CGFloat = 0, pressOffset: CGFloat = 0

    public convenience init(value: Float = 0, steps: Int = 0, trackRange: ClosedRange<Float> = 0...1) { self.init(mutableStateOf(value), steps, trackRange) }
    init(_ value: MutableState<Float>, _ steps: Int, _ range: ClosedRange<Float>) {
        valueState = value; self.steps = steps; trackRange = range
        tickFractions = stepsToTickFractions(steps)
    }
    public var value: Float {
        get { valueState.value }
        set { let v = shouldAutoSnap ? snapped(newValue) : newValue; if valueState.untrackedValue != v { valueState.value = v } }
    }
    public internal(set) var isDragging: Bool { get { dragging.value } set { dragging.value = newValue } }
    var thumbWidth: CGFloat { get { thumb.value } set { thumb.value = newValue } }
    var thumbHeight: CGFloat { get { tall.value } set { tall.value = newValue } }
    public var coercedValueAsFraction: Float {
        calcFraction(trackRange.lowerBound, trackRange.upperBound, value.clamped(trackRange))
    }
    var isAtAnEnd: Bool { coercedValueAsFraction == tickFractions.first || coercedValueAsFraction == tickFractions.last }

    private func snapped(_ v: Float) -> Float {
        snapValueToTick(v.clamped(trackRange), tickFractions, trackRange)
    }
    func onPress(_ at: CGPoint) { pressOffset = (orientation == .vertical ? (reverseVerticalDirection ? totalHeight - at.y : at.y) : isRtl ? totalWidth - at.x : at.x) - rawOffset }
    func dispatchRawDelta(_ delta: CGFloat, _ onValueChange: ((Float) -> Void)?) {
        let total = orientation == .vertical ? totalHeight : totalWidth, thumb = orientation == .vertical ? thumbHeight : thumbWidth
        let most = max(total - thumb / 2, 0), least = min(thumb / 2, most)
        rawOffset += delta + pressOffset; pressOffset = 0
        let part = most == least ? 0 : Float((min(max(rawOffset, least), most) - least) / (most - least))
        let new = snapped(trackRange.lowerBound + (trackRange.upperBound - trackRange.lowerBound) * part)
        if new != value { if let onValueChange { onValueChange(new) } else { value = new } }
    }
}

public struct SliderColors: Equatable {
    public var thumbColor, activeTrackColor, activeTickColor, inactiveTrackColor, inactiveTickColor, disabledThumbColor, disabledActiveTrackColor, disabledActiveTickColor, disabledInactiveTrackColor,
        disabledInactiveTickColor: Color
    public init(thumbColor: Color, activeTrackColor: Color, activeTickColor: Color, inactiveTrackColor: Color, inactiveTickColor: Color, disabledThumbColor: Color, disabledActiveTrackColor: Color, disabledActiveTickColor: Color, disabledInactiveTrackColor: Color, disabledInactiveTickColor: Color) {
        self.thumbColor = thumbColor; self.activeTrackColor = activeTrackColor; self.activeTickColor = activeTickColor; self.inactiveTrackColor = inactiveTrackColor; self.inactiveTickColor = inactiveTickColor; self.disabledThumbColor = disabledThumbColor; self.disabledActiveTrackColor = disabledActiveTrackColor; self.disabledActiveTickColor = disabledActiveTickColor; self.disabledInactiveTrackColor = disabledInactiveTrackColor; self.disabledInactiveTickColor = disabledInactiveTickColor
    }
    public func copy(thumbColor: Color? = nil, activeTrackColor: Color? = nil, activeTickColor: Color? = nil, inactiveTrackColor: Color? = nil, inactiveTickColor: Color? = nil, disabledThumbColor: Color? = nil, disabledActiveTrackColor: Color? = nil, disabledActiveTickColor: Color? = nil, disabledInactiveTrackColor: Color? = nil, disabledInactiveTickColor: Color? = nil) -> SliderColors {
        SliderColors(thumbColor: thumbColor.specified ?? self.thumbColor, activeTrackColor: activeTrackColor.specified ?? self.activeTrackColor, activeTickColor: activeTickColor.specified ?? self.activeTickColor, inactiveTrackColor: inactiveTrackColor.specified ?? self.inactiveTrackColor, inactiveTickColor: inactiveTickColor.specified ?? self.inactiveTickColor, disabledThumbColor: disabledThumbColor.specified ?? self.disabledThumbColor, disabledActiveTrackColor: disabledActiveTrackColor.specified ?? self.disabledActiveTrackColor, disabledActiveTickColor: disabledActiveTickColor.specified ?? self.disabledActiveTickColor, disabledInactiveTrackColor: disabledInactiveTrackColor.specified ?? self.disabledInactiveTrackColor, disabledInactiveTickColor: disabledInactiveTickColor.specified ?? self.disabledInactiveTickColor)
    }
    func thumb(_ enabled: Bool) -> Color { enabled ? thumbColor : disabledThumbColor }
    func track(_ enabled: Bool, active: Bool) -> Color { enabled ? (active ? activeTrackColor : inactiveTrackColor) : active ? disabledActiveTrackColor : disabledInactiveTrackColor }
    func tick(_ enabled: Bool, active: Bool) -> Color { enabled ? (active ? activeTickColor : inactiveTickColor) : active ? disabledActiveTickColor : disabledInactiveTickColor }
}

public enum SliderDefaults {
    public static let TrackStopIndicatorSize = SliderTokens.stopIndicatorSize
    public static let TickSize = SliderTokens.stopIndicatorSize
    public static func colors(thumbColor: Color? = nil, activeTrackColor: Color? = nil, activeTickColor: Color? = nil, inactiveTrackColor: Color? = nil, inactiveTickColor: Color? = nil, disabledThumbColor: Color? = nil,
                              disabledActiveTrackColor: Color? = nil, disabledActiveTickColor: Color? = nil, disabledInactiveTrackColor: Color? = nil, disabledInactiveTickColor: Color? = nil) -> SliderColors {
        // Compose's takeOrElse: an unspecified colour means the default.
        let thumbColor = thumbColor.specified
        let activeTrackColor = activeTrackColor.specified
        let activeTickColor = activeTickColor.specified
        let inactiveTrackColor = inactiveTrackColor.specified
        let inactiveTickColor = inactiveTickColor.specified
        let disabledThumbColor = disabledThumbColor.specified
        let disabledActiveTrackColor = disabledActiveTrackColor.specified
        let disabledActiveTickColor = disabledActiveTickColor.specified
        let disabledInactiveTrackColor = disabledInactiveTrackColor.specified
        let disabledInactiveTickColor = disabledInactiveTickColor.specified
        typealias T = SliderTokens
        let c = LocalMaterialColorScheme.current
        let offActive = T.disabledActiveTrackColor(c).copy(alpha: T.disabledActiveTrackOpacity), offInactive = T.disabledInactiveTrackColor(c).copy(alpha: T.disabledInactiveTrackOpacity)
        return SliderColors(thumbColor: thumbColor ?? T.handleColor(c), activeTrackColor: activeTrackColor ?? T.activeTrackColor(c), activeTickColor: activeTickColor ?? T.inactiveTrackColor(c),
            inactiveTrackColor: inactiveTrackColor ?? T.inactiveTrackColor(c), inactiveTickColor: inactiveTickColor ?? T.activeTrackColor(c),
            disabledThumbColor: disabledThumbColor ?? T.disabledHandleColor(c).copy(alpha: T.disabledHandleOpacity).compositeOver(c.surface), disabledActiveTrackColor: disabledActiveTrackColor ?? offActive,
            disabledActiveTickColor: disabledActiveTickColor ?? offInactive, disabledInactiveTrackColor: disabledInactiveTrackColor ?? offInactive, disabledInactiveTickColor: disabledInactiveTickColor ?? offActive)
    }

    /// The bar that is dragged. It gets half as wide while it is held.
    public static func Thumb(interactionSource: MutableInteractionSource, isVertical: Bool = false, modifier: Modifier = .empty, colors: SliderColors? = nil, enabled: Bool = true,
                             thumbSize: CGSize? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [interactionSource, isVertical, modifier, colors as Any, enabled, thumbSize as Any]) {
            let c = colors ?? SliderDefaults.colors()
            let thumbSize = thumbSize ?? (isVertical ? CGSize(width: SliderTokens.handleHeight, height: SliderTokens.handleWidth) : CGSize(width: SliderTokens.handleWidth, height: SliderTokens.handleHeight))
            let held = interactionSource.collectIsPressedAsState().value || interactionSource.collectIsDraggedAsState().value || interactionSource.collectIsFocusedAsState().value
            Box(modifier.size(thumbSize).hoverable(interactionSource).pointerHoverIcon(.Hand), contentAlignment: .center, file: file, line: line, column: column) {
                Spacer(Modifier.empty.size(CGSize(width: held && !isVertical ? thumbSize.width / 2 : thumbSize.width, height: held && isVertical ? thumbSize.height / 2 : thumbSize.height)).background(c.thumb(enabled), shape: SliderTokens.handleShape(LocalMaterialShapes.current)))
            }
        }
    }

    public typealias DrawStop = (DrawScope, CGPoint) -> Void
    public typealias DrawTick = (DrawScope, CGPoint, Color) -> Void
    /// The dot at a track's end and on each step.
    public static func drawStopIndicator(_ s: DrawScope, offset: CGPoint, size: CGFloat, color: Color) { s.drawCircle(color, radius: size / 2, center: offset) }

    /// The two parts of the track with a gap for the thumb, a dot for each step and one at the end.
    /// Giving `trackCornerSize`, even as nil, also shrinks the outer corners near an end, as Compose's second overload.
    public static func Track(_ sliderState: SliderState, modifier: Modifier = .empty, trackCornerSize: CGFloat?? = .none, colors: SliderColors? = nil, enabled: Bool = true, drawStopIndicator: DrawStop?? = .none,
                             drawTick: DrawTick? = nil, thumbTrackGapSize: CGFloat = 6, trackInsideCornerSize: CGFloat = 2, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        let shrinks: Bool, corner: CGFloat?
        if case .some(let given) = trackCornerSize { shrinks = true; corner = given } else { shrinks = false; corner = nil }
        restartable(siteKey(file, line, column), [sliderState, modifier, corner as Any, shrinks, colors as Any, enabled, drawStopIndicator.map { SameFunction($0) } as Any, SameFunction(drawTick), thumbTrackGapSize, trackInsideCornerSize]) {
            TrackImpl(sliderState, modifier, corner, colors, enabled, drawStopIndicator, drawTick, thumbTrackGapSize, trackInsideCornerSize, shrinks: shrinks,
                      centered: false, file, line, column)
        }
    }

    /// A track whose coloured part grows from the middle.
    public static func CenteredTrack(_ sliderState: SliderState, modifier: Modifier = .empty, trackCornerSize: CGFloat? = nil, colors: SliderColors? = nil, enabled: Bool = true, drawStopIndicator: DrawStop?? = .none,
                                     drawTick: DrawTick? = nil, thumbTrackGapSize: CGFloat = 6, trackInsideCornerSize: CGFloat = 2, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [sliderState, modifier, trackCornerSize as Any, colors as Any, enabled, drawStopIndicator.map { SameFunction($0) } as Any, SameFunction(drawTick), thumbTrackGapSize, trackInsideCornerSize]) {
            TrackImpl(sliderState, modifier, trackCornerSize, colors, enabled, drawStopIndicator, drawTick, thumbTrackGapSize, trackInsideCornerSize, shrinks: true, centered: true, file, line, column)
        }
    }

    /// The track of a RangeSlider.
    public static func Track(_ rangeSliderState: RangeSliderState, modifier: Modifier = .empty, trackCornerSize: CGFloat? = nil, colors: SliderColors? = nil, enabled: Bool = true, drawStopIndicator: DrawStop?? = .none,
                             drawTick: DrawTick? = nil, thumbTrackGapSize: CGFloat = 6, trackInsideCornerSize: CGFloat = 2, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [rangeSliderState, modifier, trackCornerSize as Any, colors as Any, enabled, drawStopIndicator.map { SameFunction($0) } as Any, SameFunction(drawTick), thumbTrackGapSize, trackInsideCornerSize]) {
            let c = colors ?? SliderDefaults.colors(), state = rangeSliderState, rtl = LocalLayoutDirection.current == .rtl, end = c.track(enabled, active: true)
            let stop = drawStopIndicator ?? { SliderDefaults.drawStopIndicator($0, offset: $1, size: TrackStopIndicatorSize, color: end) }
            let pads: (CGFloat, CGFloat) = isInsetFocusRingTheme ? (rangeSliderState.isStartFocused ? InsetFocusRingPadding : 0, rangeSliderState.isEndFocused ? InsetFocusRingPadding : 0) : (0, 0)
            Canvas(modifier.fillMaxWidth().height(SliderTokens.inactiveTrackHeight).cornerLine(nil, vertical: false, file, line, column), file: file, line: line, column: column) { s in
                s.drawTrack(state.tickFractions, state.coercedStartValueAsFraction, state.coercedEndValueAsFraction, c, enabled, startThumb: state.startThumbWidth, endThumb: state.endThumbWidth,
                            startSpace: thumbTrackGapSize + pads.0, endSpace: thumbTrackGapSize + pads.1, inside: trackInsideCornerSize, corner: trackCornerSize ?? s.size.height / 2, stop, drawTick, isRange: true, shrinks: false, vertical: false, centered: false, rtl: rtl)
            }
        }
    }

    private static func TrackImpl(_ state: SliderState, _ modifier: Modifier, _ trackCornerSize: CGFloat?, _ colors: SliderColors?, _ enabled: Bool, _ drawStopIndicator: DrawStop??, _ drawTick: DrawTick?, _ space: CGFloat,
                                  _ inside: CGFloat, shrinks: Bool, centered: Bool, _ file: StaticString, _ line: UInt, _ column: UInt) {
        let c = colors ?? SliderDefaults.colors(), rtl = LocalLayoutDirection.current == .rtl, vertical = state.orientation == .vertical, end = c.track(enabled, active: true)
        let stop = drawStopIndicator ?? { SliderDefaults.drawStopIndicator($0, offset: $1, size: TrackStopIndicatorSize, color: end) }
        var m = vertical ? modifier.width(SliderTokens.inactiveTrackHeight).fillMaxHeight() : modifier.fillMaxWidth().height(SliderTokens.inactiveTrackHeight)
        if vertical, state.reverseVerticalDirection { m = m.scale(1, -1) }
        let pad: CGFloat = isInsetFocusRingTheme && state.isFocused ? InsetFocusRingPadding : 0
        Canvas(m.cornerLine(trackCornerSize, vertical: vertical, file, line, column), file: file, line: line, column: column) { s in
            let f = state.coercedValueAsFraction, thumb = vertical ? state.thumbHeight : state.thumbWidth
            s.drawTrack(state.tickFractions, 0, f, c, enabled, startThumb: centered && f <= 0.5 ? thumb : 0, endThumb: centered && f < 0.5 ? 0 : thumb, startSpace: centered ? space + pad : 0, endSpace: space + pad, inside: inside,
                        corner: trackCornerSize ?? (vertical ? s.size.width : s.size.height) / 2, stop, drawTick, isRange: false, shrinks: shrinks, vertical: vertical, centered: centered, rtl: rtl)
        }
    }
}

private let InsetFocusRingPadding: CGFloat = 4

/// Where the theme shows the focus as an inset ring: the ring round the thumb, with room for it.
private func sliderFocusRing(_ ring: Bool, _ source: InteractionSource, _ focused: Bool, _ file: StaticString, _ line: UInt, _ column: UInt) -> Modifier {
    guard ring else { return .empty }
    return Modifier.empty.indication(source, ripple(focusRingShape: SliderTokens.handleShape(LocalMaterialShapes.current), enablePressIndication: false, enableFocusIndication: true,
                                                    enableHoverIndication: false, enableDragIndication: false))
        .padding(focused ? InsetFocusRingPadding : 0)
}

private extension DrawScope {
    /// Everything is worked out along the track, from its start; right to left only mirrors it.
    func drawTrack(_ ticks: [Float], _ from: Float, _ to: Float, _ colors: SliderColors, _ enabled: Bool, startThumb: CGFloat, endThumb: CGFloat, startSpace: CGFloat, endSpace: CGFloat, inside: CGFloat, corner: CGFloat,
                   _ stop: SliderDefaults.DrawStop?, _ tick: SliderDefaults.DrawTick?, isRange: Bool, shrinks: Bool, vertical: Bool, centered: Bool, rtl: Bool) {
        let length = vertical ? size.height : size.width, middle = length / 2, rtl = rtl && !vertical, both = centered || isRange
        func place(_ f: Float) -> CGFloat {
            !ticks.isEmpty && f != ticks.first && f != ticks.last ? (length - corner * 2) * CGFloat(f) + corner : length * CGFloat(f)
        }
        func at(_ x: CGFloat) -> CGPoint { vertical ? CGPoint(x: size.width / 2, y: x) : CGPoint(x: rtl ? length - x : x, y: size.height / 2) }
        func part(_ a: CGFloat, _ b: CGFloat, _ start: CGFloat, _ end: CGFloat, _ color: Color) {
            let p = Path()
            if vertical { p.addRoundRect(CGRect(x: 0, y: a, width: size.width, height: b - a), topLeft: start, topRight: start, bottomRight: end, bottomLeft: end) } else {
                let l = rtl ? end : start, r = rtl ? start : end
                p.addRoundRect(CGRect(x: rtl ? length - b : a, y: 0, width: b - a, height: size.height), topLeft: l, topRight: r, bottomRight: r, bottomLeft: l)
            }
            drawPath(p, color: color)
        }
        let valueStart = place(from), valueEnd = place(to), startGap = startSpace > 0 ? startThumb / 2 + startSpace : 0, endGap = endSpace > 0 ? endThumb / 2 + endSpace : 0
        let edge = !shrinks || !ticks.isEmpty ? corner : 0, off = colors.track(enabled, active: false)
        let low = centered ? min(valueEnd, middle) : valueStart, high = centered ? max(valueEnd, middle) : valueEnd
        if both, low > startGap + edge { part(0, low - startGap, corner, inside, off); stop?(self, at(corner)) }
        if high < length - endGap - edge { part(high + endGap, length, inside, corner, off); stop?(self, at(length - corner)) }
        let a = centered ? low + (low < middle ? startGap : 0) : isRange ? valueStart + startGap : 0, b = centered ? high - (high > middle ? endGap : 0) : valueEnd - endGap
        let first = both ? inside : corner
        if b - a > (!shrinks || !ticks.isEmpty ? (rtl ? inside : first) : 0) { part(a, b, first, inside, colors.track(enabled, active: true)) }
        for (i, t) in ticks.enumerated() {
            if stop != nil, i == ticks.count - 1 || (both && i == 0) { continue }
            let x = corner + (length - corner * 2) * CGFloat(t), after = valueEnd > middle
            func near(_ y: CGFloat, _ gap: CGFloat) -> Bool { x >= y - gap && x <= y + gap }
            if centered && near(middle, after ? startGap : endGap) || isRange && near(valueStart, startGap) || near(valueEnd, centered && !after ? startGap : endGap) { continue }
            let color = colors.tick(enabled, active: x >= a && x <= b)
            if let tick { tick(self, at(x), color) } else { SliderDefaults.drawStopIndicator(self, offset: at(x), size: SliderDefaults.TickSize, color: color) }
        }
    }
}

private extension Modifier {
    __consuming func cornerLine(_ corner: CGFloat?, vertical: Bool, _ file: StaticString, _ line: UInt, _ column: UInt) -> Modifier {
        layout(file: file, line: line, column: column) { m, k in
            let p = m.measure(k)
            return SwiftMultiplatform.layout(p.width, p.height, alignmentLines: [CornerSizeAlignmentLine: corner.map { PixelGrid.round($0) } ?? PixelGrid.halved(vertical ? p.width : p.height)]) { _ in p.place(x: 0, y: 0) }
        }
    }

    /// Arrows move a step, or a hundredth; Page Up and Down ten times that; Home and End go to the ends.
    __consuming func slideOnKeyEvents(_ enabled: Bool, _ steps: Int, _ range: ClosedRange<Float>, _ reversed: Bool, _ vertical: Bool, _ value: @escaping () -> Float, _ change: @escaping (Float) -> Void,
                          _ finished: @escaping () -> Void, length: Float? = nil, _ file: StaticString, _ line: UInt, _ column: UInt) -> Modifier {
        onKeyEvent(file: file, line: line, column: column) { e in
            guard enabled else { return false }
            let count = steps > 0 ? steps + 1 : 100, delta = (length ?? range.upperBound - range.lowerBound) / Float(count), sign: Float = reversed ? -1 : 1, page = Float(min(max(count / 10, 1), 10))
            let by: Float
            switch e.key {
            case .MoveHome, .MoveEnd, .NumPadMoveHome, .NumPadMoveEnd: by = 0
            case .DirectionUp where vertical, .NumPadDirectionUp where vertical: by = -sign * delta
            case .DirectionDown where vertical, .NumPadDirectionDown where vertical: by = sign * delta
            case .DirectionRight where !vertical, .NumPadDirectionRight where !vertical: by = sign * delta
            case .DirectionLeft where !vertical, .NumPadDirectionLeft where !vertical: by = -sign * delta
            case .PageUp, .NumPadPageUp: by = vertical ? -page * sign * delta : page * delta
            case .PageDown, .NumPadPageDown: by = vertical ? page * sign * delta : -page * delta
            default: return false
            }
            switch e.type {
            case .keyDown: change(e.key == .MoveHome || e.key == .NumPadMoveHome ? range.lowerBound : e.key == .MoveEnd || e.key == .NumPadMoveEnd ? range.upperBound : (value() + by).clamped(range))
            case .keyUp: finished()
            default: return false
            }
            return true
        }
    }

    __consuming func rangeSliderThumbSemantics(_ state: RangeSliderState, _ isStart: Bool, _ enabled: Bool, _ onValueChange: @escaping (ClosedRange<Float>) -> Void, _ finished: @escaping () -> Void) -> Modifier {
        let a = state.startValue, b = state.endValue, value = isStart ? a : b, range = isStart ? state.trackRange.lowerBound...b : a...state.trackRange.upperBound, steps = isStart ? state.startSteps : state.endSteps
        return semantics { s in
            if !enabled { s.disabled() }
            s.stateDescription = "\(Float(Int((value * 100).rounded())) / 100)"
            s.setProgress { target in
                let new = nearestStepForProgress(target.clamped(range), steps, range)
                if new == value { return false }
                onValueChange(isStart ? new...b : a...new); finished()
                return true
            }
        }.increaseSemanticsBounds(vertical: false).progressSemantics(value, valueRange: range, steps: steps)
    }

    __consuming func sliderSemantics(_ state: SliderState, _ enabled: Bool, _ onValueChange: @escaping (Float) -> Void, _ finished: @escaping () -> Void) -> Modifier {
        let value = state.value, range = state.trackRange
        return semantics { s in
            if !enabled { s.disabled() }
            let hundredths = Int((value * 100).rounded())
            s.stateDescription = "\(Float(hundredths) / 100)"
            s.setProgress { target in
                let new = nearestStepForProgress(min(max(target, range.lowerBound), range.upperBound), state.steps, range)
                if new == state.value { return false }
                onValueChange(new); finished()
                return true
            }
        }.increaseSemanticsBounds(vertical: state.orientation == .vertical).progressSemantics(value, valueRange: range, steps: state.steps)
    }
}
#endif
