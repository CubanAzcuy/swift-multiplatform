/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: reads the desktop's settings from the settings portal, kdeglobals and COSMIC's config, and says
// when they may have changed. The linux-window branch's LinuxDesktop asks the same portal; merge the two when both are in.
#if os(Linux)
import SwiftMultiplatformFoundation
#if canImport(Glibc)
import Glibc
#endif

enum DesktopSettings {
    static var desktop: String { env("XDG_CURRENT_DESKTOP") }
    static func env(_ name: String) -> String { getenv(name).map { String(cString: $0) } ?? "" }
    static var configHome: String { env("XDG_CONFIG_HOME").isEmpty ? env("HOME") + "/.config" : env("XDG_CONFIG_HOME") }
    static var cosmicDirs: [String] {
        let data = env("XDG_DATA_DIRS").isEmpty ? "/usr/local/share:/usr/share" : env("XDG_DATA_DIRS")
        return [configHome + "/cosmic"] + data.split(separator: ":").map { $0 + "/cosmic" }
    }

    static func file(_ path: String) -> String? {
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
    /// A key the user never set comes from the system's folders.
    static func cosmicKey(_ name: String, _ version: Int, _ key: String) -> String? {
        for dir in cosmicDirs { if let text = file("\(dir)/\(name)/v\(version)/\(key)") { return text } }
        return nil
    }

    private static func portal(_ namespace: String, _ key: String) -> String {
        // Both names are this file's own constants, so there is nothing to quote.
        output("dbus-send --session --reply-timeout=500 --print-reply=literal --dest=org.freedesktop.portal.Desktop "
            + "/org/freedesktop/portal/desktop org.freedesktop.portal.Settings.Read string:\(namespace) string:\(key) 2>/dev/null")
    }
    /// What a command of this file's own constants prints.
    private static func output(_ command: String) -> String {
        guard let pipe = popen(command, "r") else { return "" }
        defer { pclose(pipe) }
        var out: [UInt8] = [], buffer = [UInt8](repeating: 0, count: 512)
        while true {
            let n = fread(&buffer, 1, buffer.count, pipe)
            if n <= 0 { return String(decoding: out, as: UTF8.self) }
            out += buffer[0..<n]
        }
    }

    /// Everything, asked now. It starts a few short programs, so later reads are off the main thread.
    static func read(_ style: LinuxStyle) -> LinuxAppearance {
        var a = LinuxAppearance(style: style)
        let appearance = "org.freedesktop.appearance"
        let scheme = Parse.portalNumber(portal(appearance, "color-scheme"))
        a.dark = scheme == 1 ? true : scheme == 2 ? false : nil
        a.accent = Parse.portalColor(portal(appearance, "accent-color"))
        a.highContrast = Parse.portalNumber(portal(appearance, "contrast")) == 1
        a.fontScale = min(max(Parse.portalNumber(portal("org.gnome.desktop.interface", "text-scaling-factor")) ?? 1, 0.5), 3)
        if style == .breeze, let text = file(configHome + "/kdeglobals") { Parse.kde(text, into: &a) }
        if style == .cosmic {
            a.dark = cosmicKey("com.system76.CosmicTheme.Mode", 1, "is_dark").map { Parse.trim($0) == "true" } ?? a.dark ?? true
            let theme = "com.system76.CosmicTheme." + (a.dark == true ? "Dark" : "Light")
            Parse.cosmic({ cosmicKey(theme, 2, $0) }, into: &a)
        }
        if style == .mintY, a.accent == nil { a.accent = Parse.mintAccent(output("gsettings get org.cinnamon.desktop.interface gtk-theme 2>/dev/null")) }
        readFont(style, into: &a)
        return a
    }
    private static func readFont(_ style: LinuxStyle, into a: inout LinuxAppearance) {
        var named: (String, Double?) = ("", nil)
        switch style {
        case .breeze:
            if let text = file(configHome + "/kdeglobals"), let font = Parse.ini(text)["General/font"] { named = Parse.qtFont(font) }
        case .cosmic:
            let theme = "com.system76.CosmicTheme." + (a.dark == true ? "Dark" : "Light")
            if let font = cosmicKey(theme, 2, "font"), let family = Parse.ronField(font, "family") { named = (family.filter { $0 != "\"" }, nil) }
        case .adwaita: named = Parse.pangoFont(portal("org.gnome.desktop.interface", "font-name"))
        case .mintY: named = Parse.pangoFont(output("gsettings get org.cinnamon.desktop.interface font-name 2>/dev/null"))
        }
        let installed = Parse.families(output("fc-list : family 2>/dev/null"))
        a.fontFamily = ([named.0] + Parse.usualFonts(style)).first { installed.contains($0) }
        a.fontPoints = a.fontFamily == named.0 ? named.1.map { min(max($0, 6), 24) } : nil
    }

    /// Changes when a settings file of the desktop is written.
    static func stamp() -> Int {
        var h = 0
        func add(_ path: String) {
            var s = stat()
            if stat(path, &s) == 0 { h = h &* 31 &+ Int(s.st_mtim.tv_sec) &* 1000 &+ Int(s.st_mtim.tv_nsec) / 1_000_000 }
        }
        add(configHome + "/kdeglobals")
        let cosmic = configHome + "/cosmic/com.system76.CosmicTheme."
        for name in ["Mode/v1/is_dark", "Dark/v2", "Light/v2", "Dark/v2/accent", "Light/v2/accent", "Dark/v2/frosted", "Light/v2/frosted",
                     "Dark/v2/corner_radii", "Light/v2/corner_radii", "Dark/v2/spacing", "Light/v2/spacing", "Dark/v2/background", "Light/v2/background"] { add(cosmic + name) }
        return h
    }
}

/// dbus-monitor, watching the portal's "a setting changed". A shell holds it: it stops the monitor when the pipe from this
/// process closes, which also happens when the app dies, and it keeps none of the app's other files open (a child that did
/// would hold the app's locks for as long as it lived).
final class PortalMonitor {
    private var pid: pid_t = 0, fd: Int32 = -1, hold: Int32 = -1

