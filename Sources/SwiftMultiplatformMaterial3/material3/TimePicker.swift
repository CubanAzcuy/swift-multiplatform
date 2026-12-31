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
// Modified for SwiftMultiplatform: translated to Swift. English strings; only the updated AM/PM toggle (ComposeMaterial3Flags.isUpdatedTimepickerToggleEnabled is always on); no BlendMode, the numbers under the selector are drawn twice.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

// MARK: - The pickers

/// A clock dial to choose a time on.
public func TimePicker(state: TimePickerState, modifier: Modifier = .empty, colors: TimePickerColors? = nil, layoutType: TimePickerLayoutType? = nil,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [state, modifier, colors as Any, layoutType as Any]) {
        TimePickerImpl(state: state, modifier: modifier, colors: colors ?? TimePickerDefaults.colors(), layoutType: layoutType ?? TimePickerDefaults.layoutType(), shapes: nil,
                       file: file, line: line, column: column)
    }
}

/// The expressive clock dial.
public func TimePicker(state: TimePickerState, shapes: TimePickerShapes, modifier: Modifier = .empty, colors: TimePickerColors? = nil, layoutType: TimePickerLayoutType? = nil,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [state, modifier, colors as Any, layoutType as Any, shapes]) {
        TimePickerImpl(state: state, modifier: modifier, colors: colors ?? TimePickerDefaults.vibrantColors(), layoutType: layoutType ?? TimePickerDefaults.layoutType(), shapes: shapes,
                       file: file, line: line, column: column)
    }
}

/// Two text fields to type a time in.
public func TimeInput(state: TimePickerState, modifier: Modifier = .empty, colors: TimeInputColors? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [state, modifier, colors as Any]) {
        TimeInputImpl(modifier: modifier, colors: colors ?? TimeInputDefaults.colors(), timePickerState: state, file: file, line: line, column: column)
    }
}

public func TimeInput(state: TimePickerState, shapes: TimePickerShapes, modifier: Modifier = .empty, colors: TimeInputColors? = nil,
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [state, shapes, modifier, colors as Any]) {
        TimeInputImpl(modifier: modifier, colors: colors ?? TimeInputDefaults.vibrantColors(), timePickerState: state, shapes: shapes, file: file, line: line, column: column)
    }
}

/// The same with AM, PM and a toggle of the caller's in a column at its side.
public func TimeInput(state: TimePickerState, shapes: TimePickerShapes, toggle: @escaping () -> Void, modifier: Modifier = .empty, colors: TimeInputColors? = nil,
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [state, shapes, SameClosure(f: toggle), modifier, colors as Any]) {
        TimeInputImpl(modifier: modifier, colors: colors ?? TimeInputDefaults.vibrantColors(), timePickerState: state, shapes: shapes, toggle: toggle, file: file, line: line, column: column)
    }
}

/// Hour and minute chosen by scrolling. `rolls`: a flick rolls a wheel on until it slows down; false, as in Compose, takes it one number further.
public func TimeScroll(state: TimePickerState, shapes: TimePickerShapes, modifier: Modifier = .empty, colors: TimePickerColors? = nil, rolls: Bool = true,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [state, shapes, modifier, colors as Any, rolls]) {
        TimeScrollImpl(modifier: modifier, colors: colors ?? TimePickerDefaults.vibrantColors(), state: state, shapes: shapes, toggle: nil, rolls: rolls, file: file, line: line, column: column)
    }
}

public func TimeScroll(state: TimePickerState, shapes: TimePickerShapes, toggle: @escaping () -> Void, modifier: Modifier = .empty, colors: TimePickerColors? = nil, rolls: Bool = true,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [state, shapes, SameClosure(f: toggle), modifier, colors as Any, rolls]) {
        TimeScrollImpl(modifier: modifier, colors: colors ?? TimePickerDefaults.vibrantColors(), state: state, shapes: shapes, toggle: toggle, rolls: rolls, file: file, line: line, column: column)
    }
}

private func TimePickerImpl(state: TimePickerState, modifier: Modifier, colors: TimePickerColors, layoutType: TimePickerLayoutType, shapes: TimePickerShapes?,
                            file: StaticString, line: UInt, column: UInt) {
    let a11yServicesEnabled = LocalAccessibilityManager.current.isVoiceOverRunning || LocalAccessibilityManager.current.isSwitchControlRunning || LocalAccessibilityManager.current.isVoiceAccessRunning
    let autoSwitch = !a11yServicesEnabled && LocalInputModeManager.current.inputMode != .keyboard
    let userOverride = remember(file: file, line: line, column: column) { Ref<Bool?>(nil) }
    let analogState = remember(ObjectIdentifier(state), file: file, line: line, column: column) { AnalogTimePickerState(state, userOverride) }
    LaunchedEffect(state.hour, state.minute, file: file, line: line, column: column) { _ in
        if userOverride.value == true {
            analogState.hour = state.hour
            analogState.minute = state.minute
        }
        userOverride.value = true
    }
    if layoutType == .vertical {
        VerticalTimePicker(state: analogState, modifier: modifier, colors: colors, autoSwitchToMinute: autoSwitch, shapes: shapes, file: file, line: line, column: column)
    } else {
        HorizontalTimePicker(state: analogState, modifier: modifier, colors: colors, autoSwitchToMinute: autoSwitch, shapes: shapes, file: file, line: line, column: column)
    }
}

// MARK: - Defaults

public enum TimePickerDefaults {
    public static func colors(clockDialColor: Color? = nil, clockDialSelectedContentColor: Color? = nil, clockDialContentColor: Color? = nil, selectorColor: Color? = nil,
                              containerColor: Color? = nil, periodSelectorBorderColor: Color? = nil, periodSelectorSelectedContainerColor: Color? = nil,
                              periodSelectorContainerColor: Color? = nil, periodSelectorSelectedContentColor: Color? = nil, periodSelectorContentColor: Color? = nil,
                              timeSelectorSelectedContainerColor: Color? = nil, timeSelectorContainerColor: Color? = nil, timeSelectorSelectedContentColor: Color? = nil,
                              timeSelectorContentColor: Color? = nil) -> TimePickerColors {
        let s = LocalMaterialColorScheme.current, T = TimePickerTokens.self
        return TimePickerColors(
            clockDialColor: clockDialColor ?? T.clockDialColor(s), selectorColor: selectorColor ?? T.clockDialSelectorHandleContainerColor(s),
            containerColor: containerColor ?? T.containerColor(s), periodSelectorBorderColor: periodSelectorBorderColor ?? T.periodSelectorOutlineColor(s),
            clockDialSelectedContentColor: clockDialSelectedContentColor ?? T.clockDialSelectedLabelTextColor(s),
            clockDialContentColor: clockDialContentColor ?? T.clockDialUnselectedLabelTextColor(s),
            periodSelectorSelectedContainerColor: periodSelectorSelectedContainerColor ?? s.primaryContainer,
            periodSelectorContainerColor: periodSelectorContainerColor ?? s.surfaceContainerLowest,
            periodSelectorSelectedContentColor: periodSelectorSelectedContentColor ?? s.onPrimaryContainer,
            periodSelectorContentColor: periodSelectorContentColor ?? T.periodSelectorUnselectedLabelTextColor(s),
            timeSelectorSelectedContainerColor: timeSelectorSelectedContainerColor ?? T.timeSelectorSelectedContainerColor(s),
            timeSelectorContainerColor: timeSelectorContainerColor ?? T.timeSelectorUnselectedContainerColor(s),
            timeSelectorSelectedContentColor: timeSelectorSelectedContentColor ?? T.timeSelectorSelectedLabelTextColor(s),
            timeSelectorContentColor: timeSelectorContentColor ?? T.timeSelectorUnselectedLabelTextColor(s))
    }

    public static func vibrantColors(clockDialColor: Color? = nil, clockDialSelectedContentColor: Color? = nil, clockDialContentColor: Color? = nil, selectorColor: Color? = nil,
                                     containerColor: Color? = nil, periodSelectorBorderColor: Color? = nil, periodSelectorSelectedContainerColor: Color? = nil,
                                     periodSelectorContainerColor: Color? = nil, periodSelectorSelectedContentColor: Color? = nil, periodSelectorContentColor: Color? = nil,
                                     timeSelectorSelectedContainerColor: Color? = nil, timeSelectorContainerColor: Color? = nil, timeSelectorSelectedContentColor: Color? = nil,
                                     timeSelectorContentColor: Color? = nil) -> TimePickerColors {
        let s = LocalMaterialColorScheme.current
        return colors(clockDialColor: clockDialColor ?? s.surfaceContainerLowest, clockDialSelectedContentColor: clockDialSelectedContentColor,
                      clockDialContentColor: clockDialContentColor, selectorColor: selectorColor, containerColor: containerColor ?? s.surfaceContainer,
                      periodSelectorBorderColor: periodSelectorBorderColor, periodSelectorSelectedContainerColor: periodSelectorSelectedContainerColor,
                      periodSelectorContainerColor: periodSelectorContainerColor, periodSelectorSelectedContentColor: periodSelectorSelectedContentColor,
                      periodSelectorContentColor: periodSelectorContentColor, timeSelectorSelectedContainerColor: timeSelectorSelectedContainerColor ?? s.surfaceContainerLowest,
                      timeSelectorContainerColor: timeSelectorContainerColor ?? s.surfaceContainerLowest, timeSelectorSelectedContentColor: timeSelectorSelectedContentColor ?? s.primary,
                      timeSelectorContentColor: timeSelectorContentColor ?? s.onSurface)
    }

    /// Horizontal when the screen is wider than it is high.
    public static func layoutType() -> TimePickerLayoutType {
        let c = LocalConfiguration.current
        return c.screenHeightDp < c.screenWidthDp ? .horizontal : .vertical
    }

    public static func shapes(timeFieldShape: Shape? = nil, periodSelectorShape: Shape? = nil) -> TimePickerShapes {
        TimePickerShapes(timeFieldShape: timeFieldShape ?? LocalMaterialShapes.current.large, periodSelectorShape: periodSelectorShape ?? .circle)
    }
}

