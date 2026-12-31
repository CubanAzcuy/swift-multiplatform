/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: the day and time the pickers hold, without Foundation. The day counting is Howard Hinnant's
// public domain "days_from_civil".
#if os(Linux)
#if canImport(Glibc)
import Glibc
#endif

public struct LinuxDate: Hashable, Sendable {
    public var year: Int, month: Int, day: Int
    public init(_ year: Int, _ month: Int, _ day: Int) { self.year = year; self.month = month; self.day = day }

    public static func today() -> LinuxDate {
        var now = time(nil), parts = tm()
        localtime_r(&now, &parts)
        return LinuxDate(Int(parts.tm_year) + 1900, Int(parts.tm_mon) + 1, Int(parts.tm_mday))
    }
    /// Days since 1970-01-01.
    public var days: Int {
        let y = month <= 2 ? year - 1 : year, era = (y >= 0 ? y : y - 399) / 400, yoe = y - era * 400
        let doy = (153 * (month > 2 ? month - 3 : month + 9) + 2) / 5 + day - 1
        return era * 146097 + yoe * 365 + yoe / 4 - yoe / 100 + doy - 719468
    }
    public init(days: Int) {
        let z = days + 719468, era = (z >= 0 ? z : z - 146096) / 146097, doe = z - era * 146097
        let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365, doy = doe - (365 * yoe + yoe / 4 - yoe / 100), mp = (5 * doy + 2) / 153
        let month = mp < 10 ? mp + 3 : mp - 9
        self.init(yoe + era * 400 + (month <= 2 ? 1 : 0), month, doy - (153 * mp + 2) / 5 + 1)
    }
    /// 0 is Monday.
    public var weekday: Int { ((days + 3) % 7 + 7) % 7 }
    /// The day a week starts with, 0 is Monday: the system's (LC_TIME), read as GNOME Shell and GTK's calendar read it.
    public nonisolated(unsafe) static var firstWeekday = systemFirstWeekday()
    static func systemFirstWeekday(_ name: String = "") -> Int {
        guard let locale = newlocale(1 << LC_TIME, name, nil) else { return 0 }
        defer { freelocale(locale) }
        // The first is a number kept in place of the pointer: the date of the day that counts as 1. The second counts from it.
        let base = Int(bitPattern: nl_langinfo_l(nl_item(_NL_TIME_WEEK_1STDAY), locale)) & 0xffff_ffff
        guard let day = nl_langinfo_l(nl_item(_NL_TIME_FIRST_WEEKDAY), locale), base == 19971130 || base == 19971201 else { return 0 }
        return (Int(day.pointee) - 1 + (base == 19971130 ? 6 : 0)) % 7
    }
    /// How many days of the week come before this one.
    var daysIntoWeek: Int { (weekday - Self.firstWeekday + 7) % 7 }
    public static func length(year: Int, month: Int) -> Int {
        month == 2 ? (year % 4 == 0 && (year % 100 != 0 || year % 400 == 0) ? 29 : 28) : [4, 6, 9, 11].contains(month) ? 30 : 31
    }
    /// The same day `n` months on, or the month's last one.
    public func addingMonths(_ n: Int) -> LinuxDate {
        let total = year * 12 + month - 1 + n, y = total >= 0 ? total / 12 : (total - 11) / 12, m = total - y * 12 + 1
        return LinuxDate(y, m, min(day, Self.length(year: y, month: m)))
    }
    /// 2026-12-23
    public var text: String {
        func two(_ v: Int) -> String { v < 10 ? "0\(v)" : "\(v)" }
        return "\(year)-\(two(month))-\(two(day))"
    }
    public init?(_ text: String) {
        let p = text.split(separator: "-", omittingEmptySubsequences: false)
        guard p.count == 3, p[0].count == 4, let y = Int(p[0]), let m = Int(p[1]), let d = Int(p[2]), (1...12).contains(m), d >= 1, d <= Self.length(year: y, month: m) else { return nil }
        self.init(y, m, d)
    }
    static var months: [String] { LinuxStrings.months }
    static var weekdays: [String] { LinuxStrings.weekdays }
}

/// A time of day on the 24 hour clock.
public struct LinuxTime: Hashable, Sendable {
    public var hour: Int, minute: Int
    public init(_ hour: Int, _ minute: Int) { self.hour = hour; self.minute = minute }
    public var text: String { (hour < 10 ? "0\(hour)" : "\(hour)") + ":" + (minute < 10 ? "0\(minute)" : "\(minute)") }
    /// "9:05", "09:05" or "0905".
    public init?(_ text: String) {
        let p = text.split(separator: ":", omittingEmptySubsequences: false)
        let h: Int?, m: Int?
        if p.count == 2, p[1].count == 2 { h = Int(p[0]); m = Int(p[1]) }
        else if p.count == 1, text.count == 4 { h = Int(text.prefix(2)); m = Int(text.suffix(2)) }
        else { return nil }
        guard let h, let m, (0..<24).contains(h), (0..<60).contains(m) else { return nil }
        self.init(h, m)
    }
}
#endif
