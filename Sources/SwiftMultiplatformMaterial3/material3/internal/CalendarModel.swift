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
// Modified for SwiftMultiplatform: translated to Swift. One plain Swift model (proleptic Gregorian, UTC epoch milliseconds, no java.time) in place of CalendarModel, its expect parts and the androidMain implementations.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

let daysInWeek = 7
let millisecondsIn24Hours: Int64 = 86_400_000

extension Int64 {
    func floorDiv(_ d: Int64) -> Int64 { let q = self / d; return self % d < 0 ? q - 1 : q }
}

/// Days from 1 January 1970 to a date of the proleptic Gregorian calendar (Howard Hinnant's `days_from_civil`).
func epochDay(year: Int, month: Int, day: Int) -> Int64 {
    let y = Int64(month <= 2 ? year - 1 : year), m = Int64(month), d = Int64(day)
    let era = y.floorDiv(400), yoe = y - era * 400
    let doy = (153 * (m > 2 ? m - 3 : m + 9) + 2) / 5 + d - 1
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
    return era * 146_097 + doe - 719_468
}

/// The other way round (`civil_from_days`).
func civil(epochDay: Int64) -> (year: Int, month: Int, day: Int) {
    let z = epochDay + 719_468, era = z.floorDiv(146_097), doe = z - era * 146_097
    let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100), mp = (5 * doy + 2) / 153
    let d = doy - (153 * mp + 2) / 5 + 1, m = mp < 10 ? mp + 3 : mp - 9
    return (Int(yoe + era * 400 + (m <= 2 ? 1 : 0)), Int(m), Int(d))
}

/// 1 is Monday, 7 is Sunday. 1 January 1970 was a Thursday.
func dayOfWeek(epochDay: Int64) -> Int { Int((epochDay + 3) - (epochDay + 3).floorDiv(7) * 7) + 1 }

func lengthOfMonth(year: Int, month: Int) -> Int {
    switch month {
    case 4, 6, 9, 11: return 30
    case 2: return year % 4 == 0 && (year % 100 != 0 || year % 400 == 0) ? 29 : 28
    default: return 31
    }
}

struct CalendarDate: Equatable, Comparable {
    let year, month, dayOfMonth: Int
    let utcTimeMillis: Int64

    init(epochDay day: Int64) {
        let c = civil(epochDay: day)
        year = c.year; month = c.month; dayOfMonth = c.day; utcTimeMillis = day * millisecondsIn24Hours
    }
    init(year: Int, month: Int, day: Int) { self.init(epochDay: epochDay(year: year, month: month, day: day)) }
    static func < (a: CalendarDate, b: CalendarDate) -> Bool { a.utcTimeMillis < b.utcTimeMillis }
}

struct CalendarMonth: Equatable {
    let year, month, numberOfDays, daysFromStartOfWeekToFirstOfMonth: Int
    let startUtcTimeMillis: Int64
    var endUtcTimeMillis: Int64 { startUtcTimeMillis + Int64(numberOfDays) * millisecondsIn24Hours - 1 }
    func indexIn(_ years: ClosedRange<Int>) -> Int { (year - years.lowerBound) * 12 + month - 1 }
}

struct DateInputFormat: Hashable {
    let patternWithDelimiters: String
    let delimiter: Character
    var patternWithoutDelimiters: String { patternWithDelimiters.filter { $0 != delimiter } }
}

/// The locale's short date with two digits for the day and month and four for the year, for example MM/dd/yyyy.
func datePatternAsInputFormat(_ localeFormat: String) -> DateInputFormat {
    var out = ""
    var last: Character = " "
    for c in localeFormat where "dMy/-.".contains(c) {
        if "dMy".contains(c) {
            if c != last { out += c == "y" ? "yyyy" : String(repeating: c, count: 2) }
        } else {
            out.append(c)
        }
        last = c
    }
    if out.hasSuffix(".") { out.removeLast() }
    // A pattern without anything between them, as "My": yyyy and MM still need it.
    var split = ""
    for c in out { if c == "y", split.last == "M" { split += "/" }; split.append(c) }
    out = split
    let delimiter = out.first { "/-.".contains($0) } ?? "/"
    return DateInputFormat(patternWithDelimiters: out, delimiter: delimiter)
}

