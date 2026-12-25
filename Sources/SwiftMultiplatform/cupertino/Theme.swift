#if canImport(UIKit)
import UIKit

/// iOS semantic colors (the MaterialTheme.colorScheme analogue). Resolved from UIKit's dynamic system
/// colors for the current trait collection, so light/dark, increased contrast and elevated levels match
/// native controls exactly.
public struct ColorScheme: Equatable {
    public var label, secondaryLabel, tertiaryLabel, quaternaryLabel: Color
    public var background, secondaryBackground, tertiaryBackground: Color
    public var groupedBackground, secondaryGroupedBackground, tertiaryGroupedBackground: Color
    public var fill, secondaryFill, tertiaryFill: Color
    public var separator, opaqueSeparator: Color
    public var tint, onTint: Color
    public var red, orange, yellow, green, mint, teal, cyan, blue, indigo, purple, pink, gray: Color
    public var isDark: Bool
    // Grays, the fourth fill, link and placeholder (UIColor.systemGray2…6, quaternarySystemFill, link, placeholderText).
    public var gray2 = Color(0.68, 0.68, 0.70), gray3 = Color(0.78, 0.78, 0.80), gray4 = Color(0.82, 0.82, 0.84)
    public var gray5 = Color(0.90, 0.90, 0.92), gray6 = Color(0.95, 0.95, 0.97)
    public var quaternaryFill = Color(0.45, 0.45, 0.50, 0.08)
    public var link = Color(0, 0.48, 1)
    public var placeholderText = Color(0.24, 0.24, 0.26, 0.3)
    public var brown = Color(0.635, 0.518, 0.369)
    /// Increase Contrast, from the traits these colors were resolved for.
    public var isHighContrast = false
    /// The track of a disabled switch: its own colors at half strength, the thumb stays (`alpha(0.5)` would wash it out too).
    public var disabledSwitchTrackOff = Color(0.45, 0.45, 0.50, 0.16)
    public var disabledSwitchTrackOn = Color(0.2, 0.78, 0.35, 0.35)

    public static func resolve(_ traits: UITraitCollection, tint: UIColor = .systemBlue) -> ColorScheme {
        func c(_ ui: UIColor) -> Color { Color(ui.resolvedColor(with: traits)) }
        var scheme = ColorScheme(
            label: c(.label), secondaryLabel: c(.secondaryLabel), tertiaryLabel: c(.tertiaryLabel),
            quaternaryLabel: c(.quaternaryLabel),
            background: c(.systemBackground), secondaryBackground: c(.secondarySystemBackground),
            tertiaryBackground: c(.tertiarySystemBackground),
            groupedBackground: c(.systemGroupedBackground),
            secondaryGroupedBackground: c(.secondarySystemGroupedBackground),
            tertiaryGroupedBackground: c(.tertiarySystemGroupedBackground),
            fill: c(.systemFill), secondaryFill: c(.secondarySystemFill), tertiaryFill: c(.tertiarySystemFill),
            separator: c(.separator), opaqueSeparator: c(.opaqueSeparator),
            tint: c(tint), onTint: Color(1, 1, 1),
            red: c(.systemRed), orange: c(.systemOrange), yellow: c(.systemYellow), green: c(.systemGreen),
            mint: c(.systemMint), teal: c(.systemTeal), cyan: c(.systemCyan), blue: c(.systemBlue),
            indigo: c(.systemIndigo), purple: c(.systemPurple), pink: c(.systemPink), gray: c(.systemGray),
            isDark: traits.userInterfaceStyle == .dark)
        scheme.gray2 = c(.systemGray2); scheme.gray3 = c(.systemGray3); scheme.gray4 = c(.systemGray4)
        scheme.gray5 = c(.systemGray5); scheme.gray6 = c(.systemGray6)
        scheme.isHighContrast = traits.accessibilityContrast == .high
        scheme.quaternaryFill = c(.quaternarySystemFill); scheme.link = c(.link)
        scheme.placeholderText = c(.placeholderText); scheme.brown = c(.systemBrown)
        // Fill ladder (addendum §4): systemFill…quaternarySystemFill are cool gray at 20/16/12/8% in
        // light mode and light gray at 36/32/24/18% in dark mode — they come straight from UIKit's
        // dynamic colors resolved against these traits, including `accessibilityContrast: .high`.
        // A disabled `UISwitch` is its own colors at half strength (iOS 26.5: light 226 off, 153 227 172 on; dark 35, 24 105 44).
        let off = CupertinoMetrics.isGlass ? scheme.tertiaryLabel : scheme.fill
        scheme.disabledSwitchTrackOff = off.copy(alpha: off.alpha / 2)
        scheme.disabledSwitchTrackOn = scheme.green.copy(alpha: 0.5)
        return scheme
    }

