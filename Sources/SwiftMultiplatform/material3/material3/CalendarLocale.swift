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
// Modified for SwiftMultiplatform: translated to Swift. Not the device's locale: English names, MM/dd/yyyy, weeks from Sunday, a 12 hour clock, all here to be replaced later.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// The language and habits of the calendar: English, month first, weeks from Sunday, a 12 hour clock. The device's locale isn't read yet.
public struct CalendarLocale: Hashable {
    var months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    var shortMonths = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    /// Monday first, as ISO counts them.
    var weekdays = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
    var shortWeekdays = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    var narrowWeekdays = ["M", "T", "W", "T", "F", "S", "S"]
    /// 1 is Monday, 7 is Sunday.
    var firstDayOfWeek = 7
    /// The short date pattern, which the input fields are made from.
    var shortDatePattern = "M/d/yy"
    var is24Hour = false

    public static let `default` = CalendarLocale()
    public init() {}
}

func defaultLocale() -> CalendarLocale { .default }

extension Int {
    func toLocalString(minDigits: Int = 1) -> String {
        let digits = String(Swift.abs(self)), zeros = String(repeating: "0", count: Swift.max(0, minDigits - digits.count))
        return (self < 0 ? "-" : "") + zeros + digits
    }
}

extension CalendarLocale {
    /// ICU's skeletons as English writes them: which of the year (y), month (M), day (d) and weekday (E) are shown, and how long.
    func format(_ date: CalendarDate, skeleton: String) -> String {
        func count(_ c: Character) -> Int { skeleton.reduce(0) { $0 + ($1 == c ? 1 : 0) } }
        let y = count("y"), m = count("M"), d = count("d"), e = count("E")
        let year = y == 2 ? (date.year % 100).toLocalString(minDigits: 2) : date.year.toLocalString()
        var out: String
        if m >= 3 {
            out = m >= 4 ? months[date.month - 1] : shortMonths[date.month - 1]
            if d > 0 { out += " " + date.dayOfMonth.toLocalString(minDigits: d) }
            if y > 0 { out += (d > 0 ? ", " : " ") + year }
        } else {
            var parts: [String] = []
            if m > 0 { parts.append(date.month.toLocalString(minDigits: m)) }
            if d > 0 { parts.append(date.dayOfMonth.toLocalString(minDigits: d)) }
            if y > 0 { parts.append(year) }
            out = parts.joined(separator: "/")
        }
        if e > 0 {
            let day = dayOfWeek(epochDay: date.utcTimeMillis.floorDiv(millisecondsIn24Hours)) - 1
            let name = e >= 4 ? weekdays[day] : shortWeekdays[day]
            out = out.isEmpty ? name : name + ", " + out
        }
        return out
    }
}

/// Java's `String.format` for `%1$s`, `%2$s` and `%1$d`.
func formatString(_ template: String, _ args: Any?...) -> String {
    var out = "", i = template.startIndex
    while i < template.endIndex {
        if template[i] == "%", let n = template.index(i, offsetBy: 1, limitedBy: template.endIndex), n < template.endIndex, let which = template[n].wholeNumberValue,
           let end = template.index(n, offsetBy: 3, limitedBy: template.endIndex), which >= 1, which <= args.count {
            out += args[which - 1].map { "\($0)" } ?? "null"
            i = end
        } else {
            out.append(template[i]); i = template.index(after: i)
        }
    }
    return out
}
#endif
