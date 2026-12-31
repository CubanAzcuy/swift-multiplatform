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
    /// Asks the portal. It takes a few milliseconds, so it is for a thread of its own; `apply` is for the main one.
    static func read() -> Settings {
        let appearance = "org.freedesktop.appearance", interface = "org.gnome.desktop.interface"
        return Settings(accent: parseColor(ask(appearance, "accent-color")),
                        highContrast: parseNumber(ask(appearance, "contrast")).map { $0 == 1 },
                        fontScale: parseNumber(ask(interface, "text-scaling-factor")).map { Float($0) },
                        fontName: parseText(ask(interface, "font-name")),
                        buttonsOnLeft: parseText(ask("org.gnome.desktop.wm.preferences", "button-layout")).map(closeIsLeft))
    }
    private static func ask(_ namespace: String, _ key: String) -> String {
        LinuxPortal.read(namespace, key)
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
        return w.isEmpty ? nil : w.joined(separator: " ")
    }
    /// GNOME's button-layout is "left:right".
    static func closeIsLeft(_ layout: String) -> Bool { layout.split(separator: ":", omittingEmptySubsequences: false).first?.contains("close") == true }

    /// True when the text size changed, which the window has to hear.
    @discardableResult func apply(_ s: Settings) -> Bool {
        let color = s.accent.map { Color(Float($0[0]), Float($0[1]), Float($0[2])) }
        if accent.value != color { accent.value = color }
        if contrast.value != (s.highContrast ?? false) { contrast.value = s.highContrast ?? false }
        if font.value != s.fontName { font.value = s.fontName }
        if leftButtons.value != (s.buttonsOnLeft ?? false) { leftButtons.value = s.buttonsOnLeft ?? false }
        let size = s.fontScale.map { min(max($0, 0.5), 3) } ?? 1
        if scale.value == size { return false }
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
