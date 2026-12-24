/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: which desktop runs the app and what its user chose, read from text. No files here, so it is tested.
#if os(Linux)

/// One of the four looks.
public enum LinuxStyle: String, CaseIterable, Sendable {
    case adwaita, breeze, cosmic, mintY

    public var title: String {
        switch self {
        case .adwaita: "Adwaita (GNOME)"
        case .breeze: "Breeze (KDE)"
        case .cosmic: "COSMIC"
        case .mintY: "Mint-Y (Cinnamon)"
        }
    }
    /// From XDG_CURRENT_DESKTOP. A desktop we don't know gets Adwaita: it is GTK's own default shape, the toolkit most
    /// programs on other desktops use, and it takes the portal's dark mode and accent.
    public static func forDesktop(_ current: String) -> LinuxStyle {
        let names = current.uppercased().split(separator: ":").map { String($0) }
        return names.contains("KDE") ? .breeze : names.contains("COSMIC") ? .cosmic
            : names.contains("X-CINNAMON") || names.contains("CINNAMON") ? .mintY : .adwaita
    }
}

public struct LinuxRGB: Equatable, Sendable {
    public var r: Double, g: Double, b: Double, a: Double
    public init(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) { self.r = r; self.g = g; self.b = b; self.a = a }
    public init(_ hex: UInt32, alpha: Double = 1) { self.init(Double(hex >> 16 & 255) / 255, Double(hex >> 8 & 255) / 255, Double(hex & 255) / 255, alpha) }
    var isDark: Bool { 0.2126 * r + 0.7152 * g + 0.0722 * b < 0.5 }
}

/// The user's choices. nil where the desktop says nothing, and the look's own value is used.
public struct LinuxAppearance: Equatable, Sendable {
    public var style: LinuxStyle = .adwaita
    public var dark: Bool?
    public var accent: LinuxRGB?
    public var highContrast = false
    public var fontScale = 1.0
    /// KDE's colour scheme.
    public var window: LinuxRGB?, view: LinuxRGB?, button: LinuxRGB?, text: LinuxRGB?
    /// COSMIC: the corner radius of buttons and of cards, its spacing relative to standard, and glass.
    public var buttonRadius: Double?, cardRadius: Double?, spacingScale: Double?
    /// The alpha of the window's fill when the user asked for frosted windows.
    public var glassAlpha: Double?
    public var destructive: LinuxRGB?
    /// The desktop's interface font, only when it is installed, and its size in points.
    public var fontFamily: String?, fontPoints: Double?
    public init(style: LinuxStyle = .adwaita) { self.style = style }
}

