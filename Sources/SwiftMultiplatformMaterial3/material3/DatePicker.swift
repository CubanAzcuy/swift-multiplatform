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
// Modified for SwiftMultiplatform: translated to Swift. Saver as RestorableValue, the months' snap fling written here, no selection colour cache.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

let recommendedSizeForAccessibility: CGFloat = 48, monthYearHeight: CGFloat = 56, datePickerHorizontalPadding: CGFloat = 12
let datePickerModeTogglePadding = EdgeInsets(left: 0, top: 0, right: 12, bottom: 12)
private let datePickerTitlePadding = EdgeInsets(left: 24, top: 16, right: 12, bottom: 0)
private let datePickerHeadlinePadding = EdgeInsets(left: 24, top: 0, right: 12, bottom: 12)
private let yearsVerticalPadding: CGFloat = 16
private let maxCalendarRows = 6, yearsInRow = 3

// MARK: - Public types

/// Which dates and years can be chosen.
public protocol SelectableDates: AnyObject {
    func isSelectableDate(_ utcTimeMillis: Int64) -> Bool
    func isSelectableYear(_ year: Int) -> Bool
}
public extension SelectableDates {
    func isSelectableDate(_ utcTimeMillis: Int64) -> Bool { true }
    func isSelectableYear(_ year: Int) -> Bool { true }
}

public protocol DatePickerFormatter {
    func formatMonthYear(monthMillis: Int64?, locale: CalendarLocale) -> String?
    func formatDate(dateMillis: Int64?, locale: CalendarLocale, forContentDescription: Bool) -> String?
}
public extension DatePickerFormatter {
    func formatDate(dateMillis: Int64?, locale: CalendarLocale) -> String? { formatDate(dateMillis: dateMillis, locale: locale, forContentDescription: false) }
}

/// The calendar or the typed date.
public enum DisplayMode: Int, Hashable, CustomStringConvertible {
    case picker = 0, input = 1
    public static let Picker = DisplayMode.picker, Input = DisplayMode.input
    public var description: String { self == .picker ? "Picker" : "Input" }
}

public func rememberDatePickerState(initialSelectedDateMillis: Int64? = nil, initialDisplayedMonthMillis: Int64? = Int64.min, yearRange: ClosedRange<Int> = DatePickerDefaults.YearRange,
                                    initialDisplayMode: DisplayMode = .picker, selectableDates: SelectableDates = DatePickerDefaults.AllDates,
                                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> DatePickerState {
    let locale = defaultLocale()
    let state = rememberSaveable(file: file, line: line, column: column) {
        DatePickerState(locale: locale, initialSelectedDateMillis: initialSelectedDateMillis, initialDisplayedMonthMillis: initialDisplayedMonthMillis, yearRange: yearRange,
                        initialDisplayMode: initialDisplayMode, selectableDates: selectableDates)
    }
    if state.selectableDates !== selectableDates { state.selectableDates = selectableDates }
    return state
}

// MARK: - The picker

/// A calendar to choose one date in, with a second mode to type it. The title and headline are the usual ones.
public func DatePicker(state: DatePickerState, modifier: Modifier = .empty, dateFormatter: DatePickerFormatter? = nil, colors: DatePickerColors? = nil, showModeToggle: Bool = true,
                       focusRequester: FocusRequester? = .Default, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [state, modifier, dateFormatter as Any, colors as Any, showModeToggle, focusRequester as Any]) {
        let formatter = dateFormatter ?? DatePickerDefaults.dateFormatter(), c = colors ?? DatePickerDefaults.colors()
        DatePicker(state: state, modifier: modifier, dateFormatter: formatter, colors: c, title: {
            DatePickerDefaults.DatePickerTitle(displayMode: state.displayMode, modifier: Modifier.empty.paddingRelative(datePickerTitlePadding), contentColor: c.titleContentColor)
        }, headline: {
            DatePickerDefaults.DatePickerHeadline(selectedDateMillis: state.selectedDateMillis, displayMode: state.displayMode, dateFormatter: formatter,
                                                  modifier: Modifier.empty.paddingRelative(datePickerHeadlinePadding), contentColor: c.headlineContentColor)
        }, showModeToggle: showModeToggle, focusRequester: focusRequester, file: file, line: line, column: column)
    }
}

/// The same with a title and headline of the caller's; nil leaves one out.
public func DatePicker(state: DatePickerState, modifier: Modifier = .empty, dateFormatter: DatePickerFormatter? = nil, colors: DatePickerColors? = nil, title: (() -> Void)?, headline: (() -> Void)?,
                       showModeToggle: Bool = true, focusRequester: FocusRequester? = .Default, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [state, modifier, dateFormatter as Any, colors as Any, SameClosure(f: title), SameClosure(f: headline), showModeToggle, focusRequester as Any]) {
        let formatter = dateFormatter ?? DatePickerDefaults.dateFormatter(), c = colors ?? DatePickerDefaults.colors()
        let own = remember(file: file, line: line, column: column) { FocusRequester() }
        let requester = focusRequester === FocusRequester.Default ? own : focusRequester
        let calendarModel = state.calendarModel
        DateEntryContainer(modifier: modifier, title: title, headline: headline, modeToggleButton: showModeToggle ? {
            DisplayModeToggleButton(modifier: Modifier.empty.paddingRelative(datePickerModeTogglePadding), displayMode: state.displayMode, onDisplayModeChange: { state.displayMode = $0 }, colors: c)
        } : nil, headlineTextStyle: DatePickerModalTokens.headerHeadlineFont(LocalMaterialTypography.current), headerMinHeight: DatePickerModalTokens.headerContainerHeight, colors: c,
                           file: file, line: line, column: column) {
            SwitchableDateEntryContent(selectedDateMillis: state.selectedDateMillis, displayedMonthMillis: state.displayedMonthMillis, displayMode: state.displayMode,
                                       onDateSelectionChange: { state.selectedDateMillis = $0 }, onDisplayedMonthChange: { state.displayedMonthMillis = $0 }, calendarModel: calendarModel,
                                       yearRange: state.yearRange, dateFormatter: formatter, selectableDates: state.selectableDates, colors: c, focusRequester: requester)
        }
    }
}

// MARK: - Defaults

public final class AllSelectableDates: SelectableDates { public init() {} }

public enum DatePickerDefaults {
    public static let YearRange: ClosedRange<Int> = 1900...2100
    public static let TonalElevation = ElevationTokens.level0
    public static var shape: Shape { DatePickerModalTokens.containerShape(LocalMaterialShapes.current) }
    public static let AllDates: SelectableDates = AllSelectableDates()
    public static let YearMonthSkeleton = "yMMMM", YearAbbrMonthDaySkeleton = "yMMMd", YearMonthWeekdayDaySkeleton = "yMMMMEEEEd"