/// The calendar maths, in UTC.
struct CalendarModel {
    let locale: CalendarLocale

    /// The device's date, at midnight UTC.
    var today: CalendarDate {
        var now = time(nil)
        var parts = tm()
        localtime_r(&now, &parts)
        return CalendarDate(epochDay: (Int64(now) + Int64(parts.tm_gmtoff)).floorDiv(86_400))
    }
    var firstDayOfWeek: Int { locale.firstDayOfWeek }
    /// Full and narrow names, Monday first.
    var weekdayNames: [(String, String)] { Array(zip(locale.weekdays, locale.narrowWeekdays)) }
    func getDateInputFormat() -> DateInputFormat { datePatternAsInputFormat(locale.shortDatePattern) }
    func getCanonicalDate(_ timeInMillis: Int64) -> CalendarDate { CalendarDate(epochDay: timeInMillis.floorDiv(millisecondsIn24Hours)) }
    func getMonth(_ timeInMillis: Int64) -> CalendarMonth {
        let d = getCanonicalDate(timeInMillis)
        return getMonth(year: d.year, month: d.month)
    }
    func getMonth(_ date: CalendarDate) -> CalendarMonth { getMonth(year: date.year, month: date.month) }
    func getMonth(year: Int, month: Int) -> CalendarMonth {
        let first = epochDay(year: year, month: month, day: 1)
        let difference = dayOfWeek(epochDay: first) - firstDayOfWeek
        return CalendarMonth(year: year, month: month, numberOfDays: lengthOfMonth(year: year, month: month),
                             daysFromStartOfWeekToFirstOfMonth: difference < 0 ? difference + daysInWeek : difference, startUtcTimeMillis: first * millisecondsIn24Hours)
    }
    func plusMonths(_ from: CalendarMonth, _ count: Int) -> CalendarMonth {
        if count <= 0 { return from }
        let index = from.year * 12 + from.month - 1 + count
        return getMonth(year: index / 12, month: index % 12 + 1)
    }
    func formatWithPattern(_ utcTimeMillis: Int64, _ pattern: String) -> String {
        let d = getCanonicalDate(utcTimeMillis)
        var out = "", i = pattern.startIndex
        while i < pattern.endIndex {
            let c = pattern[i]
            var n = 0
            while i < pattern.endIndex && pattern[i] == c { n += 1; i = pattern.index(after: i) }
            switch c {
            case "y": out += d.year.toLocalString(minDigits: n, locale: locale)
            case "M" where n >= 3: out += (n >= 4 ? locale.months : locale.shortMonths)[d.month - 1]
            case "E":
                let names = n >= 4 ? locale.weekdays : locale.shortWeekdays
                out += names[dayOfWeek(epochDay: d.utcTimeMillis.floorDiv(millisecondsIn24Hours)) - 1]
            case "M": out += d.month.toLocalString(minDigits: n, locale: locale)
            case "d": out += d.dayOfMonth.toLocalString(minDigits: n, locale: locale)
            default: out += String(repeating: c, count: n)
            }
        }
        return out
    }
    /// Digits only, in the pattern's order. As Java's smart resolving: a day past the month's end (up to 31) becomes the last one.
    func parse(_ date: String, _ pattern: String) -> CalendarDate? {
        let digits = date.compactMap { $0.isNumber ? $0.wholeNumberValue : nil }
        guard digits.count == date.count, digits.count == pattern.count else { return nil }
        var year = 0, month = 0, day = 0
        for (c, v) in zip(pattern, digits) {
            switch c {
            case "y": year = year * 10 + v
            case "M": month = month * 10 + v
            case "d": day = day * 10 + v
            default: return nil
            }
        }
        guard year >= 1, (1...12).contains(month), (1...31).contains(day) else { return nil }
        return CalendarDate(year: year, month: month, day: min(day, lengthOfMonth(year: year, month: month)))
    }
    func formatWithSkeleton(_ utcTimeMillis: Int64, _ skeleton: String) -> String { locale.format(getCanonicalDate(utcTimeMillis), skeleton: skeleton) }
}
#endif