public enum TimeInputDefaults {
    public static func colors(containerColor: Color? = nil, periodSelectorBorderColor: Color? = nil, periodSelectorSelectedContainerColor: Color? = nil,
                              periodSelectorContainerColor: Color? = nil, periodSelectorSelectedContentColor: Color? = nil, periodSelectorContentColor: Color? = nil,
                              timeTextFieldColors: TextFieldColors? = nil) -> TimeInputColors {
        let s = LocalMaterialColorScheme.current, T = TimePickerTokens.self
        return TimeInputColors(
            containerColor: containerColor ?? T.containerColor(s), periodSelectorBorderColor: periodSelectorBorderColor ?? T.periodSelectorOutlineColor(s),
            periodSelectorSelectedContainerColor: periodSelectorSelectedContainerColor ?? s.primaryContainer,
            periodSelectorContainerColor: periodSelectorContainerColor ?? s.surfaceContainerLowest,
            periodSelectorSelectedContentColor: periodSelectorSelectedContentColor ?? s.onPrimaryContainer,
            periodSelectorContentColor: periodSelectorContentColor ?? T.periodSelectorUnselectedLabelTextColor(s),
            timeTextFieldColors: timeTextFieldColors ?? OutlinedTextFieldDefaults.colors(
                focusedTextColor: T.timeSelectorSelectedLabelTextColor(s), unfocusedTextColor: T.timeSelectorUnselectedLabelTextColor(s),
                focusedContainerColor: T.timeSelectorSelectedContainerColor(s), unfocusedContainerColor: T.timeSelectorUnselectedContainerColor(s),
                errorContainerColor: s.errorContainer, focusedBorderColor: s.outline, unfocusedBorderColor: s.outline, errorBorderColor: s.error))
    }

    public static func vibrantColors(containerColor: Color? = nil, periodSelectorBorderColor: Color? = nil, periodSelectorSelectedContainerColor: Color? = nil,
                                     periodSelectorContainerColor: Color? = nil, periodSelectorSelectedContentColor: Color? = nil, periodSelectorContentColor: Color? = nil,
                                     timeTextFieldColors: TextFieldColors? = nil) -> TimeInputColors {
        let s = LocalMaterialColorScheme.current
        return colors(containerColor: containerColor ?? s.surfaceContainer, periodSelectorBorderColor: periodSelectorBorderColor,
                      periodSelectorSelectedContainerColor: periodSelectorSelectedContainerColor, periodSelectorContainerColor: periodSelectorContainerColor,
                      periodSelectorSelectedContentColor: periodSelectorSelectedContentColor, periodSelectorContentColor: periodSelectorContentColor,
                      timeTextFieldColors: timeTextFieldColors ?? OutlinedTextFieldDefaults.colors(
                          focusedTextColor: s.primary, unfocusedTextColor: s.onSurface, focusedContainerColor: s.surfaceContainerLowest,
                          unfocusedContainerColor: s.surfaceContainerLowest, errorContainerColor: s.errorContainer, focusedBorderColor: s.primary,
                          unfocusedBorderColor: .clear, errorBorderColor: s.error))
    }

    public static func shapes(timeFieldShape: Shape? = nil, periodSelectorShape: Shape? = nil) -> TimePickerShapes {
        TimePickerDefaults.shapes(timeFieldShape: timeFieldShape, periodSelectorShape: periodSelectorShape)
    }
}

public struct TimePickerShapes: Equatable {
    public var timeFieldShape, periodSelectorShape: Shape
    public init(timeFieldShape: Shape, periodSelectorShape: Shape) { self.timeFieldShape = timeFieldShape; self.periodSelectorShape = periodSelectorShape }
}

public struct TimePickerColors: Equatable {
    public var clockDialColor, selectorColor, containerColor, periodSelectorBorderColor, clockDialSelectedContentColor, clockDialContentColor,
        periodSelectorSelectedContainerColor, periodSelectorContainerColor, periodSelectorSelectedContentColor, periodSelectorContentColor,
        timeSelectorSelectedContainerColor, timeSelectorContainerColor, timeSelectorSelectedContentColor, timeSelectorContentColor: Color

    public init(clockDialColor: Color, selectorColor: Color, containerColor: Color, periodSelectorBorderColor: Color, clockDialSelectedContentColor: Color, clockDialContentColor: Color, periodSelectorSelectedContainerColor: Color, periodSelectorContainerColor: Color, periodSelectorSelectedContentColor: Color, periodSelectorContentColor: Color, timeSelectorSelectedContainerColor: Color, timeSelectorContainerColor: Color, timeSelectorSelectedContentColor: Color, timeSelectorContentColor: Color) {
        self.clockDialColor = clockDialColor
        self.selectorColor = selectorColor
        self.containerColor = containerColor
        self.periodSelectorBorderColor = periodSelectorBorderColor
        self.clockDialSelectedContentColor = clockDialSelectedContentColor
        self.clockDialContentColor = clockDialContentColor
        self.periodSelectorSelectedContainerColor = periodSelectorSelectedContainerColor
        self.periodSelectorContainerColor = periodSelectorContainerColor
        self.periodSelectorSelectedContentColor = periodSelectorSelectedContentColor
        self.periodSelectorContentColor = periodSelectorContentColor
        self.timeSelectorSelectedContainerColor = timeSelectorSelectedContainerColor
        self.timeSelectorContainerColor = timeSelectorContainerColor
        self.timeSelectorSelectedContentColor = timeSelectorSelectedContentColor
        self.timeSelectorContentColor = timeSelectorContentColor
    }

    public func copy(clockDialColor: Color? = nil, selectorColor: Color? = nil, containerColor: Color? = nil, periodSelectorBorderColor: Color? = nil, clockDialSelectedContentColor: Color? = nil, clockDialContentColor: Color? = nil, periodSelectorSelectedContainerColor: Color? = nil, periodSelectorContainerColor: Color? = nil, periodSelectorSelectedContentColor: Color? = nil, periodSelectorContentColor: Color? = nil, timeSelectorSelectedContainerColor: Color? = nil, timeSelectorContainerColor: Color? = nil, timeSelectorSelectedContentColor: Color? = nil, timeSelectorContentColor: Color? = nil) -> TimePickerColors {
        var c = self
        c.clockDialColor = clockDialColor ?? c.containerColor      // Compose's default, odd as it is
        c.selectorColor = selectorColor ?? c.selectorColor
        c.containerColor = containerColor ?? c.containerColor
        c.periodSelectorBorderColor = periodSelectorBorderColor ?? c.periodSelectorBorderColor
        c.clockDialSelectedContentColor = clockDialSelectedContentColor ?? c.clockDialSelectedContentColor
        c.clockDialContentColor = clockDialContentColor ?? c.clockDialContentColor
        c.periodSelectorSelectedContainerColor = periodSelectorSelectedContainerColor ?? c.periodSelectorSelectedContainerColor
        c.periodSelectorContainerColor = periodSelectorContainerColor ?? c.periodSelectorContainerColor
        c.periodSelectorSelectedContentColor = periodSelectorSelectedContentColor ?? c.periodSelectorSelectedContentColor
        c.periodSelectorContentColor = periodSelectorContentColor ?? c.periodSelectorContentColor
        c.timeSelectorSelectedContainerColor = timeSelectorSelectedContainerColor ?? c.timeSelectorSelectedContainerColor
        c.timeSelectorContainerColor = timeSelectorContainerColor ?? c.timeSelectorContainerColor
        c.timeSelectorSelectedContentColor = timeSelectorSelectedContentColor ?? c.timeSelectorSelectedContentColor
        c.timeSelectorContentColor = timeSelectorContentColor ?? c.timeSelectorContentColor
        return c
    }

    func clockDialContentColor(selected: Bool) -> Color { selected ? clockDialSelectedContentColor : clockDialContentColor }

    /// The colours the selectors and the AM/PM toggle take when a clock dial's colours are what there is.
    func toTimeInputColors() -> TimeInputColors {
        TimeInputColors(containerColor: containerColor, periodSelectorBorderColor: periodSelectorBorderColor,
                        periodSelectorSelectedContainerColor: periodSelectorSelectedContainerColor, periodSelectorContainerColor: periodSelectorContainerColor,
                        periodSelectorSelectedContentColor: periodSelectorSelectedContentColor, periodSelectorContentColor: periodSelectorContentColor,
                        timeTextFieldColors: OutlinedTextFieldDefaults.colors(focusedTextColor: timeSelectorSelectedContentColor, unfocusedTextColor: timeSelectorContentColor,
                                                                              focusedContainerColor: timeSelectorSelectedContainerColor,
                                                                              unfocusedContainerColor: timeSelectorContainerColor))
    }
}

public struct TimeInputColors {
    public var containerColor, periodSelectorBorderColor, periodSelectorSelectedContainerColor, periodSelectorContainerColor,
        periodSelectorSelectedContentColor, periodSelectorContentColor: Color
    public var timeTextFieldColors: TextFieldColors

    public init(containerColor: Color, periodSelectorBorderColor: Color, periodSelectorSelectedContainerColor: Color, periodSelectorContainerColor: Color, periodSelectorSelectedContentColor: Color, periodSelectorContentColor: Color, timeTextFieldColors: TextFieldColors) {
        self.containerColor = containerColor
        self.periodSelectorBorderColor = periodSelectorBorderColor
        self.periodSelectorSelectedContainerColor = periodSelectorSelectedContainerColor
        self.periodSelectorContainerColor = periodSelectorContainerColor
        self.periodSelectorSelectedContentColor = periodSelectorSelectedContentColor
        self.periodSelectorContentColor = periodSelectorContentColor
        self.timeTextFieldColors = timeTextFieldColors
    }

