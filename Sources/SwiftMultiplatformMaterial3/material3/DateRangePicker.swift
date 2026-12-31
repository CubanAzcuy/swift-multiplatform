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
// Modified for SwiftMultiplatform: translated to Swift. Saver as RestorableValue.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

// MARK: - Public types

public func rememberDateRangePickerState(initialSelectedStartDateMillis: Int64? = nil, initialSelectedEndDateMillis: Int64? = nil, initialDisplayedMonthMillis: Int64? = Int64.min,
                                         yearRange: ClosedRange<Int> = DatePickerDefaults.YearRange, initialDisplayMode: DisplayMode = .picker,
                                         selectableDates: SelectableDates = DatePickerDefaults.AllDates, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> DateRangePickerState {
    let locale = defaultLocale()
    let state = rememberSaveable(file: file, line: line, column: column) {
        DateRangePickerState(locale: locale, initialSelectedStartDateMillis: initialSelectedStartDateMillis, initialSelectedEndDateMillis: initialSelectedEndDateMillis,
                             initialDisplayedMonthMillis: initialDisplayedMonthMillis, yearRange: yearRange, initialDisplayMode: initialDisplayMode, selectableDates: selectableDates)
    }
    if state.selectableDates !== selectableDates { state.selectableDates = selectableDates }
    return state
}

// MARK: - The picker

private let dateRangePickerTitlePadding = EdgeInsets(left: 64, top: 0, right: 12, bottom: 0)
private let dateRangePickerHeadlinePadding = EdgeInsets(left: 64, top: 0, right: 12, bottom: 12)
private let headerHeightOffset: CGFloat = 60
let calendarMonthSubheadPadding = EdgeInsets(left: 24, top: 20, right: 0, bottom: 8)

/// A list of months to choose a first and a last date in, with a second mode to type them.
public func DateRangePicker(state: DateRangePickerState, modifier: Modifier = .empty, dateFormatter: DatePickerFormatter? = nil, colors: DatePickerColors? = nil, showModeToggle: Bool = true,
                            focusRequester: FocusRequester? = .Default, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [state, modifier, dateFormatter as Any, colors as Any, showModeToggle, focusRequester as Any]) {
        let formatter = dateFormatter ?? DatePickerDefaults.dateFormatter(), c = colors ?? DatePickerDefaults.colors()
        DateRangePicker(state: state, modifier: modifier, dateFormatter: formatter, colors: c, title: {
            DateRangePickerDefaults.DateRangePickerTitle(displayMode: state.displayMode, modifier: Modifier.empty.paddingRelative(dateRangePickerTitlePadding), contentColor: c.titleContentColor)
        }, headline: {
            DateRangePickerDefaults.DateRangePickerHeadline(selectedStartDateMillis: state.selectedStartDateMillis, selectedEndDateMillis: state.selectedEndDateMillis,
                                                            displayMode: state.displayMode, dateFormatter: formatter, modifier: Modifier.empty.paddingRelative(dateRangePickerHeadlinePadding),
                                                            contentColor: c.headlineContentColor)
        }, showModeToggle: showModeToggle, focusRequester: focusRequester, file: file, line: line, column: column)
    }
}