    /// Elevated (sheets, popovers in dark mode: backgrounds lift to #1C1C1E) and Increase Contrast variants.
    public static func resolve(_ traits: UITraitCollection, elevated: Bool, highContrast: Bool, tint: UIColor = .systemBlue) -> ColorScheme {
        let t = traits.modifyingTraits {
            #if !os(tvOS)
            $0.userInterfaceLevel = elevated ? .elevated : .base
            #endif
            $0.accessibilityContrast = highContrast ? .high : .normal
        }
        return resolve(t, tint: tint)
    }

    public static let light = resolve(UITraitCollection(userInterfaceStyle: .light))
    public static let dark = resolve(UITraitCollection(userInterfaceStyle: .dark))
}

/// iOS text styles (Large Title ... Caption 2), sized from UIKit's preferred fonts for the trait collection,
/// so they follow Dynamic Type, including accessibility sizes.
public struct Typography: Equatable {
    public var largeTitle, title1, title2, title3, headline, body, callout, subheadline, footnote, caption1, caption2: TextStyle

    public static func resolve(_ traits: UITraitCollection) -> Typography {
        let regular = traits.modifyingTraits { $0.legibilityWeight = .regular }
        let textScale = UIFont.preferredFont(forTextStyle: .body, compatibleWith: regular).pointSize
            / UIFont.preferredFont(forTextStyle: .body, compatibleWith: UITraitCollection(preferredContentSizeCategory: .large)).pointSize
        func s(_ style: UIFont.TextStyle, _ role: FontRole = .regular) -> TextStyle {
            let ui = UIFont.preferredFont(forTextStyle: style, compatibleWith: regular)
            var t = TextStyle(size: ui.pointSize, role: role)
            // The style's own weight (headline is semibold). Bold Text is added once, when the font is made
            // (`BoldText`, `weight.bolder`).
            if let dict = ui.fontDescriptor.object(forKey: .traits) as? [UIFontDescriptor.TraitKey: Any],
               let w = dict[.weight] as? CGFloat {
                t.role.weight = fontWeight(fromTrait: w)
            }
            // SF Pro optical tracking: the modern SDK no longer exposes a font-level tracking attribute;
            // CoreText applies the system font's `trak` table automatically inside CTTypesetter whenever
            // kCTKern is unset. Leaving `letterSpacing` unspecified therefore matches UILabel and
            // NSAttributedString exactly (pair kerning stays intact too) — verified by TypographyParityTests.
            // `lineHeight` stays unspecified: a single line is as high as the font. Between lines SwiftUI adds the style's own
            // leading (iOS 26.5, exact for every style at every size), which the font made from the size alone doesn't have.
            t.styleLeading = TextStyle.StyleLeading(size: ui.pointSize, leading: ui.leading, textScale: textScale)
            return t
        }
        return Typography(largeTitle: s(.largeTitle), title1: s(.title1), title2: s(.title2), title3: s(.title3),
                          headline: s(.headline, .semibold), body: s(.body), callout: s(.callout),
                          subheadline: s(.subheadline), footnote: s(.footnote), caption1: s(.caption1),
                          caption2: s(.caption2))
    }

    /// UIFont.Weight trait (-0.8 ... 0.62) → Compose FontWeight (100 ... 900).
    static func fontWeight(fromTrait w: CGFloat) -> FontWeight {
        switch w {
        case ..<(-0.7): return FontWeight(100)   // ultraLight
        case ..<(-0.5): return FontWeight(200)   // thin
        case ..<(-0.2): return FontWeight(300)   // light
        case ..<0.115: return FontWeight(400)    // regular
        case ..<0.265: return FontWeight(500)    // medium
        case ..<0.35: return FontWeight(600)     // semibold (headline)
        case ..<0.48: return FontWeight(700)     // bold
        case ..<0.59: return FontWeight(800)     // heavy
        default: return FontWeight(900)          // black
        }
    }