    static let script = "dbus-monitor --session \"type='signal',interface='org.freedesktop.portal.Settings',member='SettingChanged'\" </dev/null 2>/dev/null & "
        + "m=$!; read line; kill $m 2>/dev/null"

    init(_ script: String = PortalMonitor.script) {
        var out: [Int32] = [0, 0], into: [Int32] = [0, 0]
        guard pipe(&out) == 0 else { return }
        guard pipe(&into) == 0 else { close(out[0]); close(out[1]); return }
        // Our ends are not for any other program this app starts.
        _ = fcntl(out[0], F_SETFD, FD_CLOEXEC); _ = fcntl(into[1], F_SETFD, FD_CLOEXEC)
        var actions = posix_spawn_file_actions_t()
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        posix_spawn_file_actions_adddup2(&actions, into[0], 0)
        posix_spawn_file_actions_adddup2(&actions, out[1], 1)
        for other in Self.inherited() { posix_spawn_file_actions_addclose(&actions, other) }
        var argv: [UnsafeMutablePointer<CChar>?] = ["sh", "-c", script].map { strdup($0) } + [nil]
        defer { argv.forEach { free($0) } }
        let ok = posix_spawnp(&pid, "sh", &actions, nil, &argv, environ) == 0
        close(into[0]); close(out[1])
        if !ok { close(into[1]); close(out[0]); pid = 0; return }
        fd = out[0]; hold = into[1]
        _ = fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) | O_NONBLOCK)
    }
    /// The files a child would get from this process, apart from the three standard ones.
    static func inherited() -> [Int32] {
        guard let dir = opendir("/proc/self/fd") else { return [] }
        defer { closedir(dir) }
        var found: [Int32] = []
        while let entry = readdir(dir) {
            var name = entry.pointee.d_name
            let text = withUnsafeBytes(of: &name) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
            if let n = Int32(text), n > 2, n != dirfd(dir), fcntl(n, F_GETFD) & FD_CLOEXEC == 0 { found.append(n) }
        }
        return found
    }
    /// True when it wrote something since the last call.
    func changed() -> Bool {
        guard fd >= 0 else { return false }
        var buffer = [UInt8](repeating: 0, count: 1024), some = false
        while Glibc.read(fd, &buffer, buffer.count) > 0 { some = true }
        return some
    }
    func stop() {
        if hold >= 0 { close(hold); hold = -1 }
        if pid > 0 { var status: Int32 = 0; waitpid(pid, &status, 0); pid = 0 }
        if fd >= 0 { close(fd); fd = -1 }
    }
    deinit { stop() }
}
#endif