/// The same with a title and headline of the caller's; nil leaves one out.
public func DateRangePicker(state: DateRangePickerState, modifier: Modifier = .empty, dateFormatter: DatePickerFormatter? = nil, colors: DatePickerColors? = nil,
                            title: (() -> Void)?, headline: (() -> Void)?, showModeToggle: Bool = true, focusRequester: FocusRequester? = .Default,
                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [state, modifier, dateFormatter as Any, colors as Any, SameClosure(f: title), SameClosure(f: headline), showModeToggle, focusRequester as Any]) {
        let formatter = dateFormatter ?? DatePickerDefaults.dateFormatter(), c = colors ?? DatePickerDefaults.colors()
        let own = remember(file: file, line: line, column: column) { (own: FocusRequester(), top: FocusRequester(), bottom: FocusRequester()) }
        let requester = focusRequester === FocusRequester.Default ? own.own : focusRequester
        let calendarModel = state.calendarModel
        DateEntryContainer(modifier: modifier, title: title, headline: headline, modeToggleButton: showModeToggle ? {
            DisplayModeToggleButton(modifier: Modifier.empty.paddingRelative(datePickerModeTogglePadding), displayMode: state.displayMode, onDisplayModeChange: { state.displayMode = $0 }, colors: c)
        } : nil, headlineTextStyle: DatePickerModalTokens.rangeSelectionHeaderHeadlineFont(LocalMaterialTypography.current),
                           headerMinHeight: DatePickerModalTokens.rangeSelectionHeaderContainerHeight - headerHeightOffset, colors: c,
                           topFocusTarget: own.top, bottomFocusTarget: own.bottom, file: file, line: line, column: column) {
            SwitchableDateRangeContent(selectedStartDateMillis: state.selectedStartDateMillis, selectedEndDateMillis: state.selectedEndDateMillis,
                                       displayedMonthMillis: state.displayedMonthMillis, displayMode: state.displayMode,
                                       onDatesSelectionChange: { state.setSelection(startDateMillis: $0, endDateMillis: $1) },
                                       onDisplayedMonthChange: { state.displayedMonthMillis = $0 }, calendarModel: calendarModel, yearRange: state.yearRange,
                                       dateFormatter: formatter, selectableDates: state.selectableDates, colors: c, focusRequester: requester,
                                       topTarget: own.top, bottomTarget: own.bottom)
        }
    }
}

public enum DateRangePickerDefaults {
    public static func DateRangePickerTitle(displayMode: DisplayMode, modifier: Modifier = .empty, contentColor: Color? = nil,
                                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [displayMode, modifier, contentColor as Any]) {
            Text(displayMode == .picker ? composeString("m3c_date_range_picker_title", "Select dates") : composeString("m3c_date_range_input_title", "Enter dates"), modifier: modifier, color: contentColor ?? DatePickerDefaults.colors().titleContentColor,
                 file: file, line: line, column: column)
        }
    }

    public static func DateRangePickerHeadline(selectedStartDateMillis: Int64?, selectedEndDateMillis: Int64?, displayMode: DisplayMode, dateFormatter: DatePickerFormatter,
                                               modifier: Modifier = .empty, contentColor: Color? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [selectedStartDateMillis as Any, selectedEndDateMillis as Any, displayMode, dateFormatter, modifier, contentColor as Any]) {
            let color = contentColor ?? DatePickerDefaults.colors().headlineContentColor, locale = defaultLocale()
            let start = dateFormatter.formatDate(dateMillis: selectedStartDateMillis, locale: locale), end = dateFormatter.formatDate(dateMillis: selectedEndDateMillis, locale: locale)
            let none = displayMode == .picker ? composeString("m3c_date_picker_no_selection_description", "None") : composeString("m3c_date_input_no_input_description", "None")
            let spokenStart = dateFormatter.formatDate(dateMillis: selectedStartDateMillis, locale: locale, forContentDescription: true) ?? none
            let spokenEnd = dateFormatter.formatDate(dateMillis: selectedEndDateMillis, locale: locale, forContentDescription: true) ?? none
            let description = "\(composeString("m3c_date_range_picker_start_headline", "Start date")): \(spokenStart), \(composeString("m3c_date_range_picker_end_headline", "End date")): \(spokenEnd)"
            Row(modifier.clearAndSetSemantics(file: file, line: line, column: column) { $0.liveRegion = .polite; $0.contentDescription = description },
                horizontalArrangement: .spacedBy(4), verticalAlignment: .center, file: file, line: line, column: column) {
                Text(start ?? composeString("m3c_date_range_picker_start_headline", "Start date"), color: color)
                Text("-", color: color)
                Text(end ?? composeString("m3c_date_range_picker_end_headline", "End date"), color: color)
            }
        }
    }
}

/// What a date range picker remembers.
/// Kotlin's interface and factory in one: an app's own state subclasses it and overrides these.
open class DateRangePickerState: BaseDatePickerState, RestorableValue {
    private let start: MutableState<CalendarDate?>, end: MutableState<CalendarDate?>
    private let mode: MutableState<DisplayMode>