    public static func colors(containerColor: Color? = nil, titleContentColor: Color? = nil, headlineContentColor: Color? = nil, weekdayContentColor: Color? = nil,
                              subheadContentColor: Color? = nil, navigationContentColor: Color? = nil, yearContentColor: Color? = nil, disabledYearContentColor: Color? = nil,
                              currentYearContentColor: Color? = nil, selectedYearContentColor: Color? = nil, disabledSelectedYearContentColor: Color? = nil,
                              selectedYearContainerColor: Color? = nil, disabledSelectedYearContainerColor: Color? = nil, dayContentColor: Color? = nil, disabledDayContentColor: Color? = nil,
                              selectedDayContentColor: Color? = nil, disabledSelectedDayContentColor: Color? = nil, selectedDayContainerColor: Color? = nil,
                              disabledSelectedDayContainerColor: Color? = nil, todayContentColor: Color? = nil, todayDateBorderColor: Color? = nil,
                              dayInSelectionRangeContentColor: Color? = nil, dayInSelectionRangeContainerColor: Color? = nil, dividerColor: Color? = nil,
                              dateTextFieldColors: TextFieldColors? = nil) -> DatePickerColors {
        let s = LocalMaterialColorScheme.current, T = DatePickerModalTokens.self, faint: Float = 0.38
        return DatePickerColors(
            containerColor: containerColor ?? T.containerColor(s), titleContentColor: titleContentColor ?? T.headerSupportingTextColor(s),
            headlineContentColor: headlineContentColor ?? T.headerHeadlineColor(s), weekdayContentColor: weekdayContentColor ?? T.weekdaysLabelTextColor(s),
            subheadContentColor: subheadContentColor ?? T.rangeSelectionMonthSubheadColor(s), navigationContentColor: navigationContentColor ?? s.onSurfaceVariant,
            yearContentColor: yearContentColor ?? T.selectionYearUnselectedLabelTextColor(s),
            disabledYearContentColor: disabledYearContentColor ?? T.selectionYearUnselectedLabelTextColor(s).copy(alpha: faint),
            currentYearContentColor: currentYearContentColor ?? T.dateTodayLabelTextColor(s),
            selectedYearContentColor: selectedYearContentColor ?? T.selectionYearSelectedLabelTextColor(s),
            disabledSelectedYearContentColor: disabledSelectedYearContentColor ?? T.selectionYearSelectedLabelTextColor(s).copy(alpha: faint),
            selectedYearContainerColor: selectedYearContainerColor ?? T.selectionYearSelectedContainerColor(s),
            disabledSelectedYearContainerColor: disabledSelectedYearContainerColor ?? T.selectionYearSelectedContainerColor(s).copy(alpha: faint),
            dayContentColor: dayContentColor ?? T.dateUnselectedLabelTextColor(s),
            disabledDayContentColor: disabledDayContentColor ?? T.dateUnselectedLabelTextColor(s).copy(alpha: faint),
            selectedDayContentColor: selectedDayContentColor ?? T.dateSelectedLabelTextColor(s),
            disabledSelectedDayContentColor: disabledSelectedDayContentColor ?? T.dateSelectedLabelTextColor(s).copy(alpha: faint),
            selectedDayContainerColor: selectedDayContainerColor ?? T.dateSelectedContainerColor(s),
            disabledSelectedDayContainerColor: disabledSelectedDayContainerColor ?? T.dateSelectedContainerColor(s).copy(alpha: faint),
            todayContentColor: todayContentColor ?? T.dateTodayLabelTextColor(s), todayDateBorderColor: todayDateBorderColor ?? T.dateTodayContainerOutlineColor(s),
            dayInSelectionRangeContainerColor: dayInSelectionRangeContainerColor ?? T.rangeSelectionActiveIndicatorContainerColor(s),
            dayInSelectionRangeContentColor: dayInSelectionRangeContentColor ?? T.selectionDateInRangeLabelTextColor(s),
            dividerColor: dividerColor ?? DividerTokens.color(s), dateTextFieldColors: dateTextFieldColors ?? OutlinedTextFieldDefaults.colors())
    }

    public static func dateFormatter(yearSelectionSkeleton: String = YearMonthSkeleton, selectedDateSkeleton: String = YearAbbrMonthDaySkeleton,
                                     selectedDateDescriptionSkeleton: String = YearMonthWeekdayDaySkeleton) -> DatePickerFormatter {
        DatePickerFormatterImpl(yearSelectionSkeleton: yearSelectionSkeleton, selectedDateSkeleton: selectedDateSkeleton, selectedDateDescriptionSkeleton: selectedDateDescriptionSkeleton)
    }

    public static func DatePickerTitle(displayMode: DisplayMode, modifier: Modifier = .empty, contentColor: Color? = nil,
                                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [displayMode, modifier, contentColor as Any]) {
            Text(displayMode == .picker ? composeString("m3c_date_picker_title", "Select date") : composeString("m3c_date_input_title", "Select date"), modifier: modifier, color: contentColor ?? colors().titleContentColor, file: file, line: line, column: column)
        }
    }

    public static func DatePickerHeadline(selectedDateMillis: Int64?, displayMode: DisplayMode, dateFormatter: DatePickerFormatter, modifier: Modifier = .empty, contentColor: Color? = nil,
                                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [selectedDateMillis as Any, displayMode, dateFormatter, modifier, contentColor as Any]) {
            let locale = defaultLocale(), formatted = dateFormatter.formatDate(dateMillis: selectedDateMillis, locale: locale)
            let verbose = dateFormatter.formatDate(dateMillis: selectedDateMillis, locale: locale, forContentDescription: true) ?? (displayMode == .picker ? composeString("m3c_date_picker_no_selection_description", "None") : composeString("m3c_date_input_no_input_description", "None"))
            let headline = formatted ?? (displayMode == .picker ? composeString("m3c_date_picker_headline", "Selected date") : composeString("m3c_date_input_headline", "Entered date"))
            let description = formatString(displayMode == .picker ? composeString("m3c_date_picker_headline_description", "Current selection: %1$s") : composeString("m3c_date_input_headline_description", "Entered date: %1$s"), verbose)
            Text(headline, modifier: modifier.semantics(file: file, line: line, column: column) { $0.liveRegion = .polite; $0.contentDescription = description },
                 color: contentColor ?? colors().headlineContentColor, maxLines: 1, file: file, line: line, column: column)
        }
    }
}

/// The colours of the date pickers.
public struct DatePickerColors: Equatable {
    public var containerColor, titleContentColor, headlineContentColor, weekdayContentColor, subheadContentColor, navigationContentColor, yearContentColor,
        disabledYearContentColor, currentYearContentColor, selectedYearContentColor, disabledSelectedYearContentColor, selectedYearContainerColor,
        disabledSelectedYearContainerColor, dayContentColor, disabledDayContentColor, selectedDayContentColor, disabledSelectedDayContentColor, selectedDayContainerColor,
        disabledSelectedDayContainerColor, todayContentColor, todayDateBorderColor, dayInSelectionRangeContainerColor, dayInSelectionRangeContentColor, dividerColor: Color
    public var dateTextFieldColors: TextFieldColors