    /// Native UIKit line pitch (`ascender - descender + leading`, as SwiftUI's `Text`) for a text style and trait collection.
    public static func nativeLineHeight(for style: UIFont.TextStyle, compatibleWith traits: UITraitCollection) -> CGFloat {
        let ui = UIFont.preferredFont(forTextStyle: style, compatibleWith: traits)
        return ui.lineHeight + ui.leading
    }

    public static let `default` = resolve(UITraitCollection(preferredContentSizeCategory: .large))
}

public struct Shapes: Equatable {
    public var small = Shape.rounded(8)
    public var medium = Shape.rounded(12)
    public var large = Shape.rounded(20)
    public init() {}
}

public let LocalColorScheme = staticCompositionLocalOf { ColorScheme.light }
public let LocalTypography = staticCompositionLocalOf { Typography.default }
public let LocalShapes = staticCompositionLocalOf { Shapes() }

/// `UIUserInterfaceLevel` (addendum §1): depth inside sheets, popovers, alerts and floating panels. In
/// dark mode an elevated surface shifts the whole background ladder one step brighter
/// (systemBackground #000000 → #1C1C1E, secondarySystemGroupedBackground #1C1C1E → #2C2C2E,
/// tertiarySystemGroupedBackground #2C2C2E → #3A3A3C); in light mode base and elevated are identical.
public enum UserInterfaceLevel: Equatable { case base, elevated }

public let LocalUserInterfaceLevel = staticCompositionLocalOf { UserInterfaceLevel.base }
public let LocalHighContrast = staticCompositionLocalOf { false }

/// An elevated surface (sheet, popover, alert, floating panel): provides `LocalUserInterfaceLevel =
/// .elevated` and, in dark mode, re-resolves the color scheme with the `.elevated` trait so grouped and
/// system backgrounds lift per the addendum ladder. Light mode keeps the resolved scheme untouched.
@Composable
public func ElevatedSurface(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                            content: () -> Void) {
    let colors = LocalColorScheme.current
    let highContrast = LocalHighContrast.current || UIAccessibility.isDarkerSystemColorsEnabled
    let tint = LocalTint.current ?? colors.tint
    let uiTint = UIColor(red: CGFloat(tint.r), green: CGFloat(tint.g), blue: CGFloat(tint.b), alpha: 1)
    // Resolving a scheme asks UIKit for some forty colours: kept while the tint and the contrast stay.
    let system = remember(highContrast, tint, file: file, line: line, column: column) { Ref(Optional<(base: ColorScheme, up: ColorScheme)>.none) }
    var elevated = colors
    if colors.isDark {
        if system.value == nil {
            let dark = UITraitCollection(userInterfaceStyle: .dark)
            system.value = (ColorScheme.resolve(dark, elevated: false, highContrast: highContrast, tint: uiTint),
                            ColorScheme.resolve(dark, elevated: true, highContrast: highContrast, tint: uiTint))
        }
        let (base, up) = system.value!
        // Only what is still the system's is lifted: a palette of the app's own stays.
        elevated.tint = up.tint
        if colors.background == base.background { elevated.background = up.background }
        if colors.secondaryBackground == base.secondaryBackground { elevated.secondaryBackground = up.secondaryBackground }
        if colors.tertiaryBackground == base.tertiaryBackground { elevated.tertiaryBackground = up.tertiaryBackground }
        if colors.groupedBackground == base.groupedBackground { elevated.groupedBackground = up.groupedBackground }
        if colors.secondaryGroupedBackground == base.secondaryGroupedBackground { elevated.secondaryGroupedBackground = up.secondaryGroupedBackground }
        if colors.tertiaryGroupedBackground == base.tertiaryGroupedBackground { elevated.tertiaryGroupedBackground = up.tertiaryGroupedBackground }
    }
    CompositionLocalProvider(
        LocalUserInterfaceLevel.provides(.elevated),
        LocalHighContrast.provides(highContrast),
        LocalColorScheme.provides(elevated),
        LocalContentColor.provides(elevated.label),
        file: file, line: line, column: column, content: content)
}

