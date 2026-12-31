/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: the colours and sizes of the four looks. Numbers as docs/multiplatform/LINUX_LOOKS.md cites them;
// no code, stylesheet or icon of a desktop is copied.
#if os(Linux)
import Glibc
import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformMaterial3

public struct LinuxLook: Equatable {
    public var style: LinuxStyle, dark: Bool
    // Colours.
    public var window: Color, view: Color, card: Color, cardBorder: Color, sidebar: Color, header: Color, popover: Color
    public var text: Color, dimText: Color, accent: Color, onAccent: Color, destructive: Color, onDestructive: Color
    public var button: Color, buttonBorder: Color, field: Color, fieldBorder: Color, trough: Color, separator: Color, tooltip: Color, onTooltip: Color
    // Sizes, in dp.
    public var font: CGFloat, controlHeight: CGFloat, controlPadding: CGFloat, buttonRadius: CGFloat, fieldRadius: CGFloat, cardRadius: CGFloat
    public var menuRadius: CGFloat, dialogRadius: CGFloat, rowHeight: CGFloat, spacing: CGFloat, border: CGFloat, checkSize: CGFloat, checkRadius: CGFloat
    public var animationMillis: Int
    public var fontFamily: String?

    /// GNOME's accent of the same hue: blue, teal, green, yellow, orange, red, pink, purple, and slate for what has hardly any colour.
    /// The hue is Oklab's; where one accent ends and the next begins is as libadwaita has it.
    static func adwaitaAccent(_ c: LinuxRGB) -> LinuxRGB {
        let (r, g, b) = (linear(c.r), linear(c.g), linear(c.b))
        let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        let m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        let s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        let x = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s, y = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
        if (x * x + y * y).squareRoot() < 0.04 { return LinuxRGB(0x6f8396) }
        let angle = atan2(y, x) * 180 / Double.pi, hue = angle < 0 ? angle + 360 : angle
        switch hue {
        case ...10: return LinuxRGB(0xd56199)
        case ...35: return LinuxRGB(0xe62d42)
        case ...75.5: return LinuxRGB(0xed5b00)
        case ...115: return LinuxRGB(0xc88800)
        case ...175: return LinuxRGB(0x3a944a)
        case ...230: return LinuxRGB(0x2190a4)
        case ...280: return LinuxRGB(0x3584e4)
        case ...345: return LinuxRGB(0x9141ac)
        default: return LinuxRGB(0xd56199)
        }
    }
    private static func linear(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }

    static func color(_ c: LinuxRGB) -> Color { Color(Float(c.r), Float(c.g), Float(c.b), Float(c.a)) }

