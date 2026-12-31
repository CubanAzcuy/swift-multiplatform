// SPDX-License-Identifier: Apache-2.0
// The one place that knows the desktop the app runs on and its settings, read from the settings portal
// (org.freedesktop.portal.Settings), which GNOME, KDE Plasma, COSMIC and Cinnamon answer. UI reads them as state; themes
// build on them. The window's frame and its buttons are the desktop's own.
#if os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

public final class LinuxDesktop {
    public enum Kind: String { case gnome, kde, cosmic, cinnamon, other }
    public nonisolated(unsafe) static let shared = LinuxDesktop()
    public let kind: Kind

    private let dark = mutableStateOf(false), contrast = mutableStateOf(false), scale = mutableStateOf(Float(1))
    private let accent = mutableStateOf(Color?.none), font = mutableStateOf(String?.none), leftButtons = mutableStateOf(false)
    public var isDark: Bool { get { dark.value } set { if dark.value != newValue { dark.value = newValue } } }
    public var isHighContrast: Bool { contrast.value }
    /// nil when the desktop names none.
    public var accentColor: Color? { accent.value }
    public var fontScale: Float { scale.value }
    /// The desktop's interface font, such as "Cantarell 11"; nil when it says none.
    public var fontName: String? { font.value }
    /// The family of `fontName`, "Cantarell": text with no family of its own is drawn with it.
    public var fontFamily: String? { font.value.flatMap(Self.family) }
    /// The close button is on the left of title bars.
    public var buttonsOnLeft: Bool { leftButtons.value }

    init(_ current: String = getenv("XDG_CURRENT_DESKTOP").map { String(cString: $0) } ?? "") {
        let names = current.uppercased().split(separator: ":").map { String($0) }
        kind = names.contains("KDE") ? .kde : names.contains("COSMIC") ? .cosmic
            : names.contains("X-CINNAMON") || names.contains("CINNAMON") ? .cinnamon : names.contains("GNOME") || names.contains("UBUNTU") ? .gnome : .other
    }

    /// What the portal answered; nil for a setting it doesn't have.
    struct Settings: Equatable {
        var accent: [Double]?, highContrast: Bool?, fontScale: Float?, fontName: String?, buttonsOnLeft: Bool?
    }
    /// Asks the portal, and the desktop's own settings where the portal has none. It takes a few milliseconds, so it is for a
    /// thread of its own; `apply` is for the main one.
    static func read(_ kind: Kind) -> Settings {
        let home = getenv("HOME").map { String(cString: $0) } ?? ""
        let config = getenv("XDG_CONFIG_HOME").map { String(cString: $0) } ?? ""
        return settings(kind, portal: LinuxPortal.read,
                        kdeglobals: kind == .kde ? LinuxPortal.file((config.isEmpty ? home + "/.config" : config) + "/kdeglobals") : nil,
                        cinnamon: { kind == .cinnamon ? LinuxPortal.output("gsettings get org.cinnamon.desktop.interface \($0) 2>/dev/null") : "" })
    }
    static func settings(_ kind: Kind, portal: (String, String) -> String, kdeglobals: String?, cinnamon: (String) -> String) -> Settings {
        let appearance = "org.freedesktop.appearance", interface = "org.gnome.desktop.interface"
        var s = Settings(accent: parseColor(portal(appearance, "accent-color")),
                         highContrast: parseNumber(portal(appearance, "contrast")).map { $0 == 1 },
                         fontScale: (parseNumber(cinnamon("text-scaling-factor")) ?? parseNumber(portal(interface, "text-scaling-factor"))).map { Float($0) },
                         fontName: parseText(cinnamon("font-name")) ?? parseText(portal(interface, "font-name")),
                         buttonsOnLeft: parseText(portal("org.gnome.desktop.wm.preferences", "button-layout")).map(closeIsLeft))
        // KDE has no text scale: a larger interface font than its own 10 points is how its user asks for larger text.
        if kind == .kde, let font = kdeglobals.flatMap(kdeFont) {
            s.fontName = font.name
            if let points = font.points { s.fontName = "\(font.name) \(Int(points.rounded()))"; s.fontScale = Float(points / 10) }
        }
        return s
    }
    /// "font=Noto Sans,10,-1,5,400,0" in kdeglobals' [General].
    static func kdeFont(_ text: String) -> (name: String, points: Double?)? {
        var general = false
        for line in text.split(whereSeparator: \.isNewline) {
            if line.hasPrefix("[") { general = line.hasPrefix("[General]") }
            guard general, line.hasPrefix("font=") else { continue }
            let parts = line.dropFirst(5).split(separator: ",", omittingEmptySubsequences: false)
            guard let name = parts.first, !name.isEmpty else { return nil }
            return (String(name), parts.count > 1 ? Double(parts[1]).flatMap { $0 > 0 ? $0 : nil } : nil)
        }
        return nil
    }
    private static let styles: Set<String> = ["Regular", "Medium", "Light", "Book", "Bold", "SemiBold", "Semi-Bold", "Italic", "Oblique", "Thin"]
    /// "Ubuntu Medium 10" to "Ubuntu": the size and the style words go.
    static func family(_ fontName: String) -> String? {
        var w = words(fontName)
        if w.last.flatMap({ Double($0) }) != nil { w.removeLast() }
        while w.count > 1, styles.contains(w[w.count - 1]) { w.removeLast() }
        let name = w.joined(separator: " ").split(separator: ",").first.map { String($0) }
        return name
    }
    private static func words(_ reply: String) -> [String] { reply.split(whereSeparator: { $0 == " " || $0 == "\n" }).map { String($0) } }
    /// "variant variant double 1.25" and the like.
    static func parseNumber(_ reply: String) -> Double? { words(reply).last.flatMap { Double($0) } }
    /// Three doubles from 0 to 1; a desktop without an accent answers outside of that.
    static func parseColor(_ reply: String) -> [Double]? {
        let w = words(reply), values = w.indices.filter { w[$0] == "double" && $0 + 1 < w.count }.compactMap { Double(w[$0 + 1]) }
        return values.count == 3 && values.allSatisfy { $0 >= 0 && $0 <= 1 } ? values : nil
    }
    static func parseText(_ reply: String) -> String? {
        var w = words(reply)
        while w.first == "variant" { w.removeFirst() }
        // gsettings puts the text in quotes.
        let text = w.joined(separator: " ").filter { $0 != "'" }
        return text.isEmpty ? nil : text
    }
    /// GNOME's button-layout is "left:right".
    static func closeIsLeft(_ layout: String) -> Bool { layout.split(separator: ":", omittingEmptySubsequences: false).first?.contains("close") == true }

