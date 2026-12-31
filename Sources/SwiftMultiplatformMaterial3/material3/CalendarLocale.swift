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
// Modified for SwiftMultiplatform: translated to Swift. On Android the names and formats come from the device (CalendarModel.android.kt); on Linux they are English.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// The language and habits of the calendar: names, the first day of the week, the order of a date, the digits.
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
    var zeroDigit: Character = "0"
    /// What parts groups of thousands.
    var groupingSeparator: Character = ","
    /// As "de-DE"; nil: English, without asking the device.
    var languageTag: String?

    public static let `default` = CalendarLocale()
    public init() {}

    /// The habits of a language, as "de-DE". English where the device can't tell.
    public init(languageTag: String) { self.init(asked: languageTag) }
    init(asked tag: String) {
        #if os(Android)
        let l = composeString("calendar:locale|" + tag, "").split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard l.count == 7 else { return }
        groupingSeparator = l[6].first ?? ","
        languageTag = l[0]; firstDayOfWeek = Int(l[1]) ?? 7; shortDatePattern = l[2]; zeroDigit = l[3].first ?? "0"
        let full = l[4].split(separator: "|").map(String.init), narrow = l[5].split(separator: "|").map(String.init)
        if full.count == 7, narrow.count == 7 { weekdays = full; narrowWeekdays = narrow }
        #endif
    }
}

#if os(Android)
/// The last answer of the device, parsed: every day and year cell asks.
nonisolated(unsafe) private var parsedDefault: (answer: String, locale: CalendarLocale)?
private let parsedLock = NSLock()
#endif

/// The device's.
func defaultLocale() -> CalendarLocale {
    #if os(Android)
    let answer = composeString("calendar:locale|", "")
    parsedLock.lock(); defer { parsedLock.unlock() }
    if let p = parsedDefault, p.answer == answer { return p.locale }
    let locale = CalendarLocale(asked: "")
    parsedDefault = (answer, locale)
    return locale
    #else
    return .default
    #endif
}

extension Int {
    /// NumberFormat's: at least `minDigits`, the high ones cut off above `maxDigits`. Groups are parted by the locale's separator.
    func toLocalString(minDigits: Int = 1, maxDigits: Int = 40, isGroupingUsed: Bool = false, locale: CalendarLocale = defaultLocale()) -> String {
        var digits = String(magnitude)
        digits = String(repeating: "0", count: Swift.max(0, minDigits - digits.count)) + digits
        digits = String(digits.suffix(Swift.max(0, maxDigits)))
        if isGroupingUsed, digits.count > 3 {
            var grouped = ""
            for (i, c) in digits.enumerated() { if i > 0, (digits.count - i) % 3 == 0 { grouped.append(locale.groupingSeparator) }; grouped.append(c) }
            digits = grouped
        }
        let text = (self < 0 ? "-" : "") + digits
        guard let zero = locale.zeroDigit.unicodeScalars.first, zero != "0" else { return text }
        return String(String.UnicodeScalarView(text.unicodeScalars.map { ("0"..."9").contains($0) ? Unicode.Scalar($0.value - 48 + zero.value) ?? $0 : $0 }))
    }
}

extension CalendarLocale {
    /// ICU's skeletons as English writes them: which of the year (y), month (M), day (d) and weekday (E) are shown, and how long.
    func format(_ date: CalendarDate, skeleton: String) -> String {
        #if os(Android)
        if let tag = languageTag { return composeString("calendar:date|\(tag)|\(skeleton)|\(date.utcTimeMillis)", "") }
        #endif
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

#endif

// The panes on iPhone format their strings with it too.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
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