    public init(locale: CalendarLocale, initialSelectedStartDateMillis: Int64? = nil, initialSelectedEndDateMillis: Int64? = nil, initialDisplayedMonthMillis: Int64? = Int64.min,
                yearRange: ClosedRange<Int> = DatePickerDefaults.YearRange, initialDisplayMode: DisplayMode = .picker, selectableDates: SelectableDates = DatePickerDefaults.AllDates) {
        start = mutableStateOf(nil); end = mutableStateOf(nil)
        mode = mutableStateOf(initialDisplayMode)
        super.init(initialDisplayedMonthMillis == Int64.min ? initialSelectedStartDateMillis : initialDisplayedMonthMillis, yearRange, selectableDates, locale)
        setSelection(startDateMillis: initialSelectedStartDateMillis, endDateMillis: initialSelectedEndDateMillis)
    }

    open var selectedStartDateMillis: Int64? { start.value?.utcTimeMillis }
    open var selectedEndDateMillis: Int64? { end.value?.utcTimeMillis }
    open var displayMode: DisplayMode {
        get { mode.value }
        set {
            if let millis = selectedStartDateMillis { displayedMonthMillis = calendarModel.getMonth(millis).startUtcTimeMillis }
            mode.value = newValue
        }
    }

    /// An end before the start clears both.
    open func setSelection(startDateMillis: Int64?, endDateMillis: Int64?) {
        let a = date(startDateMillis), b = date(endDateMillis)
        let valid = a.map { a in b.map { a <= $0 } ?? true } ?? false
        let first = valid ? a : nil, last = valid ? b : nil
        if start.untrackedValue != first { start.value = first }
        if end.untrackedValue != last { end.value = last }
    }

    public var savedValue: Any {
        [start.untrackedValue?.utcTimeMillis ?? Int64.min, end.untrackedValue?.utcTimeMillis ?? Int64.min, displayed.untrackedValue.startUtcTimeMillis, Int64(mode.untrackedValue.rawValue),
         yearRange.lowerBound, yearRange.upperBound] as [Any]
    }
    public func restore(from saved: Any) {
        guard let a = saved as? [Any], a.count == 6, let s = a[0] as? Int64, let e = a[1] as? Int64, let m = a[2] as? Int64, let d = a[3] as? Int64,
              let first = a[4] as? Int, let last = a[5] as? Int, first <= last else { return }
        yearRange = first...last
        setSelection(startDateMillis: s == Int64.min ? nil : s, endDateMillis: e == Int64.min ? nil : e)
        displayedMonthMillis = m
        mode.value = DisplayMode(rawValue: Int(d)) ?? .picker
    }
}

private func SwitchableDateRangeContent(selectedStartDateMillis: Int64?, selectedEndDateMillis: Int64?, displayedMonthMillis: Int64, displayMode: DisplayMode,
                                        onDatesSelectionChange: @escaping (Int64?, Int64?) -> Void, onDisplayedMonthChange: @escaping (Int64) -> Void, calendarModel: CalendarModel,
                                        yearRange: ClosedRange<Int>, dateFormatter: DatePickerFormatter, selectableDates: SelectableDates, colors: DatePickerColors,
                                        focusRequester: FocusRequester?, topTarget: FocusRequester, bottomTarget: FocusRequester) {
    Crossfade(displayMode, modifier: Modifier.empty.semantics { $0.isTraversalGroup = true }, animationSpec: MotionSchemeKeyTokens.fastEffects) { mode in
        switch mode {
        case .picker:
            DateRangePickerContent(selectedStartDateMillis: selectedStartDateMillis, selectedEndDateMillis: selectedEndDateMillis, displayedMonthMillis: displayedMonthMillis,
                                   onDatesSelectionChange: onDatesSelectionChange, onDisplayedMonthChange: onDisplayedMonthChange, calendarModel: calendarModel, yearRange: yearRange,
                                   dateFormatter: dateFormatter, selectableDates: selectableDates, colors: colors, topTarget: topTarget, bottomTarget: bottomTarget)
        case .input:
            DateRangeInputContent(selectedStartDateMillis: selectedStartDateMillis, selectedEndDateMillis: selectedEndDateMillis, onDatesSelectionChange: onDatesSelectionChange,
                                  calendarModel: calendarModel, yearRange: yearRange, dateFormatter: dateFormatter, selectableDates: selectableDates, colors: colors,
                                  focusRequester: focusRequester)
        }
    }
}

