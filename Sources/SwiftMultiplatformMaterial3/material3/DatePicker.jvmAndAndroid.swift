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
// Modified for SwiftMultiplatform: translated to Swift. LocalDate and YearMonth are our own small structs: Swift has no java.time.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// A date without a time or a time zone, as `java.time.LocalDate`.
public struct LocalDate: Hashable, Comparable, CustomStringConvertible {
    public let year, monthValue, dayOfMonth: Int
    public init(_ year: Int, _ month: Int, _ dayOfMonth: Int) {
        precondition((1...12).contains(month) && (1...lengthOfMonth(year: year, month: month)).contains(dayOfMonth), "Invalid date")
        self.year = year; monthValue = month; self.dayOfMonth = dayOfMonth
    }
    public static func < (a: LocalDate, b: LocalDate) -> Bool { (a.year, a.monthValue, a.dayOfMonth) < (b.year, b.monthValue, b.dayOfMonth) }
    public var description: String { "\(YearMonth(year, monthValue))-\(dayOfMonth < 10 ? "0" : "")\(dayOfMonth)" }
}

/// A month of a year, as `java.time.YearMonth`.
public struct YearMonth: Hashable, Comparable, CustomStringConvertible {
    public let year, monthValue: Int
    public init(_ year: Int, _ month: Int) {
        precondition((1...12).contains(month), "Invalid month")
        self.year = year; monthValue = month
    }
    public static func from(_ date: LocalDate) -> YearMonth { YearMonth(date.year, date.monthValue) }
    public static func < (a: YearMonth, b: YearMonth) -> Bool { (a.year, a.monthValue) < (b.year, b.monthValue) }
    public var description: String { "\(year)-\(monthValue < 10 ? "0" : "")\(monthValue)" }
}

public func rememberDatePickerState(initialSelectedDate: LocalDate?, initialDisplayedMonth: YearMonth? = nil,
                                    yearRange: ClosedRange<Int> = DatePickerDefaults.YearRange, initialDisplayMode: DisplayMode = .picker,
                                    selectableDates: SelectableDates = DatePickerDefaults.AllDates,
                                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> DatePickerState {
    rememberDatePickerState(initialSelectedDateMillis: getLocalDateMillisUtc(initialSelectedDate),
                            initialDisplayedMonthMillis: (initialDisplayedMonth ?? initialSelectedDate.map { .from($0) }).map(getYearMonthMillisUtc),
                            yearRange: yearRange, initialDisplayMode: initialDisplayMode, selectableDates: selectableDates,
                            file: file, line: line, column: column)
}

public func rememberDateRangePickerState(initialSelectedStartDate: LocalDate?, initialSelectedEndDate: LocalDate?,
                                         initialDisplayedMonth: YearMonth? = nil, yearRange: ClosedRange<Int> = DatePickerDefaults.YearRange,
                                         initialDisplayMode: DisplayMode = .picker, selectableDates: SelectableDates = DatePickerDefaults.AllDates,
                                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> DateRangePickerState {
    rememberDateRangePickerState(initialSelectedStartDateMillis: getLocalDateMillisUtc(initialSelectedStartDate),
                                 initialSelectedEndDateMillis: getLocalDateMillisUtc(initialSelectedEndDate),
                                 initialDisplayedMonthMillis: (initialDisplayedMonth ?? initialSelectedStartDate.map { .from($0) }).map(getYearMonthMillisUtc),
                                 yearRange: yearRange, initialDisplayMode: initialDisplayMode, selectableDates: selectableDates,
                                 file: file, line: line, column: column)
}

public extension DatePickerState {
    convenience init(locale: CalendarLocale, initialSelectedDate: LocalDate?, initialDisplayedMonth: YearMonth? = nil,
                     yearRange: ClosedRange<Int> = DatePickerDefaults.YearRange, initialDisplayMode: DisplayMode = .picker,
                     selectableDates: SelectableDates = DatePickerDefaults.AllDates) {
        self.init(locale: locale, initialSelectedDateMillis: getLocalDateMillisUtc(initialSelectedDate),
                  initialDisplayedMonthMillis: (initialDisplayedMonth ?? initialSelectedDate.map { .from($0) }).map(getYearMonthMillisUtc),
                  yearRange: yearRange, initialDisplayMode: initialDisplayMode, selectableDates: selectableDates)
    }
    func setSelectedDate(_ date: LocalDate?) { selectedDateMillis = getLocalDateMillisUtc(date) }
    func getSelectedDate() -> LocalDate? { getLocalDate(selectedDateMillis) }
    func setDisplayedMonth(_ yearMonth: YearMonth) { displayedMonthMillis = getYearMonthMillisUtc(yearMonth) }
    func getDisplayedMonth() -> YearMonth { getYearMonth(displayedMonthMillis) }
}

public extension DateRangePickerState {
    convenience init(locale: CalendarLocale, initialSelectedStartDate: LocalDate?, initialSelectedEndDate: LocalDate?,
                     initialDisplayedMonth: YearMonth? = nil, yearRange: ClosedRange<Int> = DatePickerDefaults.YearRange,
                     initialDisplayMode: DisplayMode = .picker, selectableDates: SelectableDates = DatePickerDefaults.AllDates) {
        self.init(locale: locale, initialSelectedStartDateMillis: getLocalDateMillisUtc(initialSelectedStartDate),
                  initialSelectedEndDateMillis: getLocalDateMillisUtc(initialSelectedEndDate),
                  initialDisplayedMonthMillis: (initialDisplayedMonth ?? initialSelectedStartDate.map { .from($0) }).map(getYearMonthMillisUtc),
                  yearRange: yearRange, initialDisplayMode: initialDisplayMode, selectableDates: selectableDates)
    }
    func setSelection(startDate: LocalDate?, endDate: LocalDate?) {
        setSelection(startDateMillis: getLocalDateMillisUtc(startDate), endDateMillis: getLocalDateMillisUtc(endDate))
    }
    func getSelectedStartDate() -> LocalDate? { getLocalDate(selectedStartDateMillis) }
    func getSelectedEndDate() -> LocalDate? { getLocalDate(selectedEndDateMillis) }
    func setDisplayedMonth(_ yearMonth: YearMonth) { displayedMonthMillis = getYearMonthMillisUtc(yearMonth) }
    func getDisplayedMonth() -> YearMonth { getYearMonth(displayedMonthMillis) }
}

private func getYearMonth(_ millisUtcFirstOfMonth: Int64) -> YearMonth {
    let date = CalendarDate(epochDay: millisUtcFirstOfMonth.floorDiv(millisecondsIn24Hours))
    return YearMonth(date.year, date.month)
}
private func getYearMonthMillisUtc(_ yearMonth: YearMonth) -> Int64 {
    CalendarDate(year: yearMonth.year, month: yearMonth.monthValue, day: 1).utcTimeMillis
}
private func getLocalDate(_ millisUtc: Int64?) -> LocalDate? {
    guard let millisUtc else { return nil }
    let date = CalendarDate(epochDay: millisUtc.floorDiv(millisecondsIn24Hours))
    return LocalDate(date.year, date.month, date.dayOfMonth)
}
private func getLocalDateMillisUtc(_ date: LocalDate?) -> Int64? {
    date.map { CalendarDate(year: $0.year, month: $0.monthValue, day: $0.dayOfMonth).utcTimeMillis }
}
#endif
