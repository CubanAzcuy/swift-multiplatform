#if canImport(UIKit)
import UIKit
import notify
import SwiftMultiplatform

/// How see-through Liquid Glass is, for all glass at once: the person's choice in Settings › Liquid Glass (iOS 26.1: Clear or
/// Tinted; iOS 27: a slider; macOS 27: a slider in Appearance). Glass that is drawn reads it, so a change shows at once and screens need nothing of their own.
public enum LiquidGlass {
    /// Follow the system's setting. iOS has no public API for it: this reads the preference UIKit itself keeps. Set to
    /// false (before the first glass is drawn) never to look at it. Setting it to false puts `tinting` back to 0, so set `tinting` after it.
    public static var followsSystemSetting = true {
        didSet { guard followsSystemSetting != oldValue else { return }; followsSystemSetting ? system.refresh() : (level.value = 0) }
    }

    /// 0: as designed. 1: Tinted, the least see-through. -1: the clearest. Your own value wins until the system's changes.
    public static var tinting: Float {
        get { _ = started; return level.value }
        set { _ = started; level.value = min(1, max(-1, newValue)) }
    }

    static let level = mutableStateOf(Float(0))
    /// Settings › Accessibility › Reduce Transparency.
    static let reduced = mutableStateOf(UIAccessibility.isReduceTransparencyEnabled)
    static let system = SystemGlassSetting()
    private static let started: Void = { if followsSystemSetting { system.refresh() }; system.observe() }()

    /// `spec` as the setting wants it. Measured on iOS 26.5, Clear against Tinted: light glass gets 48 % white over it, dark glass
    /// lets 17 % less through and its veil turns nearly black, a colour gets denser. `Glass.clear`, lenses and materials stay.
    static func apply(to spec: GlassSpec) -> GlassSpec {
        guard spec.contentScale == 0, spec.refraction > 0, spec.edgeFade == 0 else { return spec }
        let t = tinting
        if reduced.value { return covered(spec, contrast: false) }
        if spec.highContrast > 0 { return covered(spec, contrast: true) }
        if spec.tone == GlassSpec.macOS27 {
            guard spec.adaptsToSetting, !isColored(spec.tint) else { return spec }
            var g = spec
            g.tint = macOS27(t, dark: spec.dark)
            return g
        }
        guard spec.adaptsToSetting, t != 0 else { return spec }
        var g = spec
        if spec.isBar, spec.dark, t > 0, !isColored(spec.tint) { g.tint = body(spec.tint, 1 - (1 - spec.tint.alpha) * (1 - (macSlider ? 0.5 : 0.17) * t)); return g }
        g.tint = veil(spec.tint, t, dark: spec.dark, tone: spec.tone)
        for i in g.more.indices { g.more[i].tint = veil(spec.more[i].tint, t, dark: spec.dark, tone: spec.tone) }
        return g
    }

    /// Reduce Transparency and Increase Contrast keep the glass but make it nearly solid: an almost fixed brightness, and some of the
    /// colour (not the brightness) of what lies behind. Fitted to SwiftUI's over white, gray, black and orange (iPadOS 26.5).
    static func covered(_ spec: GlassSpec, contrast: Bool) -> GlassSpec {
        /// Brightness and opacity of the veil, and how much of the backdrop's colour is left.
        typealias Look = (light: Float, alpha: Float, chroma: Float)
        let big = contrast && min(spec.rect.width, spec.rect.height) >= 100
        let light: Look = contrast ? (0.974, 0.93, 0.15) : (0.949, 0.98, 0.17)
        let dark: Look = contrast ? (big ? (0.06, 0.8, 0.3) : (0.08, 0.98, 0.3)) : (0.08, 0.98, 0.28)
        let clear: Look = contrast ? (0.25, 0.3, 0.77) : spec.dark ? (0.078, 0.55, 0.41) : (0.52, 0.5, 0.53)
        let t = spec.tone >= 0 && spec.tone <= 1 ? spec.tone : spec.dark ? 0 : 1
        let look: Look = spec.adaptsToSetting ? (dark.light + (light.light - dark.light) * t, dark.alpha + (light.alpha - dark.alpha) * t, dark.chroma + (light.chroma - dark.chroma) * t) : clear
        func veil(_ c: Color) -> Color { isColored(c) ? c.copy(alpha: 1) : Color(look.light, look.light, look.light, look.alpha) }
        var g = spec
        g.tint = veil(spec.tint)
        for i in g.more.indices { g.more[i].tint = veil(spec.more[i].tint) }
        g.saturation = look.chroma / (1 - look.alpha)
        g.tone = -1
        if !contrast { g.blur = max(spec.blur, 20) }
        return g
    }

    /// The veil of macOS 27's glass at the slider's position (-1 clear ... 1 tinted), measured at 0, 1/4, 1/2, 3/4 and 1: dark, 28 to 31 of 255 over black and 60 % of
    /// what is behind up to the middle, 30 % at the tinted end; light, white that goes from 40 % to 70 %.
    static func macOS27(_ t: Float, dark: Bool) -> Color {
        if dark {
            let a = 0.4 + 0.3 * max(0, t), body = (0.1216 - 0.0137 * (1 - abs(2 * max(0, t) - 1))) / a
            return Color(body, body, body, a)
        }
        return Color(0.97, 0.97, 0.97, t < 0 ? 0.52 + 0.12 * t : 0.52 + 0.18 * t)
    }

