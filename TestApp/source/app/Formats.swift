// Only with the database: it is what brings Foundation into this app, and these lines show what its ICU data can do.
#if canImport(ComposeDatabaseCompose)
import Foundation

/// Dates, numbers, money, a calendar in another time zone and file-name order, in English, in a language compose.properties
/// keeps (German) and in one it leaves out (French).
func formatLines() -> [String] {
    let date = Date(timeIntervalSince1970: 1_700_000_000)
    let utc = TimeZone(identifier: "UTC")!
    var lines = ["current locale \(Locale.current.identifier), zone \(TimeZone.current.identifier)"]
    for identifier in ["en_US", "de_DE", "fr_FR"] {
        let locale = Locale(identifier: identifier)
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = utc
        formatter.dateStyle = .full
        formatter.timeStyle = .short
        lines.append("\(identifier): \(formatter.string(from: date))")
        lines.append("  \(date.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale, timeZone: utc)))"
            + " | \(1234567.891.formatted(.number.locale(locale))) | \(1234.5.formatted(.currency(code: "EUR").locale(locale)))")
        let number = NumberFormatter()
        number.locale = locale
        number.numberStyle = .currency
        lines.append("  \(number.string(from: 1234.5) ?? "nil")")
    }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
    let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
    lines.append("Tokyo: \(parts.year!)-\(parts.month!)-\(parts.day!) \(parts.hour!):\(parts.minute!), "
        + (calendar.timeZone.localizedName(for: .standard, locale: Locale(identifier: "en_US")) ?? "no name"))
    lines.append(["item10", "item9", "Zebra", "apple", "Äpfel"].sorted { $0.localizedStandardCompare($1) == .orderedAscending }.joined(separator: " "))
    lines.append("Shift-JIS: \("日本".data(using: .shiftJIS).map { "\($0.count) bytes" } ?? "none"), UTF-16: \("日本".data(using: .utf16)?.count ?? 0) bytes")
    return lines
}
#endif