    public func copy(containerColor: Color? = nil, periodSelectorBorderColor: Color? = nil, periodSelectorSelectedContainerColor: Color? = nil, periodSelectorContainerColor: Color? = nil, periodSelectorSelectedContentColor: Color? = nil, periodSelectorContentColor: Color? = nil, timeTextFieldColors: TextFieldColors? = nil) -> TimeInputColors {
        var c = self
        c.containerColor = containerColor ?? c.containerColor
        c.periodSelectorBorderColor = periodSelectorBorderColor ?? c.periodSelectorBorderColor
        c.periodSelectorSelectedContainerColor = periodSelectorSelectedContainerColor ?? c.periodSelectorSelectedContainerColor
        c.periodSelectorContainerColor = periodSelectorContainerColor ?? c.periodSelectorContainerColor
        c.periodSelectorSelectedContentColor = periodSelectorSelectedContentColor ?? c.periodSelectorSelectedContentColor
        c.periodSelectorContentColor = periodSelectorContentColor ?? c.periodSelectorContentColor
        c.timeTextFieldColors = timeTextFieldColors ?? c.timeTextFieldColors
        return c
    }

    func timeSelectorContainerColor(_ selected: Bool) -> Color { timeTextFieldColors.container(true, false, selected) }
    func timeSelectorContentColor(_ selected: Bool) -> Color { timeTextFieldColors.text(true, false, selected) }
}

// MARK: - State

public enum TimePickerLayoutType: Hashable {
    case horizontal, vertical
    public static let Horizontal = TimePickerLayoutType.horizontal, Vertical = TimePickerLayoutType.vertical
}

public enum TimePickerSelectionMode: Int, Hashable {
    case hour = 0, minute = 1
    public static let Hour = TimePickerSelectionMode.hour, Minute = TimePickerSelectionMode.minute
}

private let maxHourValue = 23, maxMinuteValue = 59

/// What a time picker remembers: the time, whether the clock has 24 hours, and which of hour and minute is being set.
/// Kotlin's interface and factory in one: an app's own state subclasses it and overrides the properties.
open class TimePickerState: RestorableValue {
    open var is24hour: Bool
    private let selectionState: MutableState<TimePickerSelectionMode>
    private let hourState, minuteState, hourInputState, minuteInputState: MutableState<Int>

    public init(initialHour: Int, initialMinute: Int, is24Hour: Bool, initialSelection: TimePickerSelectionMode = .hour) {
        precondition((0...maxHourValue).contains(initialHour), "initialHour should in [0..23] range")
        precondition((0...maxMinuteValue).contains(initialMinute), "initialMinute should be in [0..59] range")
        is24hour = is24Hour
        selectionState = mutableStateOf(initialSelection)
        hourState = mutableStateOf(initialHour); minuteState = mutableStateOf(initialMinute)
        hourInputState = mutableStateOf(initialHour); minuteInputState = mutableStateOf(initialMinute)
    }

    open var selection: TimePickerSelectionMode { get { selectionState.value } set { if selectionState.untrackedValue != newValue { selectionState.value = newValue } } }
    open var minute: Int { get { minuteState.value } set { minuteState.value = newValue; minuteInputState.value = newValue } }
    open var hour: Int { get { hourState.value } set { hourState.value = newValue; hourInputState.value = newValue } }
    open var hourInput: Int { get { hourInputState.value } set { if isValidHour(newValue) { hour = newValue }; hourInputState.value = newValue } }
    open var minuteInput: Int { get { minuteInputState.value } set { if (0...maxMinuteValue).contains(newValue) { minute = newValue }; minuteInputState.value = newValue } }

    public var savedValue: Any { [hourState.untrackedValue, minuteState.untrackedValue, is24hour, selectionState.untrackedValue.rawValue] as [Any] }
    public func restore(from saved: Any) {
        guard let a = saved as? [Any], a.count >= 3, let h = a[0] as? Int, let m = a[1] as? Int, let is24 = a[2] as? Bool else { return }
        hour = h; minute = m; is24hour = is24
        selection = a.count > 3 && a[3] as? Int == TimePickerSelectionMode.minute.rawValue ? .minute : .hour
    }
}

public extension TimePickerState {
    var isPm: Bool { hour >= 12 }
    var isHourInputValid: Bool { isValidHour(hourInput) }
    var isMinuteInputValid: Bool { (0...59).contains(minuteInput) }
    var isInputValid: Bool { isMinuteInputValid && isHourInputValid }
}

extension TimePickerState {
    func isValidHour(_ hour: Int) -> Bool { is24hour ? (0...maxHourValue).contains(hour) : isPm ? (12...maxHourValue).contains(hour) : (0...11).contains(hour) }
    var hourForDisplay: Int { is24hour ? hour % 24 : hour % 12 == 0 ? 12 : isPm ? hour - 12 : hour }
}