extension Color {
    /// One step of Increase Contrast on a tint: a fifth darker, or in dark mode a quarter of the way to white.
    func contrastStep(dark: Bool) -> Color {
        dark ? Color(red + (1 - red) * 0.25, green + (1 - green) * 0.25, blue + (1 - blue) * 0.25, alpha) : Color(red * 0.8, green * 0.8, blue * 0.8, alpha)
    }
}
extension ColorScheme {
    /// The colours inside a `NavigationStack` or a `List`. With Increase Contrast SwiftUI strengthens the tint once more in each
    /// of them, and sliders and progress bars do it again, wherever they are (iPadOS 26.5: #1E6EF4, in a list or stack #1858C3, a list in a
    /// stack or a slider in a list #13469C). Only the device's own setting does this, not one put on a view as a trait.
    nonisolated(unsafe) static var stepsTint = true
    var insideContainer: ColorScheme {
        isHighContrast && Self.stepsTint && !Mac.isOn && !TV.isOn ? deeper : self
    }
    func controlTint(_ c: Color) -> Color { isHighContrast && Self.stepsTint && !Mac.isOn && !TV.isOn ? c.contrastStep(dark: isDark) : c }
    var deeper: ColorScheme { var s = self; s.tint = tint.contrastStep(dark: isDark); return s }
}

/// `MaterialTheme` equivalent: `Theme.colors.tint`, `Theme.typography.body`, `Theme.shapes.medium`.
public enum Theme {
    public static var colors: ColorScheme { LocalColorScheme.current }
    public static var typography: Typography { LocalTypography.current }
    public static var shapes: Shapes { LocalShapes.current }
}

/// Overrides theme values for a subtree. ComposeView already provides values from its trait collection;
/// use this for app tints or custom palettes.
public func ComposeTheme(colorScheme: ColorScheme? = nil, typography: Typography? = nil, shapes: Shapes? = nil,
                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                         content: () -> Void) {
    let colors = colorScheme ?? LocalColorScheme.current
    CompositionLocalProvider(
        LocalColorScheme.provides(colors),
        LocalTypography.provides(typography ?? LocalTypography.current),
        LocalShapes.provides(shapes ?? LocalShapes.current),
        LocalContentColor.provides(colors.label),
        file: file, line: line, column: column, content: content)
}

#if os(tvOS)
/// The system colors UIKit doesn't have on a TV, with their values on iOS 26 (light, dark). Not compared with a TV yet.
private extension UIColor {
    @nonobjc static func pair(_ light: Int, _ dark: Int, _ a: CGFloat = 1, _ b: CGFloat = 1) -> UIColor {
        func c(_ v: Int, _ a: CGFloat) -> UIColor { UIColor(red: CGFloat(v >> 16) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: a) }
        return UIColor { $0.userInterfaceStyle == .dark ? c(dark, b) : c(light, a) }
    }
    @nonobjc static var systemBackground: UIColor { pair(0xFFFFFF, 0x000000) }
    @nonobjc static var secondarySystemBackground: UIColor { pair(0xF2F2F7, 0x1C1C1E) }
    @nonobjc static var tertiarySystemBackground: UIColor { pair(0xFFFFFF, 0x2C2C2E) }
    @nonobjc static var systemGroupedBackground: UIColor { pair(0xF2F2F7, 0x000000) }
    @nonobjc static var secondarySystemGroupedBackground: UIColor { pair(0xFFFFFF, 0x1C1C1E) }
    @nonobjc static var tertiarySystemGroupedBackground: UIColor { pair(0xF2F2F7, 0x2C2C2E) }
    @nonobjc static var systemFill: UIColor { pair(0x787880, 0x787880, 0.2, 0.36) }
    @nonobjc static var secondarySystemFill: UIColor { pair(0x787880, 0x787880, 0.16, 0.32) }
    @nonobjc static var tertiarySystemFill: UIColor { pair(0x767680, 0x767680, 0.12, 0.24) }
    @nonobjc static var quaternarySystemFill: UIColor { pair(0x747480, 0x747480, 0.08, 0.18) }
    @nonobjc static var systemGray2: UIColor { pair(0xAEAEB2, 0x636366) }
    @nonobjc static var systemGray3: UIColor { pair(0xC7C7CC, 0x48484A) }
    @nonobjc static var systemGray4: UIColor { pair(0xD1D1D6, 0x3A3A3C) }
    @nonobjc static var systemGray5: UIColor { pair(0xE5E5EA, 0x2C2C2E) }
    @nonobjc static var systemGray6: UIColor { pair(0xF2F2F7, 0x1C1C1E) }
}
private extension UIFont.TextStyle {
    /// A TV's largest style.
    static var largeTitle: UIFont.TextStyle { .title1 }
}
#endif
#endif