private func DateRangePickerContent(selectedStartDateMillis: Int64?, selectedEndDateMillis: Int64?, displayedMonthMillis: Int64, onDatesSelectionChange: @escaping (Int64?, Int64?) -> Void,
                                    onDisplayedMonthChange: @escaping (Int64) -> Void, calendarModel: CalendarModel, yearRange: ClosedRange<Int>, dateFormatter: DatePickerFormatter,
                                    selectableDates: SelectableDates, colors: DatePickerColors, topTarget: FocusRequester, bottomTarget: FocusRequester) {
    let monthIndex = max(0, calendarModel.getMonth(displayedMonthMillis).indexIn(yearRange))
    let monthsListState = rememberLazyListState(initialFirstVisibleItemIndex: monthIndex)
    LaunchedEffect(monthIndex) { _ in
        if monthsListState.firstVisibleItemIndex != monthIndex { monthsListState.scrollToItem(monthIndex) }
    }
    let focusManager = LocalFocusManager.current
    Column(Modifier.empty.padding(horizontal: datePickerHorizontalPadding).onPreviewKeyEvent { event in
        guard event.type == .keyDown && event.key == .Tab else { return false }
        if event.isShiftPressed { topTarget.requestFocus(); focusManager.moveFocus(.previous) } else { bottomTarget.requestFocus(); focusManager.moveFocus(.next) }
        return true
    }) {
        WeekDays(colors, calendarModel)
        VerticalMonthsList(lazyListState: monthsListState, selectedStartDateMillis: selectedStartDateMillis, selectedEndDateMillis: selectedEndDateMillis,
                           onDatesSelectionChange: onDatesSelectionChange, onDisplayedMonthChange: onDisplayedMonthChange, calendarModel: calendarModel, yearRange: yearRange,
                           dateFormatter: dateFormatter, selectableDates: selectableDates, colors: colors)
    }
}

private func VerticalMonthsList(lazyListState: LazyListState, selectedStartDateMillis: Int64?, selectedEndDateMillis: Int64?, onDatesSelectionChange: @escaping (Int64?, Int64?) -> Void,
                                onDisplayedMonthChange: @escaping (Int64) -> Void, calendarModel: CalendarModel, yearRange: ClosedRange<Int>, dateFormatter: DatePickerFormatter,
                                selectableDates: SelectableDates, colors: DatePickerColors) {
    let today = calendarModel.today, firstMonth = calendarModel.getMonth(year: yearRange.lowerBound, month: 1)
    ProvideTextStyle(DatePickerModalTokens.dateLabelTextFont(LocalMaterialTypography.current)) {
        let coroutineScope = rememberCoroutineScope()
        let onDateSelectionChange = { (millis: Int64) in
            updateDateSelection(millis, selectedStartDateMillis, selectedEndDateMillis, onDatesSelectionChange)
        }
        let actions = customScrollActions(lazyListState, coroutineScope, composeString("m3c_date_range_picker_scroll_to_previous_month", "Scroll to show the previous month"), composeString("m3c_date_range_picker_scroll_to_next_month", "Scroll to show the next month"))
        let subheadStyle = DatePickerModalTokens.rangeSelectionMonthSubheadFont(LocalMaterialTypography.current)
        LazyColumn(Modifier.empty.semantics { $0.verticalScrollAxisRange = ScrollAxisRange(value: { 0 }, maxValue: { 0 }) }, state: lazyListState) { list in
            list.items(count: numberOfMonthsInRange(yearRange)) { index in
                let month = calendarModel.plusMonths(firstMonth, index)
                Column(Modifier.empty.fillMaxWidth()) {
                    ProvideTextStyle(subheadStyle) {
                        Text(dateFormatter.formatMonthYear(monthMillis: month.startUtcTimeMillis, locale: calendarModel.locale) ?? "-",
                             modifier: Modifier.empty.paddingRelative(calendarMonthSubheadPadding).semantics { $0.customActions = actions }, color: colors.subheadContentColor)
                    }
                    var info: SelectedRangeInfo?
                    if let a = selectedStartDateMillis, let b = selectedEndDateMillis {
                        info = SelectedRangeInfo.calculateRangeInfo(month, calendarModel.getCanonicalDate(a), calendarModel.getCanonicalDate(b))
                    }
                    Month(month: month, onDateSelectionChange: onDateSelectionChange, todayMillis: today.utcTimeMillis, startDateMillis: selectedStartDateMillis,
                          endDateMillis: selectedEndDateMillis, rangeSelectionInfo: info, dateFormatter: dateFormatter, selectableDates: selectableDates, colors: colors,
                          locale: calendarModel.locale, lazyListState: lazyListState, focusManager: nil, onReturnFocus: {})
                }
            }
        }
    }
    LaunchedEffect(ObjectIdentifier(lazyListState)) { _ in
        await updateDisplayedMonth(lazyListState, onDisplayedMonthChange, calendarModel, yearRange)
    }
}