enum Parse {
    static func words(_ s: String) -> [String] { s.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" }).map { String($0) } }

    // The settings portal, as dbus-send prints it: "variant variant uint32 1".
    static func portalNumber(_ reply: String) -> Double? { words(reply).last.flatMap { Double($0) } }
    /// Three doubles from 0 to 1. A desktop without an accent answers outside of that.
    static func portalColor(_ reply: String) -> LinuxRGB? {
        let w = words(reply), v = w.indices.filter { w[$0] == "double" && $0 + 1 < w.count }.compactMap { Double(w[$0 + 1]) }
        return v.count == 3 && v.allSatisfy { $0 >= 0 && $0 <= 1 } ? LinuxRGB(v[0], v[1], v[2]) : nil
    }

    /// kdeglobals and other INI files: "group/key" to value.
    static func ini(_ text: String) -> [String: String] {
        var out: [String: String] = [:], group = ""
        for line in text.split(separator: "\n") {
            let l = trim(String(line))
            if l.hasPrefix("["), l.hasSuffix("]") { group = String(l.dropFirst().dropLast()) }
            else if !l.hasPrefix("#"), let eq = l.firstIndex(of: "=") { out[group + "/" + trim(String(l[..<eq]))] = trim(String(l[l.index(after: eq)...])) }
        }
        return out
    }
    static func trim(_ s: String) -> String {
        var t = Substring(s)
        while t.first == " " || t.first == "\t" || t.first == "\r" { t = t.dropFirst() }
        while t.last == " " || t.last == "\t" || t.last == "\r" || t.last == "\n" { t = t.dropLast() }
        return String(t)
    }
    /// "61,174,233"
    static func iniColor(_ s: String?) -> LinuxRGB? {
        let v = (s ?? "").split(separator: ",").compactMap { Double(trim(String($0))) }
        return v.count >= 3 ? LinuxRGB(v[0] / 255, v[1] / 255, v[2] / 255) : nil
    }
    static func kde(_ text: String, into a: inout LinuxAppearance) {
        let k = ini(text)
        a.window = iniColor(k["Colors:Window/BackgroundNormal"]); a.view = iniColor(k["Colors:View/BackgroundNormal"])
        a.button = iniColor(k["Colors:Button/BackgroundNormal"]); a.text = iniColor(k["Colors:Window/ForegroundNormal"])
        a.accent = iniColor(k["General/AccentColor"]) ?? iniColor(k["Colors:Selection/BackgroundNormal"]) ?? a.accent
        if let w = a.window { a.dark = w.isDark }
    }

    // COSMIC writes one file per key, in RON.
    /// The text of field `name` in "(a: 1, b: (c: 2))": up to the comma or bracket that ends it.
    static func ronField(_ text: String, _ name: String) -> String? {
        let b = Array(text.utf8), n = Array((name + ":").utf8)
        var depth = 0, i = 0
        let top = b.first(where: { $0 != 32 && $0 != 10 }) == UInt8(ascii: "(") ? 1 : 0
        while i < b.count {
            if b[i] == UInt8(ascii: "(") || b[i] == UInt8(ascii: "[") { depth += 1 }
            if b[i] == UInt8(ascii: ")") || b[i] == UInt8(ascii: "]") { depth -= 1 }
            if depth == top, i + n.count <= b.count, Array(b[i..<i + n.count]) == n, i == 0 || [32, 10, 40, 44].contains(b[i - 1]) {
                var j = i + n.count, inner = 0
                while j < b.count {
                    if b[j] == UInt8(ascii: "(") || b[j] == UInt8(ascii: "[") { inner += 1 }
                    if b[j] == UInt8(ascii: ")") || b[j] == UInt8(ascii: "]") { if inner == 0 { break }; inner -= 1 }
                    if b[j] == UInt8(ascii: ",") && inner == 0 { break }
                    j += 1
                }
                return trim(String(decoding: b[(i + n.count)..<j], as: UTF8.self))
            }
            i += 1
        }
        return nil
    }
    /// "#63D0DFFF", or (red: 0.1, green: 0.2, blue: 0.3, alpha: 1).
    static func ronColor(_ text: String?) -> LinuxRGB? {
        guard let t = text else { return nil }
        if let hash = t.firstIndex(of: "#") {
            let hex = String(t[t.index(after: hash)...].prefix(while: { $0.isHexDigit }))
            guard hex.count == 6 || hex.count == 8, let v = UInt64(hex, radix: 16) else { return nil }
            return hex.count == 6 ? LinuxRGB(UInt32(v)) : LinuxRGB(UInt32(v >> 8), alpha: Double(v & 255) / 255)
        }
        guard let r = ronField(t, "red").flatMap({ Double($0) }), let g = ronField(t, "green").flatMap({ Double($0) }),
              let b = ronField(t, "blue").flatMap({ Double($0) }) else { return nil }
        return LinuxRGB(r, g, b, ronField(t, "alpha").flatMap { Double($0) } ?? 1)
    }
    static let frostSteps = ["ExtremelyLow", "ExtremelyLow2", "VeryLow", "VeryLow2", "Low", "Low2", "Medium", "Medium2", "High", "High2",
                             "VeryHigh", "VeryHigh2", "ExtremelyHigh", "ExtremelyHigh2"]
    static let alphaNames = ["extremely_low", "extremely_low_2", "very_low", "very_low_2", "low", "low_2", "medium", "medium_2", "high", "high_2",
                             "very_high", "very_high_2", "extremely_high", "extremely_high_2"]
    // Fonts. No font is shipped: a family counts only when the system has it.
    /// "Ubuntu Medium 10", as GNOME and Cinnamon write it.
    static func pangoFont(_ text: String) -> (String, Double?) {
        var w = words(text.filter { $0 != "'" && $0 != "\"" })
        while w.first == "variant" { w.removeFirst() }
        let points = w.last.flatMap { Double($0) }
        if points != nil { w.removeLast() }
        while let last = w.last, ["Regular", "Medium", "Light", "Book", "Bold"].contains(last) { w.removeLast() }
        return (w.joined(separator: " "), points)
    }
    /// "Noto Sans,10,-1,5,400,0,0", as kdeglobals writes it.
    static func qtFont(_ text: String) -> (String, Double?) {
        let p = text.split(separator: ",", omittingEmptySubsequences: false).map { trim(String($0)) }
        return (p.first ?? "", p.count > 1 ? Double(p[1]).flatMap { $0 > 0 ? $0 : nil } : nil)
    }
    /// What the desktop ships with, tried when it names none.
    static func usualFonts(_ style: LinuxStyle) -> [String] {
        switch style {
        case .adwaita: ["Adwaita Sans", "Cantarell"]
        case .breeze: ["Noto Sans"]
        case .cosmic: ["Open Sans", "Fira Sans"]
        case .mintY: ["Ubuntu", "Noto Sans"]
        }
    }
    /// `fc-list : family` prints "Name" or "Name,Other name" lines.
    static func families(_ list: String) -> Set<String> {
        Set(list.split(separator: "\n").flatMap { $0.split(separator: ",").map { trim(String($0)) } })
    }

    /// Mint-Y's variants, for a theme such as "Mint-Y-Dark-Aqua" whose accent the portal does not say.
    static func mintAccent(_ theme: String) -> LinuxRGB? {
        let colors: [String: UInt32] = ["Aqua": 0x1f9ede, "Blue": 0x0c75de, "Grey": 0x70737a, "Orange": 0xff7139,
                                        "Pink": 0xe54980, "Purple": 0x8c5dd9, "Red": 0xe82127, "Sand": 0xc5a07c, "Teal": 0x199ca8]
        let parts = trim(theme.filter { $0 != "'" }).split(separator: "-").map { String($0) }
        guard parts.first == "Mint", parts.count > 1, parts[1] == "Y" else { return nil }
        return parts.last.flatMap { colors[$0] }.map { LinuxRGB($0) }
    }

    /// The built theme's keys (com.system76.CosmicTheme.Dark or .Light, v2): `key` gives a file's text.
    static func cosmic(_ key: (String) -> String?, into a: inout LinuxAppearance) {
        if let bg = key("background") {
            a.window = ronColor(ronField(bg, "base")); a.text = ronColor(ronField(bg, "on"))
            if let c = ronField(bg, "component") { a.button = ronColor(ronField(c, "base")) }
        }
        if let p = key("primary") { a.view = ronColor(ronField(p, "base")) }
        if let c = key("accent") { a.accent = ronColor(ronField(c, "base")) ?? a.accent }
        if let c = key("destructive") { a.destructive = ronColor(ronField(c, "base")) }
        if let r = key("corner_radii") {
            func first(_ name: String) -> Double? { ronField(r, name).flatMap { Double($0.split(whereSeparator: { !$0.isNumber && $0 != "." }).first.map { String($0) } ?? "") } }
            a.buttonRadius = first("radius_xl"); a.cardRadius = first("radius_s")
        }
        if let s = key("spacing"), let m = ronField(s, "space_s").flatMap({ Double($0) }) { a.spacingScale = m / 16 }
        let frosted = key("frosted_windows").map { trim($0) == "true" } ?? false
        if frosted {
            let step = frostSteps.firstIndex(of: trim(key("frosted") ?? "Medium")) ?? 6
            a.glassAlpha = key("alpha_map").flatMap { ronField($0, alphaNames[step]) }.flatMap { Double($0) } ?? 0.8
        }
    }
}
#endif