    public init(containerColor: Color, titleContentColor: Color, headlineContentColor: Color,
                weekdayContentColor: Color, subheadContentColor: Color, navigationContentColor: Color,
                yearContentColor: Color, disabledYearContentColor: Color, currentYearContentColor: Color,
                selectedYearContentColor: Color, disabledSelectedYearContentColor: Color, selectedYearContainerColor: Color,
                disabledSelectedYearContainerColor: Color, dayContentColor: Color, disabledDayContentColor: Color,
                selectedDayContentColor: Color, disabledSelectedDayContentColor: Color, selectedDayContainerColor: Color,
                disabledSelectedDayContainerColor: Color, todayContentColor: Color, todayDateBorderColor: Color,
                dayInSelectionRangeContainerColor: Color, dayInSelectionRangeContentColor: Color, dividerColor: Color,
                dateTextFieldColors: TextFieldColors) {
        self.containerColor = containerColor
        self.titleContentColor = titleContentColor
        self.headlineContentColor = headlineContentColor
        self.weekdayContentColor = weekdayContentColor
        self.subheadContentColor = subheadContentColor
        self.navigationContentColor = navigationContentColor
        self.yearContentColor = yearContentColor
        self.disabledYearContentColor = disabledYearContentColor
        self.currentYearContentColor = currentYearContentColor
        self.selectedYearContentColor = selectedYearContentColor
        self.disabledSelectedYearContentColor = disabledSelectedYearContentColor
        self.selectedYearContainerColor = selectedYearContainerColor
        self.disabledSelectedYearContainerColor = disabledSelectedYearContainerColor
        self.dayContentColor = dayContentColor
        self.disabledDayContentColor = disabledDayContentColor
        self.selectedDayContentColor = selectedDayContentColor
        self.disabledSelectedDayContentColor = disabledSelectedDayContentColor
        self.selectedDayContainerColor = selectedDayContainerColor
        self.disabledSelectedDayContainerColor = disabledSelectedDayContainerColor
        self.todayContentColor = todayContentColor
        self.todayDateBorderColor = todayDateBorderColor
        self.dayInSelectionRangeContainerColor = dayInSelectionRangeContainerColor
        self.dayInSelectionRangeContentColor = dayInSelectionRangeContentColor
        self.dividerColor = dividerColor
        self.dateTextFieldColors = dateTextFieldColors
    }
    /// nil keeps the colour.
    public func copy(containerColor: Color? = nil, titleContentColor: Color? = nil, headlineContentColor: Color? = nil,
                     weekdayContentColor: Color? = nil, subheadContentColor: Color? = nil, navigationContentColor: Color? = nil,
                     yearContentColor: Color? = nil, disabledYearContentColor: Color? = nil, currentYearContentColor: Color? = nil,
                     selectedYearContentColor: Color? = nil, disabledSelectedYearContentColor: Color? = nil, selectedYearContainerColor: Color? = nil,
                     disabledSelectedYearContainerColor: Color? = nil, dayContentColor: Color? = nil, disabledDayContentColor: Color? = nil,
                     selectedDayContentColor: Color? = nil, disabledSelectedDayContentColor: Color? = nil, selectedDayContainerColor: Color? = nil,
                     disabledSelectedDayContainerColor: Color? = nil, todayContentColor: Color? = nil, todayDateBorderColor: Color? = nil,
                     dayInSelectionRangeContainerColor: Color? = nil, dayInSelectionRangeContentColor: Color? = nil, dividerColor: Color? = nil,
                     dateTextFieldColors: TextFieldColors? = nil) -> DatePickerColors {
        var c = self
        if let containerColor { c.containerColor = containerColor }
        if let titleContentColor { c.titleContentColor = titleContentColor }
        if let headlineContentColor { c.headlineContentColor = headlineContentColor }
        if let weekdayContentColor { c.weekdayContentColor = weekdayContentColor }
        if let subheadContentColor { c.subheadContentColor = subheadContentColor }
        if let navigationContentColor { c.navigationContentColor = navigationContentColor }
        if let yearContentColor { c.yearContentColor = yearContentColor }
        if let disabledYearContentColor { c.disabledYearContentColor = disabledYearContentColor }
        if let currentYearContentColor { c.currentYearContentColor = currentYearContentColor }
        if let selectedYearContentColor { c.selectedYearContentColor = selectedYearContentColor }
        if let disabledSelectedYearContentColor { c.disabledSelectedYearContentColor = disabledSelectedYearContentColor }
        if let selectedYearContainerColor { c.selectedYearContainerColor = selectedYearContainerColor }
        if let disabledSelectedYearContainerColor { c.disabledSelectedYearContainerColor = disabledSelectedYearContainerColor }
        if let dayContentColor { c.dayContentColor = dayContentColor }
        if let disabledDayContentColor { c.disabledDayContentColor = disabledDayContentColor }
        if let selectedDayContentColor { c.selectedDayContentColor = selectedDayContentColor }
        if let disabledSelectedDayContentColor { c.disabledSelectedDayContentColor = disabledSelectedDayContentColor }
        if let selectedDayContainerColor { c.selectedDayContainerColor = selectedDayContainerColor }
        if let disabledSelectedDayContainerColor { c.disabledSelectedDayContainerColor = disabledSelectedDayContainerColor }
        if let todayContentColor { c.todayContentColor = todayContentColor }
        if let todayDateBorderColor { c.todayDateBorderColor = todayDateBorderColor }
        if let dayInSelectionRangeContainerColor { c.dayInSelectionRangeContainerColor = dayInSelectionRangeContainerColor }
        if let dayInSelectionRangeContentColor { c.dayInSelectionRangeContentColor = dayInSelectionRangeContentColor }
        if let dividerColor { c.dividerColor = dividerColor }
        if let dateTextFieldColors { c.dateTextFieldColors = dateTextFieldColors }
        return c
    }