    /// `c` with another opacity, looking the same over black.
    private static func body(_ c: Color, _ a: Float) -> Color { let k = c.alpha / a; return Color(c.r * k, c.g * k, c.b * k, a) }

    static func isColored(_ c: Color) -> Bool { max(c.r, c.g, c.b) - min(c.r, c.g, c.b) > 0.1 }

    #if targetEnvironment(macCatalyst)
    static let macSlider = true
    #else
    static let macSlider = false
    #endif

    /// `mac`: the slider of macOS 27, measured at 0, 1/4, 1/2, 3/4 and 1 (Tools/MacNative/LiveGlass.swift): light glass lets a quarter more through at the clear end and
    /// 38 % less at the tinted end, dark glass stays as designed up to the middle and then lets half as much through, as bright over black as before.
    static func veil(_ c: Color, _ t: Float, dark: Bool, tone: Float, mac: Bool = macSlider) -> Color {
        let colored = isColored(c), lightness: Float = colored ? (dark ? 0 : 1) : tone >= 0 ? tone : dark ? 0 : 1
        // Clearer than designed: the Mac's numbers on iPhone and iPad too, not measured there (needs iOS 27).
        guard t > 0 else { return c.copy(alpha: max(0, 1 - (1 - c.alpha) * (1 - 0.25 * t * lightness))) }
        if mac {
            let add = (0.5 - 0.12 * lightness) * t, a = 1 - (1 - c.alpha) * (1 - add), white = add * lightness
            guard a > 0 else { return c }
            if colored { return c.copy(alpha: a) }
            func channel(_ v: Float) -> Float { min(1, (v * c.alpha * (1 - white) + white) / a) }
            return Color(channel(c.r), channel(c.g), channel(c.b), a)
        }
        if colored { return c.copy(alpha: 1 - (1 - c.alpha) * (1 - (dark ? 0.25 : 0.48) * t)) }
        let add = (0.17 + (0.48 - 0.17) * lightness) * t, a = 1 - (1 - c.alpha) * (1 - add)
        guard a > 0 else { return c }
        // The dark veil itself goes black, the light one white.
        func channel(_ v: Float) -> Float {
            let old = v * c.alpha * (1 - add), black = old * (1 - 0.9 * t * (1 - lightness))
            return min(1, (black + add * lightness) / a)
        }
        return Color(channel(c.r), channel(c.g), channel(c.b), a)
    }
}

/// Reads UIKit's preference (on a Mac AppKit's, which all apps share) and hears of changes. Missing or renamed: 0, glass as designed.
final class SystemGlassSetting: NSObject {
    static let suite = "com.apple.UIKit"
    static let slider = (key: "UIViewGlassTintAmount", changed: "UIViewGlassTintAmountUpdateNotification")               // iOS 27: 0...1, 0.5 when unset
    static let toggle = (key: "UIViewGlassLegibilitySetting", changed: "UIViewGlassLegibilityUpdateNotification")        // iOS 26.1: 1 = Tinted

    static let macSlider = "NSGlassTintAmount"                                                                          // macOS 27: 0...1

    private var tokens: [Int32] = []

    static func value(in defaults: UserDefaults?, slider hasSlider: Bool, key: String? = nil) -> Float {
        guard let n = defaults?.object(forKey: key ?? (hasSlider ? slider.key : toggle.key)) as? NSNumber else { return 0 }
        guard hasSlider else { return n.intValue == 1 ? 1 : 0 }
        let v = n.floatValue
        return v.isFinite ? min(1, max(-1, (v - 0.5) * 2)) : 0
    }

    func refresh() {
        guard LiquidGlass.followsSystemSetting else { return }
        var hasSlider = false
        if #available(iOS 27, *) { hasSlider = true }
        #if targetEnvironment(macCatalyst)
        let v = Self.value(in: .standard, slider: hasSlider, key: Self.macSlider)
        #else
        let v = Self.value(in: UserDefaults(suiteName: Self.suite), slider: hasSlider)
        #endif
        if v != LiquidGlass.level.value { LiquidGlass.level.value = v }
    }

    func observe() {
        guard tokens.isEmpty else { return }
        NotificationCenter.default.addObserver(forName: UIAccessibility.reduceTransparencyStatusDidChangeNotification, object: nil, queue: .main) { _ in
            LiquidGlass.reduced.value = UIAccessibility.isReduceTransparencyEnabled
        }
        #if targetEnvironment(macCatalyst)
        // Observing the defaults also hears of what another program (System Settings) changes.
        UserDefaults.standard.addObserver(self, forKeyPath: Self.macSlider, options: [], context: nil)
        #endif
        for name in [Self.slider.changed, Self.toggle.changed] {
            var token: Int32 = 0
            if notify_register_dispatch(name, &token, DispatchQueue.main, { [weak self] _ in self?.refresh() }) == UInt32(NOTIFY_STATUS_OK) { tokens.append(token) }
        }
    }
    override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {
        DispatchQueue.main.async { [weak self] in self?.refresh() }
    }
    deinit { for t in tokens { notify_cancel(t) } }
}
#endif