    /// `dark` wins over the desktop's; `blurBehind` says the window can have the desktop blurred behind it, and only then
    /// is a fill see-through.
    public init(_ a: LinuxAppearance, dark asked: Bool? = nil, blurBehind: Bool = false) {
        let style = a.style, dark = asked ?? a.dark ?? (style == .cosmic)
        // The desktop's own colours count only for the mode they were read in.
        let own = asked == nil || asked == a.dark
        self.style = style; self.dark = dark
        func c(_ light: UInt32, _ darkValue: UInt32) -> Color { Self.color(LinuxRGB(dark ? darkValue : light)) }
        func pick(_ v: LinuxRGB?, _ other: Color) -> Color { own ? v.map(Self.color) ?? other : other }
        let ink: Color = dark ? c(0xffffff, 0xffffff) : Self.color(LinuxRGB(0x000006))
        func wash(_ x: Float) -> Color { ink.copy(alpha: x) }
        let defaults: LinuxRGB
        switch style {
        case .adwaita:
            window = c(0xfafafb, 0x222226); view = c(0xffffff, 0x1d1d20); card = dark ? wash(0.08) : c(0xffffff, 0); cardBorder = wash(dark ? 0 : 0.08)
            sidebar = c(0xebebed, 0x2e2e32); header = c(0xffffff, 0x2e2e32); popover = c(0xffffff, 0x36363a)
            text = dark ? ink : ink.copy(alpha: 0.8); dimText = text.copy(alpha: 0.55)
            button = wash(0.1); buttonBorder = .transparent; field = wash(0.1); fieldBorder = .transparent; trough = wash(0.15); separator = wash(dark ? 0.15 : 0.07)
            defaults = LinuxRGB(0x3584e4); destructive = Self.color(LinuxRGB(0xe62d42))
            font = 14.5; controlHeight = 34; controlPadding = 10; buttonRadius = 9; fieldRadius = 9; cardRadius = 12; menuRadius = 15; dialogRadius = 15
            rowHeight = 50; spacing = 12; border = 0; checkSize = 20; checkRadius = 6; animationMillis = 200
        case .breeze:
            window = pick(a.window, c(0xeff0f1, 0x202326)); view = pick(a.view, c(0xffffff, 0x141618)); card = view
            text = pick(a.text, c(0x232629, 0xfcfcfc)); dimText = c(0x707d8a, 0xa1a9b1)
            cardBorder = text.copy(alpha: 0.2); sidebar = view; header = window; popover = view
            button = pick(a.button, c(0xfcfcfc, 0x292c30)); buttonBorder = text.copy(alpha: 0.25); field = view; fieldBorder = text.copy(alpha: 0.25)
            trough = text.copy(alpha: 0.2); separator = text.copy(alpha: 0.15)
            defaults = LinuxRGB(0x3daee9); destructive = Self.color(LinuxRGB(0xda4453))
            font = 13.5; controlHeight = 30; controlPadding = 10; buttonRadius = 5; fieldRadius = 5; cardRadius = 5; menuRadius = 5; dialogRadius = 5
            rowHeight = 36; spacing = 8; border = 1; checkSize = 18; checkRadius = 4; animationMillis = 100
        case .cosmic:
            window = pick(a.window, c(0xd7d7d7, 0x1b1b1b)); view = pick(a.view, c(0xe4e4e4, 0x262626)); card = view; cardBorder = .transparent
            sidebar = view; header = window; popover = view
            text = pick(a.text, c(0x000000, 0xdedede)); dimText = text.copy(alpha: 0.7)
            button = text.copy(alpha: 0.1); buttonBorder = .transparent; field = text.copy(alpha: 0.06); fieldBorder = text.copy(alpha: 0.2)
            trough = text.copy(alpha: 0.2); separator = text.copy(alpha: 0.12)
            defaults = dark ? LinuxRGB(0x63d0df) : LinuxRGB(0x00525a); destructive = pick(a.destructive, c(0x890418, 0xffa09a))
            font = 14; controlHeight = 32; controlPadding = 16; buttonRadius = CGFloat(a.buttonRadius ?? 160); fieldRadius = min(buttonRadius, 8)
            cardRadius = CGFloat(a.cardRadius ?? 8); menuRadius = cardRadius * 2; dialogRadius = cardRadius * 2
            rowHeight = 48; spacing = 12 * CGFloat(a.spacingScale ?? 1); border = 0; checkSize = 18; checkRadius = min(4, cardRadius); animationMillis = 200
        case .mintY:
            window = c(0xf7f7f8, 0x2e2e33); view = c(0xffffff, 0x333339); card = view; cardBorder = c(0xc9c9cb, 0x202024)
            sidebar = window; header = c(0xebebed, 0x222226); popover = view
            text = ink.copy(alpha: 0.87); dimText = ink.copy(alpha: 0.55)
            button = view; buttonBorder = cardBorder; field = view; fieldBorder = cardBorder; trough = wash(0.15); separator = wash(0.1)
            defaults = LinuxRGB(0x35a854); destructive = Self.color(LinuxRGB(0xfc4138))
            font = 13; controlHeight = 30; controlPadding = 8; buttonRadius = 3; fieldRadius = 3; cardRadius = 3; menuRadius = 3; dialogRadius = 5
            rowHeight = 40; spacing = 8; border = 1; checkSize = 16; checkRadius = 2; animationMillis = 200
        }
        // GNOME knows nine accents and takes the nearest of them for any other, so white is readable on it.
        let l = a.accent.map { style == .adwaita ? Self.adwaitaAccent($0) : $0 } ?? defaults
        accent = Self.color(l)
        // Dark ink on a pale accent.
        onAccent = 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b > 0.62 || (style == .cosmic && dark) ? Color(0xff000000) : Color(0xffffffff)
        onDestructive = style == .cosmic && dark ? Color(0xff000000) : Color(0xffffffff)
        tooltip = style == .breeze || style == .cosmic ? popover : Color(0xf0202024); onTooltip = style == .breeze || style == .cosmic ? text : Color(0xffffffff)
        fontFamily = a.fontFamily
        // A point is 4/3 of a dp.
        if let points = a.fontPoints { font = CGFloat(points) * 4 / 3 }
        font *= CGFloat(a.fontScale)
        // COSMIC's interface density: compact and spacious change the controls and rows as well as the gaps.
        if style == .cosmic, let scale = a.spacingScale {
            let more = CGFloat(min(max(scale, 0.5), 1.5) - 1) * 8
            controlHeight += more; rowHeight += more * 2
        }
        if a.highContrast { dimText = text; border = max(border, 1); buttonBorder = text; fieldBorder = text; cardBorder = text; separator = text.copy(alpha: 0.5) }
        if blurBehind, style == .cosmic, let glass = a.glassAlpha {
            window = window.copy(alpha: Float(glass)); sidebar = sidebar.copy(alpha: Float(glass)); header = header.copy(alpha: Float(glass))
        }
    }
}
#endif