private func updateDateSelection(_ millis: Int64, _ start: Int64?, _ end: Int64?, _ change: (Int64?, Int64?) -> Void) {
    if (start == nil && end == nil) || (start != nil && end != nil) { change(millis, nil) }
    else if let start, millis >= start { change(start, millis) }
    else { change(millis, nil) }
}

/// Where a month's part of the range begins and ends in its grid of days.
struct SelectedRangeInfo: Equatable {
    let start, end: (x: Int, y: Int)
    let firstIsSelectionStart, lastIsSelectionEnd: Bool
    static func == (a: SelectedRangeInfo, b: SelectedRangeInfo) -> Bool { a.start == b.start && a.end == b.end && a.firstIsSelectionStart == b.firstIsSelectionStart && a.lastIsSelectionEnd == b.lastIsSelectionEnd }

    static func calculateRangeInfo(_ month: CalendarMonth, _ startDate: CalendarDate, _ endDate: CalendarDate) -> SelectedRangeInfo? {
        if startDate.utcTimeMillis > month.endUtcTimeMillis || endDate.utcTimeMillis < month.startUtcTimeMillis { return nil }
        let first = startDate.utcTimeMillis >= month.startUtcTimeMillis, last = endDate.utcTimeMillis <= month.endUtcTimeMillis
        let offset = month.daysFromStartOfWeekToFirstOfMonth
        let a = first ? offset + startDate.dayOfMonth - 1 : offset
        let b = last ? offset + endDate.dayOfMonth - 1 : offset + month.numberOfDays - 1
        return SelectedRangeInfo(start: (a % daysInWeek, a / daysInWeek), end: (b % daysInWeek, b / daysInWeek), firstIsSelectionStart: first, lastIsSelectionEnd: last)
    }
}

extension ContentDrawScope {
    /// The band behind the days of a range: from the first day's middle, over whole rows, to the last day's middle.
    func drawRangeBackground(_ info: SelectedRangeInfo, _ color: Color, _ isRtl: Bool) {
        let itemWidth = recommendedSizeForAccessibility, itemHeight = recommendedSizeForAccessibility, layerHeight = DatePickerModalTokens.dateStateLayerHeight
        let padding = (itemHeight - layerHeight) / 2, space = (size.width - CGFloat(daysInWeek) * itemWidth) / CGFloat(daysInWeek)
        var startX = CGFloat(info.start.x) * (itemWidth + space) + (info.firstIsSelectionStart ? itemWidth / 2 : 0) + space / 2
        let startY = CGFloat(info.start.y) * itemHeight + padding
        var endX = CGFloat(info.end.x) * (itemWidth + space) + (info.lastIsSelectionEnd ? itemWidth / 2 : itemWidth) + space / 2
        let endY = CGFloat(info.end.y) * itemHeight + padding
        if isRtl { startX = size.width - startX; endX = size.width - endX }
        let rows = info.end.y - info.start.y
        func band(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat) {
            drawRect(color, topLeft: CGPoint(x: min(x, x + width), y: y), size: CGSize(width: abs(width), height: layerHeight))
        }
        band(startX, startY, rows == 0 ? endX - startX : isRtl ? -startX : size.width - startX)
        if rows != 0 {
            for y in stride(from: rows - 1, to: 0, by: -1) { band(0, startY + CGFloat(y) * itemHeight, size.width) }
            band(isRtl ? size.width : 0, endY, isRtl ? endX - size.width : endX)
        }
    }
}

private func customScrollActions(_ state: LazyListState, _ scope: TaskScope, _ upLabel: String, _ downLabel: String) -> [CustomAccessibilityAction] {
    [CustomAccessibilityAction(label: upLabel) {
        if !state.canScrollBackward { return false }
        scope.launch { state.scrollToItem(state.firstVisibleItemIndex - 1) }
        return true
    }, CustomAccessibilityAction(label: downLabel) {
        if !state.canScrollForward { return false }
        scope.launch { state.scrollToItem(state.firstVisibleItemIndex + 1) }
        return true
    }]
}
#endif