public func rememberTimePickerState(initialHour: Int = 0, initialMinute: Int = 0, is24Hour: Bool? = nil,
                                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> TimePickerState {
    let is24 = is24Hour ?? is24HourFormat
    return rememberSaveable(file: file, line: line, column: column) { TimePickerState(initialHour: initialHour, initialMinute: initialMinute, is24Hour: is24) }
}

private let fullCircle = Float.pi * 2, halfCircle = fullCircle / 2, quarterCircle = Float.pi / 2
private let radiansPerMinute = fullCircle / 60, radiansPerHour = fullCircle / 12

/// What the clock dial adds to a TimePickerState: the hand's angle and the focus of its parts.
private final class AnalogTimePickerState: TimePickerState {
    let state: TimePickerState
    private let userOverride: Ref<Bool?>
    private let diameter = mutableStateOf(CGFloat(0))
    private let dialFocusable = mutableStateOf(false)
    let dialFocusRequester = FocusRequester(), hourNodeFocusRequester = FocusRequester(), minuteNodeFocusRequester = FocusRequester(), amPmNodeFocusRequester = FocusRequester()
    private var hourAngle: Float, minuteAngle: Float
    private let anim: MutableState<Animatable<Float>>
    /// Compose's MutatorMutex: while an animation of the hand's own runs, the finger is not listened to.
    private var preventing = 0
    /// Read by the dial's gestures when they happen.
    var autoSwitchToMinute = true

    init(_ state: TimePickerState, _ userOverride: Ref<Bool?>) {
        self.state = state; self.userOverride = userOverride
        hourAngle = radiansPerHour * Float(state.hour % 12) - fullCircle / 4
        minuteAngle = radiansPerMinute * Float(state.minute) - fullCircle / 4
        anim = mutableStateOf(Animatable(state.selection == .hour ? hourAngle : minuteAngle, converter: .float))
        super.init(initialHour: state.hour, initialMinute: state.minute, is24Hour: state.is24hour)
    }

    var currentDiameter: CGFloat { get { diameter.value } set { if diameter.untrackedValue != newValue { diameter.value = newValue } } }
    var isDialFocusable: Bool { get { dialFocusable.value } set { if dialFocusable.untrackedValue != newValue { dialFocusable.value = newValue } } }
    var currentAngle: Float { anim.value.value }

    override var minute: Int { get { state.minute } set { state.minute = newValue } }
    override var hour: Int { get { state.hour } set { state.hour = newValue } }
    override var is24hour: Bool { get { state.is24hour } set { state.is24hour = newValue } }
    override var selection: TimePickerSelectionMode { get { state.selection } set { state.selection = newValue } }
    override var minuteInput: Int {
        get { state.minute }
        set {
            minuteAngle = radiansPerMinute * Float(newValue) - fullCircle / 4
            state.minute = newValue
            if selection == .minute { anim.value = Animatable(minuteAngle, converter: .float) }
        }
    }
    override var hourInput: Int {
        get { state.hour }
        set {
            hourAngle = radiansPerHour * Float(newValue % 12) - fullCircle / 4
            state.hour = newValue
            if selection == .hour { anim.value = Animatable(hourAngle, converter: .float) }
        }
    }

    var clockFaceValues: [Int] { selection == .minute ? minutes : hours }

    private func normalize(_ angle: Float) -> Float {
        let a = angle.truncatingRemainder(dividingBy: fullCircle)
        return a < 0 ? a + fullCircle : a
    }
    private func endValueForAnimation(_ new: Float) -> Float {
        let value = anim.value.value
        var diff = value - new
        while diff > halfCircle { diff -= fullCircle }
        while diff <= -halfCircle { diff += fullCircle }
        return value - diff
    }
    private func preventingUserInput(_ end: Float, _ spec: AnimationSpec) async {
        preventing += 1
        defer { preventing -= 1 }
        _ = await anim.value.animateTo(end, animationSpec: spec)
    }
    func animateToCurrent(_ spec: AnimationSpec) async {
        let angle = selection == .hour ? hourAngle : minuteAngle
        if normalize(anim.value.targetValue) == normalize(angle) { return }
        await preventingUserInput(endValueForAnimation(angle), spec)
    }
    func onGestureEnd(_ spec: AnimationSpec) async {
        await preventingUserInput(endValueForAnimation(selection == .hour ? hourAngle : minuteAngle), spec)
    }
    /// False where the finger isn't listened to just now.
    @MainActor
    func rotateTo(_ angle: Float, _ spec: AnimationSpec, animate: Bool = false) async -> Bool {
        userOverride.value = false
        if preventing > 0 { return false }
        if selection == .hour {
            hourAngle = Float(toHour(angle) % 12) * radiansPerHour
            state.hourInput = toHour(hourAngle) % 12 + (isPm ? 12 : 0)
        } else {
            minuteAngle = Float(toMinute(angle)) * radiansPerMinute
            state.minuteInput = toMinute(minuteAngle)
        }
        if !animate { anim.value.snapTo(offsetAngle(angle)); return true }
        // Taken over by a drag or another tap: this one goes no further.
        return await anim.value.animateTo(endValueForAnimation(offsetAngle(angle)), animationSpec: spec).endReason != .interrupted
    }
    private func toHour(_ a: Float) -> Int { Int((a + radiansPerHour / 2 + quarterCircle) / radiansPerHour) % 12 }
    private func toMinute(_ a: Float) -> Int { Int((a + radiansPerMinute / 2 + quarterCircle) / radiansPerMinute) % 60 }
    private func offsetAngle(_ a: Float) -> Float { let r = a + quarterCircle; return r < 0 ? r + fullCircle : r }

    /// In the 24 hour clock the inner ring is the other half of the day.
    func moveSelector(_ x: CGFloat, _ y: CGFloat, maxDist: CGFloat, center: CGPoint) {
        if selection == .hour && is24hour {
            let distance = hypot(center.x - x, center.y - y)
            if isPm { hour -= distance >= maxDist ? 12 : 0 }
            else { hour += distance < maxDist ? 12 : 0 }
        }
    }

    @MainActor
    func onTap(_ x: CGFloat, _ y: CGFloat, maxDist: CGFloat, autoSwitchToMinute: Bool, center: CGPoint, spec: AnimationSpec) async {
        var angle = angleOf(y - center.y, x - center.x)
        if selection == .minute { angle = (angle / radiansPerMinute / 5).rounded() * 5 * radiansPerMinute }
        else { angle = (angle / radiansPerHour).rounded() * radiansPerHour }
        moveSelector(x, y, maxDist: maxDist, center: center)
        if !(await rotateTo(angle, spec, animate: true)) { return }
        if selection == .hour && autoSwitchToMinute { try? await Task.sleep(nanoseconds: 100_000_000) }
        if autoSwitchToMinute { selection = .minute }
    }

    /// Where the middle of the selector's circle is, from the dial's top left.
    var selectorPos: CGPoint {
        let diameter = currentDiameter, scale = diameter / TimePickerTokens.clockDialContainerSize
        let handleRadius = TimePickerTokens.clockDialSelectorHandleContainerSize / 2 * scale
        let ratio = is24hour && isPm && selection == .hour ? innerCircleToSizeRatio : outerCircleToSizeRatio
        let length = max(diameter * ratio - handleRadius, 0) + handleRadius
        return CGPoint(x: length * CGFloat(cos(currentAngle)) + diameter / 2, y: length * CGFloat(sin(currentAngle)) + diameter / 2)
    }
    var selectorRadius: CGFloat { TimePickerTokens.clockDialSelectorHandleContainerSize / 2 * currentDiameter / TimePickerTokens.clockDialContainerSize }
}

private func angleOf(_ y: CGFloat, _ x: CGFloat) -> Float {
    let r = Float(atan2(y, x)) - quarterCircle
    return r < 0 ? r + fullCircle : r
}

// MARK: - Sizes

private let outerCircleDiameter: CGFloat = 101, innerCircleDiameter: CGFloat = 69
private var outerCircleToSizeRatio: CGFloat { outerCircleDiameter / TimePickerTokens.clockDialContainerSize }
private var innerCircleToSizeRatio: CGFloat { innerCircleDiameter / TimePickerTokens.clockDialContainerSize }
private let clockDisplayBottomMargin: CGFloat = 36, clockFaceBottomMargin: CGFloat = 24, displaySeparatorWidth: CGFloat = 24, supportLabelTop: CGFloat = 7
private let maxDistance: CGFloat = 74, minimumInteractiveSize: CGFloat = 48
private let periodTogglePaddingSmall: CGFloat = 4
private let timePickerMaxHeight: CGFloat = 384, timePickerMidHeight: CGFloat = 330, clockDialMidContainerSize: CGFloat = 238
let clockDialMinContainerSize: CGFloat = 200
private let vibrantTimeFieldWidth: CGFloat = 100, vibrantTimeFieldWidthPortrait: CGFloat = 132, vibrantTimeFieldHeight: CGFloat = 120, vibrantSeparatorWidth: CGFloat = 16
private let vibrantPeriodToggleWidth: CGFloat = 56, vibrantPeriodToggleHeight: CGFloat = 120, uncontainedTimeFieldHeight: CGFloat = 136, uncontainedScrollFieldItemHeight: CGFloat = 60
private let uncontainedToggleHeight: CGFloat = 140, vibrantPeriodToggleHorizontalHeight: CGFloat = 40, vibrantPeriodTogglePadding: CGFloat = 8, vibrantPeriodToggleLargePadding: CGFloat = 16
private let vibrantHorizontalTimePickerGap: CGFloat = 52, vibrantVerticalTimePickerGap: CGFloat = 12
private let minutes = [0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55]
private let hours = [12, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]
private let extraHours = hours.map { $0 % 12 + 12 }

private extension Optional where Wrapped == TimePickerShapes {
    func orVibrant<T>(_ value: T, _ vibrant: T) -> T { self == nil ? value : vibrant }
}

// MARK: - Layouts

private func VerticalTimePicker(state: AnalogTimePickerState, modifier: Modifier, colors: TimePickerColors, autoSwitchToMinute: Bool, shapes: TimePickerShapes?,
                                file: StaticString, line: UInt, column: UInt) {
    Column(modifier.semantics(file: file, line: line, column: column) { $0.isTraversalGroup = true }, horizontalAlignment: .center, file: file, line: line, column: column) {
        VerticalClockDisplay(state, colors, shapes)
        Spacer(Modifier.empty.height(shapes.orVibrant(clockDisplayBottomMargin, vibrantVerticalTimePickerGap)))
        ClockFace(modifier: Modifier.empty.size(TimePickerTokens.clockDialContainerSize, TimePickerTokens.clockDialContainerSize), state: state, colors: colors, autoSwitchToMinute: autoSwitchToMinute)
        Spacer(Modifier.empty.height(shapes.orVibrant(clockFaceBottomMargin, 0)))
    }
}

private func HorizontalTimePicker(state: AnalogTimePickerState, modifier: Modifier, colors: TimePickerColors, autoSwitchToMinute: Bool, shapes: TimePickerShapes?,
                                  file: StaticString, line: UInt, column: UInt) {
    Row(modifier.semantics(file: file, line: line, column: column) { $0.isTraversalGroup = true }, verticalAlignment: .center, file: file, line: line, column: column) {
        HorizontalClockDisplay(state, colors, shapes)
        Spacer(Modifier.empty.width(shapes.orVibrant(clockDisplayBottomMargin, vibrantHorizontalTimePickerGap)))
        let size = TimePickerTokens.clockDialContainerSize
        ClockFace(modifier: shapes != nil ? Modifier.empty.size(size, size) : Modifier.empty.layout { measurable, constraints in
            let side = constraints.maxH >= timePickerMaxHeight ? size : constraints.maxH >= timePickerMidHeight ? clockDialMidContainerSize : clockDialMinContainerSize
            let placeable = measurable.measure(.fixed(width: side, height: side))
            return layout(placeable.width, placeable.height) { _ in placeable.place(x: 0, y: 0) }
        }, state: state, colors: colors, autoSwitchToMinute: autoSwitchToMinute)
    }
}

// MARK: - Input and scroll

/// Kotlin's toIntOrNull: the digits of any script, which the fields show in the locale's.
private func digitsValue(_ text: String) -> Int? {
    var value = 0
    if text.isEmpty { return nil }
    for c in text {
        guard let d = c.wholeNumberValue, (0...9).contains(d), value <= 999 else { return nil }
        value = value * 10 + d
    }
    return value
}

private func shouldSwitchFocusToMinute(_ event: KeyEvent, _ hourState: TextFieldState, _ state: TimePickerState) -> Bool {
    let isDigit = (48...57).contains(Int(event.utf16CodePoint))
    let isCursorAtEnd = hourState.selection.start == 2 && hourState.text.utf16.count == 2
    let valid = digitsValue(hourState.text).map { state.is24hour ? (0...23).contains($0) : (1...12).contains($0) } ?? false
    return isDigit && isCursorAtEnd && valid
}

private func timeTextStyle(_ colors: TimeInputColors, _ shapes: TimePickerShapes?) -> TextStyle {
    let type = LocalMaterialTypography.current
    var style = shapes.orVibrant(TimeInputTokens.timeFieldLabelTextFont(type), type.displayLarge)
    style.textAlign = .center; style.color = colors.timeSelectorContentColor(true)
    return style
}

private func TimeInputImpl(modifier: Modifier, colors: TimeInputColors, timePickerState: TimePickerState, shapes: TimePickerShapes? = nil, toggle: (() -> Void)? = nil,
                           file: StaticString, line: UInt, column: UInt) {
    func hourTextValue() -> String { (timePickerState.isHourInputValid ? timePickerState.hourForDisplay : timePickerState.hourInput).toLocalString(minDigits: 2) }
    func minuteTextValue() -> String { (timePickerState.isMinuteInputValid ? timePickerState.minute : timePickerState.minuteInput).toLocalString(minDigits: 2) }
    let hourState = rememberTextFieldState(hourTextValue(), initialSelection: .Zero, file: file, line: line, column: column)
    let minuteState = rememberTextFieldState(minuteTextValue(), initialSelection: .Zero, file: file, line: line, column: column &+ 1)
    let hourUserOverride = remember(file: file, line: line, column: column) { Ref<Bool?>(nil) }
    let minuteUserOverride = remember(file: file, line: line, column: column &+ 1) { Ref<Bool?>(nil) }
    LaunchedEffect(timePickerState.hour, file: file, line: line, column: column) { _ in
        if hourUserOverride.value == true {
            let text = hourTextValue()
            if hourState.text != text { hourState.edit { $0.replace(0, $0.length, text); $0.placeCursorBeforeCharAt(0) } }
        }
        hourUserOverride.value = true
    }
    LaunchedEffect(timePickerState.minute, file: file, line: line, column: column &+ 1) { _ in
        if minuteUserOverride.value == true {
            let text = minuteTextValue()
            if minuteState.text != text { minuteState.edit { $0.replace(0, $0.length, text); $0.placeCursorBeforeCharAt(0) } }
        }
        minuteUserOverride.value = true
    }
    let fieldHeight = toggle != nil ? uncontainedTimeFieldHeight : vibrantTimeFieldHeight
    Row(modifier.semantics(file: file, line: line, column: column) { $0.isTraversalGroup = true }, verticalAlignment: .top, file: file, line: line, column: column) {
        let textStyle = timeTextStyle(colors, shapes)
        let a11yServicesEnabled = LocalAccessibilityManager.current.isVoiceOverRunning || LocalAccessibilityManager.current.isSwitchControlRunning || LocalAccessibilityManager.current.isVoiceAccessRunning
        let errorHandler = TimeInputErrorHandler(haptics: LocalHapticFeedback.current, view: LocalView.current, isTouchExplorationEnabled: a11yServicesEnabled)
        let hourTransformation = remember(ObjectIdentifier(timePickerState)) { TimeInputTransformation(.hour, timePickerState, hourUserOverride) }
        hourTransformation.a11yServicesEnabled = a11yServicesEnabled; hourTransformation.errorHandler = errorHandler
        let minuteTransformation = remember(ObjectIdentifier(timePickerState), column: 1) { TimeInputTransformation(.minute, timePickerState, minuteUserOverride) }
        minuteTransformation.a11yServicesEnabled = a11yServicesEnabled; minuteTransformation.errorHandler = errorHandler
        CompositionLocalProvider(LocalTextStyle.provides(textStyle), LocalLayoutDirection.provides(.ltr)) {
            Row {
                TimePickerTextField(modifier: Modifier.empty.onKeyEvent { event in
                    if shouldSwitchFocusToMinute(event, hourState, timePickerState) && timePickerState.isHourInputValid { timePickerState.selection = .minute }
                    return false
                }, textFieldState: hourState, timePickerState: timePickerState, selection: .hour,
                                    keyboardOptions: KeyboardOptions(keyboardType: .number, imeAction: .next),
                                    onKeyboardAction: { _ in if timePickerState.isHourInputValid { timePickerState.selection = .minute } },
                                    inputTransformation: hourTransformation, colors: colors, shapes: shapes, vibrantHeight: fieldHeight)
                DisplaySeparator(Modifier.empty.size(shapes.orVibrant(displaySeparatorWidth, vibrantSeparatorWidth), shapes.orVibrant(TimeInputTokens.periodSelectorContainerHeight, fieldHeight)))
                TimePickerTextField(modifier: .empty, textFieldState: minuteState, timePickerState: timePickerState, selection: .minute,
                                    keyboardOptions: KeyboardOptions(keyboardType: .number, imeAction: .done), onKeyboardAction: nil,
                                    inputTransformation: minuteTransformation, colors: colors, shapes: shapes, vibrantHeight: fieldHeight)
            }
        }
        PeriodColumn(timePickerState, colors, shapes, toggle)
    }
}

/// What stands beside the fields: the column with the caller's toggle, or AM and PM.
private func PeriodColumn(_ state: TimePickerState, _ colors: TimeInputColors, _ shapes: TimePickerShapes?, _ toggle: (() -> Void)?) {
    if let toggle {
        SideControlColumn(modifier: Modifier.empty.padding(start: periodTogglePaddingSmall).height(uncontainedToggleHeight), state: state, colors: colors, toggle: toggle)
    } else if !state.is24hour {
        Box(Modifier.empty.padding(start: shapes.orVibrant(periodTogglePaddingSmall, vibrantPeriodTogglePadding))) {
            VerticalPeriodToggle(modifier: Modifier.empty.size(shapes.orVibrant(TimeInputTokens.periodSelectorContainerWidth, vibrantPeriodToggleWidth),
                                                               shapes.orVibrant(TimeInputTokens.periodSelectorContainerHeight, vibrantPeriodToggleHeight)),
                                 state: state, colors: colors, shapes: shapes)
        }
    }
}

private func TimeScrollImpl(modifier: Modifier, colors: TimePickerColors, state: TimePickerState, shapes: TimePickerShapes, toggle: (() -> Void)?, rolls: Bool,
                            file: StaticString, line: UInt, column: UInt) {
    let hourState = rememberScrollFieldState(itemCount: state.is24hour ? 24 : 12, index: state.is24hour ? state.hour : (state.hour % 12 == 0 ? 11 : state.hour % 12 - 1),
                                             file: file, line: line, column: column)
    let minuteState = rememberScrollFieldState(itemCount: 60, index: state.minute, file: file, line: line, column: column &+ 1)
    LaunchedEffect(hourState.selectedOption, file: file, line: line, column: column) { _ in
        let option = hourState.selectedOption
        let hour = state.is24hour ? option : (option + 1) % 12 + (state.isPm ? 12 : 0)
        state.hour = hour
    }
    LaunchedEffect(minuteState.selectedOption, file: file, line: line, column: column &+ 1) { _ in state.minute = minuteState.selectedOption }
    LaunchedEffect(state.hour, file: file, line: line, column: column &+ 2) { _ in
        let option = state.is24hour ? state.hour : (state.hour % 12 == 0 ? 11 : state.hour % 12 - 1)
        // Compose jumps there always, which would end a roll at the first hour it passes.
        if !rolls || (hourState.selectedOption != option && !hourState.isScrollInProgress) { hourState.scrollToOption(option) }
    }
    LaunchedEffect(state.minute, file: file, line: line, column: column &+ 3) { _ in
        if minuteState.selectedOption != state.minute && !minuteState.isScrollInProgress { minuteState.scrollToOption(state.minute) }
    }
    let fieldHeight = toggle != nil ? uncontainedTimeFieldHeight : vibrantTimeFieldHeight
    let itemHeight = toggle != nil ? uncontainedScrollFieldItemHeight : ScrollFieldDefaults.ItemHeight
    Row(modifier.semantics(file: file, line: line, column: column) { $0.isTraversalGroup = true }, verticalAlignment: .top, file: file, line: line, column: column) {
        let inputColors = colors.toTimeInputColors()
        let textStyle = timeTextStyle(inputColors, shapes)
        let hourSuffix = state.is24hour ? composeString("m3c_time_picker_hour_24h_suffix", "%1$d hours") : composeString("m3c_time_picker_hour_suffix", "%1$d o'clock")
        CompositionLocalProvider(LocalTextStyle.provides(textStyle), LocalLayoutDirection.provides(.ltr)) {
            let fieldColors = ScrollFieldDefaults.colors()
            ScrollFieldImpl(state: hourState, contentDescription: composeString("m3c_time_picker_hour_selection", "Select hour"), modifier: Modifier.empty.size(100, fieldHeight), colors: fieldColors,
                            fieldAccessibilityDescription: { formatString(hourSuffix, state.is24hour ? $0 : $0 + 1) }, itemHeight: itemHeight, flingBehavior: rolls ? nil : ScrollFieldDefaults.steppingFlingBehavior(hourState),
                            field: { index, selected, enabled in ScrollFieldDefaults.Item(index: state.is24hour ? index : index + 1, selected: selected, enabled: enabled) })
            DisplaySeparator(Modifier.empty.size(vibrantSeparatorWidth, fieldHeight))
            ScrollFieldImpl(state: minuteState, contentDescription: composeString("m3c_time_picker_minute_selection", "Select minutes"), modifier: Modifier.empty.size(100, fieldHeight), colors: fieldColors,
                            fieldAccessibilityDescription: { formatString(composeString("m3c_time_picker_minute_suffix", "%1$d minutes"), $0) }, itemHeight: itemHeight, flingBehavior: rolls ? nil : ScrollFieldDefaults.steppingFlingBehavior(minuteState))
        }
        PeriodColumn(state, inputColors, shapes, toggle)
    }
}

// MARK: - The display above the dial

private func HorizontalClockDisplay(_ state: AnalogTimePickerState, _ colors: TimePickerColors, _ shapes: TimePickerShapes?) {
    Column(verticalArrangement: .center) {
        ClockDisplayNumbers(state, colors, shapes)
        if !state.is24hour {
            Box(Modifier.empty.padding(top: vibrantPeriodToggleLargePadding)) {
                HorizontalPeriodToggle(modifier: Modifier.empty.size(TimePickerTokens.periodSelectorHorizontalContainerWidth,
                                                                     shapes.orVibrant(TimePickerTokens.periodSelectorHorizontalContainerHeight, vibrantPeriodToggleHorizontalHeight)),
                                       state: state, colors: colors.toTimeInputColors(), shapes: shapes)
            }
        }
    }
}

private func VerticalClockDisplay(_ state: AnalogTimePickerState, _ colors: TimePickerColors, _ shapes: TimePickerShapes?) {
    Row(horizontalArrangement: .center) {
        ClockDisplayNumbers(state, colors, shapes)
        if !state.is24hour {
            Box(Modifier.empty.padding(start: shapes.orVibrant(periodTogglePaddingSmall, vibrantPeriodToggleLargePadding))) {
                VerticalPeriodToggle(modifier: Modifier.empty.size(shapes.orVibrant(TimePickerTokens.periodSelectorVerticalContainerWidth, vibrantPeriodToggleWidth),
                                                                   shapes.orVibrant(TimePickerTokens.periodSelectorVerticalContainerHeight, vibrantPeriodToggleHeight)),
                                     state: state, colors: colors.toTimeInputColors(), shapes: shapes)
            }
        }
    }
}

private func ClockDisplayNumbers(_ state: AnalogTimePickerState, _ colors: TimePickerColors, _ shapes: TimePickerShapes?) {
    let isPortrait = TimePickerDefaults.layoutType() == .vertical
    let width = shapes.orVibrant(TimePickerTokens.timeSelectorContainerWidth, isPortrait && state.is24hour ? vibrantTimeFieldWidthPortrait : vibrantTimeFieldWidth)
    let height = shapes.orVibrant(TimePickerTokens.timeSelectorContainerHeight, vibrantTimeFieldHeight)
    let onActivate = { state.isDialFocusable = true }
    CompositionLocalProvider(LocalTextStyle.provides(TimePickerTokens.timeSelectorLabelTextFont(LocalMaterialTypography.current)), LocalLayoutDirection.provides(.ltr)) {
        Row {
            TimeSelector(modifier: Modifier.empty.size(width, height).onFocusChanged { if $0.isFocused { state.isDialFocusable = false } }.focusRequester(state.hourNodeFocusRequester),
                         value: state.hourForDisplay, timePickerState: state, selection: .hour, colors: colors.toTimeInputColors(), isValid: true, shapes: shapes,
                         onSelectorActivated: onActivate)
            DisplaySeparator(Modifier.empty.size(shapes.orVibrant(displaySeparatorWidth, vibrantSeparatorWidth),
                                                 shapes.orVibrant(TimePickerTokens.periodSelectorVerticalContainerHeight, vibrantTimeFieldHeight)))
            TimeSelector(modifier: Modifier.empty.size(width, height).onFocusChanged { if $0.isFocused { state.isDialFocusable = false } }
                             .focusProperties { if state.isDialFocusable { $0.down = state.dialFocusRequester } }.focusRequester(state.minuteNodeFocusRequester),
                         value: state.minute, timePickerState: state, selection: .minute, colors: colors.toTimeInputColors(), isValid: true, shapes: shapes,
                         onSelectorActivated: onActivate)
        }
    }
}

// MARK: - AM and PM

private func HorizontalPeriodToggle(modifier: Modifier, state: TimePickerState, colors: TimeInputColors, shapes: TimePickerShapes?) {
    let gap = shapes.orVibrant(periodTogglePaddingSmall, vibrantSeparatorWidth)
    PeriodToggleImpl(modifier: modifier, state: state, colors: colors, toggle: nil) { measurables, constraints in
        let room = constraints.copy(minWidth: 0, maxWidth: max(0, PixelGrid.halved(constraints.maxW - gap)), minHeight: 0)
        let items = measurables.map { $0.measure(room) }
        return layout(constraints.maxW, constraints.maxH) { _ in
            guard items.count == 2 else { return }
            items[0].place(x: 0, y: 0)
            items[1].place(x: items[0].width + gap, y: 0)
        }
    }
}

private func VerticalPeriodToggle(modifier: Modifier, state: TimePickerState, colors: TimeInputColors, shapes: TimePickerShapes?) {
    let gap = shapes.orVibrant(periodTogglePaddingSmall, vibrantPeriodTogglePadding)
    PeriodToggleImpl(modifier: modifier, state: state, colors: colors, toggle: nil) { measurables, constraints in
        let room = constraints.copy(minWidth: 0, minHeight: 0, maxHeight: max(0, PixelGrid.halved(constraints.maxH - gap)))
        let items = measurables.map { $0.measure(room) }
        return layout(constraints.maxW, constraints.maxH) { _ in
            guard items.count == 2 else { return }
            items[0].place(x: 0, y: 0)
            items[1].place(x: 0, y: items[0].height + gap)
        }
    }
}

private func SideControlColumn(modifier: Modifier, state: TimePickerState, colors: TimeInputColors, toggle: @escaping () -> Void) {
    PeriodToggleImpl(modifier: modifier, state: state, colors: colors, toggle: toggle) { measurables, constraints in
        let target = minimumInteractiveSize
        let room = Constraints(minW: 0, maxW: constraints.maxW, minH: target, maxH: target)
        let items = measurables.map { $0.measure(room) }
        let columnWidth = min(max(max(items.map { $0.width }.max() ?? 0, target), constraints.minW), constraints.maxW)
        return layout(columnWidth, constraints.maxH) { _ in
            func place(_ i: Int, _ y: CGFloat) { items[i].place(x: PixelGrid.halved(columnWidth - items[i].width), y: y) }
            if items.count == 3 { place(0, -4); place(1, 44); place(2, 92) }
            else if items.count == 1 { place(0, 84) }
            else {
                let top = PixelGrid.halved(constraints.maxH - CGFloat(items.count) * target)
                for i in items.indices { place(i, top + CGFloat(i) * target) }
            }
        }
    }
}

private func PeriodToggleImpl(modifier: Modifier, state: TimePickerState, colors: TimeInputColors, toggle: (() -> Void)?,
                              measurePolicy: @escaping ([Measurable], Constraints) -> MeasureResult) {
    var style = TimePickerTokens.periodSelectorLabelTextFont(LocalMaterialTypography.current)
    let plain = style
    style.role.weight = .bold
    let bold = style
    var m = modifier.onFocusChanged { if $0.isFocused { (state as? AnalogTimePickerState)?.isDialFocusable = false } }
        .semantics { $0.isTraversalGroup = true; $0.contentDescription = composeString("m3c_time_picker_period_toggle_description", "Select AM or PM") }
        .selectableGroup()
    if let analog = state as? AnalogTimePickerState { m = m.focusRequester(analog.amPmNodeFocusRequester) }
    Layout(m, content: {
        if !state.is24hour {
            let am = { if state.isPm && state.isHourInputValid { state.hour -= 12 } }
            let pm = { if !state.isPm && state.isHourInputValid { state.hour += 12 } }
            if toggle != nil {
                SideControlItem(checked: !state.isPm, onClick: am, colors: colors) { Text(composeString("m3c_time_picker_am", "AM"), style: state.isPm ? plain : bold) }
                SideControlItem(checked: state.isPm, onClick: pm, colors: colors) { Text(composeString("m3c_time_picker_pm", "PM"), style: state.isPm ? bold : plain) }
            } else {
                ToggleItem(checked: !state.isPm, onClick: am, colors: colors) { Text(composeString("m3c_time_picker_am", "AM"), style: state.isPm ? plain : bold) }
                ToggleItem(checked: state.isPm, onClick: pm, colors: colors) { Text(composeString("m3c_time_picker_pm", "PM"), style: state.isPm ? bold : plain) }
            }
        }
        toggle?()
    }, measurePolicy: measurePolicy)
}

private func periodToggleColors(_ colors: TimeInputColors) -> ToggleButtonColors {
    ToggleButtonDefaults.colors(containerColor: colors.periodSelectorContainerColor, contentColor: colors.periodSelectorContentColor,
                                checkedContainerColor: colors.periodSelectorSelectedContainerColor, checkedContentColor: colors.periodSelectorSelectedContentColor)
}
private var periodToggleShapes: ToggleButtonShapes { ToggleButtonShapes(shape: .circle, pressedShape: .rounded(12), checkedShape: .rounded(12)) }

private func SideControlItem(checked: Bool, onClick: @escaping () -> Void, colors: TimeInputColors, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                             content: @escaping () -> Void) {
    CompositionLocalProvider(LocalMinimumInteractiveComponentSize.provides(minimumInteractiveSize), file: file, line: line, column: column) {
        Box(Modifier.empty.defaultMinSize(minWidth: minimumInteractiveSize, minHeight: minimumInteractiveSize), contentAlignment: .center) {
            ToggleButton(checked: checked, onCheckedChange: { _ in onClick() },
                         modifier: Modifier.empty.zIndex(checked ? 0 : 1).height(40).defaultMinSize(minWidth: 40).semantics { $0.selected = checked },
                         shapes: periodToggleShapes, colors: periodToggleColors(colors), contentPadding: EdgeInsets(horizontal: 4, vertical: 0), content: content)
        }
    }
}

private func ToggleItem(checked: Bool, onClick: @escaping () -> Void, colors: TimeInputColors, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                        content: @escaping () -> Void) {
    ToggleButton(checked: checked, onCheckedChange: { _ in onClick() }, modifier: Modifier.empty.zIndex(checked ? 0 : 1).fillMaxSize().semantics { $0.selected = checked },
                 shapes: periodToggleShapes, colors: periodToggleColors(colors), contentPadding: EdgeInsets(all: 0), file: file, line: line, column: column, content: content)
}

// MARK: - Selectors and fields

private func DisplaySeparator(_ modifier: Modifier, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    var style = LocalTextStyle.current
    style.textAlign = .center
    style.paragraph.lineHeightStyle = LineHeightStyle(alignment: .center, trim: .both)
    Box(modifier.clearAndSetSemantics(file: file, line: line, column: column) { _ in }, contentAlignment: .center, file: file, line: line, column: column) {
        Text(":", modifier: Modifier.empty.offset(y: -4), style: style, color: TimeInputTokens.timeFieldSeparatorColor(LocalMaterialColorScheme.current))
    }
}

private func TimeSelector(modifier: Modifier, value: Int, timePickerState: TimePickerState, selection: TimePickerSelectionMode, colors: TimeInputColors, isValid: Bool,
                          shapes: TimePickerShapes?, onSelectorActivated: @escaping () -> Void = {}, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let selected = timePickerState.selection == selection
    let description = selection == .hour ? composeString("m3c_time_picker_hour_selection", "Select hour") : composeString("m3c_time_picker_minute_selection", "Select minutes")
    let scheme = LocalMaterialColorScheme.current
    let container = isValid ? colors.timeSelectorContainerColor(selected) : scheme.errorContainer
    let content = isValid ? colors.timeSelectorContentColor(selected) : scheme.onErrorContainer
    let border = shapes != nil && selected ? BorderStroke(2, isValid ? scheme.primary : scheme.error) : nil
    let valueDescription = numberContentDescription(selection: selection, is24Hour: timePickerState.is24hour, number: value)
    selectableSurface(selected, {
        if selection != timePickerState.selection { timePickerState.selection = selection }
        onSelectorActivated()
    }, modifier.semantics(mergeDescendants: true, file: file, line: line, column: column) { $0.role = .radioButton; $0.contentDescription = description }, true,
                      shapes?.timeFieldShape ?? TimePickerTokens.timeSelectorContainerShape(LocalMaterialShapes.current), container, border, file, line, column) {
        Box(contentAlignment: .center) {
            Text(value.toLocalString(minDigits: 2), modifier: Modifier.empty.semantics { $0.contentDescription = valueDescription }, color: content)
        }
    }
}

// MARK: - The clock dial

private func ClockFace(modifier: Modifier, state: AnalogTimePickerState, colors: TimePickerColors, autoSwitchToMinute: Bool,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let focusManager = LocalFocusManager.current
    let requesters = remember(file: file, line: line, column: column) { (firstOuter: FocusRequester(), lastOuter: FocusRequester(), firstInner: FocusRequester(), lastInner: FocusRequester()) }
    state.autoSwitchToMinute = autoSwitchToMinute
    let spatial = MotionSchemeKeyTokens.defaultSpatial
    // The hand turns to the other value when the selection changes.
    let shown = remember(ObjectIdentifier(state), file: file, line: line, column: column) { Ref<TimePickerSelectionMode>(state.selection) }
    LaunchedEffect(state.selection, file: file, line: line, column: column) { _ in
        if shown.value != state.selection { shown.value = state.selection; await state.animateToCurrent(spatial) }
    }
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    let gestures = Modifier.empty.pointerInput(ObjectIdentifier(state)) { input in
        var offset = CGPoint.zero
        try await input.detectDragGestures(onDragStart: { offset = $0 }, onDragEnd: {
            scope.launch {
                if state.autoSwitchToMinute { state.selection = .minute }
                await state.onGestureEnd(spatial)
            }
        }, onDrag: { change, _ in
            offset = change.position
            let at = offset
            scope.launch {
                let center = CGPoint(x: state.currentDiameter / 2, y: state.currentDiameter / 2)
                if await state.rotateTo(angleOf(at.y - center.y, at.x - center.x), spatial) {
                    state.moveSelector(at.x, at.y, maxDist: maxDistance * state.currentDiameter / TimePickerTokens.clockDialContainerSize, center: center)
                }
            }
        })
    }.pointerInput(ObjectIdentifier(state), 1) { input in
        try await input.detectTapGestures(onPress: { _, _ in focusManager.clearFocus() }, onTap: { at in
            focusManager.clearFocus()
            scope.launch {
                let center = CGPoint(x: state.currentDiameter / 2, y: state.currentDiameter / 2)
                await state.onTap(at.x, at.y, maxDist: maxDistance * state.currentDiameter / TimePickerTokens.clockDialContainerSize,
                                  autoSwitchToMinute: state.autoSwitchToMinute, center: center, spec: spatial)
            }
        })
    }
    let effects = MotionSchemeKeyTokens.defaultEffects
    Box(modifier.background(colors.clockDialColor, shape: .circle).then(gestures).onSizeChanged { state.currentDiameter = $0.width },
        propagateMinConstraints: true, file: file, line: line, column: column) {
        Crossfade(state.clockFaceValues, modifier: Modifier.empty.drawSelector(state, colors).focusGroup(), animationSpec: effects) { screen in
            ClockNumbers(screen: screen, state: state, contentColor: colors.clockDialContentColor(selected: false)) { value, index, inner in
                var m = Modifier.empty.semantics { $0.traversalIndex = Float((inner ? index + 12 : index) + 1) }
                let isMinute = state.selection == .minute, twoRings = state.is24hour && !isMinute
                let first = inner ? requesters.firstInner : requesters.firstOuter, last = inner ? requesters.lastInner : requesters.lastOuter
                if index == 0 { m = m.focusRequester(first) }
                if index == screen.count - 1 { m = m.focusRequester(last) }
                m = m.focusProperties {
                    if index == 0 { $0.previous = inner ? requesters.lastOuter : twoRings ? requesters.lastInner : requesters.lastOuter }
                    if index == screen.count - 1 { $0.next = inner ? requesters.firstOuter : twoRings ? requesters.firstInner : requesters.firstOuter }
                }
                ClockText(modifier: m, state: state, value: value, autoSwitchToMinute: autoSwitchToMinute, focusManager: focusManager, isActiveScreen: screen == state.clockFaceValues)
            }
        }
        // Android's recorder has no blend modes. The numbers under the selector are drawn a second time in their other colour, clipped to its circle.
        Crossfade(state.clockFaceValues, modifier: Modifier.empty.clipToSelector(state).clearAndSetSemantics { _ in }, animationSpec: effects) { screen in
            ClockNumbers(screen: screen, state: state, contentColor: colors.clockDialContentColor(selected: true)) { value, _, _ in
                Box(Modifier.empty.minimumInteractiveComponentSize().size(minimumInteractiveSize, minimumInteractiveSize), contentAlignment: .center) {
                    Text(value.toLocalString(), style: TimePickerTokens.clockDialLabelTextFont(LocalMaterialTypography.current))
                }
            }
        }
    }
}

/// The ring of numbers, and the inner ring of the 24 hour clock's hours.
private func ClockNumbers(screen: [Int], state: AnalogTimePickerState, contentColor: Color, number: @escaping (Int, Int, Bool) -> Void) {
    let isMinute = state.selection == .minute, is24Hour = state.is24hour && !isMinute
    let size = TimePickerTokens.clockDialContainerSize
    CircularLayout(modifier: Modifier.empty.size(size, size).selectableGroup(), radiusToSizeRatio: outerCircleToSizeRatio) {
        CompositionLocalProvider(LocalContentColor.provides(contentColor)) {
            for index in 0..<screen.count {
                key(index) { number(!state.is24hour || isMinute ? screen[index] : screen[index] % 12, index, false) }
            }
            if is24Hour {
                CircularLayout(modifier: Modifier.empty.layoutId("InnerCircle").size(size, size), radiusToSizeRatio: innerCircleToSizeRatio) {
                    for index in 0..<extraHours.count {
                        key(index) { number(extraHours[index], index, true) }
                    }
                }
            }
        }
    }
}

private extension Modifier {
    /// The hand, its circle and the dot in the middle.
    __consuming func drawSelector(_ state: AnalogTimePickerState, _ colors: TimePickerColors) -> Modifier {
        drawWithContent { s in
            s.drawContent()
            let at = state.selectorPos, radius = state.selectorRadius, angle = CGFloat(state.currentAngle), color = colors.selectorColor
            s.drawCircle(color, radius: radius, center: at)
            let center = CGPoint(x: s.size.width / 2, y: s.size.height / 2)
            s.drawLine(color, start: center, end: CGPoint(x: at.x - radius * cos(angle), y: at.y - radius * sin(angle)), strokeWidth: TimePickerTokens.clockDialSelectorTrackContainerWidth)
            s.drawCircle(color, radius: TimePickerTokens.clockDialSelectorCenterContainerSize / 2, center: center)
        }
    }

    __consuming func clipToSelector(_ state: AnalogTimePickerState) -> Modifier {
        drawWithContent { s in
            let at = state.selectorPos, radius = state.selectorRadius
            let circle = Path()
            circle.addOval(CGRect(x: at.x - radius, y: at.y - radius, width: radius * 2, height: radius * 2))
            s.clipPath(circle) { s.drawContent() }
        }
    }
}

private func ClockText(modifier: Modifier, state: AnalogTimePickerState, value: Int, autoSwitchToMinute: Bool, focusManager: FocusManager, isActiveScreen: Bool,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let inputModeManager = LocalInputModeManager.current
    let style = TimePickerTokens.clockDialLabelTextFont(LocalMaterialTypography.current)
    let boundsInParent = remember(file: file, line: line, column: column) { mutableStateOf(CGRect.zero) }
    let interactionSource = remember(file: file, line: line, column: column) { MutableInteractionSource() }
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    let description = numberContentDescription(selection: state.selection, is24Hour: state.is24hour, number: value)
    let isTheSelectedValue = state.selection == .hour ? value == (state.is24hour ? state.hour : state.hourForDisplay) : value == Int((Float(state.minute) / 5).rounded()) * 5 % 60
    let selected = remember(ObjectIdentifier(state), file: file, line: line, column: column &+ 1) { derivedStateOf { boundsInParent.value.contains(state.selectorPos) } }
    let onClockTextClick = { (autoSwitch: Bool) in
        let at = CGPoint(x: boundsInParent.untrackedValue.midX, y: boundsInParent.untrackedValue.midY)
        scope.launch {
            let center = CGPoint(x: state.currentDiameter / 2, y: state.currentDiameter / 2)
            await state.onTap(at.x, at.y, maxDist: maxDistance, autoSwitchToMinute: autoSwitch, center: center, spec: .snap())
        }
    }
    if isTheSelectedValue && isActiveScreen {
        LaunchedEffect(state.isDialFocusable, file: file, line: line, column: column) { _ in
            if state.isDialFocusable { state.dialFocusRequester.requestFocus() }
        }
    }
    var m = modifier
    if isTheSelectedValue { m = m.focusRequester(state.dialFocusRequester) }
    m = m.onGloballyPositioned(file: file, line: line, column: column) { let b = $0.boundsInParent; if boundsInParent.untrackedValue != b { boundsInParent.value = b } }
        .minimumInteractiveComponentSize()
        .size(minimumInteractiveSize, minimumInteractiveSize)
        .onKeyEvent(file: file, line: line, column: column) { event in
            if event.type == .keyDown {
                if [Key.DirectionDown, .DirectionRight, .NumPadDirectionDown, .NumPadDirectionRight].contains(event.key) { focusManager.moveFocus(.next); return true }
                if [Key.DirectionUp, .DirectionLeft, .NumPadDirectionUp, .NumPadDirectionLeft].contains(event.key) { focusManager.moveFocus(.previous); return true }
                if event.key == .Tab {
                    if event.isShiftPressed {
                        state.isDialFocusable = false
                        (state.selection == .hour ? state.hourNodeFocusRequester : state.minuteNodeFocusRequester).requestFocus()
                    } else if state.selection == .hour {
                        state.minuteNodeFocusRequester.requestFocus()
                    } else if state.is24hour {
                        state.minuteNodeFocusRequester.requestFocus()
                        focusManager.moveFocus(.next)
                    } else {
                        state.amPmNodeFocusRequester.requestFocus()
                    }
                    return true
                }
            }
            if event.type == .keyUp && [Key.DirectionCenter, .Enter, .NumPadEnter, .Spacebar].contains(event.key) { onClockTextClick(false); return true }
            return false
        }
        .focusProperties(file: file, line: line, column: column) { $0.canFocus = isActiveScreen && state.isDialFocusable && inputModeManager.inputMode != .touch }
        .indication(interactionSource, ripple(radius: minimumInteractiveSize / 2))
        .focusable(true, interactionSource: interactionSource, file: file, line: line, column: column)
        .semantics(mergeDescendants: true, file: file, line: line, column: column) {
            $0.onClick { onClockTextClick(autoSwitchToMinute); return true }
            $0.selected = selected.value
        }
    Box(m, contentAlignment: .center, file: file, line: line, column: column) {
        Text(value.toLocalString(), modifier: Modifier.empty.clearAndSetSemantics { $0.contentDescription = description }, style: style)
    }
}

// MARK: - Typing

/// A digit too many or a value out of range: a buzz, and Android's "invalid key" sound where no service speaks.
private struct TimeInputErrorHandler {
    let haptics: HapticFeedback
    weak var view: ComposeView?
    let isTouchExplorationEnabled: Bool
    func onError() {
        haptics.performHapticFeedback(.reject)
        if !isTouchExplorationEnabled { view?.ime(.invalidKeySound) }
    }
}

private final class TimeInputTransformation: InputTransformation {
    private let selection: TimePickerSelectionMode, state: TimePickerState, userOverride: Ref<Bool?>
    var a11yServicesEnabled = false
    var errorHandler: TimeInputErrorHandler?

    init(_ selection: TimePickerSelectionMode, _ state: TimePickerState, _ userOverride: Ref<Bool?>) { self.selection = selection; self.state = state; self.userOverride = userOverride }

    func transformInput(original: TextFieldCharSequence, buffer: TextFieldBuffer) {
        if buffer.length == 0 {
            if selection == .hour {
                let target = state.isPm && !state.is24hour ? 12 : 0
                if state.hour != target { userOverride.value = false }
                state.hourInput = target
            } else {
                if state.minute != 0 { userOverride.value = false }
                state.minuteInput = 0
            }
            return
        }
        if !buffer.text.allSatisfy({ $0.isNumber }) { buffer.revertAllChanges(); return }
        let hasInsertedText = buffer.length - (original.length - original.selection.length) > 0
        if original.selection.collapsed && original.length == 2 && buffer.length == 3 {
            switch buffer.selection.start {
            case 1: buffer.delete(1, 3)
            case 3: buffer.delete(0, 2)
            case 2: buffer.delete(2, 3); buffer.delete(0, 1)
            default: break
            }
        }
        if buffer.length > 2 { buffer.revertAllChanges(); errorHandler?.onError(); return }
        guard let value = digitsValue(buffer.text), value <= 99 else { buffer.revertAllChanges(); errorHandler?.onError(); return }
        if selection == .hour {
            let target = state.is24hour ? value : value == 12 ? (state.isPm ? 12 : 0) : state.isPm ? value + 12 : value
            if state.isValidHour(target) && state.hour != target { userOverride.value = false }
            state.hourInput = target
            let advanceDigit = !state.is24hour && (2...9).contains(value)
            if (buffer.length == 2 || (hasInsertedText && advanceDigit)) && !a11yServicesEnabled && state.isHourInputValid { state.selection = .minute }
        } else {
            if (0...maxMinuteValue).contains(value) && state.minute != value { userOverride.value = false }
            state.minuteInput = value
        }
    }
}

private func SupportingText(modifier: Modifier, selection: TimePickerSelectionMode, timePickerState: TimePickerState, isValid: Bool) {
    let text: String
    if isValid { text = selection == .hour ? composeString("m3c_time_picker_hour", "Hour") : composeString("m3c_time_picker_minute", "Minute") }
    else if selection == .hour { text = timePickerState.is24hour ? composeString("m3c_time_picker_hour_error_24h", "Hour must be 0–23") : composeString("m3c_time_picker_hour_error", "Hour must be 1–12") }
    else { text = composeString("m3c_time_picker_minute_error", "Minute must be 0–59") }
    let scheme = LocalMaterialColorScheme.current
    let color = isValid ? TimeInputTokens.timeFieldSupportingTextColor(scheme) : scheme.error
    let padded = modifier.padding(top: supportLabelTop)
    Text(text, modifier: isValid ? padded.clearAndSetSemantics { _ in } : padded.semantics { $0.liveRegion = .polite },
         style: TimeInputTokens.timeFieldSupportingTextFont(LocalMaterialTypography.current), color: color, minLines: 2)
}

private func TimePickerTextField(modifier: Modifier, textFieldState: TextFieldState, timePickerState: TimePickerState, selection: TimePickerSelectionMode,
                                 keyboardOptions: KeyboardOptions, onKeyboardAction: KeyboardActionHandler?, inputTransformation: InputTransformation?, colors: TimeInputColors,
                                 shapes: TimePickerShapes?, vibrantHeight: CGFloat, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let focusRequester = remember(file: file, line: line, column: column) { FocusRequester() }
    let textFieldColors = colors.timeTextFieldColors
    let selected = selection == timePickerState.selection
    let isValid = selection == .hour ? timePickerState.isHourInputValid : timePickerState.isMinuteInputValid
    let scheme = LocalMaterialColorScheme.current
    let textColor = isValid ? colors.timeSelectorContentColor(selected) : scheme.error
    let width = shapes.orVibrant(TimeInputTokens.timeFieldContainerWidth, vibrantTimeFieldWidth)
    let height = shapes.orVibrant(TimeInputTokens.timeFieldContainerHeight, vibrantHeight)
    let size = Modifier.empty.size(width, height)
    Column(modifier.width(.min), file: file, line: line, column: column) {
        if !selected {
            TimeSelector(modifier: size, value: selection == .hour ? (timePickerState.isHourInputValid ? timePickerState.hourForDisplay : timePickerState.hourInput) : timePickerState.minuteInput,
                         timePickerState: timePickerState, selection: selection, colors: colors, isValid: isValid, shapes: shapes)
        }
        let description = selection == .minute ? composeString("m3c_time_picker_minute_text_field", "for minutes") : composeString("m3c_time_picker_hour_text_field", "for hour")
        let source = remember { MutableInteractionSource() }
        // Kept but of no size while the selector stands in its place (the original's Modifier.visible).
        Box(Modifier.empty.layout { measurable, constraints in
            let placeable = measurable.measure(constraints)
            if selection != timePickerState.selection { return layout(0, 0) { _ in } }
            return layout(placeable.width, placeable.height) { _ in placeable.place(x: 0, y: 0) }
        }) {
            let ink = shapes.orVibrant(scheme.primary, colors.timeSelectorContentColor(true))
            var textStyle = LocalTextStyle.current
            textStyle.color = textColor
            CoreTextField(state: textFieldState, modifier: Modifier.empty.focusRequester(focusRequester).size(width, height).semantics { $0.contentDescription = description; $0.maxTextLength = 2 },
                          enabled: true, readOnly: false, inputTransformation: inputTransformation, textStyle: textStyle, keyboardOptions: keyboardOptions,
                          onKeyboardAction: onKeyboardAction, lineLimits: .singleLine, onTextLayout: nil,
                          cursorBrush: Brush.verticalGradient(colorStops: [ColorStop(0, .clear), ColorStop(0.1, .clear), ColorStop(0.1, ink), ColorStop(0.9, ink),
                                                                           ColorStop(0.9, .clear), ColorStop(1, .clear)]),
                          outputTransformation: nil, decorator: { innerTextField in
                Box(contentAlignment: .center, propagateMinConstraints: false) {
                    OutlinedTextFieldDefaults.Container(enabled: true, isError: !isValid, interactionSource: source, modifier: Modifier.empty.matchParentSize(), colors: textFieldColors,
                                                        shape: shapes?.timeFieldShape ?? TimeInputTokens.timeFieldContainerShape(LocalMaterialShapes.current),
                                                        focusedBorderThickness: 2, unfocusedBorderThickness: 1)
                    Box(Modifier.empty.size(width, height), contentAlignment: .center) { innerTextField() }
                }
            }, secure: nil, onValueChange: nil, interactionSource: source, file: file, line: line, column: column)
        }
        if shapes == nil || !isValid {
            SupportingText(modifier: Modifier.empty.fillMaxWidth(), selection: selection, timePickerState: timePickerState, isValid: isValid)
        }
    }
    LaunchedEffect(timePickerState.selection, file: file, line: line, column: column) { _ in
        if timePickerState.selection == selection { focusRequester.requestFocus() }
    }
}

private func CircularLayout(modifier: Modifier, radiusToSizeRatio: CGFloat, content: @escaping () -> Void) {
    Layout(modifier, content: content) { measurables, constraints in
        let radius = constraints.maxH * radiusToSizeRatio
        let room = constraints.copy(minWidth: 0, minHeight: 0)
        let inner = measurables.first { $0.layoutId == AnyHashable("InnerCircle") }?.measure(room)
        let placeables = measurables.filter { $0.layoutId != AnyHashable("InnerCircle") }.map { $0.measure(room) }
        let theta = Double(fullCircle) / Double(max(1, placeables.count))
        return layout(constraints.minW, constraints.minH) { _ in
            for (i, p) in placeables.enumerated() {
                let x = radius * cos(theta * Double(i) - Double(quarterCircle)) + PixelGrid.halved(constraints.maxW) - PixelGrid.halved(p.width)
                let y = radius * sin(theta * Double(i) - Double(quarterCircle)) + PixelGrid.halved(constraints.maxH) - PixelGrid.halved(p.height)
                p.place(x: PixelGrid.round(x), y: PixelGrid.round(y))
            }
            if let inner { inner.place(x: PixelGrid.halved(constraints.minW - inner.width), y: PixelGrid.halved(constraints.minH - inner.height)) }
        }
    }
}

private func numberContentDescription(selection: TimePickerSelectionMode, is24Hour: Bool, number: Int) -> String {
    formatString(selection == .minute ? composeString("m3c_time_picker_minute_suffix", "%1$d minutes") : is24Hour ? composeString("m3c_time_picker_hour_24h_suffix", "%1$d hours") : composeString("m3c_time_picker_hour_suffix", "%1$d o'clock"), number)
}
#endif