    /// True when the text size or the font changed, which the window has to hear.
    @discardableResult func apply(_ s: Settings) -> Bool {
        let color = s.accent.map { Color(Float($0[0]), Float($0[1]), Float($0[2])) }
        if accent.value != color { accent.value = color }
        if contrast.value != (s.highContrast ?? false) { contrast.value = s.highContrast ?? false }
        let newFont = font.value != s.fontName
        if newFont { font.value = s.fontName }
        if leftButtons.value != (s.buttonsOnLeft ?? false) { leftButtons.value = s.buttonsOnLeft ?? false }
        let size = s.fontScale.map { min(max($0, 0.5), 3) } ?? 1
        if scale.value == size { return newFont }
        scale.value = size
        return true
    }
}

/// The desktop's settings portal, asked with the program the system has: dbus-send, or gdbus where that is missing (Fedora's
/// GNOME has only gdbus).
package enum LinuxPortal {
    /// The answer as dbus-send prints it, "variant variant uint32 1"; empty when there is none.
    /// It waits for a short program. The names are constants of the caller: they are not quoted.
    package static func read(_ namespace: String, _ key: String) -> String {
        plain(output("if command -v dbus-send >/dev/null; then dbus-send --session --reply-timeout=500 --print-reply=literal "
            + "--dest=org.freedesktop.portal.Desktop /org/freedesktop/portal/desktop org.freedesktop.portal.Settings.Read "
            + "string:\(namespace) string:\(key); else gdbus call --session --timeout 1 --dest org.freedesktop.portal.Desktop "
            + "--object-path /org/freedesktop/portal/desktop --method org.freedesktop.portal.Settings.Read \(namespace) \(key); fi 2>/dev/null"))
    }
    /// Starts the program that writes something at each change of a setting, in the background of a shell script.
    package static let watch = "if command -v dbus-monitor >/dev/null; then dbus-monitor --session "
        + "\"type='signal',interface='org.freedesktop.portal.Settings',member='SettingChanged'\" </dev/null 2>/dev/null & "
        + "else gdbus monitor --session --dest org.freedesktop.portal.Desktop --object-path /org/freedesktop/portal/desktop </dev/null 2>/dev/null & fi"

    /// gdbus's "(<<uint32 1>>,)", "(<<(0.2, 0.5, 0.9)>>,)" and "(<<'Cantarell 11'>>,)" as dbus-send prints them.
    package static func plain(_ reply: String) -> String {
        guard reply.hasPrefix("(<"), let end = reply.lastIndex(of: ">") else { return reply }
        var body = reply[reply.index(after: reply.startIndex)..<end]
        while body.first == "<" { body = body.dropFirst() }
        while body.last == ">" { body = body.dropLast() }
        if let quote = body.first, quote == "'" || quote == "\"", body.count > 1, body.last == quote { body = body.dropFirst().dropLast() }
        else if body.first == "(", body.last == ")" {
            let parts = body.dropFirst().dropLast().split(separator: ",").map { "double " + $0.filter { $0 != " " } }
            return "variant variant struct { " + parts.joined(separator: " ") + " }"
        }
        return "variant variant " + body
    }
    /// A small file's text; nil when it can't be opened.
    package static func file(_ path: String) -> String? {
        guard let f = fopen(path, "r") else { return nil }
        defer { fclose(f) }
        var out: [UInt8] = [], buffer = [UInt8](repeating: 0, count: 4096)
        while out.count < 1 << 20 {
            let n = fread(&buffer, 1, buffer.count, f)
            if n <= 0 { break }
            out += buffer[0..<n]
        }
        return String(decoding: out, as: UTF8.self)
    }
    /// What a command prints.
    package static func output(_ command: String) -> String {
        guard let pipe = popen(command, "r") else { return "" }
        defer { pclose(pipe) }
        var out: [UInt8] = [], buffer = [UInt8](repeating: 0, count: 512)
        while true {
            let n = fread(&buffer, 1, buffer.count, pipe)
            if n <= 0 { return String(decoding: out, as: UTF8.self) }
            out += buffer[0..<n]
        }
    }
}
#endif