    func dayContentColor(isToday: Bool, selected: Bool, inRange: Bool, enabled: Bool, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Color {
        let target = selected && enabled ? selectedDayContentColor : selected ? disabledSelectedDayContentColor : inRange && enabled ? dayInSelectionRangeContentColor
            : inRange ? disabledDayContentColor : isToday && enabled ? todayContentColor : enabled ? dayContentColor : disabledDayContentColor
        return inRange ? target : animateColorAsState(target, animationSpec: MotionSchemeKeyTokens.defaultEffects, file: file, line: line, column: column)
    }
    func dayContainerColor(selected: Bool, enabled: Bool, animate: Bool, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Color {
        let target = selected ? (enabled ? selectedDayContainerColor : disabledSelectedDayContainerColor) : .clear
        return animate ? animateColorAsState(target, animationSpec: MotionSchemeKeyTokens.defaultEffects, file: file, line: line, column: column) : target
    }
    func yearContentColor(currentYear: Bool, selected: Bool, enabled: Bool, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Color {
        let target = selected && enabled ? selectedYearContentColor : selected ? disabledSelectedYearContentColor : currentYear && enabled ? currentYearContentColor
            : enabled ? yearContentColor : disabledYearContentColor
        return animateColorAsState(target, animationSpec: MotionSchemeKeyTokens.defaultEffects, file: file, line: line, column: column)
    }
    func yearContainerColor(selected: Bool, enabled: Bool, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Color {
        let target = selected ? (enabled ? selectedYearContainerColor : disabledSelectedYearContainerColor) : .clear
        return animateColorAsState(target, animationSpec: MotionSchemeKeyTokens.defaultEffects, file: file, line: line, column: column)
    }
}

// MARK: - State

/// What the date pickers' states share.
open class BaseDatePickerState {
    open internal(set) var yearRange: ClosedRange<Int>
    public let locale: CalendarLocale
    let calendarModel: CalendarModel
    private let dates: MutableState<SelectableDates>
    let displayed: MutableState<CalendarMonth>

    open var selectableDates: SelectableDates { get { dates.value } set { dates.value = newValue } }
    open var displayedMonthMillis: Int64 {
        get { displayed.value.startUtcTimeMillis }
        set { let month = calendarModel.getMonth(newValue); if yearRange.contains(month.year), displayed.untrackedValue != month { displayed.value = month } }
    }

    init(_ initialDisplayedMonthMillis: Int64?, _ yearRange: ClosedRange<Int>, _ selectableDates: SelectableDates, _ locale: CalendarLocale) {
        self.yearRange = yearRange; self.locale = locale
        let model = CalendarModel(locale: locale)
        calendarModel = model
        dates = mutableStateOf(selectableDates)
        var month = initialDisplayedMonthMillis.map { model.getMonth($0) } ?? model.getMonth(model.today)
        if !yearRange.contains(month.year) { month = model.getMonth(model.today) }
        displayed = mutableStateOf(month)
    }

    func date(_ millis: Int64?) -> CalendarDate? {
        guard let millis else { return nil }
        let date = calendarModel.getCanonicalDate(millis)
        return yearRange.contains(date.year) ? date : nil
    }
}

/// What a date picker remembers. Dates are milliseconds since 1970 at midnight UTC.
/// Kotlin's interface and factory in one: an app's own state subclasses it and overrides the properties.
open class DatePickerState: BaseDatePickerState, RestorableValue {
    private let selected: MutableState<CalendarDate?>
    private let mode: MutableState<DisplayMode>

    public init(locale: CalendarLocale, initialSelectedDateMillis: Int64? = nil, initialDisplayedMonthMillis: Int64? = Int64.min, yearRange: ClosedRange<Int> = DatePickerDefaults.YearRange,
                initialDisplayMode: DisplayMode = .picker, selectableDates: SelectableDates = DatePickerDefaults.AllDates) {
        selected = mutableStateOf(nil)
        mode = mutableStateOf(initialDisplayMode)
        // Left out, the month of the selected date; an explicit nil is this month.
        super.init(initialDisplayedMonthMillis == Int64.min ? initialSelectedDateMillis : initialDisplayedMonthMillis, yearRange, selectableDates, locale)
        selected.value = date(initialSelectedDateMillis)
    }

    open var selectedDateMillis: Int64? { get { selected.value?.utcTimeMillis } set { let d = date(newValue); if selected.untrackedValue != d { selected.value = d } } }
    open var displayMode: DisplayMode {
        get { mode.value }
        set {
            if let millis = selectedDateMillis { displayedMonthMillis = calendarModel.getMonth(millis).startUtcTimeMillis }
            mode.value = newValue
        }
    }

    public var savedValue: Any { [selected.untrackedValue?.utcTimeMillis ?? Int64.min, displayed.untrackedValue.startUtcTimeMillis, Int64(mode.untrackedValue.rawValue), yearRange.lowerBound, yearRange.upperBound] as [Any] }
    public func restore(from saved: Any) {
        guard let a = saved as? [Any], a.count == 5, let s = a[0] as? Int64, let m = a[1] as? Int64, let d = a[2] as? Int64,
              let first = a[3] as? Int, let last = a[4] as? Int, first <= last else { return }
        yearRange = first...last
        selected.value = date(s == Int64.min ? nil : s)
        displayedMonthMillis = m
        mode.value = DisplayMode(rawValue: Int(d)) ?? .picker
    }
}

private struct DatePickerFormatterImpl: DatePickerFormatter {
    let yearSelectionSkeleton, selectedDateSkeleton, selectedDateDescriptionSkeleton: String
    func formatMonthYear(monthMillis: Int64?, locale: CalendarLocale) -> String? {
        monthMillis.map { CalendarModel(locale: locale).formatWithSkeleton($0, yearSelectionSkeleton) }
    }
    func formatDate(dateMillis: Int64?, locale: CalendarLocale, forContentDescription: Bool) -> String? {
        dateMillis.map { CalendarModel(locale: locale).formatWithSkeleton($0, forContentDescription ? selectedDateDescriptionSkeleton : selectedDateSkeleton) }
    }
}

// MARK: - The parts

func DateEntryContainer(modifier: Modifier, title: (() -> Void)?, headline: (() -> Void)?, modeToggleButton: (() -> Void)?, headlineTextStyle: TextStyle,
                        headerMinHeight: CGFloat, colors: DatePickerColors, topFocusTarget: FocusRequester? = nil, bottomFocusTarget: FocusRequester? = nil,
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    Column(modifier.sizeIn(minWidth: DatePickerModalTokens.containerWidth).semantics(file: file, line: line, column: column) { $0.isTraversalGroup = true }.background(colors.containerColor),
           file: file, line: line, column: column) {
        let focusManager = LocalFocusManager.current
        DatePickerHeader(modifier: .empty, title: title, titleContentColor: colors.titleContentColor, headlineContentColor: colors.headlineContentColor, minHeight: headerMinHeight) {
            Column(Modifier.empty.fillMaxWidth()) {
                let arrangement: Arrangement = headline != nil && modeToggleButton != nil ? .spaceBetween : headline != nil ? .start : .end
                Row(Modifier.empty.fillMaxWidth(), horizontalArrangement: arrangement, verticalAlignment: .center) {
                    if let headline {
                        ProvideTextStyle(headlineTextStyle) { Box(Modifier.empty.weight(1)) { headline() } }
                    }
                    modeToggleButton?()
                }
                if title != nil || headline != nil || modeToggleButton != nil { HorizontalDivider(color: colors.dividerColor) }
            }
        }
        if let topFocusTarget { InvisibleDivider(topFocusTarget, focusManager) }
        content()
        if let bottomFocusTarget { InvisibleDivider(bottomFocusTarget, focusManager) }
    }
}

func DisplayModeToggleButton(modifier: Modifier, displayMode: DisplayMode, onDisplayModeChange: @escaping (DisplayMode) -> Void, colors: DatePickerColors) {
    CompositionLocalProvider(LocalContentColor.provides(colors.headlineContentColor)) {
        if displayMode == .picker {
            IconButtonWithTooltip(onClick: { onDisplayModeChange(.input) }, icon: PickerIcons.edit, contentDescription: composeString("m3c_date_picker_switch_to_input_mode", "Switch to text input mode"), modifier: modifier)
        } else {
            IconButtonWithTooltip(onClick: { onDisplayModeChange(.picker) }, icon: PickerIcons.dateRange, contentDescription: composeString("m3c_date_picker_switch_to_calendar_mode", "Switch to calendar input mode"), modifier: modifier)
        }
    }
}

/// The typed date slides up over the calendar, the calendar down over it.
private func SwitchableDateEntryContent(selectedDateMillis: Int64?, displayedMonthMillis: Int64, displayMode: DisplayMode, onDateSelectionChange: @escaping (Int64?) -> Void,
                                        onDisplayedMonthChange: @escaping (Int64) -> Void, calendarModel: CalendarModel, yearRange: ClosedRange<Int>, dateFormatter: DatePickerFormatter,
                                        selectableDates: SelectableDates, colors: DatePickerColors, focusRequester: FocusRequester?) {
    let parallaxTarget: CGFloat = -48
    let effectsIn = MotionSchemeKeyTokens.defaultEffects, effectsOut = MotionSchemeKeyTokens.fastEffects, spatial = MotionSchemeKeyTokens.defaultSpatial
    AnimatedContent(displayMode, modifier: Modifier.empty.semantics { $0.isTraversalGroup = true }, transitionSpec: { scope in
        let transform: ContentTransform
        if scope.targetState == .input {
            transform = (slideInVertically(animationSpec: spatial, initialOffsetY: { $0 }) + fadeIn(animationSpec: effectsIn))
                .togetherWith(fadeOut(animationSpec: effectsOut) + slideOutVertically(animationSpec: spatial, targetOffsetY: { _ in parallaxTarget }))
        } else {
            transform = (slideInVertically(animationSpec: spatial, initialOffsetY: { _ in parallaxTarget }) + fadeIn(animationSpec: effectsIn))
                .togetherWith(slideOutVertically(animationSpec: spatial, targetOffsetY: { $0 }) + fadeOut(animationSpec: effectsOut))
        }
        return transform.using(SizeTransform(clip: true, sizeAnimationSpec: { _, _ in spatial }))
    }, label: "DatePickerDisplayModeAnimation") { _, mode in
        switch mode {
        case .picker:
            DatePickerContent(selectedDateMillis: selectedDateMillis, displayedMonthMillis: displayedMonthMillis, onDateSelectionChange: onDateSelectionChange,
                              onDisplayedMonthChange: onDisplayedMonthChange, calendarModel: calendarModel, yearRange: yearRange, dateFormatter: dateFormatter,
                              selectableDates: selectableDates, colors: colors)
        case .input:
            DateInputContent(selectedDateMillis: selectedDateMillis, onDateSelectionChange: onDateSelectionChange, calendarModel: calendarModel, yearRange: yearRange,
                             dateFormatter: dateFormatter, selectableDates: selectableDates, colors: colors, focusRequester: focusRequester)
        }
    }
}

private func DatePickerContent(selectedDateMillis: Int64?, displayedMonthMillis: Int64, onDateSelectionChange: @escaping (Int64?) -> Void, onDisplayedMonthChange: @escaping (Int64) -> Void,
                               calendarModel: CalendarModel, yearRange: ClosedRange<Int>, dateFormatter: DatePickerFormatter, selectableDates: SelectableDates, colors: DatePickerColors) {
    let displayedMonth = calendarModel.getMonth(displayedMonthMillis), monthIndex = max(0, displayedMonth.indexIn(yearRange))
    let monthsListState = rememberLazyListState(initialFirstVisibleItemIndex: monthIndex)
    LaunchedEffect(monthIndex) { _ in
        if !monthsListState.isScrollInProgress && monthsListState.firstVisibleItemIndex != monthIndex { monthsListState.scrollToItem(monthIndex) }
    }
    let coroutineScope = rememberCoroutineScope()
    let yearPickerVisible = rememberSaveable { mutableStateOf(false) }
    let focusManager = LocalFocusManager.current
    let requesters = remember { (next: FocusRequester(), yearSelectionButton: FocusRequester(), currentYear: FocusRequester(), divider: FocusRequester()) }
    let totalMonths = numberOfMonthsInRange(yearRange)
    Column {
        MonthsNavigation(modifier: Modifier.empty.padding(horizontal: datePickerHorizontalPadding), nextAvailable: monthIndex < totalMonths - 1, previousAvailable: monthIndex > 0,
                         yearPickerVisible: yearPickerVisible.value, yearPickerText: dateFormatter.formatMonthYear(monthMillis: displayedMonthMillis, locale: calendarModel.locale) ?? "-",
                         nextButtonModifier: Modifier.empty.focusRequester(requesters.next),
                         onNextClicked: {
                             let to = monthsListState.firstVisibleItemIndex + 1
                             if to < totalMonths { coroutineScope.launch { await monthsListState.animateScrollToItem(to) } }
                         },
                         onPreviousClicked: {
                             let to = monthsListState.firstVisibleItemIndex - 1
                             if to >= 0 { coroutineScope.launch { await monthsListState.animateScrollToItem(to) } }
                         },
                         onYearPickerButtonClicked: { yearPickerVisible.value.toggle() },
                         onYearPickerButtonTabPressed: { if !requesters.currentYear.requestFocus() { focusManager.moveFocus(.down) } },
                         yearSelectionButtonFocusRequester: requesters.yearSelectionButton, colors: colors)
        Box {
            Column(Modifier.empty.padding(horizontal: datePickerHorizontalPadding)) {
                WeekDays(colors, calendarModel)
                HorizontalMonthsList(lazyListState: monthsListState, selectedDateMillis: selectedDateMillis, onDateSelectionChange: onDateSelectionChange,
                                     onDisplayedMonthChange: onDisplayedMonthChange, calendarModel: calendarModel, yearRange: yearRange, dateFormatter: dateFormatter,
                                     selectableDates: selectableDates, colors: colors, onReturnFocus: { requesters.next.requestFocus() }, focusManager: focusManager)
            }
            let effects = MotionSchemeKeyTokens.defaultEffects
            AnimatedVisibility(yearPickerVisible.value, modifier: Modifier.empty.clipToBounds(),
                               enter: expandVertically(animationSpec: effects) + fadeIn(animationSpec: effects, initialAlpha: 0.6),
                               exit: shrinkVertically(animationSpec: effects) + fadeOut(animationSpec: MotionSchemeKeyTokens.fastEffects)) { _ in
                Column(Modifier.empty.semantics { $0.paneTitle = composeString("m3c_date_picker_year_picker_pane_title", "Year picker visible") }) {
                    YearPicker(modifier: Modifier.empty.requiredHeight(recommendedSizeForAccessibility * CGFloat(maxCalendarRows + 1) - DividerDefaults.Thickness)
                                   .padding(horizontal: datePickerHorizontalPadding),
                               displayedMonthMillis: displayedMonthMillis, onYearSelected: { year in
                                   yearPickerVisible.value.toggle()
                                   monthsListState.scrollToItem((year - yearRange.lowerBound) * 12 + displayedMonth.month - 1)
                               }, selectableDates: selectableDates, calendarModel: calendarModel, yearRange: yearRange, colors: colors,
                               currentYearFocusRequester: requesters.currentYear, onYearShiftTabPressed: { requesters.yearSelectionButton.requestFocus() },
                               onYearTabPressed: { requesters.divider.requestFocus(); focusManager.moveFocus(.next) })
                    HorizontalDivider(Modifier.empty.focusRequester(requesters.divider).onKeyEvent { event in
                        if event.key == .DirectionUp || event.key == .NumPadDirectionUp { focusManager.moveFocus(.previous); return true }
                        if event.isShiftPressed && event.key == .Tab { requesters.currentYear.requestFocus(); return true }
                        if event.key == .DirectionDown || event.key == .NumPadDirectionDown || event.key == .Tab { focusManager.moveFocus(.next); return true }
                        return false
                    }.focusTarget(), color: colors.dividerColor)
                }
            }
        }
    }
}

func DatePickerHeader(modifier: Modifier, title: (() -> Void)?, titleContentColor: Color, headlineContentColor: Color, minHeight: CGFloat,
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    let height = title != nil ? Modifier.empty.defaultMinSize(minHeight: minHeight) : .empty
    Column(modifier.fillMaxWidth().then(height), verticalArrangement: .spaceBetween, file: file, line: line, column: column) {
        if let title {
            ProvideContentColorTextStyle(titleContentColor, DatePickerModalTokens.headerSupportingTextFont(LocalMaterialTypography.current)) {
                Box(contentAlignment: .bottomStart) { title() }
            }
        }
        CompositionLocalProvider(LocalContentColor.provides(headlineContentColor), content: content)
    }
}

/// One month a page, and a fling turns one page.
private func HorizontalMonthsList(lazyListState: LazyListState, selectedDateMillis: Int64?, onDateSelectionChange: @escaping (Int64?) -> Void,
                                  onDisplayedMonthChange: @escaping (Int64) -> Void, calendarModel: CalendarModel, yearRange: ClosedRange<Int>, dateFormatter: DatePickerFormatter,
                                  selectableDates: SelectableDates, colors: DatePickerColors, onReturnFocus: @escaping () -> Void, focusManager: FocusManager) {
    let today = calendarModel.today, firstMonth = calendarModel.getMonth(year: yearRange.lowerBound, month: 1)
    ProvideTextStyle(DatePickerModalTokens.dateLabelTextFont(LocalMaterialTypography.current)) {
        BoxWithConstraints { constraints in
            LazyRow(Modifier.empty.semantics { $0.horizontalScrollAxisRange = ScrollAxisRange(value: { 0 }, maxValue: { 0 }) }, state: lazyListState, flingBehavior: MonthSnapFlingBehavior(state: lazyListState)) { list in
                list.items(count: numberOfMonthsInRange(yearRange)) { index in
                    let month = calendarModel.plusMonths(firstMonth, index)
                    Box(Modifier.empty.width(constraints.maxW)) {
                        Month(month: month, onDateSelectionChange: onDateSelectionChange, todayMillis: today.utcTimeMillis, startDateMillis: selectedDateMillis, endDateMillis: nil,
                              rangeSelectionInfo: nil, dateFormatter: dateFormatter, selectableDates: selectableDates, colors: colors, locale: calendarModel.locale,
                              lazyListState: lazyListState, focusManager: focusManager, onReturnFocus: onReturnFocus)
                    }
                }
            }
        }
    }
    LaunchedEffect(ObjectIdentifier(lazyListState)) { _ in
        await updateDisplayedMonth(lazyListState, onDisplayedMonthChange, calendarModel, yearRange)
    }
}

/// Compose's snap fling without an approach: the next month in the fling's direction, on the theme's effects spring.
private struct MonthSnapFlingBehavior: FlingBehavior {
    let state: LazyListState

    @MainActor
    func performFling(_ scope: ScrollScope, initialVelocity v: CGFloat, clock: FrameClock?) async -> CGFloat {
        let info = state.layoutInfoState.untrackedValue
        guard !info.visibleItemsInfo.isEmpty else { return v }
        let offsets = info.visibleItemsInfo.map { $0.offset - state.pendingScroll }
        let lower = offsets.filter { $0 <= 0 }.max(), upper = offsets.filter { $0 >= 0 }.min()
        let nearest = offsets.min { abs($0) < abs($1) }!
        let target = v > 400 ? upper ?? nearest : v < -400 ? lower ?? nearest : nearest
        var applied: CGFloat = 0
        _ = await animateScalar(from: 0, to: target, velocity: v, spec: MotionSchemeKeyTokens.defaultEffects, clock: clock, isCurrent: { !Task.isCancelled }) { x in
            applied += scope.scrollBy(x - applied)
        }
        if !Task.isCancelled, abs(target - applied) > 0.01 { applied += scope.scrollBy(target - applied) }
        return 0
    }
}

func updateDisplayedMonth(_ lazyListState: LazyListState, _ onDisplayedMonthChange: (Int64) -> Void, _ calendarModel: CalendarModel, _ yearRange: ClosedRange<Int>) async {
    for await _ in snapshotFlow({ lazyListState.firstVisibleItemIndex }) {
        let index = lazyListState.firstVisibleItemIndex
        onDisplayedMonthChange(calendarModel.getMonth(year: yearRange.lowerBound + index / 12, month: index % 12 + 1).startUtcTimeMillis)
    }
}

func WeekDays(_ colors: DatePickerColors, _ calendarModel: CalendarModel) {
    let first = calendarModel.firstDayOfWeek, weekdays = calendarModel.weekdayNames
    let names = Array(weekdays[(first - 1)...]) + Array(weekdays[..<(first - 1)])
    let style = DatePickerModalTokens.weekdaysLabelTextFont(LocalMaterialTypography.current), target = LocalMinimumInteractiveComponentSize.current
    Row(Modifier.empty.defaultMinSize(minHeight: recommendedSizeForAccessibility).fillMaxWidth(), horizontalArrangement: .spaceEvenly, verticalAlignment: .center) {
        for i in 0..<names.count {
            key(i) {
                Box(Modifier.empty.clearAndSetSemantics { $0.contentDescription = names[i].0 }
                        .sizeIn(minWidth: DatePickerModalTokens.dateContainerWidth, minHeight: DatePickerModalTokens.dateContainerHeight).size(target, target), contentAlignment: .center) {
                    Text(names[i].1, modifier: Modifier.empty.wrapContentSize(), style: style, color: colors.weekdayContentColor, textAlign: .center)
                }
            }
        }
    }
}

func Month(month: CalendarMonth, onDateSelectionChange: @escaping (Int64) -> Void, todayMillis: Int64, startDateMillis: Int64?, endDateMillis: Int64?,
           rangeSelectionInfo: SelectedRangeInfo?, dateFormatter: DatePickerFormatter, selectableDates: SelectableDates, colors: DatePickerColors, locale: CalendarLocale,
           lazyListState: LazyListState, focusManager: FocusManager?, onReturnFocus: @escaping () -> Void) {
    let isRtl = LocalLayoutDirection.current == .rtl
    var rangeDraw = Modifier.empty
    if let info = rangeSelectionInfo {
        let color = colors.dayInSelectionRangeContainerColor
        rangeDraw = Modifier.empty.drawWithContent { scope in scope.drawRangeBackground(info, color, isRtl); scope.drawContent() }
    }
    let coroutineScope = rememberCoroutineScope()
    let firstEnabled = getFirstEnabledDay(month, selectableDates), lastEnabled = getLastEnabledDay(month, selectableDates)
    let target = LocalMinimumInteractiveComponentSize.current
    Column(Modifier.empty.requiredHeight(recommendedSizeForAccessibility * CGFloat(maxCalendarRows)).then(rangeDraw), verticalArrangement: .spaceEvenly) {
        for weekIndex in 0..<maxCalendarRows {
            key(weekIndex) {
                Row(Modifier.empty.fillMaxWidth(), horizontalArrangement: .spaceEvenly, verticalAlignment: .center) {
                    for dayIndex in 0..<daysInWeek {
                        let cellIndex = weekIndex * daysInWeek + dayIndex, dayNumber = cellIndex - month.daysFromStartOfWeekToFirstOfMonth
                        key(dayIndex) {
                            if dayNumber < 0 || dayNumber >= month.numberOfDays {
                                Spacer(Modifier.empty.sizeIn(minWidth: DatePickerModalTokens.dateContainerWidth, minHeight: DatePickerModalTokens.dateContainerHeight).size(target, target))
                            } else {
                                let millis = month.startUtcTimeMillis + Int64(dayNumber) * millisecondsIn24Hours
                                let isToday = millis == todayMillis, startSelected = millis == startDateMillis, endSelected = millis == endDateMillis
                                let inRange = rangeSelectionInfo != nil && millis >= (startDateMillis ?? Int64.max) && millis <= (endDateMillis ?? Int64.min)
                                let role = dayContentDescription(rangeSelectionEnabled: rangeSelectionInfo != nil, isToday: isToday, isStartDate: startSelected,
                                                                 isEndDate: endSelected, isInRange: inRange)
                                let date = dateFormatter.formatDate(dateMillis: millis, locale: locale, forContentDescription: true) ?? ""
                                let enabled = selectableDates.isSelectableYear(month.year) && selectableDates.isSelectableDate(millis)
                                Day(text: (dayNumber + 1).toLocalString(locale: locale),
                                    modifier: Modifier.empty.dayOnKeyEvent(isRtl: isRtl, isFirstDay: cellIndex == firstEnabled, isLastDay: cellIndex == lastEnabled, state: lazyListState,
                                                                           coroutineScope: coroutineScope, focusManager: focusManager, onReturnFocus: onReturnFocus),
                                    selected: startSelected || endSelected, onClick: { onDateSelectionChange(millis) }, animateChecked: startSelected, enabled: enabled,
                                    today: isToday, inRange: inRange, description: role.map { "\($0), \(date)" } ?? date, colors: colors)
                            }
                        }
                    }
                }
            }
        }
    }
}

func numberOfMonthsInRange(_ yearRange: ClosedRange<Int>) -> Int { yearRange.count * 12 }

private extension KeyEvent {
    var isTab: Bool { type == .keyDown && key == .Tab && !isShiftPressed }
    var isShiftTab: Bool { type == .keyDown && key == .Tab && isShiftPressed }
    func isBackwards(_ rtl: Bool) -> Bool { type == .keyDown && (rtl ? key == .DirectionRight || key == .NumPadDirectionRight : key == .DirectionLeft || key == .NumPadDirectionLeft) }
    func isForward(_ rtl: Bool) -> Bool { type == .keyDown && (rtl ? key == .DirectionLeft || key == .NumPadDirectionLeft : key == .DirectionRight || key == .NumPadDirectionRight) }
}

private extension Modifier {
    /// The arrow keys walk through the days and on into the next or the previous month.
    __consuming func dayOnKeyEvent(isRtl: Bool, isFirstDay: Bool, isLastDay: Bool, state: LazyListState, coroutineScope: TaskScope, focusManager: FocusManager?,
                       onReturnFocus: @escaping () -> Void) -> Modifier {
        guard let focusManager else { return self }
        func goToMonth(_ by: Int, _ direction: FocusDirection) {
            coroutineScope.launch { await state.animateScrollToItem(state.firstVisibleItemIndex + by); focusManager.moveFocus(direction) }
        }
        return onKeyEvent { event in
            if isFirstDay {
                if event.isShiftTab { onReturnFocus(); return true }
                if state.isScrollInProgress { return true }
                if event.isBackwards(isRtl) { goToMonth(-1, .previous); return true }
                if event.isForward(isRtl) { focusManager.moveFocus(.next); return true }
            } else if isLastDay {
                if event.isTab { focusManager.moveFocus(.down); return true }
                if state.isScrollInProgress { return true }
                if event.isForward(isRtl) { goToMonth(1, .next); return true }
                if event.isBackwards(isRtl) { focusManager.moveFocus(.previous); return true }
            } else {
                if event.isForward(isRtl) { focusManager.moveFocus(.next); return true }
                if event.isBackwards(isRtl) { focusManager.moveFocus(.previous); return true }
            }
            return false
        }
    }
}

private func getFirstEnabledDay(_ month: CalendarMonth, _ selectableDates: SelectableDates) -> Int {
    var first = month.daysFromStartOfWeekToFirstOfMonth
    let last = month.daysFromStartOfWeekToFirstOfMonth + month.numberOfDays - 1
    if selectableDates.isSelectableYear(month.year) {
        var day: Int64 = 0
        while !selectableDates.isSelectableDate(month.startUtcTimeMillis + day * millisecondsIn24Hours) && first <= last { day += 1; first += 1 }
    }
    return first
}

private func getLastEnabledDay(_ month: CalendarMonth, _ selectableDates: SelectableDates) -> Int {
    let first = month.daysFromStartOfWeekToFirstOfMonth
    var last = month.daysFromStartOfWeekToFirstOfMonth + month.numberOfDays - 1
    if selectableDates.isSelectableYear(month.year) {
        var day: Int64 = 0
        while !selectableDates.isSelectableDate(month.endUtcTimeMillis - day * millisecondsIn24Hours) && last >= first { day += 1; last -= 1 }
    }
    return last
}

private func dayContentDescription(rangeSelectionEnabled: Bool, isToday: Bool, isStartDate: Bool, isEndDate: Bool, isInRange: Bool) -> String? {
    var parts: [String] = []
    if rangeSelectionEnabled {
        if isStartDate { parts.append(composeString("m3c_date_range_picker_start_headline", "Start date")) } else if isEndDate { parts.append(composeString("m3c_date_range_picker_end_headline", "End date")) } else if isInRange { parts.append(composeString("m3c_date_range_picker_day_in_range", "In range")) }
    }
    if isToday { parts.append(composeString("m3c_date_picker_today_description", "Today")) }
    return parts.isEmpty ? nil : parts.joined(separator: ", ")
}

private func Day(text: String, modifier: Modifier, selected: Bool, onClick: @escaping () -> Void, animateChecked: Bool, enabled: Bool, today: Bool, inRange: Bool,
                 description: String, colors: DatePickerColors, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [text, modifier, selected, SameClosure(f: onClick), animateChecked, enabled, today, inRange, description, colors]) {
        let container = colors.dayContainerColor(selected: selected, enabled: enabled, animate: animateChecked)
        let border = today && !selected ? BorderStroke(DatePickerModalTokens.dateTodayContainerOutlineWidth, colors.todayDateBorderColor) : nil
        selectableSurface(selected, onClick, modifier.semantics(mergeDescendants: true, file: file, line: line, column: column) { $0.text = [description]; $0.role = .button }, enabled,
                          DatePickerModalTokens.dateContainerShape(LocalMaterialShapes.current), container, border, file, line, column) {
            Box(Modifier.empty.requiredSize(DatePickerModalTokens.dateContainerWidth, DatePickerModalTokens.dateContainerHeight), contentAlignment: .center) {
                Text(text, modifier: Modifier.empty.clearAndSetSemantics { _ in }, color: colors.dayContentColor(isToday: today, selected: selected, inRange: inRange, enabled: enabled), textAlign: .center)
            }
        }
    }
}

/// Compose's `Surface(selected:onClick:)`.
func selectableSurface(_ selected: Bool, _ onClick: @escaping () -> Void, _ modifier: Modifier, _ enabled: Bool, _ shape: Shape, _ color: Color, _ border: BorderStroke?,
                               _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping () -> Void) {
    let source = remember(file: file, line: line, column: column) { MutableInteractionSource() }
    let ink = contentColorFor(color)
    interactiveSurface(modifier.minimumInteractiveComponentSize(file: file, line: line, column: column), shape, color, ink, 0, 0, border, {
        $0.childSemantics(file: file, line: line, column: column).selectable(selected: selected, interactionSource: source, indication: ripple(color: ink, focusRingShape: shape), enabled: enabled, file: file, line: line, column: column, onClick: onClick)
    }, file, line, column, content)
}

private func YearPicker(modifier: Modifier, displayedMonthMillis: Int64, onYearSelected: @escaping (Int) -> Void, selectableDates: SelectableDates, calendarModel: CalendarModel,
                        yearRange: ClosedRange<Int>, colors: DatePickerColors, currentYearFocusRequester: FocusRequester, onYearShiftTabPressed: @escaping () -> Void,
                        onYearTabPressed: @escaping () -> Void) {
    ProvideTextStyle(DatePickerModalTokens.selectionYearLabelTextFont(LocalMaterialTypography.current)) {
        let currentYear = calendarModel.getMonth(calendarModel.today).year, displayedYear = calendarModel.getMonth(displayedMonthMillis).year
        let gridState = rememberLazyGridState(initialFirstVisibleItemIndex: max(0, displayedYear - yearRange.lowerBound - yearsInRow))
        LazyVerticalGrid(columns: .fixed(yearsInRow), modifier.background(colors.containerColor), state: gridState,
                         verticalArrangement: .spacedBy(yearsVerticalPadding, alignment: VAlign.top), horizontalArrangement: .spaceEvenly) { grid in
            grid.items(count: yearRange.count) { index in
                let year = index + yearRange.lowerBound, text = year.toLocalString(locale: calendarModel.locale)
                var m = Modifier.empty.requiredSize(DatePickerModalTokens.selectionYearContainerWidth, DatePickerModalTokens.selectionYearContainerHeight).onKeyEvent { event in
                    if event.isShiftTab { onYearShiftTabPressed(); return true }
                    if event.isTab { onYearTabPressed(); return true }
                    return false
                }
                if year == displayedYear { m = m.focusRequester(currentYearFocusRequester) }
                Year(text: text, modifier: m, selected: year == displayedYear, currentYear: year == currentYear, onClick: { onYearSelected(year) },
                     enabled: selectableDates.isSelectableYear(year), description: formatString(composeString("m3c_date_picker_navigate_to_year_description", "Navigate to year %1$s"), text), colors: colors)
            }
        }
        LaunchedEffect(ObjectIdentifier(currentYearFocusRequester)) { _ in _ = currentYearFocusRequester.requestFocus() }
    }
}

private func Year(text: String, modifier: Modifier, selected: Bool, currentYear: Bool, onClick: @escaping () -> Void, enabled: Bool, description: String, colors: DatePickerColors,
                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let border = currentYear && !selected ? BorderStroke(DatePickerModalTokens.dateTodayContainerOutlineWidth, colors.todayDateBorderColor) : nil
    selectableSurface(selected, onClick, modifier.semantics(mergeDescendants: true, file: file, line: line, column: column) { $0.text = [description]; $0.role = .button }, enabled,
                      DatePickerModalTokens.selectionYearStateLayerShape(LocalMaterialShapes.current), colors.yearContainerColor(selected: selected, enabled: enabled), border,
                      file, line, column) {
        Box(Modifier.empty.fillMaxWidth(), contentAlignment: .center) {
            Text(text, modifier: Modifier.empty.clearAndSetSemantics { _ in }, color: colors.yearContentColor(currentYear: currentYear, selected: selected, enabled: enabled), textAlign: .center)
        }
    }
}

private func MonthsNavigation(modifier: Modifier, nextAvailable: Bool, previousAvailable: Bool, yearPickerVisible: Bool, yearPickerText: String, nextButtonModifier: Modifier,
                              onNextClicked: @escaping () -> Void, onPreviousClicked: @escaping () -> Void, onYearPickerButtonClicked: @escaping () -> Void,
                              onYearPickerButtonTabPressed: @escaping () -> Void, yearSelectionButtonFocusRequester: FocusRequester, colors: DatePickerColors) {
    Row(modifier.fillMaxWidth().requiredHeight(monthYearHeight), horizontalArrangement: yearPickerVisible ? .start : .spaceBetween, verticalAlignment: .center) {
        YearPickerMenuButton(onClick: onYearPickerButtonClicked, expanded: yearPickerVisible, modifier: Modifier.empty.focusRequester(yearSelectionButtonFocusRequester).onKeyEvent { event in
            if yearPickerVisible && event.isTab { onYearPickerButtonTabPressed(); return true }
            return false
        }) {
            Text(yearPickerText, modifier: Modifier.empty.semantics { $0.liveRegion = .polite; $0.contentDescription = yearPickerText }, color: colors.navigationContentColor)
        }
        if !yearPickerVisible {
            CompositionLocalProvider(LocalContentColor.provides(colors.navigationContentColor)) {
                Row {
                    IconButtonWithTooltip(onClick: onPreviousClicked, icon: PickerIcons.keyboardArrowLeft, contentDescription: composeString("m3c_date_picker_switch_to_previous_month", "Change to previous month"), enabled: previousAvailable)
                    IconButtonWithTooltip(onClick: onNextClicked, icon: PickerIcons.keyboardArrowRight, contentDescription: composeString("m3c_date_picker_switch_to_next_month", "Change to next month"), modifier: nextButtonModifier, enabled: nextAvailable)
                }
            }
        }
    }
}

private func YearPickerMenuButton(onClick: @escaping () -> Void, expanded: Bool, modifier: Modifier, content: @escaping () -> Void) {
    TextButton(onClick: onClick, modifier: modifier, shape: .circle, colors: ButtonDefaults.textButtonColors(contentColor: LocalContentColor.current)) {
        content()
        Spacer(Modifier.empty.size(ButtonDefaults.IconSpacing, ButtonDefaults.IconSpacing))
        Icon(imageVector: PickerIcons.arrowDropDown, contentDescription: expanded ? composeString("m3c_date_picker_switch_to_day_selection", "Activate to change month and date") : composeString("m3c_date_picker_switch_to_year_selection", "Activate to change the year"),
             modifier: Modifier.empty.rotate(expanded ? 180 : 0))
    }
}

private func IconButtonWithTooltip(onClick: @escaping () -> Void, icon: ImageVector, contentDescription: String, modifier: Modifier = .empty, enabled: Bool = true,
                                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    TooltipBox(positionProvider: TooltipDefaults.rememberTooltipPositionProvider(.above, file: file, line: line, column: column),
               tooltip: { $0.PlainTooltip { Text(contentDescription) } }, state: rememberTooltipState(file: file, line: line, column: column), file: file, line: line, column: column) {
        IconButton(onClick: onClick, modifier: modifier, enabled: enabled) { Icon(imageVector: icon, contentDescription: contentDescription) }
    }
}

/// A target of no size for the keyboard's focus to pass through.
private func InvisibleDivider(_ requester: FocusRequester, _ focusManager: FocusManager, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    HorizontalDivider(Modifier.empty.size(0, 0).focusRequester(requester).onKeyEvent(file: file, line: line, column: column) { event in
        if event.key == .DirectionUp || event.key == .NumPadDirectionUp || (event.isShiftPressed && event.key == .Tab) { focusManager.moveFocus(.previous); return true }
        if event.key == .DirectionDown || event.key == .NumPadDirectionDown || event.key == .Tab { focusManager.moveFocus(.next); return true }
        return false
    }.focusTarget(), color: .clear, file: file, line: line, column: column)
}
#endif
